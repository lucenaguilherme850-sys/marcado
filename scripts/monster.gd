extends CharacterBody3D
## O monstro "Marcado".
## - Vaga pelo andar e às vezes gruda de lado numa parede, disfarçado de mancha.
## - Quem olhar para ele fica MARCADO: susto, grito e ele persegue só essa pessoa.
## - O marcado pode passar a marca fazendo um amigo olhar para o monstro de perto.
## - A luz especial (roxa) da lanterna, apontada para ele, o atordoa: dá tempo de fugir.
## - Ele só persegue enquanto vê o marcado: se perder de vista, vai até onde viu por último,
##   procura um pouco e desiste.
## - Quando pega alguém, segura a pessoa por uns 4 s (animação de morte) antes de soltar.
## - Com a energia do andar ligada (missão completa), ele some.
## Só o anfitrião roda a inteligência; os outros recebem posição e estado pela rede.

enum State { IDLE, WANDER, CLING, ATTACK, CHASE, STUNNED, RECOVER, KILL, INVESTIGATE }

const WANDER_SPEED := 1.8
# Andar = 3,0 e correr = 5,6. O monstro começa devagar e acelera aos poucos durante a perseguição.
const CHASE_SPEED_START := 3.4
const CHASE_SPEED_MAX := 4.6
const CHASE_SPEED_CAP := 5.1 # teto final (com andar e raiva): sempre abaixo do sprint do jogador (5,6)
const CHASE_ACCEL := 0.12 # m/s ganhos por segundo de perseguição
const CATCH_DIST := 0.95
const LOSE_AFTER := 2.5 # segundos sem ver o marcado (depois de chegar onde o viu por último)
const LOSE_AFTER_HIDDEN := 3.0 # se o marcado se escondeu num armário
const LOSE_DIST := 22.0
const ATTACK_PAUSE := 1.6 # grito e "descolar da parede" antes de correr: tempo para reagir
const STUN_TIME := 3.0
const UV_NEEDED := 0.6 # segundos de luz roxa em cima dele para atordoar
const STUN_COOLDOWN := 6.0 # depois de acordar, fica imune à luz roxa por um tempo
const KILL_TIME := 4.2 # duração da animação de morte
const RECOVER_TIME := 6.0
const PASS_COOLDOWN := 30.0 # quem passou a marca não pode recebê-la de volta por 30 s
const CLING_HEIGHT := 1.5

# Fase 2 (possuído, do 4º andar em diante, depois do pacto). Tudo abaixo do sprint do jogador (5,6).
const POSSESSED_FROM_FLOOR := 3 # índice do 4º andar
const POSSESSED_SPEED_CAP := 5.3 # um pouco acima do teto da fase 1 (5,1) e ainda abaixo do sprint (5,6)
const POSSESSED_START_BONUS := 0.4 # começa a perseguição já mais rápido
const POSSESSED_ACCEL := 0.16 # m/s ganhos por segundo (fase 1: 0,12)
const POSSESSED_ATTACK_PAUSE := 0.9 # espera depois do grito (fase 1: 1,6 s)
const POSSESSED_LOSE_BONUS := 1.0 # segundos a mais antes de desistir
const POSSESSED_LOSE_DIST := 32.0 # perde o rastro só bem mais longe (fase 1: 22 m)
const POSSESSED_HEAR_MULT := 1.5 # ouve de mais longe
const TAUNT_EVERY := Vector2(14.0, 24.0) # provocação a cada tanto de segundos (só possuído)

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
var _uv: Dictionary = {} # peer -> true enquanto a luz roxa dele está em cima do monstro
var _uv_meter := 0.0
var _stun_ready_at := 0.0
var _last_seen := Vector3.ZERO # onde ele viu o marcado pela última vez
var _kill_peer := 0
var vanished := false
var rage := 0.0 # 0 a 1: sobe a cada item achado no andar (como no Devour)
var _lost_for := 0.0 # quanto tempo faz que não vê o marcado
var _was_seeing := true
var _closet_hunt := false # viu o marcado entrar no armário: vai lá abrir
var _closet_target := Vector3.ZERO
var _noise_pos := Vector3.ZERO
var _taunt_timer := 12.0
var _was_possessed := false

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
	vanished = false
	rage = 0.0
	_kill_peer = 0
	_lookers.clear()
	_pass_block.clear()
	_uv.clear()
	_uv_meter = 0.0
	_enter_wander()


func reset_idle(start_pos: Vector3) -> void:
	position = start_pos
	marked_peer = 0
	_kill_peer = 0
	state = State.IDLE


## A energia do andar voltou: o monstro some até o próximo andar.
func vanish() -> void:
	_unmark("luz")
	_leave_wall()
	vanished = true
	_kill_peer = 0
	state = State.IDLE
	position = Vector3(-200.0, 0.0, -200.0)
	_vanish_fx.rpc()


@rpc("authority", "call_local", "reliable")
func _vanish_fx() -> void:
	scream_player.pitch_scale = 0.6
	scream_player.play()
	get_tree().create_timer(2.0).timeout.connect(func(): scream_player.pitch_scale = 1.0)


## Cada jogador avisa o anfitrião se a luz roxa dele está em cima do monstro.
func report_uv(peer: int, on: bool) -> void:
	if on:
		_uv[peer] = true
	else:
		_uv.erase(peer)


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
	var poss := is_possessed()
	if poss != _was_possessed:
		_was_possessed = poss
		rig.set_possessed(poss)
	_update_visual_pose()
	_update_sounds(delta)
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_now += delta
	_tick_taunt(delta)
	if _check_uv(delta):
		return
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
				var t: Node3D = world.get_player(marked_peer)
				_last_seen = t.global_position if t else position
				_was_seeing = true
				_closet_hunt = false
				_lost_for = 0.0
		State.CHASE:
			_tick_chase(delta)
		State.STUNNED:
			_timer -= delta
			if _timer <= 0.0:
				_stun_ready_at = _now + STUN_COOLDOWN
				if marked_peer != 0:
					state = State.CHASE
					_no_sight = 0.0
					_path.clear()
				else:
					_enter_wander()
		State.INVESTIGATE:
			_tick_investigate(delta)
		State.KILL:
			_tick_kill(delta)
		State.RECOVER:
			_follow_path(delta, WANDER_SPEED * _floor_factor(0.05) * (1.0 + 0.3 * rage))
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
	_follow_path(delta, WANDER_SPEED * _floor_factor(0.05) * (1.0 + 0.3 * rage))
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

	# Passar a marca: alguém olha para ele de perto.
	for peer in _lookers:
		if peer != marked_peer and _lookers[peer] == 1 and _pass_block.get(peer, 0.0) <= _now:
			_pass_block[marked_peer] = _now + PASS_COOLDOWN
			_set_mark(peer, false)
			state = State.ATTACK
			_timer = 0.35
			return

	_chase_time += delta
	var poss := is_possessed()
	var base := CHASE_SPEED_START + _chase_time * CHASE_ACCEL
	if poss:
		base = CHASE_SPEED_START + POSSESSED_START_BONUS + _chase_time * POSSESSED_ACCEL
	var speed := minf(minf(base, CHASE_SPEED_MAX) * _floor_factor(0.06) * (1.0 + 0.2 * rage), POSSESSED_SPEED_CAP if poss else CHASE_SPEED_CAP)
	var hidden: bool = target.get("is_hidden") == true
	# Distância no chão: se o jogador for empurrado para cima do monstro (corpos se sobrepondo), ainda é pego.
	var dist := Vector2(position.x - target.global_position.x, position.z - target.global_position.z).length()
	if dist <= CATCH_DIST and not hidden:
		_start_kill(marked_peer)
		return

	# Viu a pessoa entrar no armário: vai direto lá e puxa ela para fora (esconder na frente dele não adianta).
	if hidden and _was_seeing and not _closet_hunt and dist < 10.0:
		_closet_hunt = true
		_closet_target = target.global_position
		var best := INF
		for cl in world.closets:
			var dd: float = cl.pos.distance_to(target.global_position)
			if dd < best:
				best = dd
				_closet_target = cl.exit
		_path = world.path_between(position, _closet_target)
	if _closet_hunt:
		if not hidden:
			_closet_hunt = false
		else:
			if Vector2(position.x - _closet_target.x, position.z - _closet_target.z).length() < 1.1:
				_closet_hunt = false
				_start_kill(marked_peer)
				return
			if _path.is_empty():
				_path = world.path_between(position, _closet_target)
			_follow_path(delta, speed)
			return

	var sees := not hidden and _has_line_of_sight(target)
	if sees:
		_no_sight = 0.0
		_lost_for = 0.0
		_last_seen = target.global_position
		_was_seeing = true
		_path.clear()
		_move_towards(target.global_position, delta, speed)
	else:
		# Perdeu de vista: não sabe mais onde a pessoa está. Vai até onde a viu por último e procura ali.
		_lost_for += delta
		if _was_seeing:
			_was_seeing = false
			_path = world.path_between(position, _last_seen)
		if _path.is_empty():
			_no_sight += delta # chegou no último lugar e não vê ninguém: procurando
			velocity = Vector3.ZERO
			rotate_y(delta * 2.0) # olha em volta
		else:
			_follow_path(delta, speed * 0.9)
			if hidden:
				_no_sight += delta # sumiu dentro de um armário: desiste logo

	var give_up := LOSE_AFTER_HIDDEN if hidden else maxf(1.2, LOSE_AFTER - 0.3 * _floor())
	var lose_dist := LOSE_DIST
	var lost_max := 9.0
	if poss:
		give_up += POSSESSED_LOSE_BONUS
		lose_dist = POSSESSED_LOSE_DIST
		lost_max = 14.0
	if _no_sight >= give_up or _lost_for > lost_max or dist > lose_dist:
		_unmark("despistou")
		# Fica um tempo "procurando" sem marcar ninguém, para não pegar o mesmo jogador de novo na hora.
		state = State.RECOVER
		_timer = RECOVER_TIME
		_path = world.path_between(position, world.random_nav_point())


## Pegou alguém: segura a pessoa (animação de morte de uns 4 s) e só depois solta.
func _start_kill(peer: int) -> void:
	_closet_hunt = false
	var target: Node3D = world.get_player(peer)
	_unmark("pego")
	_kill_peer = peer
	state = State.KILL
	_timer = KILL_TIME
	_path.clear()
	velocity = Vector3.ZERO
	if target:
		look_at(Vector3(target.global_position.x, position.y, target.global_position.z), Vector3.UP)
	world.begin_kill(peer)


func _tick_kill(delta: float) -> void:
	_timer -= delta
	var target: Node3D = world.get_player(_kill_peer)
	if target and _timer > KILL_TIME - 0.6:
		# avança e agarra
		var to := Vector3(target.global_position.x, 0, target.global_position.z)
		var dir := to - Vector3(position.x, 0, position.z)
		if dir.length() > 0.7:
			position += dir.normalized() * minf(dir.length() - 0.7, 4.0 * delta)
	if _timer <= 0.0:
		var caught := _kill_peer
		_kill_peer = 0
		state = State.RECOVER
		_timer = RECOVER_TIME
		_path = world.path_between(position, world.random_nav_point())
		world.on_player_caught(caught)


## Luz roxa: se alguém mantiver a luz especial em cima dele por um instante, ele fica atordoado.
## Devolve true se acabou de atordoar (pula o resto do quadro).
func _check_uv(delta: float) -> bool:
	if not state in [State.WANDER, State.CLING, State.ATTACK, State.CHASE, State.RECOVER, State.INVESTIGATE] or _now < _stun_ready_at:
		_uv_meter = 0.0
		return false
	if _uv.is_empty():
		_uv_meter = maxf(0.0, _uv_meter - delta)
		return false
	_uv_meter += delta
	if _uv_meter < UV_NEEDED:
		return false
	_uv_meter = 0.0
	if state == State.CLING:
		_leave_wall()
	state = State.STUNNED
	_timer = STUN_TIME * _floor_factor(-0.08)
	velocity = Vector3.ZERO
	_path.clear()
	_stunned_fx.rpc()
	return true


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
		_timer = POSSESSED_ATTACK_PAUSE if is_possessed() else ATTACK_PAUSE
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
## Fase 2: depois do pacto (fim do 3º andar) ele está possuído. Deriva do andar, então vale em todos os computadores.
func is_possessed() -> bool:
	return world != null and world.floor_idx >= POSSESSED_FROM_FLOOR


func _floor() -> int:
	return mini(world.floor_idx, 2) if world else 0 # acima do 3º andar não acelera mais


func _floor_factor(per_floor: float) -> float:
	return 1.0 + per_floor * _floor()


func _enter_wander() -> void:
	state = State.WANDER
	_wander_left = randf_range(14.0, 26.0)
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
	_timer = randf_range(10.0, 20.0)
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
		rig.rotation.x = 0.0
		rig.rotation.z = 0.0
		rig.position = Vector3(0, 1.28, -0.2)
		cling_glow.light_energy = 1.2 + 0.3 * sin(Time.get_ticks_msec() * 0.004)
	elif state == State.KILL:
		# Debruçado sobre a vítima, sacudindo: os trancos ficam mais fortes no meio da animação.
		var s := 0.05 + 0.04 * sin(Time.get_ticks_msec() * 0.02)
		rig.rotation.z = randf_range(-0.08, 0.08)
		rig.rotation.x = -0.35
		rig.position = Vector3(randf_range(-s, s), 1.1 + randf_range(-s, s), 0.15)
		cling_glow.light_energy = 0.0
	else:
		rig.rotation.x = 0.0
		rig.rotation.z = 0.0
		rig.position = Vector3(0, 1.2, 0)
		cling_glow.light_energy = 0.0


# --- Ouvir e investigar (inspirado no The Outlast Trials) ---

## Barulho perto (alguém correndo, porta, garrafa quebrando): ele larga o que estava fazendo
## e vai ver. Grudado na parede ele só desce se o barulho for bem perto.
func hear(pos: Vector3, radius: float) -> void:
	if is_possessed():
		radius *= POSSESSED_HEAR_MULT
	var dist := Vector2(position.x - pos.x, position.z - pos.z).length()
	if dist > radius:
		return
	if state == State.CLING:
		if dist > radius * 0.6:
			return
		_leave_wall()
	elif not state in [State.WANDER, State.RECOVER, State.INVESTIGATE]:
		return
	state = State.INVESTIGATE
	_noise_pos = pos
	_path = world.path_between(position, pos)
	_timer = randf_range(3.0, 5.0) # tempo procurando quando chegar


func _tick_investigate(delta: float) -> void:
	_check_new_mark(true)
	if state != State.INVESTIGATE:
		return
	if not _path.is_empty():
		_follow_path(delta, 2.7 * _floor_factor(0.06))
		return
	# chegou: olha em volta devagar e depois volta a vagar
	velocity = Vector3.ZERO
	rotate_y(delta * 1.6 * (1.0 if int(_now) % 4 < 2 else -1.0))
	_timer -= delta
	if _timer <= 0.0:
		_enter_wander()


## Mais um item achado: ele fica mais rápido e mais atento (como o demônio do Devour).
func enrage(amount: float) -> void:
	rage = clampf(amount, 0.0, 1.0)


## Fase 2: provoca mais. De tempos em tempos (e mais ainda durante a caça) fala o nome de um jogador.
## Picos, não o tempo todo. Só o anfitrião sorteia; todos ouvem pela rede.
func _tick_taunt(delta: float) -> void:
	if not is_possessed() or vanished or state == State.IDLE or state == State.KILL:
		return
	_taunt_timer -= delta * (2.0 if state == State.CHASE else 1.0)
	if _taunt_timer > 0.0:
		return
	_taunt_timer = randf_range(TAUNT_EVERY.x, TAUNT_EVERY.y)
	var peer := marked_peer
	if peer == 0:
		var peers: Array = Net.players.keys()
		if peers.is_empty():
			return
		peer = peers[randi() % peers.size()]
	world.monster_taunt.rpc(peer, randi())
