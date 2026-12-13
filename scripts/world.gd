extends Node3D
## Térreo do prédio em blocos cinza (fase 1).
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
				var px := i * APT_W + _rng.randf_range(0.8, APT_W - 0.8)
				var pz: float = side * _rng.randf_range(CORRIDOR_HALF + 1.5, zmax - 0.8)
				var s := Vector3(_rng.randf_range(0.6, 1.6), _rng.randf_range(0.5, 1.4), _rng.randf_range(0.6, 1.2))
				_box(Vector3(px, s.y / 2.0, pz), s, _mat_prop)

	# Elevador de carga no fim do corredor (a saída)
	var elev := _box(Vector3(CORRIDOR_LEN + 0.2, WALL_H / 2.0, 0.0), Vector3(WALL_T * 2.0, WALL_H, CORRIDOR_HALF * 2.0), _mat_elevator)
	elev.name = "Elevator"
	var sign_label := Label3D.new()
	sign_label.text = "ELEVADOR DE CARGA\nsem energia"
	sign_label.font_size = 48
	sign_label.pixel_size = 0.004
	sign_label.position = Vector3(CORRIDOR_LEN - 0.05, 2.1, 0.0)
	sign_label.rotation.y = -PI / 2.0
	sign_label.modulate = Color(1, 0.85, 0.4, 0.8)
	add_child(sign_label)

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


func _process(_delta: float) -> void:
	for l in _flicker_lights:
		if randf() < 0.04:
			l.light_energy = 0.0 if l.light_energy > 0.1 else 0.35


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
