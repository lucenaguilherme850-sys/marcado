extends Node3D
## Térreo do prédio em blocos cinza.
## Saguão (onde todos aparecem), corredor com 10 apartamentos e o elevador de carga no fim.
## O portão entre saguão e corredor só abre quando a partida começa (mínimo de 4 jogadores).

const WALL_H := 2.8
const WALL_T := 0.2
const CORRIDOR_LEN := 30.0
const CORRIDOR_HALF := 1.2
const APT_W := 6.0
const APT_DEPTH := 5.0
const DOOR_W := 1.0

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const MONSTER_SCRIPT := preload("res://scripts/monster.gd")
const SFX := preload("res://scripts/sfx.gd")

const FUSE_COUNT := 5
const MAX_CAPTURES := 4 # o grupo perde na 4ª captura
const MONSTER_START := Vector3(21.0, 0.0, 0.0)
const LOBBY_SPAWN := Vector3(-3.0, 0.1, 0.0)

# Estado da rodada (o anfitrião decide, todos recebem)
var fuses_taken: Array = [false, false, false, false, false]
var captures := 0
var ended := "" # "", "win" ou "lose"
var round_running := false

var monster: CharacterBody3D
var fuse_nodes: Array[Node3D] = []
var cling_spots: Array = [] # {pos, normal, stand}
var nav_nodes: Array[Vector3] = []
var nav_edges: Dictionary = {}
var _elevator_mat: StandardMaterial3D
var _elevator_label: Label3D
var _win_check := 0.0

var players_root: Node3D
var spawner: MultiplayerSpawner
var gate: StaticBody3D
var _flicker_lights: Array[OmniLight3D] = []
var _rng := RandomNumberGenerator.new()

var _mat_wall := _mat(Color(0.42, 0.42, 0.40))
var _mat_floor := _mat(Color(0.22, 0.21, 0.20))
var _mat_ceiling := _mat(Color(0.30, 0.30, 0.30))
var _mat_prop := _mat(Color(0.35, 0.32, 0.28))
var _mat_gate := _mat(Color(0.5, 0.15, 0.12))
var _mat_elevator := _mat(Color(0.55, 0.5, 0.25))


func _init() -> void:
	name = "World"
	players_root = Node3D.new()
	players_root.name = "Players"
	add_child(players_root)

	spawner = MultiplayerSpawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.spawn_path = NodePath("../Players")
	spawner.spawn_limit = 6
	spawner.spawn_function = _spawn_player

	_rng.seed = 1234 # mesmo mapa em todos os computadores
	_build_environment()
	_build_level()
	_build_nav()
	_build_cling_spots()
	_build_fuses()

	monster = MONSTER_SCRIPT.new()
	monster.world = self
	monster.position = MONSTER_START
	add_child(monster)

	var amb := AudioStreamPlayer.new()
	amb.stream = SFX.drone()
	amb.volume_db = -14.0
	amb.autoplay = true
	add_child(amb)


# --- Jogadores ---

func spawn_player(peer_id: int) -> void:
	# Só o anfitrião chama isto; o spawner replica para todos.
	if players_root.has_node(str(peer_id)):
		return
	var i := players_root.get_child_count()
	# Duas filas de 3 no saguão, alinhadas com a entrada do corredor.
	var pos := Vector3(-2.0 - (i / 2) * 1.5, 0.1, -0.6 + (i % 2) * 1.2)
	# Todos começam olhando para o corredor (eixo +X), não para a parede do saguão.
	spawner.spawn([peer_id, pos, -PI / 2.0])


func despawn_player(peer_id: int) -> void:
	var node := players_root.get_node_or_null(str(peer_id))
	if node:
		node.queue_free()


func _spawn_player(data: Variant) -> Node:
	var p: CharacterBody3D = PLAYER_SCRIPT.new()
	p.name = str(data[0])
	p.position = data[1]
	p.rotation.y = data[2]
	return p


func open_gate() -> void:
	if is_instance_valid(gate):
		gate.queue_free()


# --- Mapa ---

func _build_level() -> void:
	var x0 := -8.0
	var x1 := CORRIDOR_LEN + 0.5
	var zmax := CORRIDOR_HALF + APT_DEPTH
	# Chão e teto
	_box(Vector3((x0 + x1) / 2.0, -0.1, 0), Vector3(x1 - x0, 0.2, zmax * 2.0), _mat_floor)
	_box(Vector3((x0 + x1) / 2.0, WALL_H + 0.1, 0), Vector3(x1 - x0, 0.2, zmax * 2.0), _mat_ceiling)

	# Saguão
	_wall_x(-8.0, -4.0, 4.0)
	_wall_z(4.0, -8.0, 0.0)
	_wall_z(-4.0, -8.0, 0.0)
	_wall_x(0.0, CORRIDOR_HALF, 4.0)
	_wall_x(0.0, -4.0, -CORRIDOR_HALF)

	# Portão vermelho entre saguão e corredor
	gate = _box(Vector3(0.0, WALL_H / 2.0, 0.0), Vector3(WALL_T, WALL_H, CORRIDOR_HALF * 2.0), _mat_gate)
	gate.name = "Gate"

	# Corredor com portas dos apartamentos
	var door_centers: Array[float] = []
	for i in int(CORRIDOR_LEN / APT_W):
		door_centers.append(i * APT_W + APT_W / 2.0)
	_wall_z_with_doors(CORRIDOR_HALF, 0.0, CORRIDOR_LEN, door_centers)
	_wall_z_with_doors(-CORRIDOR_HALF, 0.0, CORRIDOR_LEN, door_centers)

	# Apartamentos (5 de cada lado)
	for i in int(CORRIDOR_LEN / APT_W) + 1:
		var x := i * APT_W
		_wall_x(x, CORRIDOR_HALF, zmax)
		_wall_x(x, -zmax, -CORRIDOR_HALF)
	_wall_z(zmax, 0.0, CORRIDOR_LEN)
	_wall_z(-zmax, 0.0, CORRIDOR_LEN)

	# Móveis em blocos, para quebrar a visão e dar onde se esconder
	for i in int(CORRIDOR_LEN / APT_W):
		for side in [1.0, -1.0]:
			for k in 2:
				# Longe da linha da porta (caminho do monstro) e da parede do fundo (fusível e esconderijo).
				var d := i * APT_W + APT_W / 2.0
				var px := d + (1.0 if k == 0 else -1.0) * _rng.randf_range(1.5, 2.3)
				var pz: float = side * _rng.randf_range(CORRIDOR_HALF + 1.5, zmax - 1.6)
				var s := Vector3(_rng.randf_range(0.6, 1.6), _rng.randf_range(0.5, 1.4), _rng.randf_range(0.6, 1.2))
				_box(Vector3(px, s.y / 2.0, pz), s, _mat_prop)

	# Elevador de carga no fim do corredor (a saída)
	_elevator_mat = _mat_elevator.duplicate()
	var elev := _box(Vector3(CORRIDOR_LEN + 0.2, WALL_H / 2.0, 0.0), Vector3(WALL_T * 2.0, WALL_H, CORRIDOR_HALF * 2.0), _elevator_mat)
	elev.name = "Elevator"
	var sign_label := Label3D.new()
	sign_label.text = "ELEVADOR DE CARGA\nsem energia"
	sign_label.font_size = 48
	sign_label.pixel_size = 0.004
	sign_label.position = Vector3(CORRIDOR_LEN - 0.05, 2.1, 0.0)
	sign_label.rotation.y = -PI / 2.0
	sign_label.modulate = Color(1, 0.85, 0.4, 0.8)
	add_child(sign_label)
	_elevator_label = sign_label

	# Luzes fracas do corredor, algumas piscando
	for i in 6:
		var light := OmniLight3D.new()
		light.position = Vector3(2.5 + i * 5.5, WALL_H - 0.3, 0.0)
		light.omni_range = 4.0
		light.light_energy = 0.35
		light.light_color = Color(1.0, 0.85, 0.65)
		add_child(light)
		if i % 2 == 1:
			_flicker_lights.append(light)

	var lobby_light := OmniLight3D.new()
	lobby_light.position = Vector3(-4.0, WALL_H - 0.3, 0.0)
	lobby_light.omni_range = 7.0
	lobby_light.light_energy = 0.6
	add_child(lobby_light)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.08, 0.08, 0.1)
	env.ambient_light_energy = 0.4
	env.fog_enabled = true
	env.fog_light_color = Color(0.02, 0.02, 0.03)
	env.fog_density = 0.06
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _process(delta: float) -> void:
	for l in _flicker_lights:
		if randf() < 0.04:
			l.light_energy = 0.0 if l.light_energy > 0.1 else 0.35
	# Fuga: com os 5 fusíveis, todos os vivos precisam entrar no elevador.
	if round_running and ended == "" and _is_host():
		_win_check -= delta
		if _win_check <= 0.0:
			_win_check = 0.5
			if fuses_taken.count(true) == FUSE_COUNT and _all_in_elevator():
				_finish("win")


# --- Rodada (anfitrião) ---

func start_round() -> void:
	if not _is_host():
		return
	fuses_taken = [false, false, false, false, false]
	captures = 0
	ended = ""
	_apply_state.rpc(fuses_taken, captures, ended, true)
	monster.start_round(MONSTER_START)


func restart_round() -> void:
	if not _is_host():
		return
	for p in players_root.get_children():
		p.teleport.rpc_id(p.name.to_int(), _lobby_spot(p.get_index()))
	start_round()


func on_player_caught(peer: int) -> void:
	var p := get_player(peer)
	if p:
		p.teleport.rpc_id(peer, _lobby_spot(p.get_index()))
	captures += 1
	_apply_state.rpc(fuses_taken, captures, ended, round_running)
	_announce.rpc("%s foi pego! (%d/%d)" % [Net.players.get(peer, "Alguém"), captures, MAX_CAPTURES])
	if captures >= MAX_CAPTURES:
		_finish("lose")


func sync_state_to(peer: int) -> void:
	_apply_state.rpc_id(peer, fuses_taken, captures, ended, round_running)


func _finish(result: String) -> void:
	ended = result
	monster.reset_idle(MONSTER_START)
	_apply_state.rpc(fuses_taken, captures, ended, round_running)


func _all_in_elevator() -> bool:
	if players_root.get_child_count() == 0:
		return false
	for p in players_root.get_children():
		var pos: Vector3 = p.global_position
		if pos.x < CORRIDOR_LEN - 1.8 or absf(pos.z) > CORRIDOR_HALF:
			return false
	return true


func _lobby_spot(i: int) -> Vector3:
	return Vector3(-2.0 - (i / 2) * 1.5, 0.1, -0.6 + (i % 2) * 1.2)


func _is_host() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server()


func get_player(peer: int) -> Node3D:
	return players_root.get_node_or_null(str(peer))


func local_player() -> Node3D:
	if not multiplayer.has_multiplayer_peer():
		return null
	return get_player(multiplayer.get_unique_id())


# --- Rede: estado, fusíveis e olhares ---

@rpc("authority", "call_local", "reliable")
func _apply_state(fuses: Array, caps: int, end_result: String, running: bool) -> void:
	fuses_taken = fuses
	captures = caps
	ended = end_result
	round_running = running
	for i in FUSE_COUNT:
		fuse_nodes[i].visible = not fuses_taken[i]
	var found := fuses_taken.count(true)
	if found == FUSE_COUNT:
		_elevator_mat.albedo_color = Color(0.3, 0.7, 0.35)
		_elevator_label.text = "ELEVADOR DE CARGA\nENTREM TODOS"
	else:
		_elevator_mat.albedo_color = Color(0.55, 0.5, 0.25)
		_elevator_label.text = "ELEVADOR DE CARGA\nsem energia"
	var me := local_player()
	if me:
		me.on_round_state(found, captures, MAX_CAPTURES, ended)


@rpc("authority", "call_local", "reliable")
func _announce(text: String) -> void:
	var me := local_player()
	if me:
		me.show_message(text, 3.0)


## O jogador pede para pegar um fusível; o anfitrião confere e avisa todos.
@rpc("any_peer", "call_local", "reliable")
func request_fuse(index: int) -> void:
	if not _is_host() or ended != "" or not round_running:
		return
	if index < 0 or index >= FUSE_COUNT or fuses_taken[index]:
		return
	var sender := multiplayer.get_remote_sender_id()
	var p := get_player(sender if sender != 0 else 1)
	if p == null or p.global_position.distance_to(fuse_nodes[index].global_position) > 3.0:
		return
	fuses_taken[index] = true
	_apply_state.rpc(fuses_taken, captures, ended, round_running)
	_fuse_sound.rpc(index)
	var found: int = fuses_taken.count(true)
	_announce.rpc("%s achou um fusível (%d/%d)" % [Net.players.get(p.name.to_int(), "Alguém"), found, FUSE_COUNT])
	if found == FUSE_COUNT:
		_announce.rpc("Todos os fusíveis! Corram para o elevador no fim do corredor.")


@rpc("authority", "call_local", "reliable")
func _fuse_sound(index: int) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = SFX.pickup()
	a.position = fuse_nodes[index].position
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)


## Cada jogador avisa se está olhando para o monstro (0 = não, 1 = de perto, 2 = de longe com lanterna).
@rpc("any_peer", "call_local", "reliable")
func report_look(kind: int) -> void:
	if not _is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if ended == "" and round_running:
		monster.report_look(sender, kind)


# --- Navegação simples do monstro (grafo de pontos) ---

func _build_nav() -> void:
	var lobby := _nav_add(Vector3(-4.0, 0, 0))
	var xs: Array[float] = [0.8]
	for i in int(CORRIDOR_LEN / APT_W):
		xs.append(i * APT_W + APT_W / 2.0)
		if i > 0:
			xs.append(i * APT_W)
	xs.append(CORRIDOR_LEN - 0.7)
	xs.sort()
	var corridor: Dictionary = {}
	var prev := lobby
	for x in xs:
		var n := _nav_add(Vector3(x, 0, 0))
		corridor[x] = n
		_nav_link(prev, n)
		prev = n
	for i in int(CORRIDOR_LEN / APT_W):
		var d := i * APT_W + APT_W / 2.0
		for side in [1.0, -1.0]:
			var door := _nav_add(Vector3(d, 0, side * (CORRIDOR_HALF + 0.7)))
			var room := _nav_add(Vector3(d, 0, side * (CORRIDOR_HALF + 2.5)))
			_nav_link(corridor[d], door)
			_nav_link(door, room)


func _nav_add(p: Vector3) -> int:
	nav_nodes.append(p)
	nav_edges[nav_nodes.size() - 1] = []
	return nav_nodes.size() - 1


func _nav_link(a: int, b: int) -> void:
	nav_edges[a].append(b)
	nav_edges[b].append(a)


func random_nav_point() -> Vector3:
	return nav_nodes[randi_range(1, nav_nodes.size() - 1)]


func path_between(from: Vector3, to: Vector3) -> Array[Vector3]:
	var a := _nearest_visible_node(from)
	var b := _nearest_visible_node(to)
	var prev := {a: -1}
	var queue: Array[int] = [a]
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		if cur == b:
			break
		for nb in nav_edges[cur]:
			if not prev.has(nb):
				prev[nb] = cur
				queue.append(nb)
	var out: Array[Vector3] = []
	var c := b
	while c != -1 and prev.has(c):
		out.push_front(nav_nodes[c])
		c = prev[c]
	out.append(Vector3(to.x, 0, to.z))
	return out


func _nearest_visible_node(p: Vector3) -> int:
	var best := 0
	var best_d := INF
	var fallback := 0
	var fallback_d := INF
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var exclude: Array[RID] = [monster.get_rid()]
	for c in players_root.get_children():
		exclude.append(c.get_rid())
	for i in nav_nodes.size():
		var d := p.distance_to(nav_nodes[i])
		if d < fallback_d:
			fallback_d = d
			fallback = i
		if d < best_d and space:
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, nav_nodes[i] + Vector3.UP)
			q.exclude = exclude
			if space.intersect_ray(q).is_empty():
				best_d = d
				best = i
	return best if best_d < INF else fallback


# --- Esconderijos do monstro e fusíveis ---

func _build_cling_spots() -> void:
	var inner := CORRIDOR_HALF - WALL_T / 2.0
	# Paredes do corredor, entre as portas
	for x in [1.6, 6.0, 12.0, 18.0, 24.0, 28.6]:
		for side in [1.0, -1.0]:
			cling_spots.append({
				"pos": Vector3(x, 0, side * (inner - 0.05)),
				"normal": Vector3(0, 0, -side),
				"stand": Vector3(x, 0, side * (inner - 0.6)),
			})
	# Parede do fundo de cada apartamento
	var back := CORRIDOR_HALF + APT_DEPTH - WALL_T / 2.0
	for i in int(CORRIDOR_LEN / APT_W):
		var d := i * APT_W + APT_W / 2.0
		for side in [1.0, -1.0]:
			cling_spots.append({
				"pos": Vector3(d - 1.2, 0, side * (back - 0.05)),
				"normal": Vector3(0, 0, -side),
				"stand": Vector3(d - 1.2, 0, side * (back - 0.6)),
			})


func _build_fuses() -> void:
	var rooms: Array = []
	for i in int(CORRIDOR_LEN / APT_W):
		for side in [1.0, -1.0]:
			rooms.append([i * APT_W + APT_W / 2.0, side])
	# Sorteio com semente fixa: igual em todos os computadores.
	for i in range(rooms.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = rooms[i]
		rooms[i] = rooms[j]
		rooms[j] = tmp
	var back := CORRIDOR_HALF + APT_DEPTH - WALL_T / 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.75, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.4, 0.05)
	for f in FUSE_COUNT:
		var d: float = rooms[f][0]
		var side: float = rooms[f][1]
		var fuse := Node3D.new()
		fuse.name = "Fuse%d" % f
		fuse.position = Vector3(d + 1.0, 1.0, side * (back - 0.1))
		var mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.34, 0.12)
		mesh.mesh = bm
		mesh.material_override = mat
		fuse.add_child(mesh)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.7, 0.2)
		glow.light_energy = 0.25
		glow.omni_range = 1.4
		fuse.add_child(glow)
		var area := Area3D.new()
		area.collision_layer = 4
		area.collision_mask = 0
		area.set_meta("fuse_index", f)
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.35
		cs.shape = sph
		area.add_child(cs)
		fuse.add_child(area)
		add_child(fuse)
		fuse_nodes.append(fuse)


# --- Ajudantes de construção ---

func _wall_x(x: float, z_from: float, z_to: float) -> void:
	var len := absf(z_to - z_from)
	_box(Vector3(x, WALL_H / 2.0, (z_from + z_to) / 2.0), Vector3(WALL_T, WALL_H, len), _mat_wall)


func _wall_z(z: float, x_from: float, x_to: float) -> void:
	var len := absf(x_to - x_from)
	_box(Vector3((x_from + x_to) / 2.0, WALL_H / 2.0, z), Vector3(len, WALL_H, WALL_T), _mat_wall)


func _wall_z_with_doors(z: float, x_from: float, x_to: float, doors: Array[float]) -> void:
	var cursor := x_from
	for d in doors:
		var a := d - DOOR_W / 2.0
		if a > cursor:
			_wall_z(z, cursor, a)
		# Verga em cima da porta
		_box(Vector3(d, WALL_H - 0.3, z), Vector3(DOOR_W, 0.6, WALL_T), _mat_wall)
		cursor = d + DOOR_W / 2.0
	if x_to > cursor:
		_wall_z(z, cursor, x_to)


func _box(center: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = material
	body.add_child(mesh)
	add_child(body)
	return body


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m
