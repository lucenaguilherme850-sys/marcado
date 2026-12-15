extends Node3D
## O prédio: cada andar é montado a partir de um mapa em texto (scripts/floors.gd).
## Cada caractere é um quadrado de 1,5 m:
##   #  parede            .  chão              S  saguão (onde todos nascem)
##   G  portão do saguão  D  porta             E  elevador (saída)
##   X  área do elevador  P  móvel             F  caixa onde pode haver fusível
##   H  armário (esconderijo)                  L  lâmpada no teto
##   T  escada lacrada com tijolos


const CELL := 1.1 # quadrado do mapa
const WALL_T := 0.22 # espessura das paredes (ficam no meio do quadrado "#")
const INSET := (CELL - WALL_T) / 2.0 # quanto a face da parede recua para dentro do quadrado "#"
const FACE := CELL / 2.0 + INSET # do centro de um quadrado aberto até a face da parede vizinha
const WALL_H := 2.7 # pé-direito de prédio antigo (era 3,0)
const MAX_CAPTURES := 4 # o grupo perde na 4ª captura
## Cabine do elevador: atrás da porta do meio da coluna E (x = 45), fora do mapa dos andares.
const CAB_DOOR := Vector2i(45, 13)
const CAB_CELLS: Array[Vector2i] = [Vector2i(46, 12), Vector2i(47, 12), Vector2i(46, 13), Vector2i(47, 13), Vector2i(46, 14), Vector2i(47, 14)]
const CAB_H := 2.6

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const MONSTER_SCRIPT := preload("res://scripts/monster.gd")
const SFX := preload("res://scripts/sfx.gd")
const LORE := preload("res://scripts/lore.gd")
const FLOORS_DATA := preload("res://scripts/floors.gd")
const CUTSCENE := preload("res://scripts/cutscene.gd")

var players_root: Node3D
var spawner: MultiplayerSpawner
var monster: CharacterBody3D
var exterior: Node3D # o bairro lá fora

# Estado da rodada (o anfitrião decide, todos recebem)
var fuses_taken: Array = []
var fuse_cells: Array = [] # índice da caixa (candidato) de cada fusível nesta rodada
var captures := 0
var ended := "" # "", "win" ou "lose"
var round_running := false
var floor_idx := 0
var fuse_count := 5
var level: Node3D # tudo que muda de andar para andar fica aqui dentro
var gate_opened := false
var ride_active := false
var monster_start_cell := Vector2i(40, 7)
var _dead_lights := 0.15
var _light_color := Color(1.0, 0.82, 0.6)
var _env: Environment
var _door_counter := 0
var _warn_cd := 0.0
var _elev_button_mat: StandardMaterial3D
var _ready_told := false
var _elevator_floor_label: Label3D
var _doors: Array = [] # portas: {hinge, closed, opened, open, pos}
var gaps: Array = [] # frestas e buracos na parede: {pos, a, b, kind}
var _bottle_noise_cd := 0.0
var _elev_panels: Array[Node3D] = []
var _elev_open := false
var _elev_center_z := 0.0
var _cab_light: OmniLight3D
var _cab_button_label: Label3D
var _cab_floor_label: Label3D
var _cab_sound: AudioStreamPlayer3D
var _doors_closed_for := 0.0 # sem energia e ninguém dentro: as portas fecham depois de um tempo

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
var _exit_cells: Array[Vector2i] = [] # dentro da cabine do elevador
var _hall_cells: Array[Vector2i] = [] # na frente do elevador (onde se chega nos andares de cima)
var _flicker_lights: Array[OmniLight3D] = []
var _elevator_mat: StandardMaterial3D
var _elevator_label: Label3D
var _win_check := 0.0
var note_nodes: Array[Node3D] = [] # bilhetes espalhados pelo prédio
var scratch_closets: Array[int] = [] # armários com riscos de dias na madeira
var _phone_in := -1.0
var _phone_player: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()

var _mat_wall: Material = _dirty_mat(Color(0.46, 0.44, 0.38), 0.55, 3.0)
var _mat_floor: Material = _dirty_mat(Color(0.24, 0.22, 0.2), 0.6, 1.5)
var _mat_ceiling: Material = _dirty_mat(Color(0.3, 0.29, 0.27), 0.5, 2.0)
var tasks: Node3D # tarefas em equipe (scripts/tasks.gd)
var _lights: Array[OmniLight3D] = []
var _ambient_timer := 8.0
var _ambient_variants: Dictionary = {}
var _mat_prop := _mat(Color(0.35, 0.32, 0.28))
var _mat_crate := _mat(Color(0.33, 0.28, 0.2))
var _mat_closet := _mat(Color(0.25, 0.18, 0.12))
var _mat_gate := _mat(Color(0.5, 0.15, 0.12))
var _mat_fabric := _dirty_mat(Color(0.3, 0.22, 0.2), 0.5, 2.0)
var _mat_wood := _dirty_mat(Color(0.28, 0.2, 0.13), 0.5, 2.0)
var _mat_cardboard := _dirty_mat(Color(0.45, 0.36, 0.22), 0.4, 2.0)
var _mat_linen := _dirty_mat(Color(0.55, 0.53, 0.48), 0.5, 2.0)
var _mat_brick := _brick_mat()
var _mat_baseboard := _mat(Color(0.1, 0.085, 0.07))


func _init() -> void:
	name = "World"
	tasks = preload("res://scripts/tasks.gd").new()
	tasks.name = "Tasks"
	tasks.world = self
	add_child(tasks)
	players_root = Node3D.new()
	players_root.name = "Players"
	add_child(players_root)

	spawner = MultiplayerSpawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.spawn_path = NodePath("../Players")
	spawner.spawn_limit = 6
	spawner.spawn_function = _spawn_player

	_build_environment()
	_build_cabin()
	_load_floor(0)
	# O bairro lá fora (visto pelas janelas), montado uma vez só.
	exterior = preload("res://scripts/exterior.gd").new()
	add_child(exterior)
	exterior.build(width * CELL, height * CELL)
	exterior.set_floor(floor_idx)

	monster = MONSTER_SCRIPT.new()
	monster.world = self
	monster.position = cell_to_world(monster_start_cell)
	add_child(monster)

	var amb := AudioStreamPlayer.new()
	amb.stream = SFX.get_sound("drone")
	amb.bus = "Mundo"
	amb.volume_db = -12.0
	amb.autoplay = true
	add_child(amb)


## Monta um andar do zero (mesmo resultado em todos os computadores).
func _load_floor(i: int) -> void:
	floor_idx = i
	var data: Dictionary = FLOORS_DATA.FLOORS[i]
	if level:
		level.name = "AndarAntigo"
		level.queue_free()
	level = Node3D.new()
	level.name = "Level"
	add_child(level)
	grid = PackedStringArray()
	cling_spots.clear()
	fuse_nodes.clear()
	fuse_candidates.clear()
	closets.clear()
	spawn_points.clear()
	_gate_bodies.clear()
	_exit_cells.assign(CAB_CELLS)
	_hall_cells.clear()
	_flicker_lights.clear()
	_lights.clear()
	note_nodes.clear()
	_doors.clear()
	gaps.clear()
	_bed = {}
	_carry.clear()
	for pl in players_root.get_children():
		pl.on_bed = false
		pl.carried_by = 0
	scratch_closets.clear()
	astar = AStarGrid2D.new()
	_door_counter = 0
	_phone_in = -1.0
	fuse_count = data.fuses
	monster_start_cell = data.monster_start
	_dead_lights = data.dead_lights
	_light_color = data.light
	_mat_wall = _wall_mat(i)
	_mat_floor = _photo_mat(["piso_ceramica", "granilite_cor", "taco_madeira"][i % 3], 0.35 if i % 3 != 1 else 0.4, "granilite_normal" if i % 3 == 1 else "", Color(0.85, 0.85, 0.82))
	_mat_ceiling = _photo_mat(["reboco_cor", "concreto_cor", "reboco_cor"][i % 3], 0.4, ["reboco_normal", "concreto_normal", "reboco_normal"][i % 3], [Color(0.75, 0.73, 0.68), Color(0.7, 0.72, 0.7), Color(0.6, 0.55, 0.5)][i % 3])
	if _env:
		_env.fog_density = data.fog
	fuses_taken = []
	fuse_cells = []
	_rng.seed = 1234 + i * 977
	_set_floor_lit(false)
	if exterior:
		exterior.set_floor(i)
	_parse_map(data.map)
	tasks.setup(data)
	_build_level()
	_build_nav()
	_build_notes()
	_build_graffiti()
	if OS.get_environment("SEM_DETALHES") == "": preload("res://scripts/details.gd").build(self)
	_place_ambient_models()
	for k in fuse_count:
		fuse_nodes.append(_make_fuse(k))
		fuse_cells.append(k)
		fuses_taken.append(false)
	if i == 0 and gate_opened:
		open_gate()
	_update_elevator(false)


func total_notes() -> int:
	var n := 0
	for f in FLOORS_DATA.FLOORS:
		n += int(f.notes)
	return n


# --- Bilhetes da história ---

func _build_notes() -> void:
	# Escolhe 8 paredes bem espalhadas (sempre as mesmas, em todos os computadores).
	var r := RandomNumberGenerator.new()
	r.seed = 4242 + floor_idx
	var note_count: int = FLOORS_DATA.FLOORS[floor_idx].notes
	var order := range(cling_spots.size())
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var picked: Array[Vector3] = []
	for min_dist in [16.0, 11.0, 7.0, 3.0]:
		for idx in order:
			if note_nodes.size() >= note_count:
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
	for k in [3, 8, 14]:
		if k < closets.size():
			scratch_closets.append(k)


func _make_note(i: int, spot: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Note%d" % i
	n.set_meta("note_index", i)
	var normal: Vector3 = spot.normal
	n.position = spot.pos + normal * 0.03 + Vector3(0, 1.3 - spot.pos.y, 0)
	n.basis = Basis.looking_at(-normal, Vector3.UP)
	level.add_child(n)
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


## Frases pichadas nas paredes: dão clima e pistas, sem atrapalhar o jogo.
func _build_graffiti() -> void:
	var texts: Array = LORE.GRAFFITI[mini(floor_idx, LORE.GRAFFITI.size() - 1)]
	var r := RandomNumberGenerator.new()
	r.seed = 777 + floor_idx
	var order := range(cling_spots.size())
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var used: Array[Vector3] = []
	var n := 0
	for idx in order:
		if n >= texts.size():
			break
		var spot: Dictionary = cling_spots[idx]
		var ok := true
		for q in used:
			if q.distance_to(spot.pos) < 6.0:
				ok = false
		for note in note_nodes:
			if note.position.distance_to(spot.pos) < 2.0:
				ok = false
		if not ok:
			continue
		used.append(spot.pos)
		var lbl := Label3D.new()
		lbl.name = "Grafite%d" % n
		lbl.text = texts[n]
		lbl.font_size = 72
		lbl.pixel_size = 0.003
		lbl.modulate = Color(0.5, 0.07, 0.05, 0.85)
		lbl.outline_size = 0
		var normal: Vector3 = spot.normal
		lbl.position = spot.pos + normal * 0.03 + Vector3(0, 1.7 + r.randf_range(-0.2, 0.3) - spot.pos.y, 0)
		lbl.rotation.y = atan2(normal.x, normal.z)
		lbl.rotation.z = r.randf_range(-0.08, 0.08)
		level.add_child(lbl)
		n += 1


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
		if me.notes_seen.has(floor_idx * 100 + int(n.get_meta("note_index"))):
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


# --- Decoração e peças do cenário ---

func _deco(parent: Node3D, local_pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = material
	m.position = local_pos
	parent.add_child(m)
	return m


func _solid(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	level.add_child(body)
	return body


## Quanto andar do centro do quadrado para um móvel de fundo `depth` encostar na parede vizinha.
func _to_wall(c: Vector2i, depth: float) -> Vector3:
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if tile(c + d) == "#":
			return Vector3(d.x, 0, d.y) * clampf(FACE - depth / 2.0 - 0.04, 0.0, CELL / 2.0 - 0.05)
	return Vector3.ZERO


## Móvel de um quadrado do mapa. A letra diz qual é (s sofá, m mesa, e estante, c caixas, b cama,
## g geladeira, P qualquer um). Encosta as costas do móvel na parede mais próxima, virado para o cômodo.
func _make_prop(c: Vector2i, p: Vector3, letter := "P") -> void:
	var kinds := {"s": 0, "m": 1, "e": 2, "c": 3, "g": 3, "b": 4, "f": 5, "w": 6}
	var kind: int = kinds.get(letter, _rng.randi() % 5)
	# lado da parede (o primeiro vizinho que é parede de verdade)
	var wall := Vector2i.ZERO
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if tile(c + d) == "#":
			wall = d
			break
	var yaw := 0.0
	var depth := 0.0
	if wall != Vector2i.ZERO and kind != 1:
		match kind:
			0: # sofá: encosto em +z
				yaw = atan2(wall.x, wall.y)
				depth = 0.7
			2: # estante: frente em +x, fundo em -x
				yaw = atan2(wall.y, -wall.x)
				depth = 0.5
			4: # cama: cabeceira (travesseiro) em -z
				yaw = atan2(-wall.x, -wall.y)
				depth = 1.4
			5, 6: # cozinha / banheiro: fundo em -z, encostados na parede
				yaw = atan2(-wall.x, -wall.y)
				depth = 0.7
			_: # caixas e geladeira: fundo em -z
				yaw = atan2(-wall.x, -wall.y)
				depth = 0.8 if letter == "g" else 1.0
	elif kind != 1:
		yaw = float(_rng.randi() % 4) * PI / 2.0
	if kind == 3 and letter != "g":
		yaw += _rng.randf_range(-0.15, 0.15) # pilha de caixas meio torta
	# encosta na parede (sem atravessar): o centro anda até sobrar 4 cm entre o móvel e a parede
	var shift := Vector3(wall.x, 0, wall.y) * maxf(0.0, FACE - depth / 2.0 - 0.04)
	p += shift
	var metal_dark := _mat_baseboard
	var root: StaticBody3D
	match kind:
		0: # sofá
			root = _solid(p + Vector3(0, 0.3, 0), Vector3(1.3, 0.6, 0.7))
			_deco(root, Vector3(0, -0.05, 0), Vector3(1.3, 0.45, 0.65), _mat_fabric)
			_deco(root, Vector3(0, 0.12, 0.28), Vector3(1.3, 0.5, 0.14), _mat_fabric)
			_deco(root, Vector3(-0.6, 0.05, 0), Vector3(0.14, 0.4, 0.65), _mat_fabric)
			_deco(root, Vector3(0.6, 0.05, 0), Vector3(0.14, 0.4, 0.65), _mat_fabric)
		1: # mesa com pernas
			root = _solid(p + Vector3(0, 0.38, 0), Vector3(1.0, 0.76, 0.7))
			_deco(root, Vector3(0, 0.35, 0), Vector3(1.05, 0.06, 0.75), _mat_wood)
			for sx in [-0.45, 0.45]:
				for sz in [-0.3, 0.3]:
					_deco(root, Vector3(sx, -0.03, sz), Vector3(0.06, 0.7, 0.06), _mat_wood)
		2: # estante alta
			root = _solid(p + Vector3(0, 0.95, 0), Vector3(0.5, 1.9, 1.0))
			_deco(root, Vector3.ZERO, Vector3(0.5, 1.9, 1.0), _mat_wood)
			for k in 5:
				_deco(root, Vector3(0.26, -0.8 + k * 0.4, 0), Vector3(0.02, 0.05, 0.96), _mat_prop)
		3: # pilha de caixas de papelão
			root = _solid(p + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0))
			_deco(root, Vector3(-0.1, -0.2, 0.05), Vector3(0.8, 0.6, 0.8), _mat_cardboard)
			_deco(root, Vector3(0.15, 0.25, -0.1), Vector3(0.55, 0.4, 0.6), _mat_cardboard)
			_deco(root, Vector3(-0.2, 0.3, 0.2), Vector3(0.4, 0.35, 0.4), _mat_cardboard)
		5: # cozinha: balcão com pia e fogão de duas bocas
			root = _solid(p + Vector3(0, 0.45, 0), Vector3(1.3, 0.9, 0.6))
			_deco(root, Vector3.ZERO, Vector3(1.3, 0.9, 0.6), _mat_prop)
			_deco(root, Vector3(0, 0.46, 0), Vector3(1.34, 0.04, 0.64), _mat_wood)
			_deco(root, Vector3(-0.35, 0.49, 0), Vector3(0.45, 0.04, 0.4), _mat_linen) # pia
			_deco(root, Vector3(-0.35, 0.7, -0.22), Vector3(0.04, 0.3, 0.04), _mat_linen) # torneira
			_deco(root, Vector3(0.35, 0.49, 0), Vector3(0.45, 0.04, 0.4), _mat_baseboard) # fogão
			for bx in [0.25, 0.45]:
				for bz in [-0.1, 0.1]:
					_deco(root, Vector3(bx, 0.52, bz), Vector3(0.11, 0.02, 0.11), metal_dark) # bocas
			var tiles := _photo_mat("pastilha_fachada", 2.5)
			_deco(root, Vector3(0, 0.82, -0.31), Vector3(1.34, 0.66, 0.02), tiles) # azulejo atrás da pia
			_deco(root, Vector3(-0.35, 0.515, 0), Vector3(0.36, 0.015, 0.3), metal_dark) # cuba
			_deco(root, Vector3(-0.35, 0.84, -0.14), Vector3(0.04, 0.03, 0.18), _mat_linen) # bica
			_deco(root, Vector3(0.3, -0.1, 0.305), Vector3(0.46, 0.55, 0.012), metal_dark) # porta do forno
			_deco(root, Vector3(-0.3, -0.05, 0.31), Vector3(0.02, 0.6, 0.012), metal_dark) # fresta do armário
			_deco(root, Vector3(0.35, 0.57, -0.1), Vector3(0.2, 0.12, 0.2), metal_dark) # panela
			_deco(root, Vector3(0.0, 0.52, 0.12), Vector3(0.18, 0.02, 0.18), _mat_linen) # prato sujo
		6: # banheiro: vaso, caixa acoplada e pia de coluna
			root = _solid(p + Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 0.7))
			_deco(root, Vector3(-0.3, -0.1, 0.0), Vector3(0.4, 0.4, 0.55), _mat_linen) # vaso
			_deco(root, Vector3(-0.3, 0.2, -0.25), Vector3(0.4, 0.4, 0.15), _mat_linen) # caixa
			_deco(root, Vector3(0.3, 0.0, -0.1), Vector3(0.12, 0.6, 0.12), _mat_linen) # coluna da pia
			_deco(root, Vector3(0.3, 0.33, -0.1), Vector3(0.45, 0.12, 0.35), _mat_linen) # pia
			var tiles := _photo_mat("pastilha_fachada", 2.5)
			_deco(root, Vector3(0, 0.3, -0.345), Vector3(1.1, 1.5, 0.015), tiles) # azulejo
			_deco(root, Vector3(-0.3, 0.11, 0.05), Vector3(0.36, 0.03, 0.42), _mat_wood) # assento
			_deco(root, Vector3(-0.3, 0.75, -0.3), Vector3(0.32, 0.22, 0.1), _mat_linen) # caixa de descarga alta
			_deco(root, Vector3(-0.3, 0.52, -0.31), Vector3(0.035, 0.3, 0.035), metal_dark) # cano
			_deco(root, Vector3(-0.17, 0.5, -0.26), Vector3(0.012, 0.3, 0.012), metal_dark) # corrente
			_deco(root, Vector3(0.3, 0.4, -0.1), Vector3(0.3, 0.02, 0.22), metal_dark) # cuba
			_deco(root, Vector3(0.3, 0.46, -0.24), Vector3(0.035, 0.12, 0.035), metal_dark) # torneira
			_deco(root, Vector3(0.3, 0.9, -0.325), Vector3(0.34, 0.46, 0.02), _mat(Color(0.35, 0.42, 0.45))) # espelho
			_deco(root, Vector3(0.53, 0.35, -0.31), Vector3(0.12, 0.45, 0.04), _mat_fabric) # toalha
		_: # cama velha
			root = _solid(p + Vector3(0, 0.25, 0), Vector3(0.95, 0.5, 1.4))
			_deco(root, Vector3(0, -0.1, 0), Vector3(0.95, 0.25, 1.4), _mat_wood)
			_deco(root, Vector3(0, 0.08, 0.05), Vector3(0.88, 0.14, 1.28), _mat_linen)
			_deco(root, Vector3(0, 0.2, -0.5), Vector3(0.5, 0.12, 0.28), _mat_linen)
	# Modelo do Hyper3D no lugar das caixas cinza, se existir em assets/modelos/.
	var modelos := [["sofa", Vector3(1.4, 0.9, 0.8), 180.0], ["mesa", Vector3(1.05, 0.8, 0.75), 0.0],
		["estante", Vector3(0.5, 1.9, 1.0), 90.0], ["caixas", Vector3(1.0, 1.2, 1.0), 0.0],
		["cama", Vector3(0.95, 1.0, 1.5), 0.0]]
	var info: Array = modelos[mini(kind, 4)]
	var M = preload("res://scripts/modelos.gd")
	# "g" é geladeira; no "P" antigo, metade das pilhas de caixas vira geladeira.
	if M.existe("geladeira") and (letter == "g" or (letter == "P" and kind == 3 and posmod(int(p.x + p.z), 2) == 0)):
		info = ["geladeira", Vector3(0.75, 1.6, 0.7), 0.0]
	if kind <= 4:
		_trocar_por_modelo(root, info[0], info[1], info[2], p.y)
	# Duas cadeiras em volta da mesa (só enfeite, sem colisão).
	if kind == 1 and M.existe("mesa"):
		for lado in [-1.0, 1.0]:
			var cadeira: Node3D = M.criar("cadeira", Vector3(0.45, 0.95, 0.45), 180.0 if lado > 0 else 0.0)
			if cadeira:
				cadeira.position = Vector3(lado * 0.15, p.y - root.position.y, lado * 0.55)
				root.add_child(cadeira)
	# Objetos da Biblioteca 3D em cima ou ao lado dos móveis (escolha fixa pela posição).
	var hash := posmod(c.x * 7 + c.y * 13, 6)
	var chao := p.y - root.position.y
	if letter == "c" and floor_idx != 1 and hash < 3 and M.existe("comoda"):
		# cômoda antiga com uma TV de tubo em cima, no lugar das caixas
		for n in root.get_children():
			if n is Node3D:
				n.visible = false
		_extra_model(root, "comoda", Vector3(1.2, 0.85, 0.55), 0.0, Vector3(0, chao, 0))
		_extra_model(root, "tv", Vector3(0.55, 0.45, 0.45), 0.0, Vector3(0.1, chao + 0.85, 0))
	elif letter == "e" and floor_idx == 1 and hash < 3 and M.existe("armario_ferro"):
		# no escritório, armário de aço no lugar da estante de madeira
		for n in root.get_children():
			if n is Node3D:
				n.visible = false
		_extra_model(root, "armario_ferro", Vector3(0.6, 1.9, 1.0), 90.0, Vector3(0, chao, 0))
	elif letter == "b" and hash < 4:
		_extra_model(root, "criado_mudo", Vector3(0.45, 0.6, 0.45), 0.0, Vector3(0.75, chao, -0.45))
	elif kind == 1 and letter != "P":
		if hash == 0:
			_extra_model(root, "radio", Vector3(0.35, 0.3, 0.25), 180.0, Vector3(0.2, chao + 0.79, 0.0))
		elif hash == 1:
			_extra_model(root, "telefone", Vector3(0.25, 0.15, 0.22), 160.0, Vector3(-0.25, chao + 0.79, 0.05))
		elif hash == 2 and floor_idx == 1:
			_extra_model(root, "lixeira", Vector3(0.35, 0.4, 0.35), 0.0, Vector3(0.65, chao, 0.0))
	root.rotation.y = yaw


## Esconde as peças feitas por código de `body` e põe o modelo .glb com a base no chão.
func _trocar_por_modelo(body: Node3D, nome: String, tamanho: Vector3, girar: float, chao: float, deslocar := Vector3.ZERO, esticar := false) -> void:
	var modelo: Node3D = preload("res://scripts/modelos.gd").criar(nome, tamanho, girar, esticar)
	if modelo == null:
		return
	for n in body.get_children():
		if n is MeshInstance3D:
			n.visible = false
	modelo.position = deslocar + Vector3(0, chao - body.position.y, 0)
	body.add_child(modelo)


## Porta de verdade: vão de 1 m com batente, folha com dobradiça que abre e fecha (E) com animação.
## Fechada, a folha tem colisão (segura o jogador e tapa a vista). O monstro abre as portas no caminho.
const DOOR_W := 1.0 # largura do vão
const DOOR_H := 2.3

func _decorate_door(c: Vector2i, p: Vector3) -> void:
	_door_counter += 1
	var sides: Array[Vector2i] = []
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if _walkable_char(tile(c + d)):
			sides.append(d)
	for d in sides:
		var dir := Vector3(d.x, 0, d.y)
		var lbl := Label3D.new()
		lbl.text = "%d%02d" % [floor_idx + 1, _door_counter]
		lbl.font_size = 40
		lbl.pixel_size = 0.004
		lbl.modulate = Color(0.85, 0.78, 0.55, 0.8)
		lbl.position = p + dir * (WALL_T / 2.0 + 0.01) + Vector3(0, 2.6, 0)
		lbl.rotation.y = atan2(dir.x, dir.z)
		level.add_child(lbl)
	if sides.is_empty():
		return
	# a porta abre para dentro do cômodo (o lado com mais móveis por perto), não para o corredor
	var inside := sides[0]
	if sides.size() > 1 and _room_score(c + sides[1]) > _room_score(c + sides[0]):
		inside = sides[1]
	var dir0 := Vector3(inside.x, 0, inside.y)
	var perp := Vector3(-dir0.z, 0, dir0.x)
	var thick := Vector3(absf(dir0.x), 0, absf(dir0.z)) * WALL_T # espessura da parede
	var across := Vector3(absf(perp.x), 0, absf(perp.z)) # direção do vão
	# completa a parede dos dois lados do vão (a porta é um pouco menor que o quadrado)
	var side_w := (CELL - DOOR_W) / 2.0
	for sd in [-1.0, 1.0]:
		_box(p + perp * sd * (DOOR_W / 2.0 + side_w / 2.0) + Vector3(0, WALL_H / 2.0, 0), thick + across * side_w + Vector3(0, WALL_H, 0), _mat_wall)
	# batente escuro em volta do vão, aparecendo dos dois lados da parede
	for sd in [-1.0, 1.0]:
		_deco(level, p + perp * sd * (DOOR_W / 2.0 - 0.03) + Vector3(0, DOOR_H / 2.0, 0), thick + Vector3(0, 0, 0) + across * 0.07 + Vector3(0, DOOR_H, 0) + Vector3(absf(dir0.x), 0, absf(dir0.z)) * 0.04, _mat_baseboard)
	_deco(level, p + Vector3(0, DOOR_H + 0.03, 0), thick + across * (DOOR_W + 0.02) + Vector3(0, 0.07, 0) + Vector3(absf(dir0.x), 0, absf(dir0.z)) * 0.04, _mat_baseboard)
	# dobradiça num lado do vão; a folha vai da dobradiça até o outro lado
	var leaf_w := DOOR_W - 0.06
	var hinge := Node3D.new()
	# dobradiça presa na face da parede do lado do cômodo: a folha fecha rente a essa face
	# e abre 90 graus para dentro do cômodo (antes ficava no meio da parede e sumia dentro dela)
	hinge.position = p + dir0 * (WALL_T / 2.0 - 0.03) + perp * (DOOR_W / 2.0 - 0.04)
	level.add_child(hinge)
	var leaf := AnimatableBody3D.new()
	leaf.sync_to_physics = false
	leaf.position = Vector3(0, DOOR_H / 2.0 - 0.02, leaf_w / 2.0)
	hinge.add_child(leaf)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.05, DOOR_H - 0.06, leaf_w)
	cs.shape = bs
	leaf.add_child(cs)
	_deco(leaf, Vector3.ZERO, Vector3(0.045, DOOR_H - 0.06, leaf_w), _mat_wood)
	_trocar_por_modelo(leaf, "porta", Vector3(0.05, DOOR_H - 0.06, leaf_w), 90.0, p.y, Vector3.ZERO, true)
	var idx := _doors.size()
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("door_index", idx)
	var acs := CollisionShape3D.new()
	var abs_ := BoxShape3D.new()
	abs_.size = Vector3(0.3, DOOR_H - 0.2, leaf_w)
	acs.shape = abs_
	area.add_child(acs)
	leaf.add_child(area)
	var closed := atan2(-perp.x, -perp.z)
	var opened := atan2(dir0.x, dir0.z)
	var open := _door_counter % 4 == 0 # uma em cada quatro começa aberta
	hinge.rotation.y = opened if open else closed
	_doors.append({"hinge": hinge, "closed": closed, "opened": opened, "open": open, "pos": p})


func is_door_open(i: int) -> bool:
	return i >= 0 and i < _doors.size() and _doors[i].open


## Jogador apertou E numa porta: o anfitrião confere e todos veem abrir ou fechar.
@rpc("any_peer", "call_local", "reliable")
func request_door(i: int) -> void:
	if not _is_host() or i < 0 or i >= _doors.size():
		return
	var sender := multiplayer.get_remote_sender_id()
	var p := get_player(sender if sender != 0 else 1)
	var d: Dictionary = _doors[i]
	if p == null or Vector2(p.global_position.x - d.pos.x, p.global_position.z - d.pos.z).length() > 3.0:
		return
	if d.open and _someone_near_door(d.pos, 0.85):
		return # não fecha em cima de ninguém
	_set_door.rpc(i, not d.open)
	make_noise(d.pos, 9.0) # porta abrindo ou fechando faz barulho


func _someone_near_door(pos: Vector3, dist: float) -> bool:
	for pl in players_root.get_children():
		if Vector2(pl.global_position.x - pos.x, pl.global_position.z - pos.z).length() < dist:
			return true
	return false


@rpc("authority", "call_local", "reliable")
func _set_door(i: int, open: bool) -> void:
	if i < 0 or i >= _doors.size():
		return
	var d: Dictionary = _doors[i]
	if d.open == open:
		return
	d.open = open
	var target: float = d.opened if open else d.closed
	var hinge: Node3D = d.hinge
	var from := hinge.rotation.y
	var tw := hinge.create_tween() # morre junto com a porta se o andar trocar
	tw.tween_method(func(v: float): hinge.rotation.y = lerp_angle(from, target, v), 0.0, 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if is_inside_tree():
		var a := AudioStreamPlayer3D.new()
		a.stream = _ambient_sound("creak")
		a.bus = "Mundo"
		a.unit_size = 2.5
		a.max_distance = 14.0
		a.volume_db = -14.0
		a.pitch_scale = 1.25 if open else 1.05
		a.position = d.pos + Vector3(0, 1.2, 0)
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)


## Para quem entrou no meio da partida: estado de todas as portas.
@rpc("authority", "call_local", "reliable")
func _door_states(states: Array) -> void:
	for i in mini(states.size(), _doors.size()):
		var d: Dictionary = _doors[i]
		d.open = bool(states[i])
		d.hinge.rotation.y = d.opened if d.open else d.closed


## O monstro abre as portas fechadas no caminho (só o anfitrião decide).
func _monster_opens_doors() -> void:
	if not _is_host() or monster == null or monster.state in [0, 2] or _doors.is_empty():
		return
	for i in _doors.size():
		var d: Dictionary = _doors[i]
		if not d.open and Vector2(monster.position.x - d.pos.x, monster.position.z - d.pos.z).length() < 1.5:
			_set_door.rpc(i, true)


func _make_stairs(c: Vector2i, p: Vector3) -> void:
	var dir := Vector3(0, 0, 1)
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if _walkable_char(tile(c + d)):
			dir = Vector3(d.x, 0, d.y)
			break
	var root := Node3D.new()
	root.position = p + dir * (WALL_T / 2.0)
	root.rotation.y = atan2(dir.x, dir.z)
	level.add_child(root)
	_deco(root, Vector3(0, 1.15, 0.04), Vector3(1.3, 2.3, 0.1), _mat_closet)
	_deco(root, Vector3(0, 1.05, 0.1), Vector3(1.05, 2.1, 0.08), _mat_brick)
	var sign := Label3D.new()
	sign.text = "ESCADA\nINTERDITADA"
	sign.font_size = 40
	sign.pixel_size = 0.004
	sign.modulate = Color(0.9, 0.25, 0.2, 0.85)
	sign.position = Vector3(0, 2.62, 0.14)
	root.add_child(sign)
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("inspect", LORE.STAIR_TEXTS[mini(floor_idx, LORE.STAIR_TEXTS.size() - 1)])
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.4, 2.4, 0.5)
	cs.shape = bs
	cs.position = Vector3(0, 1.2, 0.3)
	area.add_child(cs)
	root.add_child(area)
	# Luz fraca em cima, para os tijolos aparecerem de longe.
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 2.0, 0.7)
	glow.omni_range = 2.2
	glow.light_energy = 0.12
	glow.light_color = Color(1.0, 0.6, 0.45)
	root.add_child(glow)


func _decorate_lobby() -> void:
	# piso de granilite da portaria (foto da Biblioteca)
	_deco(level, Vector3(4.0 * CELL, 0.005, 13.5 * CELL), Vector3(6.0 * CELL + INSET, 0.01, 7.0 * CELL + 2.0 * INSET), _photo_mat("granilite_portaria", 0.4))
	# Balcão da portaria, caixas de correio, tapete e a placa do prédio.
	var desk := _solid(Vector3(2.4 * CELL, 0.5, 13.5 * CELL), Vector3(0.7, 1.0, 3.6))
	_deco(desk, Vector3.ZERO, Vector3(0.7, 1.0, 3.6), _mat_wood)
	_deco(desk, Vector3(0, 0.52, 0), Vector3(0.85, 0.05, 3.75), _mat_prop)
	for dz in [-0.9, 0.9]: # dois balcões lado a lado cobrem o comprimento todo
		_trocar_por_modelo(desk, "balcao", Vector3(0.85, 1.2, 1.85), 90.0, 0.0, Vector3(0, 0, dz))
	var correio := Node3D.new()
	correio.position = Vector3(CELL - INSET + 0.06, 1.26, 13.5 * CELL - 1.1)
	level.add_child(correio)
	for row in 2:
		for col in 9:
			_deco(correio, Vector3(0, -0.11 + row * 0.22, -1.44 + col * 0.36), Vector3(0.06, 0.18, 0.3), _mat_prop)
	_trocar_por_modelo(correio, "caixas_correio", Vector3(0.6, 1.2, 3.3), 90.0, 0.66)
	_deco(level, Vector3(4.8 * CELL, 0.012, 13.5 * CELL), Vector3(3.4, 0.02, 5.0), _mat_gate)
	var sign := Label3D.new()
	sign.text = "EDIFÍCIO SANTA LUZIA\nsíndica: Dona Celina"
	sign.font_size = 56
	sign.pixel_size = 0.004
	sign.modulate = Color(0.95, 0.85, 0.55, 0.85)
	sign.position = Vector3(7.5 * CELL - WALL_T / 2.0 - 0.02, 2.45, 13.5 * CELL)
	sign.rotation.y = -PI / 2.0
	level.add_child(sign)


## Letreiros do elevador no hall deste andar (as portas e a cabine são do prédio todo, ver _build_cabin).
func _build_elevator() -> void:
	var e := cell_to_world(CAB_DOOR)
	_elevator_label = Label3D.new()
	_elevator_label.font_size = 40
	_elevator_label.pixel_size = 0.004
	_elevator_label.modulate = Color(1, 0.85, 0.4, 0.85)
	_elevator_label.position = e + Vector3(-CELL / 2.0 - 0.02, 2.55, 0)
	_elevator_label.rotation.y = -PI / 2.0
	level.add_child(_elevator_label)
	# luzinha acima da porta: amarela sem energia, verde com energia
	_deco(level, e + Vector3(-CELL / 2.0 - 0.03, 2.42, -0.55), Vector3(0.04, 0.1, 0.1), _elevator_mat)
	_elevator_floor_label = Label3D.new()
	_elevator_floor_label.text = str(floor_idx + 1)
	_elevator_floor_label.font_size = 48
	_elevator_floor_label.pixel_size = 0.004
	_elevator_floor_label.modulate = Color(0.35, 0.9, 0.4, 0.9)
	_elevator_floor_label.position = e + Vector3(-CELL / 2.0 - 0.04, 2.42, 0.55)
	_elevator_floor_label.rotation.y = -PI / 2.0
	level.add_child(_elevator_floor_label)
	if _cab_button_label:
		var last := floor_idx >= FLOORS_DATA.FLOORS.size() - 1
		_cab_button_label.text = "SAÍDA" if last else "ANDAR %d" % (floor_idx + 2)
	if _cab_floor_label:
		_cab_floor_label.text = str(floor_idx + 1)


## A cabine do elevador de carga: fica atrás da porta do meio (coluna E), fora do mapa dos andares.
## É a mesma em todos os andares (o prédio "troca" do lado de fora enquanto as portas estão fechadas).
## Dá para entrar, andar dentro e apertar o botão no painel.
func _build_cabin() -> void:
	var cab := Node3D.new()
	cab.name = "Cabine"
	add_child(cab)
	var x0 := CAB_CELLS[0].x * CELL
	var x1 := (CAB_CELLS[-1].x + 1) * CELL
	var z0 := CAB_CELLS[0].y * CELL
	var z1 := (CAB_CELLS[-1].y + 1) * CELL
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	var sx := x1 - x0
	var sz := z1 - z0
	var metal := _mat(Color(0.34, 0.35, 0.36))
	metal.metallic = 0.6
	metal.roughness = 0.55
	var chapa := _mat(Color(0.2, 0.2, 0.21))
	chapa.metallic = 0.5
	var parts := [
		[Vector3(cx, -0.1, cz), Vector3(sx, 0.2, sz), chapa], # piso
		[Vector3(cx, CAB_H + 0.1, cz), Vector3(sx + 0.4, 0.2, sz + 0.4), metal], # teto
		[Vector3(cx, CAB_H / 2.0, z0 - 0.1), Vector3(sx + 0.4, CAB_H, 0.2), metal], # parede norte
		[Vector3(cx, CAB_H / 2.0, z1 + 0.1), Vector3(sx + 0.4, CAB_H, 0.2), metal], # parede sul
		[Vector3(x1 + 0.1, CAB_H / 2.0, cz), Vector3(0.2, CAB_H, sz), metal], # fundo
	]
	for part in parts:
		var body := StaticBody3D.new()
		body.position = part[0]
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = part[1]
		cs.shape = bs
		body.add_child(cs)
		cab.add_child(body)
		_deco(body, Vector3.ZERO, part[1], part[2])
	# chapas de metal na parede da porta, do lado de dentro (a folha aberta some atrás delas)
	var side := (sz - CELL) / 2.0
	for zc in [z0 + side / 2.0, z1 - side / 2.0]:
		_deco(cab, Vector3(x0 + 0.015, CAB_H / 2.0, zc), Vector3(0.03, CAB_H, side), metal)
	_deco(cab, Vector3(x0 + 0.015, (2.3 + CAB_H) / 2.0, cz), Vector3(0.03, CAB_H - 2.3, CELL), metal)
	# corrimão no fundo e nas laterais
	_deco(cab, Vector3(x1 - 0.06, 0.95, cz), Vector3(0.05, 0.05, sz - 0.3), _mat_baseboard)
	for z in [z0 + 0.06, z1 - 0.06]:
		_deco(cab, Vector3(cx + 0.2, 0.95, z), Vector3(sx - 0.8, 0.05, 0.05), _mat_baseboard)
	# luz fraca da cabine
	_cab_light = OmniLight3D.new()
	_cab_light.position = Vector3(cx, CAB_H - 0.15, cz)
	_cab_light.omni_range = 4.0
	_cab_light.light_energy = 0.7
	_cab_light.light_color = Color(1.0, 0.92, 0.75)
	cab.add_child(_cab_light)
	var bulb := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.04, 0.3)
	bulb.mesh = bm
	var lm := StandardMaterial3D.new()
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.9, 0.7)
	bulb.material_override = lm
	bulb.position = Vector3(0, 0.12, 0)
	_cab_light.add_child(bulb)
	# portas de aço que deslizam (com colisão: fechadas, ninguém entra nem sai)
	var door_x := x0 - 0.12
	_elev_center_z = cz
	var portas := AnimatableBody3D.new()
	portas.sync_to_physics = false
	portas.position = Vector3(door_x, 1.15, cz)
	var pcs := CollisionShape3D.new()
	var pbs := BoxShape3D.new()
	pbs.size = Vector3(0.1, 2.3, CELL)
	pcs.shape = pbs
	portas.add_child(pcs)
	cab.add_child(portas)
	for dz in [-0.38, 0.38]:
		_deco(portas, Vector3(0, 0, dz), Vector3(0.06, 2.3, 0.74), metal)
	_trocar_por_modelo(portas, "elevador", Vector3(0.12, 2.3, CELL), -90.0, 0.0, Vector3.ZERO, true)
	_elev_panels.append(portas)
	_elev_open = false
	# painel com o botão, na parede norte, logo ao lado da porta
	var root := Node3D.new()
	root.position = Vector3(x0 + 0.45, 1.25, z0 + 0.04)
	cab.add_child(root)
	_deco(root, Vector3.ZERO, Vector3(0.34, 0.55, 0.06), _mat(Color(0.12, 0.12, 0.13)))
	_elev_button_mat = _mat(Color(0.5, 0.15, 0.1))
	_elev_button_mat.emission_enabled = true
	_elev_button_mat.emission = Color(0.5, 0.15, 0.1)
	_elev_button_mat.emission_energy_multiplier = 0.8
	_deco(root, Vector3(0, 0.06, 0.04), Vector3(0.16, 0.16, 0.05), _elev_button_mat)
	_cab_button_label = Label3D.new()
	_cab_button_label.font_size = 28
	_cab_button_label.pixel_size = 0.004
	_cab_button_label.position = Vector3(0, -0.17, 0.04)
	root.add_child(_cab_button_label)
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("elevator_button", true)
	var acs := CollisionShape3D.new()
	var abs := BoxShape3D.new()
	abs.size = Vector3(0.5, 0.6, 0.5)
	acs.shape = abs
	acs.position = Vector3(0, 0, 0.2)
	area.add_child(acs)
	root.add_child(area)
	# indicador de andar acima da porta, do lado de dentro
	_cab_floor_label = Label3D.new()
	_cab_floor_label.font_size = 72
	_cab_floor_label.pixel_size = 0.004
	_cab_floor_label.modulate = Color(0.35, 0.9, 0.4, 0.95)
	_cab_floor_label.position = Vector3(x0 + 0.07, 2.45, cz)
	_cab_floor_label.rotation.y = PI / 2.0
	cab.add_child(_cab_floor_label)
	var last := floor_idx >= FLOORS_DATA.FLOORS.size() - 1
	_cab_button_label.text = "SAÍDA" if last else "ANDAR %d" % (floor_idx + 2)
	_cab_floor_label.text = str(floor_idx + 1)
	_cab_sound = AudioStreamPlayer3D.new()
	_cab_sound.stream = SFX.get_sound("elevador")
	_cab_sound.bus = "Mundo"
	_cab_sound.unit_size = 6.0
	_cab_sound.position = Vector3(cx, 1.5, cz)
	cab.add_child(_cab_sound)
	_cab_sound.finished.connect(func():
		if ride_active: _cab_sound.play()) # o motor continua enquanto sobe


## Alguém (o jogador local) está dentro da cabine?
func _someone_in_cabin() -> bool:
	for p in players_root.get_children():
		if world_to_cell(p.global_position) in _exit_cells:
			return true
	return false



static func _brick_mat() -> StandardMaterial3D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	img.fill(Color(0.5, 0.48, 0.45))
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for row in 8:
		var off := 16 if row % 2 == 1 else 0
		for col in 5:
			var x0 := col * 32 - off
			var shade := r.randf_range(0.8, 1.15)
			var base := Color(0.46 * shade, 0.2 * shade, 0.14 * shade)
			for y in range(row * 16 + 1, row * 16 + 15):
				for x in range(x0 + 1, x0 + 31):
					img.set_pixel(posmod(x, 128), y, base.lerp(Color(0.2, 0.1, 0.08), r.randf() * 0.25))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3(1.0, 2.0, 1.0)
	m.roughness = 1.0
	return m



# --- Mapa ---

func _parse_map(text: String) -> void:
	for line in text.split("\n"):
		if line.strip_edges() != "":
			grid.append(line.strip_edges()) # tira o \r do fim de linha do Windows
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


## Quadrado que conta como parede para ligar as paredes finas vizinhas.
func is_solid_tile(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= width or c.y >= height:
		return true
	return tile(c) in "#DZBTGE"


## Paredes finas: cada quadrado "#" vira um miolo de WALL_T x WALL_T no centro, com braços até
## as paredes vizinhas; blocos de 2x2 ou mais ficam maciços. Os pedaços são juntados em
## retângulos grandes para ter poucas peças.
func _build_walls() -> void:
	var xs: Array[float] = [0.0]
	var zs: Array[float] = [0.0]
	for i in width:
		for d in [INSET, INSET + WALL_T, CELL]:
			xs.append(i * CELL + d)
	for i in height:
		for d in [INSET, INSET + WALL_T, CELL]:
			zs.append(i * CELL + d)
	var filled := {}
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			if is_window(c):
				_build_window(c)
				continue
			if tile(c) != "#":
				continue
			for sy in [-1, 0, 1]:
				for sx in [-1, 0, 1]:
					var ok := true
					if sx != 0:
						ok = is_solid_tile(c + Vector2i(sx, 0))
					if ok and sy != 0:
						ok = is_solid_tile(c + Vector2i(0, sy))
					if ok and sx != 0 and sy != 0:
						ok = is_solid_tile(c + Vector2i(sx, sy))
					if ok:
						filled[Vector2i(x * 3 + 1 + sx, y * 3 + 1 + sy)] = true
	for j in height * 3:
		for i in width * 3:
			if not filled.has(Vector2i(i, j)):
				continue
			var i1 := i
			while filled.has(Vector2i(i1, j)):
				i1 += 1
			var j1 := j + 1
			while j1 < height * 3:
				var full := true
				for k in range(i, i1):
					if not filled.has(Vector2i(k, j1)):
						full = false
						break
				if not full:
					break
				j1 += 1
			for jj in range(j, j1):
				for k in range(i, i1):
					filled.erase(Vector2i(k, jj))
			var size := Vector3(xs[i1] - xs[i], WALL_H, zs[j1] - zs[j])
			_box(Vector3(xs[i] + size.x / 2.0, WALL_H / 2.0, zs[j] + size.z / 2.0), size, _mat_wall)


func _build_level() -> void:
	var size := Vector3(width * CELL, 0.2, height * CELL)
	_box(Vector3(size.x / 2.0, -0.1, size.z / 2.0), size, _mat_floor)
	_box(Vector3(size.x / 2.0, WALL_H + 0.1, size.z / 2.0), size, _mat_ceiling)

	_build_walls()

	_elevator_mat = _mat(Color(0.55, 0.5, 0.25))
	var lobby_cells: Array[Vector2i] = []
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			var p := cell_to_world(c)
			match tile(c):
				"D":
					var along_z := _walkable_char(tile(c + Vector2i(1, 0))) and _walkable_char(tile(c - Vector2i(1, 0)))
					var head := Vector3(WALL_T, WALL_H - DOOR_H, CELL) if along_z else Vector3(CELL, WALL_H - DOOR_H, WALL_T)
					_box(p + Vector3(0, (DOOR_H + WALL_H) / 2.0, 0), head, _mat_wall)
					_decorate_door(c, p)
				"Z", "B":
					_make_gap(c, p, tile(c))
				"T":
					_make_stairs(c, p)
				"G":
					_gate_bodies.append(_box(p + Vector3(0, WALL_H / 2.0, 0), Vector3(WALL_T, WALL_H, CELL), _mat_gate))
				"E":
					if c == CAB_DOOR: # vão da porta do elevador, com a viga em cima
						_box(p + Vector3(0, WALL_H - 0.35, 0), Vector3(CELL, 0.7, CELL), _mat_wall)
					else:
						_box(p + Vector3(0, WALL_H / 2.0, 0), Vector3(CELL, WALL_H, CELL), _mat_wall)
				"X":
					_hall_cells.append(c)
				"P", "s", "m", "e", "c", "g", "b", "f", "w":
					_make_prop(c, p, tile(c))
				"1", "2", "3", "4", "5":
					tasks.make_station(int(tile(c)), p)
				"K":
					_make_bed(c, p)
				"F":
					var fp := p + _to_wall(c, 0.8)
					_make_fuse_box(c, fp)
					fuse_candidates.append(fp + Vector3(0, 0.97, 0))
				"H":
					_make_closet(c)
				"L":
					var r := _rng.randf()
					if r < _dead_lights:
						_add_light(p, 5.5, 0.5, false, true) # lâmpada queimada: só acende quando a energia do andar volta
					else:
						_add_light(p, 5.5, 0.5, r < _dead_lights + 0.35)
				"S":
					lobby_cells.append(c)

	# Saguão (só no térreo): luz própria, lugares de nascimento perto do portão e decoração.
	if not lobby_cells.is_empty():
		_add_light(cell_to_world(Vector2i(3, 13)), 8.0, 0.6, false)
		for c in lobby_cells:
			if c.x >= 4 and c.y >= 11 and c.y <= 15:
				spawn_points.append(cell_to_world(c) + Vector3(0, 0.1, 0))
		# primeiro os do meio, de frente para o portão (antes o primeiro nascia olhando uma parede)
		spawn_points.sort_custom(func(a, b):
			var za := absf(a.z - 13.5 * CELL)
			var zb := absf(b.z - 13.5 * CELL)
			return a.x > b.x if is_equal_approx(za, zb) else za < zb)
		_decorate_lobby()
	else:
		# Nos outros andares todos chegam pelo elevador.
		for c in _hall_cells:
			spawn_points.append(cell_to_world(c) + Vector3(0, 0.1, 0))
		spawn_points.sort_custom(func(a, b): return a.x < b.x)
	_build_elevator()
	_build_cling_spots()


func _make_closet(c: Vector2i) -> void:
	var p := cell_to_world(c)
	# A porta do armário fica virada para o chão livre, de preferência com o fundo encostado numa parede.
	var exit := p
	var facing := Vector3.FORWARD
	var best := -1
	for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if not _walkable_char(tile(c + d)):
			continue
		var score := 2 if tile(c - d) == "#" else 1
		if score > best:
			best = score
			exit = cell_to_world(c + d) + Vector3(0, 0.1, 0)
			facing = Vector3(d.x, 0, d.y)
	# fundo encostado na parede de trás
	var back := Vector3.ZERO
	if tile(c - Vector2i(int(facing.x), int(facing.z))) == "#":
		back = -facing * INSET
	var body := _box(p + back + Vector3(0, 1.1, 0), Vector3(1.0, 2.2, 1.0), _mat_closet)
	# Frestas na frente, para parecer um armário.
	for i in 3:
		var slit := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.7, 0.03, 0.02)
		slit.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.04, 0.03)
		slit.material_override = m
		slit.position = facing * 0.51 + Vector3(0, 0.5 + i * 0.12, 0)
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
	_trocar_por_modelo(body, "armario", Vector3(1.0, 2.2, 1.0), rad_to_deg(atan2(facing.x, facing.z)), p.y)
	closets.append({"pos": p + back + Vector3(0, 0.15, 0), "exit": exit})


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
	# fusível de cartucho do Hyper3D (cerâmica com pontas de latão), se existir
	var fm: Node3D = preload("res://scripts/modelos.gd").criar("fusivel", Vector3(0.36, 0.14, 0.14))
	if fm:
		mesh.visible = false
		fm.position.y = -0.07
		fuse.add_child(fm)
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
	level.add_child(fuse)
	return fuse


func _add_light(p: Vector3, light_range: float, energy: float, flicker: bool, dead := false) -> void:
	var light := OmniLight3D.new()
	light.position = p + Vector3(0, WALL_H - 0.3, 0)
	light.omni_range = light_range
	light.light_energy = energy
	light.light_color = _light_color
	light.shadow_enabled = not modo_leve() # no modo leve só as lâmpadas mais perto fazem sombra (ver _update_shadows)
	light.shadow_bias = 0.12
	light.shadow_normal_bias = 2.5
	light.light_volumetric_fog_energy = 1.5
	light.set_meta("base", energy)
	light.set_meta("dead", dead)
	if dead:
		light.visible = false
	level.add_child(light)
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
	# Luminária pendurada do Hyper3D em volta da lâmpada (sem sombra, para não tapar a própria luz).
	var luminaria: Node3D = preload("res://scripts/modelos.gd").criar("luminaria", Vector3(0.4, 0.3, 0.4))
	if luminaria:
		luminaria.position.y = 0.02
		for g in luminaria.find_children("*", "GeometryInstance3D", true, false):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.add_child(luminaria)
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
				if tile(c + d) == "#" and not is_window(c + d) and _rng.randf() < 0.22:
					var dir := Vector3(d.x, 0, d.y)
					var center := cell_to_world(c)
					cling_spots.append({
						"pos": center + dir * (FACE - 0.05),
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
	env.glow_enabled = not modo_leve() # brilho pesa muito em placa simples
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.75 # cores lavadas, de prédio abandonado
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	_env = env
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
		var c := Vector2i(randi_range(1, width - 2), randi_range(1, height - 2))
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
	if node == null:
		return
	# quem saiu não pode deixar rato preso no colo nem cama ocupada
	for rat in _carry.keys():
		if rat == peer_id:
			_carry.erase(rat)
		elif _carry[rat] == peer_id:
			_set_carry.rpc(rat, 0)
	if not _bed.is_empty() and _bed.rat == peer_id:
		_bed_set.rpc(0)
	players_root.remove_child(node)
	node.queue_free()
	if round_running and ended == "" and players_root.get_child_count() > 0 and _all_rats():
		_finish("lose") # só sobraram ratos: ninguém liga a cama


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
	gate_opened = true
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
	_update_shadows(delta)
	_auto_close_elevator(delta)
	_monster_opens_doors()
	_update_phone(delta, local_player())
	_update_ambient_events(delta)
	_warn_cd -= delta
	if round_running and ended == "" and not ride_active and _is_host():
		_win_check -= delta
		if _win_check <= 0.0:
			_win_check = 0.5
			if fuses_taken.count(true) == fuse_count and _all_in_elevator():
				if floor_idx == FLOORS_DATA.FLOORS.size() - 1:
					# Último andar: quem entra marcado leva o monstro junto para fora do prédio.
					_finish("bad" if monster.marked_peer != 0 else "win")
				elif monster.marked_peer != 0:
					if _warn_cd <= 0.0:
						_warn_cd = 6.0
						_announce.rpc("O elevador não fecha com alguém marcado! Passem a marca ou despistem o monstro.")
				elif not _ready_told:
					_ready_told = true
					_announce.rpc("Todos dentro! Apertem o botão do elevador (E) para subir.")
			else:
				_ready_told = false


## Alguém apertou o botão: o anfitrião confere e só então o elevador sobe.
@rpc("any_peer", "call_local", "reliable")
func request_ride() -> void:
	if not _is_host() or ride_active or ended != "" or not round_running:
		return
	if fuses_taken.count(true) != fuse_count:
		_announce.rpc("O elevador está sem energia. Faltam %ss." % FLOORS_DATA.FLOORS[floor_idx].item)
	elif floor_idx >= FLOORS_DATA.FLOORS.size() - 1:
		_announce.rpc("Esta é a saída: entrem todos na cabine para escapar.")
	elif not _all_in_elevator():
		_announce.rpc("Esperem todos entrarem no elevador.")
	elif monster.marked_peer != 0:
		_announce.rpc("O elevador não fecha com alguém marcado! Passem a marca ou despistem o monstro.")
	else:
		_ready_told = false
		_begin_ride()


func start_round(reset_captures := true) -> void:
	if not _is_host():
		return
	# Sorteia em quais caixas estão os fusíveis deste andar (muda a cada partida).
	var idx := range(fuse_candidates.size())
	idx.shuffle()
	fuse_cells = idx.slice(0, fuse_count)
	fuses_taken = []
	for k in fuse_count:
		fuses_taken.append(false)
	tasks.reset()
	if reset_captures:
		captures = 0
	ended = ""
	_apply_state.rpc(floor_idx, fuses_taken, fuse_cells, captures, ended, true)
	monster.start_round(cell_to_world(monster_start_cell))


func restart_round() -> void:
	if not _is_host():
		return
	if floor_idx != 0:
		_load_floor(0)
	var i := 0
	for p in players_root.get_children():
		p.teleport.rpc_id(p.name.to_int(), lobby_spot(i), -PI / 2.0)
		i += 1
	# Quem perdeu como rato precisa voltar a ser gente, senão ninguém liga a cama elétrica.
	_carry.clear()
	for pl in players_root.get_children():
		if pl.is_rat:
			pl.set_rat.rpc_id(pl.name.to_int(), false, lobby_spot(0))
	start_round()


## Elevador: todos dentro, ninguém marcado. As portas fecham, a cabine treme e sobe com todo mundo
## dentro (dá para andar na cabine), e as portas abrem no andar de cima. Sem tela preta e sem teleporte:
## o andar novo é montado do lado de fora enquanto as portas estão fechadas.
const RIDE_TIME := 10.0 # segundos subindo, com as portas fechadas

func _begin_ride() -> void:
	ride_active = true
	monster.reset_idle(monster.position)
	var next := floor_idx + 1
	_ride_fx.rpc(next)
	if next == MONSTER_SCRIPT.POSSESSED_FROM_FLOOR:
		_pact_fx.rpc() # fim do 3º andar: Otávio fecha o pacto com o Senhorio
	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree() or ended != "":
		ride_active = false
		return
	_load_floor(next)
	start_round(false)
	await get_tree().create_timer(RIDE_TIME - 2.0).timeout
	if not is_inside_tree():
		return
	# Quem por algum motivo ficou fora da cabine (só em teste) vai para a frente do elevador.
	var i := 0
	for p in players_root.get_children():
		if not world_to_cell(p.global_position) in _exit_cells:
			p.teleport.rpc_id(p.name.to_int(), lobby_spot(i), PI / 2.0)
		i += 1
	_ride_done.rpc(next)
	await get_tree().create_timer(0.8).timeout
	ride_active = false


@rpc("authority", "call_local", "reliable")
func _ride_fx(next_floor: int) -> void:
	ride_active = true
	set_elevator_doors(false)
	if _cab_sound:
		_cab_sound.play()
	# A cabine treme o tempo todo da viagem, com trancos no começo e no fim.
	for k in range(int(RIDE_TIME / 0.25) - 2):
		get_tree().create_timer(0.6 + 0.25 * k).timeout.connect(func():
			var who := local_player()
			if who and ride_or_tree(): who._shake = maxf(who._shake, 0.45 if k == 0 else 0.18))
	# A luz da cabine pisca quando o motor pega.
	if _cab_light:
		var tw := create_tween()
		for k in 6:
			tw.tween_property(_cab_light, "light_energy", 0.15, 0.06).set_delay(0.6 if k == 0 else 1.4)
			tw.tween_property(_cab_light, "light_energy", 0.7, 0.08)
	get_tree().create_timer(RIDE_TIME * 0.55).timeout.connect(func():
		if _cab_floor_label: _cab_floor_label.text = str(next_floor + 1))
	var lines: Array = LORE.RIDE_LINES[mini(next_floor - 1, LORE.RIDE_LINES.size() - 1)]
	for k in lines.size():
		get_tree().create_timer(1.0 + 2.6 * k).timeout.connect(func():
			var me := local_player()
			if me and ride_or_tree(): me.show_message(lines[k], 2.4))


func ride_or_tree() -> bool:
	return is_inside_tree()


@rpc("authority", "call_local", "reliable")
func _ride_done(next_floor: int) -> void:
	var me := local_player()
	if me:
		me._shake = 0.6 # tranco do elevador parando
	if _cab_sound and _cab_sound.playing:
		_cab_sound.stop()
	if me:
		me.show_message(LORE.FLOOR_INTRO[mini(next_floor, LORE.FLOOR_INTRO.size() - 1)], 7.0)
	_doors_closed_for = 0.0
	get_tree().create_timer(0.15).timeout.connect(func():
		set_elevator_doors(true)
		get_tree().create_timer(1.5).timeout.connect(func(): ride_active = false))


## Pegou alguém (depois da animação de morte): a pessoa vira um rato, como no Devour.
## Um amigo pode carregar o rato até a cama elétrica do andar para trazê-lo de volta.
## O grupo perde quando todos viraram rato ao mesmo tempo.
func on_player_caught(peer: int) -> void:
	var p := get_player(peer)
	captures += 1
	# quem estava carregando um rato larga ele no chão
	for rat in _carry.keys():
		if _carry[rat] == peer:
			_set_carry.rpc(rat, 0)
	if p:
		p.set_rat.rpc_id(peer, true, p.global_position)
	_apply_state.rpc(floor_idx, fuses_taken, fuse_cells, captures, ended, round_running)
	_announce.rpc("%s virou um rato! Levem ele até a cama elétrica." % Net.players.get(peer, "Alguém"))
	await get_tree().create_timer(0.3).timeout
	if not is_inside_tree():
		return
	if players_root.get_child_count() == 1:
		# jogando sozinho (modo teste): ninguém para carregar o rato, ele volta sozinho
		await get_tree().create_timer(3.0).timeout
		if p and is_instance_valid(p) and ended == "":
			p.set_rat.rpc_id(peer, false, lobby_spot(0))
		return
	if _all_rats():
		_finish("lose")


func _all_rats() -> bool:
	for pl in players_root.get_children():
		if not pl.is_rat:
			return false
	return players_root.get_child_count() > 0


# --- Cama elétrica (reviver quem virou rato) ---

var _bed: Dictionary = {} # {pos, top, rat, charging, area}
var _carry: Dictionary = {} # rato -> quem carrega
const BED_TIME := 7.0

## Maca de metal com colchão rasgado, tiras de couro, aparelho de choque com mostradores, cabos e luz.
func _make_bed(c: Vector2i, p: Vector3) -> void:
	var metal := _mat(Color(0.35, 0.36, 0.37))
	metal.metallic = 0.6
	metal.roughness = 0.45
	var body := _solid(p + Vector3(0, 0.4, 0), Vector3(0.95, 0.8, 1.45))
	for sx in [-0.42, 0.42]:
		for sz in [-0.65, 0.65]:
			_deco(body, Vector3(sx, -0.18, sz), Vector3(0.05, 0.44, 0.05), metal) # pés
	_deco(body, Vector3(0, 0.05, 0), Vector3(0.95, 0.06, 1.45), metal) # estrado
	_deco(body, Vector3(0, 0.13, 0), Vector3(0.85, 0.12, 1.35), _mat_linen) # colchão
	_deco(body, Vector3(0, 0.38, -0.7), Vector3(0.95, 0.55, 0.05), metal) # cabeceira
	for z in [-0.35, 0.1, 0.5]:
		_deco(body, Vector3(0, 0.2, z), Vector3(0.9, 0.025, 0.09), _mat(Color(0.18, 0.11, 0.07))) # tiras
	# aparelho de choque ao lado, com mostradores e uma lâmpada vermelha
	var box := _deco(level, p + Vector3(0.75, 0.6, -0.5), Vector3(0.4, 1.2, 0.45), _mat(Color(0.25, 0.28, 0.24)))
	for k in 3:
		_deco(box, Vector3(-0.21, 0.3 - k * 0.2, 0.1 - k * 0.08), Vector3(0.02, 0.1, 0.1), _mat(Color(0.8, 0.78, 0.65)))
	var lamp_mat := _mat(Color(0.3, 0.05, 0.03))
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(0.6, 0.05, 0.02)
	lamp_mat.emission_energy_multiplier = 0.3
	_deco(box, Vector3(-0.21, 0.5, -0.12), Vector3(0.03, 0.08, 0.08), lamp_mat)
	var tem_modelo: bool = preload("res://scripts/modelos.gd").existe("cama_eletrica")
	# cabos do aparelho até a cabeceira
	if not tem_modelo:
		for k in 3:
			_deco(level, p + Vector3(0.45, 0.85 - k * 0.06, -0.62), Vector3(0.6, 0.025, 0.025), _mat_baseboard)
	else:
		# cama elétrica do Hyper3D (maca com tiras e aparelho de choque) no lugar das peças feitas por código
		box.visible = false
		_trocar_por_modelo(body, "cama_eletrica", Vector3(1.0, 1.3, 1.7), 0.0, p.y)
	var spark := OmniLight3D.new()
	spark.position = p + Vector3(0, 1.2, -0.4)
	spark.omni_range = 4.0
	spark.light_color = Color(0.6, 0.75, 1.0)
	spark.light_energy = 0.0
	level.add_child(spark)
	var sign := Label3D.new()
	sign.text = "CAMA ELÉTRICA"
	sign.font_size = 36
	sign.pixel_size = 0.004
	sign.modulate = Color(0.9, 0.85, 0.5, 0.8)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.position = p + Vector3(0, 1.7, 0)
	level.add_child(sign)
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("bed", true)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, 1.2, 1.7)
	cs.shape = bs
	area.add_child(cs)
	area.position = p + Vector3(0, 0.6, 0)
	level.add_child(area)
	_bed = {"pos": p, "top": p + Vector3(0, 0.62, 0.1), "rat": 0, "charging": false, "spark": spark, "lamp": lamp_mat}


func bed_info() -> Dictionary:
	return _bed


func carrier_of(peer: int) -> int:
	for rat in _carry:
		if _carry[rat] == peer:
			return rat
	return 0


func _sender() -> Node3D:
	var s := multiplayer.get_remote_sender_id()
	return get_player(s if s != 0 else 1)


## Um jogador vivo pega um rato no colo.
@rpc("any_peer", "call_local", "reliable")
func request_carry(rat_peer: int) -> void:
	if not _is_host():
		return
	var me := _sender()
	var rat := get_player(rat_peer)
	if me == null or rat == null or me.is_rat or not rat.is_rat or rat.on_bed or _carry.has(rat_peer):
		return
	if carrier_of(me.name.to_int()) != 0 or me.global_position.distance_to(rat.global_position) > 2.5:
		return
	_set_carry.rpc(rat_peer, me.name.to_int())


@rpc("authority", "call_local", "reliable")
func _set_carry(rat_peer: int, carrier: int) -> void:
	if carrier == 0:
		_carry.erase(rat_peer)
	else:
		_carry[rat_peer] = carrier
	var rat := get_player(rat_peer)
	if rat:
		rat.carried_by = carrier


## Quem carrega um rato põe ele na cama (ou o próprio rato sobe nela).
@rpc("any_peer", "call_local", "reliable")
func request_bed() -> void:
	if not _is_host() or _bed.is_empty():
		return
	var me := _sender()
	if me == null or me.global_position.distance_to(_bed.pos) > 2.6:
		return
	var my_id := me.name.to_int()
	if _bed.rat == 0:
		var rat := carrier_of(my_id) if not me.is_rat else my_id
		if rat != 0:
			_set_carry.rpc(rat, 0)
			_bed_set.rpc(rat)
	elif not me.is_rat and not _bed.charging:
		_bed_charge()


@rpc("authority", "call_local", "reliable")
func _bed_set(rat: int) -> void:
	if _bed.is_empty():
		return
	_bed.rat = rat
	for pl in players_root.get_children():
		pl.on_bed = pl.name.to_int() == rat and rat != 0


## Liga a cama: zumbido, faíscas e luz piscando por uns segundos. O barulho chama o monstro.
func _bed_charge() -> void:
	_bed_fx.rpc(true)
	var t := 0.0
	while t < BED_TIME:
		make_noise(_bed.pos, 35.0)
		await get_tree().create_timer(1.5).timeout
		t += 1.5
		if not is_inside_tree() or _bed.is_empty() or _bed.rat == 0:
			_bed_fx.rpc(false)
			return
	var rat: int = _bed.rat
	_bed_fx.rpc(false)
	_bed_set.rpc(0)
	var p := get_player(rat)
	if p:
		p.set_rat.rpc_id(rat, false, _bed.pos + Vector3(0, 0.1, 1.2))
		_announce.rpc("%s voltou à vida!" % Net.players.get(rat, "Alguém"))


@rpc("authority", "call_local", "reliable")
func _bed_fx(on: bool) -> void:
	if _bed.is_empty():
		return
	_bed.charging = on
	var spark: OmniLight3D = _bed.spark
	var lamp: StandardMaterial3D = _bed.lamp
	lamp.emission_energy_multiplier = 3.0 if on else 0.3
	if not on:
		spark.light_energy = 0.0
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = SFX.get_sound("choque")
	a.bus = "Mundo"
	a.unit_size = 6.0
	a.max_distance = 50.0
	a.position = _bed.pos + Vector3(0, 1, 0)
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)
	var tw := create_tween()
	for k in int(BED_TIME / 0.15):
		tw.tween_callback(func():
			if not _bed.is_empty() and _bed.charging:
				spark.light_energy = randf_range(0.0, 3.0) if randf() < 0.6 else 0.0)
		tw.tween_interval(0.15)
	tw.tween_callback(func(): spark.light_energy = 0.0)
	var me := local_player()
	if me and me.global_position.distance_to(_bed.pos) < 8.0:
		me._shake = maxf(me._shake, 0.3)


## O pacto (fim do 3º andar, durante a subida): luzes caem e a voz muda. A partir daí o monstro está possuído.
@rpc("authority", "call_local", "reliable")
func _pact_fx() -> void:
	_rage_until = Time.get_ticks_msec() + 2500
	if monster and monster.scream_player:
		monster.scream_player.pitch_scale = 0.5
		monster.scream_player.play()
		get_tree().create_timer(3.0).timeout.connect(func(): monster.scream_player.pitch_scale = 1.0)
	for k in LORE.PACT_LINES.size():
		get_tree().create_timer(2.0 + 2.2 * k).timeout.connect(func():
			var me := local_player()
			if me:
				me.show_message(LORE.PACT_LINES[k], 2.4))


## Fase 2: provocação com o nome do jogador. Voz dupla: o mesmo sussurro, normal e uma oitava abaixo.
@rpc("authority", "call_local", "reliable")
func monster_taunt(peer: int, seed_value: int) -> void:
	var me := local_player()
	if me == null:
		return
	var who: String = Net.players.get(peer, "você")
	me.show_message(LORE.POSSESSED_TAUNTS[seed_value % LORE.POSSESSED_TAUNTS.size()] % who, 3.0)
	for pitch in [1.0, 0.5]:
		var a := AudioStreamPlayer3D.new()
		a.stream = _ambient_sound("whisper")
		a.bus = "Mundo"
		a.pitch_scale = pitch
		a.unit_size = 6.0
		a.max_distance = 40.0
		a.position = me.global_position + Vector3(randf_range(-2, 2), 1.6, randf_range(-2, 2))
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)


## Monstro mais bravo (outro item achado): grito pelo prédio e as luzes apagam por um instante.
@rpc("authority", "call_local", "reliable")
func _rage_fx() -> void:
	if monster and monster.scream_player:
		monster.scream_player.play()
	_rage_until = Time.get_ticks_msec() + 700
	var me := local_player()
	if me:
		me._shake = maxf(me._shake, 0.35)
		me.show_message("Ele ficou mais bravo...", 2.0)


## Caixa onde pode estar o fusível: armário elétrico de metal com porta, dobradiças, alça,
## placa de "perigo" e conduíte subindo pela parede.
func _make_fuse_box(c: Vector2i, p: Vector3) -> void:
	var wall := Vector2i.ZERO
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if tile(c + d) == "#":
			wall = d
			break
	var body := _solid(p + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8))
	var metal := _mat(Color(0.34, 0.36, 0.33))
	metal.metallic = 0.5
	metal.roughness = 0.6
	_deco(body, Vector3.ZERO, Vector3(0.8, 0.8, 0.8), metal)
	var root := Node3D.new()
	body.add_child(root)
	if wall != Vector2i.ZERO:
		root.rotation.y = atan2(-wall.x, -wall.y) # frente (+z) para longe da parede
	_deco(root, Vector3(0, 0, 0.405), Vector3(0.7, 0.7, 0.02), _mat(Color(0.3, 0.32, 0.29))) # porta
	_deco(root, Vector3(0.28, 0, 0.43), Vector3(0.04, 0.16, 0.04), _mat_baseboard) # alça
	_deco(root, Vector3(0, 0.22, 0.42), Vector3(0.22, 0.16, 0.01), _mat(Color(0.75, 0.6, 0.08))) # placa amarela
	if wall != Vector2i.ZERO:
		_deco(root, Vector3(0, 1.1, -0.32), Vector3(0.06, 1.5, 0.06), _mat_baseboard) # conduíte até o teto
	# quadro de fusíveis do Hyper3D no lugar das peças feitas por código, virado para o cômodo
	if preload("res://scripts/modelos.gd").existe("quadro_fusiveis"):
		root.visible = false
		_trocar_por_modelo(body, "quadro_fusiveis", Vector3(0.8, 0.8, 0.8), rad_to_deg(root.rotation.y), p.y)


func sync_state_to(peer: int) -> void:
	_apply_state.rpc_id(peer, floor_idx, fuses_taken, fuse_cells, captures, ended, round_running)
	var states := []
	for d in _doors:
		states.append(d.open)
	_door_states.rpc_id(peer, states)


func _finish(result: String) -> void:
	ended = result
	monster.reset_idle(cell_to_world(monster_start_cell))
	_apply_state.rpc(floor_idx, fuses_taken, fuse_cells, captures, ended, round_running)


func _all_in_elevator() -> bool:
	if players_root.get_child_count() == 0:
		return false
	for p in players_root.get_children():
		if not world_to_cell(p.global_position) in _exit_cells:
			return false
	return true


func _is_host() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server()


## As portas do elevador deslizam: abertas quando há energia, fechadas durante a viagem.
func set_elevator_doors(open: bool) -> void:
	if open == _elev_open or _elev_panels.is_empty():
		return
	_elev_open = open
	if open and is_inside_tree():
		var a := AudioStreamPlayer3D.new()
		a.stream = SFX.get_sound("ding")
		a.bus = "Mundo"
		a.unit_size = 8.0
		a.max_distance = 60.0
		a.volume_db = 2.0
		a.position = _elev_panels[0].position
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)
	for panel in _elev_panels:
		create_tween().tween_property(panel, "position:z", _elev_center_z + (1.3 if open else 0.0), 0.7)


func _update_elevator(open: bool) -> void:
	# Sem energia, as portas só fecham com a cabine vazia (ninguém fica preso lá dentro).
	if open or (not ride_active and not _someone_in_cabin()):
		set_elevator_doors(open)
	_elevator_mat.albedo_color = Color(0.3, 0.7, 0.35) if open else Color(0.55, 0.5, 0.25)
	_elevator_label.text = "ELEVADOR DE CARGA\nENTREM TODOS E APERTEM O BOTÃO\n(sem ninguém marcado)" if open else "ELEVADOR DE CARGA\nsem energia"


# --- Rede: estado, fusíveis e olhares ---

@rpc("authority", "call_local", "reliable")
func _apply_state(floor_number: int, fuses: Array, cells: Array, caps: int, end_result: String, running: bool) -> void:
	if floor_number != floor_idx:
		_load_floor(floor_number)
	fuses_taken = fuses
	fuse_cells = cells
	captures = caps
	ended = end_result
	round_running = running
	for i in fuse_count:
		fuse_nodes[i].position = fuse_candidates[int(fuse_cells[i]) % fuse_candidates.size()]
		fuse_nodes[i].visible = running and not fuses_taken[i] and tasks.kind == ""
	var found := fuses_taken.count(true)
	_update_elevator(found == fuse_count)
	_set_floor_lit(found == fuse_count and running)
	var me := local_player()
	if me:
		me.on_round_state(found, captures, MAX_CAPTURES, ended, fuse_count, FLOORS_DATA.FLOORS[floor_idx].label, FLOORS_DATA.FLOORS[floor_idx].name)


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
	if tasks.kind != "" or index < 0 or index >= fuse_count or fuses_taken[index]:
		return
	var sender := multiplayer.get_remote_sender_id()
	var p := get_player(sender if sender != 0 else 1)
	if p == null or p.global_position.distance_to(fuse_nodes[index].global_position) > 3.0:
		return
	if not _fuse_has_helper(p, fuse_nodes[index].global_position):
		_announce.rpc("A caixa é pesada: precisa de um amigo ao lado para ajudar a abrir.")
		return
	_fuse_sound.rpc(index)
	_item_done(index, "%s achou um %s" % [Net.players.get(p.name.to_int(), "Alguém"), FLOORS_DATA.FLOORS[floor_idx].item])


## Um item do andar (fusível pego ou etapa de tarefa) ficou pronto. Só o anfitrião chama.
func _item_done(index: int, what: String) -> void:
	fuses_taken[index] = true
	_apply_state.rpc(floor_idx, fuses_taken, fuse_cells, captures, ended, round_running)
	var found: int = fuses_taken.count(true)
	_announce.rpc("%s (%d/%d)" % [what, found, fuse_count])
	if found < fuse_count:
		monster.enrage(float(found) / fuse_count) # como no Devour: a cada item ele fica mais bravo
		_rage_fx.rpc()
	if found == fuse_count:
		# O monstro NÃO some: ele fica furioso até todos chegarem ao elevador (corrida final).
		monster.enrage(1.0)
		_rage_fx.rpc()
		if floor_idx == FLOORS_DATA.FLOORS.size() - 1:
			_announce.rpc("Tudo no lugar! Corram para o elevador (lado direito). O monstro está furioso e quem estiver marcado não pode entrar: passem a marca ou despistem ele.")
		else:
			_announce.rpc("O elevador tem energia! O monstro está furioso: entrem todos nele (lado direito), sem ninguém marcado.")


## Cooperação obrigatória: com 2+ jogadores, outro jogador (que não seja rato) precisa estar
## perto da caixa. Sozinho (modo teste) ou sem ninguém mais vivo, dispensa o ajudante.
func _fuse_has_helper(taker: Node3D, at: Vector3) -> bool:
	var others := 0
	for pl in players_root.get_children():
		if pl == taker or pl.is_rat:
			continue
		others += 1
		if pl.global_position.distance_to(at) <= 6.0:
			return true
	return others == 0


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
	level.add_child(body)
	return body


# --- Clima: luzes e sons de fundo ---

func _update_lights() -> void:
	# Lâmpadas perto do monstro enlouquecem: é o aviso de que ele está por perto.
	# Com a energia do andar ligada (missão completa), todas acendem fortes e firmes.
	var mpos: Vector3 = monster.global_position if monster and monster.is_inside_tree() else Vector3(-999, 0, -999)
	var active: bool = round_running and ended == "" and not _floor_lit
	for l in _lights:
		var base: float = l.get_meta("base")
		var dead: bool = l.get_meta("dead", false)
		var d := Vector2(l.position.x - mpos.x, l.position.z - mpos.z).length()
		var e := l.light_energy
		if _floor_lit:
			e = base * 2.6
		elif dead:
			e = 0.0
		elif active and d < 7.0:
			if randf() < 0.3:
				e = 0.0 if randf() < 0.6 else base * randf_range(0.3, 1.2)
		elif l in _flicker_lights:
			if randf() < 0.03:
				e = 0.0 if e > 0.05 else base
		else:
			e = base
		if Time.get_ticks_msec() < _rage_until and not _floor_lit:
			e = 0.0
		l.visible = _floor_lit or not dead
		l.light_energy = e
		var bm: StandardMaterial3D = l.get_meta("bulb")
		bm.emission_energy_multiplier = 0.1 if e < 0.05 else (3.0 if _floor_lit else 1.5)


var _floor_lit := false
var _rage_until := 0 # luzes apagadas pelo grito do monstro até este instante (ms)

## Energia do andar ligada: todas as lâmpadas acendem e o prédio fica mais claro.
func _set_floor_lit(on: bool) -> void:
	if on == _floor_lit:
		return
	_floor_lit = on
	if _env:
		_env.ambient_light_energy = 1.4 if on else 0.3
		_env.fog_density = FLOORS_DATA.FLOORS[floor_idx].fog * (0.5 if on else 1.0)
	if on and is_inside_tree():
		var a := AudioStreamPlayer.new()
		a.stream = SFX.get_sound("ding")
		a.bus = "Mundo"
		a.pitch_scale = 0.5
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)


## Cada jogador avisa se a luz roxa dele está em cima do monstro.
@rpc("any_peer", "call_local", "reliable")
func report_uv(on: bool) -> void:
	if not _is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	monster.report_uv(sender, on and ended == "" and round_running)


## O monstro pegou alguém: todo mundo vê a animação de morte (uns 4 s); depois o anfitrião conta a captura.
func begin_kill(peer: int) -> void:
	_kill_fx.rpc(peer, monster.global_position)


@rpc("authority", "call_local", "reliable")
func _kill_fx(peer: int, monster_pos: Vector3) -> void:
	var p := get_player(peer)
	if p and p.has_method("play_death"):
		p.play_death(monster_pos, monster.KILL_TIME)
	if monster and monster.scream_player:
		monster.scream_player.play()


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




## Material com as texturas de assets/texturas (feitas por tools/make_textures.gd), tingido com a cor do andar.
## Cada textura cobre 3 m x 3 m do mundo; nas paredes ela vai exatamente do chão ao teto.
static func _tex_mat(nome: String, tint: Color, fallback_dirt: float, fallback_scale: float) -> StandardMaterial3D:
	var path := "res://assets/texturas/%s_cor.png" % nome
	if not ResourceLoader.exists(path):
		return _dirty_mat(tint, fallback_dirt, fallback_scale)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.albedo_color = Color(minf(tint.r * 1.5, 1.0), minf(tint.g * 1.5, 1.0), minf(tint.b * 1.5, 1.0))
	var npath := "res://assets/texturas/%s_normal.png" % nome
	if ResourceLoader.exists(npath):
		m.normal_enabled = true
		m.normal_texture = load(npath)
		m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 3.0
	m.uv1_world_triplanar = true # mesma altura em todas as paredes: a barra escura fica sempre a 1,1 m do chão
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.92
	return m

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m


## Depois de chegar num andar sem energia, as portas do elevador fecham sozinhas quando a cabine esvazia.
func _auto_close_elevator(delta: float) -> void:
	if not _elev_open or ride_active or fuse_count <= 0 or fuses_taken.count(true) == fuse_count:
		_doors_closed_for = 0.0
		return
	if _someone_in_cabin():
		_doors_closed_for = 0.0
		return
	_doors_closed_for += delta
	if _doors_closed_for > 2.5:
		set_elevator_doors(false)


## Placa de vídeo simples (o Godot caiu para o modo Compatibility/OpenGL): o jogo usa menos efeitos.
static func modo_leve() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


var _shadow_cd := 0.0

## No modo leve, só as 3 lâmpadas mais perto de quem joga fazem sombra (sombra de lâmpada é o que mais pesa).
func _update_shadows(delta: float) -> void:
	if not modo_leve() or _lights.is_empty():
		return
	_shadow_cd -= delta
	if _shadow_cd > 0.0:
		return
	_shadow_cd = 0.4
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var from := cam.global_position
	var order := _lights.filter(func(l): return l.visible)
	order.sort_custom(func(a, b): return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	for i in order.size():
		order[i].shadow_enabled = i < 3


func _ready() -> void:
	if modo_leve():
		# Antisserrilhado MSAA custa caro em placa simples (no modo leve ele fica desligado).
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED


# --- Janelas de verdade (dá para ver o bairro lá fora) ---

const WIN_BOTTOM := 0.9
const WIN_TOP := 2.2

## Janela: parede de fora do prédio, com chão livre do lado de dentro, uma a cada três quadrados.
func is_window(c: Vector2i) -> bool:
	if not (c.x == 0 or c.y == 0 or c.x == width - 1 or c.y == height - 1):
		return false
	if (c.x == 0 or c.x == width - 1) and (c.y == 0 or c.y == height - 1):
		return false # canto
	if tile(c) != "#" or posmod(c.x + c.y, 3) != 0:
		return false
	var inside := Vector2i(clampi(c.x, 1, width - 2), clampi(c.y, 1, height - 2))
	return tile(inside) in [".", "L"]


## Parede com o vão da janela: peitoril embaixo, viga em cima e uma "parede invisível" no vão
## (ninguém sai pela janela, mas dá para ver lá fora).
func _build_window(c: Vector2i) -> void:
	var p := cell_to_world(c)
	# parede de fora ao longo da borda do mapa: fina na direção que dá para a rua
	var side := c.x == 0 or c.x == width - 1
	var wx := WALL_T if side else CELL
	var wz := CELL if side else WALL_T
	_box(p + Vector3(0, WIN_BOTTOM / 2.0, 0), Vector3(wx, WIN_BOTTOM, wz), _mat_wall)
	_box(p + Vector3(0, (WIN_TOP + WALL_H) / 2.0, 0), Vector3(wx, WALL_H - WIN_TOP, wz), _mat_wall)
	var body := StaticBody3D.new()
	body.position = p + Vector3(0, (WIN_BOTTOM + WIN_TOP) / 2.0, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(wx, WIN_TOP - WIN_BOTTOM, wz)
	cs.shape = bs
	body.add_child(cs)
	level.add_child(body)


## Atalho de teste (F9): completa a missão do andar e sobe para o próximo; no último andar, vence.
@rpc("any_peer", "call_local", "reliable")
func debug_skip_floor() -> void:
	if not OS.is_debug_build() or not _is_host() or ride_active or ended != "" or not round_running:
		return
	for k in fuse_count:
		fuses_taken[k] = true
	monster.vanish()
	_apply_state.rpc(floor_idx, fuses_taken, fuse_cells, captures, ended, round_running)
	if floor_idx >= FLOORS_DATA.FLOORS.size() - 1:
		_announce.rpc("F9: andar pulado. Vocês escaparam!")
		_finish("win")
	else:
		_announce.rpc("F9: pulando para o próximo andar...")
		_begin_ride()


# --- Frestas e buracos na parede (inspirado no The Outlast Trials) ---

## Parede quebrada que só os jogadores atravessam (o monstro tem de dar a volta).
## "Z": fresta estreita, passa de lado. "B": buraco embaixo, passa agachado.
func _make_gap(c: Vector2i, p: Vector3, kind: String) -> void:
	var d := Vector2i(1, 0) if _walkable_char(tile(c + Vector2i(1, 0))) and _walkable_char(tile(c - Vector2i(1, 0))) else Vector2i(0, 1)
	var dir := Vector3(d.x, 0, d.y)
	var perp := Vector3(-dir.z, 0, dir.x)
	var thick := Vector3(absf(dir.x), 0, absf(dir.z)) * WALL_T
	var across := Vector3(absf(perp.x), 0, absf(perp.z))
	# colisão do quadrado inteiro: ninguém passa andando, só pela ação de atravessar
	var body := StaticBody3D.new()
	body.position = p + Vector3(0, WALL_H / 2.0, 0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = thick + across * CELL + Vector3(0, WALL_H, 0)
	cs.shape = bs
	body.add_child(cs)
	level.add_child(body)
	var r := RandomNumberGenerator.new()
	r.seed = c.x * 131 + c.y * 17
	if kind == "Z":
		var slit := 0.34
		var hw := (CELL - slit) / 2.0
		for s in [-1.0, 1.0]:
			_deco(level, p + perp * s * (slit / 2.0 + hw / 2.0) + Vector3(0, 1.05, 0), thick + across * hw + Vector3(0, 2.1, 0), _mat_wall)
		_deco(level, p + Vector3(0, (2.1 + WALL_H) / 2.0, 0), thick + across * CELL + Vector3(0, WALL_H - 2.1, 0), _mat_wall)
		# tijolos aparecendo nas bordas quebradas
		for k in 4:
			var s := -1.0 if k % 2 == 0 else 1.0
			var bp: Vector3 = p + perp * s * (slit / 2.0 + r.randf_range(0.0, 0.08)) + Vector3(0, r.randf_range(0.2, 2.0), 0) + dir * r.randf_range(-0.6, 0.6)
			_deco(level, bp, thick * 0.0 + Vector3(0.18, 0.08, 0.18), _mat_brick)
	else:
		var hole := 0.95
		var hh := 0.95
		var hw := (CELL - hole) / 2.0
		for s in [-1.0, 1.0]:
			_deco(level, p + perp * s * (hole / 2.0 + hw / 2.0) + Vector3(0, hh / 2.0, 0), thick + across * hw + Vector3(0, hh, 0), _mat_wall)
		_deco(level, p + Vector3(0, (hh + WALL_H) / 2.0, 0), thick + across * CELL + Vector3(0, WALL_H - hh, 0), _mat_wall)
		for k in 4:
			var bp := p + perp * r.randf_range(-hole / 2.0, hole / 2.0) + Vector3(0, hh + r.randf_range(-0.04, 0.06), 0) + dir * r.randf_range(-0.6, 0.6)
			_deco(level, bp, Vector3(0.2, 0.08, 0.18), _mat_brick)
	# entulho no chão dos dois lados
	for s in [-1.0, 1.0]:
		for k in 3:
			var rp: Vector3 = p + dir * s * r.randf_range(0.8, 1.2) + perp * r.randf_range(-0.5, 0.5) + Vector3(0, 0.04, 0)
			var chunk := _deco(level, rp, Vector3(r.randf_range(0.08, 0.22), r.randf_range(0.04, 0.1), r.randf_range(0.08, 0.2)), _mat_brick if k % 2 == 0 else _mat_wall)
			chunk.rotation.y = r.randf() * TAU
	var idx := gaps.size()
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("gap_index", idx)
	area.position = p + Vector3(0, 1.0, 0)
	var acs := CollisionShape3D.new()
	var abs_ := BoxShape3D.new()
	abs_.size = thick + Vector3(absf(dir.x), 0, absf(dir.z)) * 0.3 + across * 0.9 + Vector3(0, 1.8, 0)
	acs.shape = abs_
	area.add_child(acs)
	level.add_child(area)
	gaps.append({"pos": p, "a": cell_to_world(c - d), "b": cell_to_world(c + d), "kind": kind})


# --- Barulho (o monstro ouve e vai ver) ---

## Algo fez barulho: o anfitrião avisa o monstro (correr, porta, garrafa quebrando...).
func make_noise(pos: Vector3, radius: float) -> void:
	if _is_host() and monster and round_running and ended == "":
		monster.hear(pos, radius)


@rpc("any_peer", "call_local", "unreliable")
func report_noise(pos: Vector3, radius: float) -> void:
	if not _is_host():
		return
	make_noise(pos, minf(radius, 12.0))


## Garrafa arremessada: todos veem ela voar e ouvem quebrar; o monstro vai até lá.
@rpc("any_peer", "call_local", "reliable")
func throw_bottle(from: Vector3, to: Vector3) -> void:
	var b := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.04
	cm.height = 0.24
	cm.radial_segments = 6
	b.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.3, 0.12, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.2
	b.material_override = m
	b.position = from
	add_child(b)
	var dur := clampf(from.distance_to(to) / 14.0, 0.25, 0.9)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		b.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * (0.4 + dur), 0)
		b.rotation.x = t * 12.0, 0.0, 1.0, dur)
	tw.tween_callback(func():
		var a := AudioStreamPlayer3D.new()
		a.stream = SFX.get_sound("vidro")
		a.bus = "Mundo"
		a.unit_size = 6.0
		a.max_distance = 45.0
		a.position = to
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)
		b.queue_free()
		make_noise(to, 18.0))


## Quanto um quadrado parece "cômodo": móveis num raio de 2 (corredor quase não tem).
func _room_score(c: Vector2i) -> int:
	var n := 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if tile(c + Vector2i(dx, dy)) in "PsmecgbfwHFK":
				n += 1
	return n


# --- Texturas fotográficas (da Biblioteca 3D: ambientCG CC0 e imagens do jogo) ---

const BIB := "res://assets/texturas/bib/"

static var _tex_cache := {}

static func _bib(nome: String) -> Texture2D:
	if nome == "":
		return null
	if _tex_cache.has(nome):
		return _tex_cache[nome]
	var path := BIB + nome + ".jpg"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[nome] = t
	return t


## Parede de cada andar: textura de cima, barra de baixo (até 1,1 m) e relevo de reboco.
## 1º andar: creme com barra verde (corredor de prédio antigo). 2º: reboco claro com barra de
## concreto (escritório). Último: papel de parede com barra de reboco vinho (cobertura).
func _wall_mat(i: int) -> Material:
	var sets := [
		["parede_creme", "barra_verde", Color(0.95, 0.92, 0.85), Color(0.85, 0.9, 0.85), 0.45, 0.6],
		["reboco_cor", "concreto_cor", Color(0.82, 0.9, 0.86), Color(0.7, 0.72, 0.7), 0.5, 0.5],
		["papel_parede", "reboco_cor", Color(0.85, 0.75, 0.65), Color(0.55, 0.28, 0.22), 0.7, 0.5],
	]
	var s: Array = sets[i % sets.size()]
	var up := _bib(s[0])
	var low := _bib(s[1])
	if up == null or low == null:
		return _tex_mat("parede", FLOORS_DATA.FLOORS[i].wall, 0.55, 3.0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/parede.gdshader")
	m.set_shader_parameter("upper_tex", up)
	m.set_shader_parameter("lower_tex", low)
	var nrm := _bib("reboco_normal")
	m.set_shader_parameter("upper_nrm", nrm)
	m.set_shader_parameter("lower_nrm", _bib("concreto_normal") if s[1] == "concreto_cor" else nrm)
	m.set_shader_parameter("upper_tint", s[2])
	m.set_shader_parameter("lower_tint", s[3])
	m.set_shader_parameter("upper_scale", s[4])
	m.set_shader_parameter("dirt_tex", _bib("concreto_cor"))
	m.set_shader_parameter("lower_scale", s[5])
	return m


## Material com uma foto da Biblioteca, repetida pelo mundo (`scale` = repetições por metro).
static func _photo_mat(nome: String, scale: float, normal := "", tint := Color.WHITE) -> StandardMaterial3D:
	var tex := _bib(nome)
	if tex == null:
		return _dirty_mat(tint * 0.4, 0.5, 2.0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	if normal != "" and _bib(normal):
		m.normal_enabled = true
		m.normal_texture = _bib(normal)
		m.normal_scale = 0.7
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.85
	return m


## Põe um modelo da Biblioteca 3D como enfeite (sem colisão) dentro de `parent`.
func _extra_model(parent: Node3D, nome: String, tamanho: Vector3, girar: float, local_pos: Vector3) -> void:
	var m: Node3D = preload("res://scripts/modelos.gd").criar(nome, tamanho, girar)
	if m:
		m.position = local_pos
		parent.add_child(m)


## Cadeiras de rodas largadas nos corredores e plantas secas na portaria e no escritório.
func _place_ambient_models() -> void:
	var M = preload("res://scripts/modelos.gd")
	var r := RandomNumberGenerator.new()
	r.seed = 2718 + floor_idx
	var placed := 0
	var tries := 0
	while placed < 2 and tries < 300 and M.existe("cadeira_rodas"):
		tries += 1
		var c := Vector2i(r.randi_range(1, width - 2), r.randi_range(1, height - 2))
		if tile(c) != "." or _room_score(c) > 0:
			continue
		var wall := Vector2i.ZERO
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			if tile(c + d) == "#":
				wall = d
		if wall == Vector2i.ZERO:
			continue
		var holder := Node3D.new()
		holder.position = cell_to_world(c) + Vector3(wall.x, 0, wall.y) * 0.35
		holder.rotation.y = atan2(wall.y, -wall.x) + r.randf_range(-0.4, 0.4) # de lado para a parede, torta
		level.add_child(holder)
		_extra_model(holder, "cadeira_rodas", Vector3(0.65, 0.95, 0.9), 0.0, Vector3.ZERO)
		placed += 1
	if not M.existe("planta"):
		return
	var spots: Array[Vector3] = []
	if floor_idx == 0:
		spots = [cell_to_world(Vector2i(1, 10)), cell_to_world(Vector2i(1, 16))]
	elif floor_idx == 1:
		spots = [cell_to_world(Vector2i(5, 17)) + Vector3(0.3, 0, 0), cell_to_world(Vector2i(40, 9))]
	for s in spots:
		var holder := Node3D.new()
		holder.position = s + Vector3(-0.3, 0, 0)
		level.add_child(holder)
		_extra_model(holder, "planta", Vector3(0.6, 1.0, 0.6), 0.0, Vector3.ZERO)
