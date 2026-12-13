extends SceneTree
## Tira fotos do prédio de verdade (com o renderizador do jogo), para conferir paredes, portas e móveis.
## Uso: Godot --path . -s tools/screenshot.gd -- <pasta_saida> [andar]
## Cada foto: câmera na altura dos olhos, com a lanterna igual à do jogador.

## Por andar: [x, y, graus, inclinação]  (célula do mapa; 0 = norte, 90 = leste, 180 = sul)
const SHOTS := {
	0: [[41, 13, 90], [44, 13, 90], [47, 13, 270], [47, 14, 315, -10], [8, 3, 90], [3, 3, 0], [12, 7, 90]],
	1: [[6, 12, 90], [16, 4, 0], [5, 24, 270], [10, 7, 90]],
	2: [[17, 5, 270], [5, 6, 0], [28, 13, 90], [32, 3, 90]],
}

var _out := "user://fotos"
var _floor := -1
var _world: Node3D
var _cam: Camera3D
var _shots: Array = []
var _i := 0
var _wait := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_floor = int(args[1])
	DirAccess.make_dir_recursive_absolute(_out)
	_world = load("res://scripts/world.gd").new()
	root.add_child(_world)
	_cam = Camera3D.new()
	_cam.fov = 75.0
	_cam.near = 0.05
	root.add_child(_cam)
	_cam.current = true
	var fl := SpotLight3D.new()
	fl.spot_range = 18.0
	fl.spot_angle = 24.0
	fl.spot_attenuation = 0.8
	fl.light_energy = 4.0
	fl.light_color = Color(1.0, 0.93, 0.78)
	fl.shadow_enabled = true
	fl.shadow_bias = 0.15
	fl.shadow_normal_bias = 3.0
	fl.light_volumetric_fog_energy = 2.0
	fl.light_projector = load("res://scripts/player.gd")._flashlight_cookie()
	fl.position = Vector3(0.15, -0.15, 0.0)
	_cam.add_child(fl)
	if OS.get_environment("FOTO_GIRO") != "":
		# Gira devagar no mesmo lugar (para ver listras que aparecem ao mexer a câmera).
		var g := OS.get_environment("FOTO_GIRO").split(",")
		for k in 12:
			_shots.append([0, [int(g[0]), int(g[1]), k * 30]])
		_wait = 10
		return
	var floors := range(_world.FLOORS_DATA.FLOORS.size()) if _floor < 0 else [_floor]
	for f in floors:
		for s in SHOTS.get(f, []):
			_shots.append([f, s])
	_wait = 10
	_world.fuses_taken = []
	for k in _world.fuse_count: _world.fuses_taken.append(true)
	_world._update_elevator(true) # portas do elevador abertas nas fotos

func _process(_d: float) -> bool:
	if _wait > 0:
		_wait -= 1
		return false
	if _i > 0:
		var prev: Array = _shots[_i - 1]
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/andar%d_%02d.png" % [_out, prev[0] + 1, _i])
	if _i >= _shots.size():
		quit(0)
		return true
	var s: Array = _shots[_i]
	if _world.floor_idx != s[0]:
		_world._load_floor(s[0])
		_world.open_gate()
	var shot: Array = s[1] # [x, y, graus]  (célula do mapa e para onde olha: 0 = norte, 90 = leste)
	var p: Vector3 = _world.cell_to_world(Vector2i(shot[0], shot[1]))
	_cam.global_position = p + Vector3(0, 1.6, 0)
	_cam.rotation = Vector3(deg_to_rad(shot[3] if shot.size() > 3 else -5.0), -deg_to_rad(shot[2]), 0)
	_i += 1
	_wait = 2 if _i > 1 and _shots[_i - 2][1].slice(0, 2) == shot.slice(0, 2) else 12
	return false
