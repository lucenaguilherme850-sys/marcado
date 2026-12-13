extends CharacterBody3D
## O monstro "Marcado".
## - Vaga pelo andar e às vezes gruda de lado numa parede, disfarçado de mancha.
## - Quem olhar para ele fica MARCADO: susto, grito e ele persegue só essa pessoa.
## - O marcado pode passar a marca fazendo um amigo olhar para o monstro de perto.
## - Dois jogadores (não marcados) com lanterna apontada para ele o atordoam por 3 s.
## - Se o marcado sumir da vista dele por alguns segundos, ele perde o rastro.
## Só o anfitrião roda a inteligência; os outros recebem posição e estado pela rede.

enum State { IDLE, WANDER, CLING, ATTACK, CHASE, STUNNED, RECOVER }

const WANDER_SPEED := 1.4
# Andar = 3,0 e correr = 5,6. O monstro começa devagar e acelera aos poucos durante a perseguição.
const CHASE_SPEED_START := 3.4
const CHASE_SPEED_MAX := 4.6
const CHASE_ACCEL := 0.12 # m/s ganhos por segundo de perseguição
const CATCH_DIST := 0.95
const LOSE_AFTER := 3.5 # segundos sem ver o marcado
const LOSE_AFTER_HIDDEN := 2.0 # se o marcado se escondeu num armário
const LOSE_DIST := 22.0
const ATTACK_PAUSE := 1.6 # grito e "descolar da parede" antes de correr: tempo para reagir
const STUN_TIME := 3.0
const RECOVER_TIME := 6.0
const PASS_COOLDOWN := 30.0 # quem passou a marca não pode recebê-la de volta por 30 s
const CLING_HEIGHT := 1.5

@export var state: int = State.IDLE
@export var marked_peer := 0

var world: Node # world.gd
var _timer := 0.0
var _wander_left := 0.0
var _path: Array[Vector3] = []
var _repath := 0.0
var _no_sight := 0.0
var _cling_spot: Dictionary = {}
var _lookers: Dictionary = {} # peer -> tipo (1 = perto, 2 = longe com lanterna)
var _pass_block: Dictionary = {} # peer -> tempo até poder receber de novo
var _now := 0.0
var _chase_time := 0.0

var visual: Node3D
var rig: Node3D
var _speed := 0.0
var shape: CollisionShape3D
var look_area: Area3D
var cling_glow: OmniLight3D
var scream_player: AudioStreamPlayer3D
var breath_player: AudioStreamPlayer3D
var skitter_player: AudioStreamPlayer3D
var _skitter_timer := 0.0
var _last_pos := Vector3.ZERO


func _init() -> void:
	name = "Monster"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 2.0
	shape = CollisionShape3D.new()
	shape.shape = cap
	shape.position.y = 1.0
	add_child(shape)

	# Corpo 3D (monster_rig.gd), dentro de um nó "Visual" que fica nos pés do monstro.
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	rig = preload("res://scripts/monster_rig.gd").new()
	visual.add_child(rig)
	# Brilho pálido quando grudado na parede: o corpo inteiro aparece, não só a parte da lanterna.
	cling_glow = OmniLight3D.new()
	cling_glow.light_color = Color(0.75, 0.85, 1.0)
	cling_glow.light_energy = 0.0
	cling_glow.omni_range = 5.0
	cling_glow.shadow_enabled = false
	cling_glow.position = Vector3(0, 1.4, -1.5)
	visual.add_child(cling_glow)

	# Área usada para saber se alguém está olhando para ele (funciona até grudado na parede).
	look_area = Area3D.new()
	look_area.name = "LookArea"
	look_area.collision_layer = 2
	look_area.collision_mask = 0
	var ls := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(0.8, 2.3, 0.5)
	ls.shape = lb
	look_area.add_child(ls)
	rig.add_child(look_area)

	scream_player = AudioStreamPlayer3D.new()
	var sfx = preload("res://scripts/sfx.gd")
	scream_player.stream = sfx.get_sound("scream")
	scream_player.bus = "Mundo"
	scream_player.max_distance = 40.0
	scream_player.unit_size = 6.0
	scream_player.position.y = 1.5
	add_child(scream_player)

	# Respiração: só dá para ouvir de perto (avisa que ele está do outro lado da parede).
	breath_player = AudioStreamPlayer3D.new()
	breath_player.stream = sfx.get_sound("breath")
	breath_player.bus = "Mundo"
	breath_player.unit_size = 1.6
	breath_player.max_distance = 11.0
	breath_player.volume_db = 2.0
	breath_player.position.y = 1.6
	breath_player.autoplay = true
	add_child(breath_player)

	skitter_player = AudioStreamPlayer3D.new()
	skitter_player.stream = sfx.get_sound("skitter")
	skitter_player.bus = "Mundo"
	skitter_player.unit_size = 3.0
	skitter_player.max_distance = 22.0
	add_child(skitter_player)

	var cfg := SceneReplicationConfig.new()
	for prop in [".:position", ".:rotation", ".:state", ".:marked_peer"]:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.root_path = NodePath("..")
	sync.replication_config = cfg
	add_child(sync)


# --- Controle da rodada (só anfitrião) ---

func start_round(start_pos: Vector3) -> void:
	position = start_pos
	marked_peer = 0
	_lookers.clear()
	_pass_block.clear()
	_enter_wander()


func reset_idle(start_pos: Vector3) -> void:
	position = start_pos
	marked_peer = 0
	state = State.IDLE


## Cada jogador avisa o anfitrião se está olhando para o monstro.
func report_look(peer: int, kind: int) -> void:
	if kind == 0:
		_lookers.erase(peer)
	else:
		_lookers[peer] = kind


func forget_peer(peer: int) -> void:
	_lookers.erase(peer)
	if marked_peer == peer:
		_unmark("saiu")
		_enter_wander()


# --- Ciclo ---

func _physics_process(delta: float) -> void:
	_update_visual_pose()
	_update_sounds(delta)
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_now += delta
	match state:
		State.IDLE:
			pass
		State.WANDER:
			_tick_wander(delta)
		State.CLING:
			_tick_cling(delta)
		State.ATTACK:
			_timer -= delta
			if _timer <= 0.0:
				state = State.CHASE
				_no_sight = 0.0
				_chase_time = 0.0
		State.CHASE:
			_tick_chase(delta)
		State.STUNNED:
			_timer -= delta
			if _timer <= 0.0:
				state = State.CHASE if marked_peer != 0 else State.WANDER
		State.RECOVER:
			_follow_path(delta, WANDER_SPEED * _floor_factor(0.05))
			_timer -= delta
			if _timer <= 0.0:
				_enter_wander()


func _tick_wander(delta: float) -> void:
	_wander_left -= delta
	if _path.is_empty():
		if _wander_left <= 0.0:
			_go_cling()
		else:
			_path = world.path_between(position, world.random_nav_point())
	_follow_path(delta, WANDER_SPEED * _floor_factor(0.05))
	if _cling_spot and _path.is_empty():
		_start_cling()
	_check_new_mark(true)


func _tick_cling(delta: float) -> void:
	_timer -= delta
	_check_new_mark(false)
	if state == State.CLING and _timer <= 0.0:
		_leave_wall()
		_enter_wander()


func _tick_chase(delta: float) -> void:
	var target: Node3D = world.get_player(marked_peer)
	if target == null:
		_unmark("saiu")
		_enter_wander()
		return

	# Atordoar: dois ou mais não marcados apontando a lanterna.
	var helpers := 0
	for peer in _lookers:
		if peer != marked_peer:
			helpers += 1
	if helpers >= 2:
		state = State.STUNNED
		_timer = STUN_TIME
		_stunned_fx.rpc()
		return

	# Passar a marca: alguém olha para ele de perto.
	for peer in _lookers:
		if peer != marked_peer and _lookers[peer] == 1 and _pass_block.get(peer, 0.0) <= _now:
			_pass_block[marked_peer] = _now + PASS_COOLDOWN
			_set_mark(peer, false)
			state = State.ATTACK
			_timer = 0.35
			return

	_chase_time += delta
	var speed := minf(CHASE_SPEED_START + _chase_time * CHASE_ACCEL, CHASE_SPEED_MAX) * _floor_factor(0.06)
	var hidden: bool = target.get("is_hidden") == true
	# Distância no chão: se o jogador for empurrado para cima do monstro (corpos se sobrepondo), ainda é pego.
	var dist := Vector2(position.x - target.global_position.x, position.z - target.global_position.z).length()
	if dist <= CATCH_DIST and not hidden:
		var caught := marked_peer
		_unmark("pego")
		state = State.RECOVER
		_timer = RECOVER_TIME
		_path = world.path_between(position, world.random_nav_point())
		world.on_player_caught(caught)
		return

	var sees := not hidden and _has_line_of_sight(target)
	if sees:
		_no_sight = 0.0
		_path.clear()
		_move_towards(target.global_position, delta, speed)
	else:
		_no_sight += delta
		_repath -= delta
		if _repath <= 0.0 or _path.is_empty():
			_repath = 0.5
			_path = world.path_between(position, target.global_position)
		_follow_path(delta, speed)

	if _no_sight >= (LOSE_AFTER_HIDDEN if hidden else LOSE_AFTER - 0.4 * _floor()) or dist > LOSE_DIST:
		_unmark("despistou")
		# Fica um tempo "procurando" sem marcar ninguém, para não pegar o mesmo jogador de novo na hora.
		state = State.RECOVER
		_timer = RECOVER_TIME
		_path = world.path_between(position, world.random_nav_point())


func _check_new_mark(only_near: bool) -> void:
	if marked_peer != 0:
		return
	for peer in _lookers:
		if only_near and _lookers[peer] != 1:
			continue
		var big := state == State.CLING
		if big:
			_leave_wall()
		_set_mark(peer, big)
		state = State.ATTACK
		_timer = ATTACK_PAUSE
		var p: Node3D = world.get_player(peer)
		if p:
			look_at(Vector3(p.global_position.x, position.y, p.global_position.z), Vector3.UP)
		return


# --- Marca ---

func _set_mark(peer: int, big: bool) -> void:
	marked_peer = peer
	_lookers.clear()
	_mark_fx.rpc(peer, big)


func _unmark(reason: String) -> void:
	var old := marked_peer
	marked_peer = 0
	if old != 0:
		_unmark_fx.rpc(old, reason)


@rpc("authority", "call_local", "reliable")
func _mark_fx(peer: int, big: bool) -> void:
	scream_player.play()
	var me := multiplayer.get_unique_id()
	var p: Node = world.get_player(me)
	if p and p.has_method("on_mark_changed"):
		p.on_mark_changed(peer == me, big, str(Net.players.get(peer, "alguém")))


@rpc("authority", "call_local", "reliable")
func _unmark_fx(peer: int, reason: String) -> void:
	var me := multiplayer.get_unique_id()
	var p: Node = world.get_player(me)
	if p and p.has_method("on_unmarked") and peer == me:
		p.on_unmarked(reason)


@rpc("authority", "call_local", "reliable")
func _stunned_fx() -> void:
	var me := multiplayer.get_unique_id()
	var p: Node = world.get_player(me)
	if p and p.has_method("show_message"):
		p.show_message("O monstro está atordoado!", 2.0)


# --- Movimento ---

## Andar atual (0, 1, 2): quanto mais alto, mais rápido e mais atento o monstro fica.
func _floor() -> int:
	return world.floor_idx if world else 0


func _floor_factor(per_floor: float) -> float:
	return 1.0 + per_floor * _floor()


func _enter_wander() -> void:
	state = State.WANDER
	_wander_left = randf_range(8.0, 18.0)
	_cling_spot = {}
	_path.clear()
	shape.disabled = false


func _go_cling() -> void:
	var spots: Array = world.cling_spots.duplicate()
	spots.sort_custom(func(a, b): return position.distance_to(a.pos) < position.distance_to(b.pos))
	_cling_spot = spots[randi() % mini(4, spots.size())]
	_path = world.path_between(position, _cling_spot.stand)
	_path.append(_cling_spot.stand)


func _start_cling() -> void:
	state = State.CLING
	_timer = randf_range(20.0, 40.0)
	shape.disabled = true
	position = _cling_spot.pos
	look_at(position + _cling_spot.normal, Vector3.UP)


func _leave_wall() -> void:
	if _cling_spot:
		position = _cling_spot.stand
	shape.disabled = false
	_cling_spot = {}


func _follow_path(delta: float, speed: float) -> void:
	while not _path.is_empty() and Vector2(position.x - _path[0].x, position.z - _path[0].z).length() < 0.4:
		_path.pop_front()
	if _path.is_empty():
		velocity = Vector3.ZERO
		return
	_move_towards(_path[0], delta, speed)


func _move_towards(target: Vector3, _delta: float, speed: float) -> void:
	var dir := Vector3(target.x - position.x, 0.0, target.z - position.z)
	if dir.length() < 0.05:
		return
	dir = dir.normalized()
	velocity = dir * speed
	move_and_slide()
	position.y = 0.0
	var face := position + dir
	if not face.is_equal_approx(position):
		look_at(face, Vector3.UP)


func _has_line_of_sight(target: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 1.5, target.global_position + Vector3.UP * 1.4)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	return not hit.is_empty() and hit.collider == target


func _update_sounds(delta: float) -> void:
	# Roda em todos os computadores: estalos quando ele corre, silêncio quando está grudado.
	var speed := Vector2(position.x - _last_pos.x, position.z - _last_pos.z).length() / maxf(delta, 0.0001)
	_last_pos = position
	if speed < 20.0:
		_speed = lerpf(_speed, speed, clampf(delta * 8.0, 0.0, 1.0))
	rig.animate(state, _speed, delta)
	breath_player.volume_db = -6.0 if state == State.CLING else 2.0
	if state == State.IDLE and breath_player.playing:
		breath_player.stop()
	elif state != State.IDLE and not breath_player.playing:
		breath_player.play()
	_skitter_timer -= delta
	if speed > 2.5 and speed < 20.0 and _skitter_timer <= 0.0:
		_skitter_timer = 0.35
		skitter_player.pitch_scale = randf_range(0.8, 1.2)
		skitter_player.play()


## Ponto que os jogadores precisam olhar (centro do corpo).
func look_point() -> Vector3:
	return rig.global_position


func _update_visual_pose() -> void:
	# Grudado: deitado de lado na parede, de braços abertos, mais alto. Andando: em pé.
	if state == State.CLING:
		# Em pé, de frente para o corredor, braços e pernas abertos contra a parede: aparece inteiro.
		rig.rotation.z = 0.0
		rig.position = Vector3(0, 1.28, -0.2)
		cling_glow.light_energy = 1.2 + 0.3 * sin(Time.get_ticks_msec() * 0.004)
	else:
		rig.rotation.z = 0.0
		rig.position = Vector3(0, 1.2, 0)
		cling_glow.light_energy = 0.0
