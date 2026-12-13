extends Node3D
## O andar do prédio, montado a partir de um mapa em texto (MAP).
## Para mudar o mapa, edite o desenho abaixo. Cada caractere é um quadrado de 1,5 m:
##   #  parede            .  chão              S  saguão (onde todos nascem)
##   G  portão do saguão  D  porta             E  elevador (saída)
##   X  área do elevador  P  móvel             F  caixa onde pode haver fusível
##   H  armário (esconderijo)                  L  lâmpada no teto

const MAP := """
##############################################
###########.P.F.P#...F..####F......#PP.F..####
###########...P..#....P.####....P..#......####
###########.....H#HP..P.####......H#.P...H####
###########......#......####.......#......####
#############D######D##########D######D#######
########....L.................H.......L......#
########....H.......L.........L..............#
########..###D######D####..####D######D####..#
########..#......#......#..#.......#......#.H#
#SSSSSS#L.#HP....#P..P.H#L.#....P..#.P...P#..#
#SSSSSS#..#.P....#......#..#H......#....PH#..#
#SSSSSSG..#...FP.#P..F..#..#....FP.#F.....#XXE
#SSSSSSG..###############H.################XXE
#SSSSSSG..#.P.F..#...PPF#..#.PP...F#F....P#XXE
#SSSSSS#..#.....H#......#..#.......#H..PP.#..#
#SSSSSS#.H#....PP#H..P..#.L#HP.....#......#.L#
########..#......#......#..#.......#......#..#
########..###D######D####..####D######D####..#
########........H...L...........L............#
########....L.....................H.....L....#
#############D######D##########D######D#######
###########......#......####.......#......####
###########.....H#.....H####.......#.P....####
###########.P...P#...P..####......H#H...P.####
###########.P...F#...FPP####F...P..#....PF####
##############################################
"""

const CELL := 1.5
const WALL_H := 3.0
const FUSE_COUNT := 5
const MAX_CAPTURES := 4 # o grupo perde na 4ª captura
const MONSTER_START_CELL := Vector2i(40, 7)

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const MONSTER_SCRIPT := preload("res://scripts/monster.gd")
const SFX := preload("res://scripts/sfx.gd")
const LORE := preload("res://scripts/lore.gd")
const NOTE_COUNT := 8

var players_root: Node3D
var spawner: MultiplayerSpawner
var monster: CharacterBody3D

# Estado da rodada (o anfitrião decide, todos recebem)
var fuses_taken: Array = [false, false, false, false, false]
var fuse_cells: Array = [] # índice da caixa (candidato) de cada fusível nesta rodada
var captures := 0
var ended := "" # "", "win" ou "lose"
var round_running := false

var grid: PackedStringArray
var width := 0
var height := 0
var astar := AStarGrid2D.new()
var cling_spots: Array = [] # {pos, normal, stand}
var fuse_nodes: Array[Node3D] = []
var fuse_candidates: Array[Vector3] = [] # topo de cada caixa F
var closets: Array = [] # {pos, exit}
var spawn_points: Array[Vector3] = []
var _gate_bodies: Array[Node] = []
var _exit_cells: Array[Vector2i] = []
var _flicker_lights: Array[OmniLight3D] = []
var _elevator_mat: StandardMaterial3D
var _elevator_label: Label3D
var _win_check := 0.0
var note_nodes: Array[Node3D] = [] # bilhetes espalhados pelo prédio
var scratch_closets: Array[int] = [] # armários com riscos de dias na madeira
var _phone_in := -1.0
var _phone_player: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()

var _mat_wall := _dirty_mat(Color(0.46, 0.44, 0.38), 0.55, 3.0)
var _mat_floor := _dirty_mat(Color(0.24, 0.22, 0.2), 0.6, 1.5)
var _mat_ceiling := _dirty_mat(Color(0.3, 0.29, 0.27), 0.5, 2.0)
var _lights: Array[OmniLight3D] = []
var _ambient_timer := 8.0
var _ambient_variants: Dictionary = {}
var _mat_prop := _mat(Color(0.35, 0.32, 0.28))
var _mat_crate := _mat(Color(0.33, 0.28, 0.2))
var _mat_closet := _mat(Color(0.25, 0.18, 0.12))
var _mat_gate := _mat(Color(0.5, 0.15, 0.12))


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
	_parse_map()
	_build_environment()
	_build_level()
	_build_nav()
	_build_notes()

	for i in FUSE_COUNT:
		fuse_nodes.append(_make_fuse(i))
		fuse_cells.append(i)

	monster = MONSTER_SCRIPT.new()
	monster.world = self
	monster.position = cell_to_world(MONSTER_START_CELL)
	add_child(monster)

	var amb := AudioStreamPlayer.new()
	amb.stream = SFX.get_sound("drone")
	amb.bus = "Mundo"
	amb.volume_db = -12.0
	amb.autoplay = true
	add_child(amb)


# --- Bilhetes da história ---

func _build_notes() -> void:
	# Escolhe 8 paredes bem espalhadas (sempre as mesmas, em todos os computadores).
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var order := range(cling_spots.size())
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var picked: Array[Vector3] = []
	for min_dist in [16.0, 11.0, 7.0, 3.0]:
		for idx in order:
			if note_nodes.size() >= NOTE_COUNT:
				break
			var spot: Dictionary = cling_spots[idx]
			var ok := true
			for q in picked:
				if q.distance_to(spot.stand) < min_dist:
					ok = false
					break
			if ok:
				picked.append(spot.stand)
				note_nodes.append(_make_note(note_nodes.size(), spot))
	# Alguns armários têm riscos na madeira (a pista dos dias contados).
	for k in [3, 11, 19]:
		if k < closets.size():
			scratch_closets.append(k)


func _make_note(i: int, spot: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Note%d" % i
	n.set_meta("note_index", i)
	var normal: Vector3 = spot.normal
	n.position = spot.pos + normal * 0.03 + Vector3(0, 1.3 - spot.pos.y, 0)
	n.basis = Basis.looking_at(-normal, Vector3.UP)
	add_child(n)
	n.rotate_object_local(Vector3(0, 0, 1), randf_range(-0.12, 0.12))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.55, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(0.12, 0.1, 0.06)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.44)
	mesh.mesh = quad
	mesh.material_override = mat
	n.add_child(mesh)
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("note_index", i)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.6, 0.3)
	cs.shape = box
	cs.position = Vector3(0, 0, 0.12)
	area.add_child(cs)
	n.add_child(area)
	return n


## Chamado pelo jogador local ao ler um bilhete: o 4º dispara um telefone tocando.
func on_note_read(total_read: int) -> void:
	if total_read == 4 and _phone_in < 0.0:
		_phone_in = 12.0


func _update_phone(delta: float, me: Node3D) -> void:
	if _phone_in < 0.0 or me == null:
		return
	_phone_in -= delta
	if _phone_in > 0.0:
		return
	_phone_in = -1.0
	# Toca dentro da parede do bilhete não lido mais próximo (ou de qualquer um).
	var best: Node3D = null
	for n in note_nodes:
		if me.notes_seen.has(int(n.get_meta("note_index"))):
			continue
		if best == null or n.global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position):
			best = n
	if best == null:
		return
	if _phone_player == null:
		_phone_player = AudioStreamPlayer3D.new()
		_phone_player.stream = SFX.get_sound("telefone")
		_phone_player.bus = "Mundo"
		_phone_player.unit_size = 6.0
		_phone_player.max_distance = 40.0
		add_child(_phone_player)
	_phone_player.global_position = best.global_position
	_phone_player.play()
	me.show_message("Um telefone toca dentro da parede...", 3.0)


# --- Mapa ---

func _parse_map() -> void:
	for line in MAP.split("\n"):
		if line.strip_edges() != "":
			grid.append(line)
	height = grid.size()
	width = grid[0].length()


func tile(c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
		return "#"
	return grid[c.y][c.x]


func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL + CELL / 2.0, 0.0, c.y * CELL + CELL / 2.0)


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))


func _walkable_char(ch: String) -> bool:
	return ch in [".", "S", "G", "D", "X", "L"]


func _build_level() -> void:
	var size := Vector3(width * CELL, 0.2, height * CELL)
	_box(Vector3(size.x / 2.0, -0.1, size.z / 2.0), size, _mat_floor)
	_box(Vector3(size.x / 2.0, WALL_H + 0.1, size.z / 2.0), size, _mat_ceiling)

	# Paredes: junta quadrados seguidos de "#" numa linha só, para ter menos peças.
	for y in height:
		var x := 0
		while x < width:
			if tile(Vector2i(x, y)) == "#":
				var start := x
				while x < width and tile(Vector2i(x, y)) == "#":
					x += 1
				var run := x - start
				_box(Vector3((start + run / 2.0) * CELL, WALL_H / 2.0, y * CELL + CELL / 2.0), Vector3(run * CELL, WALL_H, CELL), _mat_wall)
			else:
				x += 1

	_elevator_mat = _mat(Color(0.55, 0.5, 0.25))
	var lobby_cells: Array[Vector2i] = []
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			var p := cell_to_world(c)
			match tile(c):
				"D":
					_box(p + Vector3(0, WALL_H - 0.35, 0), Vector3(CELL, 0.7, CELL), _mat_wall)
				"G":
					_gate_bodies.append(_box(p + Vector3(0, WALL_H / 2.0, 0), Vector3(CELL, WALL_H, CELL), _mat_gate))
				"E":
					_box(p + Vector3(0, WALL_H / 2.0, 0), Vector3(CELL, WALL_H, CELL), _elevator_mat)
				"X":
					_exit_cells.append(c)
				"P":
					var s := Vector3(_rng.randf_range(0.7, 1.3), _rng.randf_range(0.5, 1.4), _rng.randf_range(0.7, 1.3))
					_box(p + Vector3(_rng.randf_range(-0.1, 0.1), s.y / 2.0, _rng.randf_range(-0.1, 0.1)), s, _mat_prop)
				"F":
					_box(p + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), _mat_crate)
					fuse_candidates.append(p + Vector3(0, 0.97, 0))
				"H":
					_make_closet(c)
				"L":
					var r := _rng.randf()
					if r < 0.15:
						pass # lâmpada queimada: fica escuro de propósito
					else:
						_add_light(p, 5.5, 0.5, r < 0.5)
				"S":
					lobby_cells.append(c)

	# Saguão: luz própria e lugares de nascimento perto do portão.
	_add_light(cell_to_world(Vector2i(3, 13)), 8.0, 0.6, false)
	for c in lobby_cells:
		if c.x >= 4 and c.y >= 11 and c.y <= 15:
			spawn_points.append(cell_to_world(c) + Vector3(0, 0.1, 0))
	spawn_points.sort_custom(func(a, b): return a.x > b.x)

	# Placa do elevador
	_elevator_label = Label3D.new()
	_elevator_label.font_size = 48
	_elevator_label.pixel_size = 0.004
	_elevator_label.modulate = Color(1, 0.85, 0.4, 0.85)
	var e := cell_to_world(Vector2i(width - 1, 13))
	_elevator_label.position = e + Vector3(-CELL / 2.0 - 0.02, 2.4, 0)
	_elevator_label.rotation.y = -PI / 2.0
	add_child(_elevator_label)
	_update_elevator(false)

	_build_cling_spots()


func _make_closet(c: Vector2i) -> void:
	var p := cell_to_world(c)
	# A porta do armário fica virada para o primeiro chão livre ao lado.
	var exit := p
	var facing := Vector3.FORWARD
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if _walkable_char(tile(c + d)):
			exit = cell_to_world(c + d) + Vector3(0, 0.1, 0)
			facing = Vector3(d.x, 0, d.y)
			break
	var body := _box(p + Vector3(0, 1.1, 0), Vector3(1.1, 2.2, 1.1), _mat_closet)
	# Frestas na frente, para parecer um armário.
	for i in 3:
		var slit := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.7, 0.03, 0.02)
		slit.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.04, 0.03)
		slit.material_override = m
		slit.position = facing * 0.56 + Vector3(0, 0.5 + i * 0.12, 0)
		slit.look_at_from_position(slit.position, slit.position + facing, Vector3.UP)
		body.add_child(slit)
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("closet_index", closets.size())
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.2, 2.2, 1.2)
	cs.shape = bs
	area.add_child(cs)
	body.add_child(area)
	closets.append({"pos": p + Vector3(0, 0.15, 0), "exit": exit})


func _make_fuse(i: int) -> Node3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.75, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.4, 0.05)
	var fuse := Node3D.new()
	fuse.name = "Fuse%d" % i
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.34, 0.12)
	mesh.mesh = bm
	mesh.material_override = mat
	fuse.add_child(mesh)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.2)
	glow.light_energy = 0.3
	glow.omni_range = 1.6
	fuse.add_child(glow)
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("fuse_index", i)
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.35
	cs.shape = sph
	area.add_child(cs)
	fuse.add_child(area)
	fuse.visible = false
	add_child(fuse)
	return fuse


func _add_light(p: Vector3, light_range: float, energy: float, flicker: bool) -> void:
	var light := OmniLight3D.new()
	light.position = p + Vector3(0, WALL_H - 0.3, 0)
	light.omni_range = light_range
	light.light_energy = energy
	light.light_color = Color(1.0, 0.82, 0.6)
	light.shadow_enabled = true
	light.light_volumetric_fog_energy = 1.5
	light.set_meta("base", energy)
	add_child(light)
	_lights.append(light)
	# Lâmpada visível no teto
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	bulb.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.8, 0.55)
	bm.albedo_color = Color(1, 0.9, 0.7)
	bulb.material_override = bm
	bulb.position = Vector3(0, 0.15, 0)
	light.add_child(bulb)
	light.set_meta("bulb", bm)
	if flicker:
		_flicker_lights.append(light)


func _build_cling_spots() -> void:
	# Paredes ao lado de chão comum (fora do saguão), uma a cada poucas, para o monstro grudar.
	var dirs := [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			if not tile(c) in [".", "L"]:
				continue
			for d in dirs:
				if tile(c + d) == "#" and _rng.randf() < 0.22:
					var dir := Vector3(d.x, 0, d.y)
					var center := cell_to_world(c)
					cling_spots.append({
						"pos": center + dir * (CELL / 2.0 - 0.05),
						"normal": -dir,
						"stand": center,
					})


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.07, 0.07, 0.09)
	env.ambient_light_energy = 0.3 # bem escuro: a lanterna é a principal fonte de luz
	env.fog_enabled = true
	env.fog_light_color = Color(0.015, 0.015, 0.02)
	env.fog_density = 0.035
	# Neblina volumétrica: a luz da lanterna e das lâmpadas vira "feixe" no ar (só no Forward+).
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.015
	env.volumetric_fog_albedo = Color(0.8, 0.78, 0.72)
	env.volumetric_fog_length = 30.0
	env.ssao_enabled = true
	env.ssao_intensity = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.75 # cores lavadas, de prédio abandonado
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


# --- Navegação do monstro (grade com A*) ---

func _build_nav() -> void:
	astar.region = Rect2i(0, 0, width, height)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in height:
		for x in width:
			var ch := tile(Vector2i(x, y))
			astar.set_point_solid(Vector2i(x, y), not _walkable_char(ch) or ch == "G")


func path_between(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a := _nearest_open(world_to_cell(from))
	var b := _nearest_open(world_to_cell(to))
	for c in astar.get_id_path(a, b):
		out.append(cell_to_world(c))
	if not out.is_empty():
		out.pop_front()
	out.append(Vector3(to.x, 0, to.z))
	return out


func _nearest_open(c: Vector2i) -> Vector2i:
	if astar.is_in_boundsv(c) and not astar.is_point_solid(c):
		return c
	for r in range(1, 4):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if astar.is_in_boundsv(n) and not astar.is_point_solid(n):
					return n
	return c


func random_nav_point() -> Vector3:
	while true:
		var c := Vector2i(randi_range(8, width - 2), randi_range(1, height - 2))
		if not astar.is_point_solid(c) and tile(c) != "S":
			return cell_to_world(c)
	return Vector3.ZERO


# --- Jogadores ---

func spawn_player(peer_id: int) -> void:
	# Só o anfitrião chama isto; o spawner replica para todos.
	if players_root.has_node(str(peer_id)):
		return
	spawner.spawn([peer_id, lobby_spot(players_root.get_child_count()), -PI / 2.0])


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


func lobby_spot(i: int) -> Vector3:
	return spawn_points[i % spawn_points.size()]


func get_player(peer: int) -> Node3D:
	return players_root.get_node_or_null(str(peer))


func local_player() -> Node3D:
	if not multiplayer.has_multiplayer_peer():
		return null
	return get_player(multiplayer.get_unique_id())


func open_gate() -> void:
	for g in _gate_bodies:
		if is_instance_valid(g):
			g.queue_free()
	_gate_bodies.clear()
	for y in height:
		for x in width:
			if tile(Vector2i(x, y)) == "G":
				astar.set_point_solid(Vector2i(x, y), false)


# --- Rodada (anfitrião) ---

func _process(delta: float) -> void:
	_update_lights()
	_update_phone(delta, local_player())
	_update_ambient_events(delta)
	if round_running and ended == "" and _is_host():
		_win_check -= delta
		if _win_check <= 0.0:
			_win_check = 0.5
			if fuses_taken.count(true) == FUSE_COUNT and _all_in_elevator():
				# Quem entra marcado leva o monstro junto para fora do prédio.
				_finish("bad" if monster.marked_peer != 0 else "win")


func start_round() -> void:
	if not _is_host():
		return
	# Sorteia em quais caixas estão os 5 fusíveis (muda a cada partida).
	var idx := range(fuse_candidates.size())
	idx.shuffle()
	fuse_cells = idx.slice(0, FUSE_COUNT)
	fuses_taken = [false, false, false, false, false]
	captures = 0
	ended = ""
	_apply_state.rpc(fuses_taken, fuse_cells, captures, ended, true)
	monster.start_round(cell_to_world(MONSTER_START_CELL))


func restart_round() -> void:
	if not _is_host():
		return
	var i := 0
	for p in players_root.get_children():
		p.teleport.rpc_id(p.name.to_int(), lobby_spot(i))
		i += 1
	start_round()


func on_player_caught(peer: int) -> void:
	var p := get_player(peer)
	if p:
		p.teleport.rpc_id(peer, lobby_spot(p.get_index()))
	captures += 1
	_apply_state.rpc(fuses_taken, fuse_cells, captures, ended, round_running)
	_announce.rpc("%s foi pego! (%d/%d)" % [Net.players.get(peer, "Alguém"), captures, MAX_CAPTURES])
	if captures >= MAX_CAPTURES:
		_finish("lose")


func sync_state_to(peer: int) -> void:
	_apply_state.rpc_id(peer, fuses_taken, fuse_cells, captures, ended, round_running)


func _finish(result: String) -> void:
	ended = result
	monster.reset_idle(cell_to_world(MONSTER_START_CELL))
	_apply_state.rpc(fuses_taken, fuse_cells, captures, ended, round_running)


func _all_in_elevator() -> bool:
	if players_root.get_child_count() == 0:
		return false
	for p in players_root.get_children():
		if not world_to_cell(p.global_position) in _exit_cells:
			return false
	return true


func _is_host() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server()


func _update_elevator(open: bool) -> void:
	_elevator_mat.albedo_color = Color(0.3, 0.7, 0.35) if open else Color(0.55, 0.5, 0.25)
	_elevator_label.text = "ELEVADOR DE CARGA\nENTREM TODOS\n(sem ninguém marcado)" if open else "ELEVADOR DE CARGA\nsem energia"


# --- Rede: estado, fusíveis e olhares ---

@rpc("authority", "call_local", "reliable")
func _apply_state(fuses: Array, cells: Array, caps: int, end_result: String, running: bool) -> void:
	fuses_taken = fuses
	fuse_cells = cells
	captures = caps
	ended = end_result
	round_running = running
	for i in FUSE_COUNT:
		fuse_nodes[i].position = fuse_candidates[int(fuse_cells[i]) % fuse_candidates.size()]
		fuse_nodes[i].visible = running and not fuses_taken[i]
	var found := fuses_taken.count(true)
	_update_elevator(found == FUSE_COUNT)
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
	_apply_state.rpc(fuses_taken, fuse_cells, captures, ended, round_running)
	_fuse_sound.rpc(index)
	var found: int = fuses_taken.count(true)
	_announce.rpc("%s achou um fusível (%d/%d)" % [Net.players.get(p.name.to_int(), "Alguém"), found, FUSE_COUNT])
	if found == FUSE_COUNT:
		_announce.rpc("Todos os fusíveis! Corram para o elevador (lado direito). Quem estiver marcado não pode entrar: passem a marca ou despistem ele antes.")


@rpc("authority", "call_local", "reliable")
func _fuse_sound(index: int) -> void:
	var a := AudioStreamPlayer3D.new()
	a.bus = "Mundo"
	a.stream = SFX.get_sound("pickup")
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


# --- Ajudantes de construção ---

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


# --- Clima: luzes e sons de fundo ---

func _update_lights() -> void:
	# Lâmpadas perto do monstro enlouquecem: é o aviso de que ele está por perto.
	var mpos: Vector3 = monster.global_position if monster and monster.is_inside_tree() else Vector3(-999, 0, -999)
	var active: bool = round_running and ended == ""
	for l in _lights:
		var base: float = l.get_meta("base")
		var d := Vector2(l.position.x - mpos.x, l.position.z - mpos.z).length()
		var e := l.light_energy
		if active and d < 7.0:
			if randf() < 0.3:
				e = 0.0 if randf() < 0.6 else base * randf_range(0.3, 1.2)
		elif l in _flicker_lights:
			if randf() < 0.03:
				e = 0.0 if e > 0.05 else base
		else:
			e = base
		l.light_energy = e
		var bm: StandardMaterial3D = l.get_meta("bulb")
		bm.emission_energy_multiplier = 0.1 if e < 0.05 else 1.5


func _update_ambient_events(delta: float) -> void:
	# Sons soltos pelo prédio (rangidos, batidas, gotas, portas), só no computador de cada um.
	var me := local_player()
	if me == null or not round_running:
		return
	_ambient_timer -= delta
	if _ambient_timer > 0.0:
		return
	_ambient_timer = randf_range(6.0, 16.0)
	var kinds := ["creak", "creak", "knock", "drip", "drip", "slam", "whisper"]
	var kind: String = kinds[randi() % kinds.size()]
	var pos := me.global_position
	for i in 12:
		var cand := random_nav_point()
		var d := cand.distance_to(me.global_position)
		if d > 6.0 and d < 18.0:
			pos = cand
			break
	var a := AudioStreamPlayer3D.new()
	a.stream = _ambient_sound(kind)
	a.bus = "Mundo"
	a.unit_size = 4.0 if kind != "whisper" else 2.0
	a.max_distance = 30.0
	a.volume_db = randf_range(-6.0, 0.0)
	a.position = pos + Vector3(0, randf_range(0.5, 2.5), 0)
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)


func _ambient_sound(kind: String) -> AudioStream:
	# Usa o arquivo de assets/sons se existir; senão alterna entre 3 versões geradas.
	if ResourceLoader.exists(SFX.SOUND_DIR + kind + ".ogg") or ResourceLoader.exists(SFX.SOUND_DIR + kind + ".wav"):
		return SFX.get_sound(kind)
	if not _ambient_variants.has(kind):
		var script: GDScript = SFX
		_ambient_variants[kind] = [script.call(kind), script.call(kind), script.call(kind)]
	var list: Array = _ambient_variants[kind]
	return list[randi() % list.size()]


static func _dirty_mat(c: Color, dirt: float, scale: float) -> StandardMaterial3D:
	# Material com manchas (ruído), para as paredes não parecerem lisas e limpas.
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var ramp := Gradient.new()
	ramp.set_color(0, c * (1.0 - dirt))
	ramp.set_color(1, c)
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = ramp
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / scale
	m.roughness = 0.95
	return m


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m
