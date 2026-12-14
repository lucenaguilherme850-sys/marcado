extends CharacterBody3D
## Jogador em primeira pessoa.
## Lanterna (F), agachar (Ctrl ou C), correr com estamina (Shift) e balanço de câmera.
## Cada jogador controla o próprio boneco; os outros recebem a posição pela rede.

const WALK_SPEED := 3.0
const SPRINT_SPEED := 5.6
const CROUCH_SPEED := 1.6
const ACCEL := 10.0
const MOUSE_SENS := 0.0022
const GRAVITY := 9.8

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.0
const STAND_EYES := 1.6
const CROUCH_EYES := 0.85

const SFX := preload("res://scripts/sfx.gd")
const INTERACT_DIST := 2.5
const LOOK_NEAR := 6.0 # olhar de até 6 m passa a marca
const LOOK_FAR := 12.0 # com lanterna dá para ver o monstro até 12 m
const LOOK_DARK := 4.0 # sem lanterna, só de muito perto
const UV_COLOR := Color(0.55, 0.22, 1.0)
const UV_DRAIN := 0.3 # a carga da luz roxa dura ~3 s ligada
const UV_RECHARGE := 0.04 # e volta em uns 25 s desligada
const UV_MIN := 0.25 # carga mínima para ligar
const LOOK_ANGLE := 0.975 # cerca de 13 graus do centro da tela

const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 16.0 # por segundo correndo
const STAMINA_REGEN := 14.0 # por segundo descansando
const STAMINA_REGEN_DELAY := 1.0 # segundos parado antes de recuperar
const STAMINA_RECOVER_AT := 35.0 # depois de esgotar, só volta a correr com isto

# Balanço de câmera (head bob)
const BOB_FREQ_WALK := 1.9
const BOB_FREQ_SPRINT := 2.8
const BOB_AMP_WALK := 0.035
const BOB_AMP_SPRINT := 0.07
const BOB_ROLL := 0.012 # inclinação lateral em radianos

# Estado sincronizado pela rede
@export var head_pitch := 0.0
@export var flashlight_on := true
@export var crouch_amount := 0.0 # 0 em pé, 1 agachado
@export var is_sprinting := false
@export var is_hidden := false # dentro de um armário
@export var uv_on := false # luz especial (roxa) ligada: atordoa o monstro
@export var is_rat := false # o monstro pegou: virou um rato até alguém levar à cama elétrica
var carried_by := 0 # rato no colo de quem (id), 0 = solto
var on_bed := false # rato deitado na cama elétrica
var rat_node: Node3D
var _rat_light: OmniLight3D
var _aim_rat := 0
var _aim_bed := false
const RAT_SPEED := 4.2
var uv_charge := 1.0 # carga da luz roxa (0 a 1)
var dying := false # sendo pego pelo monstro (animação de morte)
var _uv_reported := false
var _death_cam: Camera3D

var stamina := STAMINA_MAX
var exhausted := false
var _regen_timer := 0.0
var _bob_time := 0.0

var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D
var body_shape: CollisionShape3D
var capsule: CapsuleShape3D
var body_mesh: MeshInstance3D
var person: Node3D # corpo animado que os outros jogadores veem
const PERSON_COLORS := [Color(0.2, 0.45, 0.7), Color(0.7, 0.3, 0.25), Color(0.3, 0.55, 0.35), Color(0.55, 0.4, 0.65), Color(0.75, 0.55, 0.2), Color(0.35, 0.6, 0.62)]
var name_tag: Label3D
var hud: Node
var step_audio: AudioStreamPlayer3D
var heart_audio: AudioStreamPlayer
var chase_audio: AudioStreamPlayer
var _flash_rot := Vector3.ZERO
var _step_dist := 0.0
var _last_pos := Vector3.ZERO
var _look_timer := 0.0
var _last_look_kind := -1
var _shake := 0.0
var _aim_fuse := -1
var _aim_station := 0
var _held_station := 0
var _aim_closet := -1
var _aim_note := -1
var _aim_inspect := ""
var _aim_button := false
var _aim_door := -1
var _aim_gap := -1
var _traversing := false # passando por uma fresta ou buraco
var _bottle_cd := 0.0
var _noise_cd := 0.0
var _last_end := ""
var notes_seen: Dictionary = {} # bilhete -> capítulo da história (ordem em que EU li)
var _scratch_told := false
var _closet := -1
var _crouch_toggled := false
var _sprint_toggled := false


func _init() -> void:
	# Tudo criado por código, para o protótipo não depender de cenas montadas no editor.
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = STAND_HEIGHT
	body_shape = CollisionShape3D.new()
	body_shape.name = "Shape"
	body_shape.shape = capsule
	body_shape.position.y = STAND_HEIGHT / 2.0
	add_child(body_shape)

	body_mesh = MeshInstance3D.new()
	body_mesh.name = "Body"
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = STAND_HEIGHT
	body_mesh.mesh = cm
	body_mesh.position.y = STAND_HEIGHT / 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.55, 0.6)
	body_mesh.material_override = mat
	add_child(body_mesh)
	body_mesh.visible = false
	person = preload("res://scripts/person_rig.gd").new()
	add_child(person)
	person.setup(PERSON_COLORS[absi(name.to_int()) % PERSON_COLORS.size()])
	_build_rat()

	head = Node3D.new()
	head.name = "Head"
	head.position.y = STAND_EYES
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 75.0
	camera.near = 0.05
	head.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.spot_range = 18.0
	flashlight.spot_angle = 24.0
	flashlight.spot_attenuation = 0.8
	flashlight.light_energy = 4.0
	flashlight.light_color = Color(1.0, 0.93, 0.78)
	flashlight.shadow_enabled = true
	# Folga maior na sombra: no modo gráfico de PCs mais simples (OpenGL) a sombra "serrilhava" e fazia listras nas paredes.
	flashlight.shadow_bias = 0.15
	flashlight.shadow_normal_bias = 3.0
	flashlight.light_volumetric_fog_energy = 2.0
	flashlight.light_projector = _flashlight_cookie()
	flashlight.position = Vector3(0.15, -0.15, 0.0)
	head.add_child(flashlight)

	name_tag = Label3D.new()
	name_tag.name = "NameTag"
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.position.y = STAND_HEIGHT + 0.3
	name_tag.font_size = 32
	name_tag.modulate = Color(1, 1, 1, 0.7)
	add_child(name_tag)

	step_audio = AudioStreamPlayer3D.new()
	step_audio.bus = "Mundo"
	step_audio.stream = SFX.get_sound("step")
	step_audio.unit_size = 3.0
	step_audio.max_distance = 20.0
	add_child(step_audio)

	# Sincronização: o dono do boneco envia, os outros recebem.
	var cfg := SceneReplicationConfig.new()
	for prop in [".:position", ".:rotation", ".:head_pitch", ".:flashlight_on", ".:crouch_amount", ".:is_sprinting", ".:is_hidden", ".:uv_on", ".:is_rat"]:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.root_path = NodePath("..")
	sync.replication_config = cfg
	add_child(sync)


func _enter_tree() -> void:
	# O nome do nó é o id de rede do dono.
	set_multiplayer_authority(name.to_int(), true)


func _ready() -> void:
	var mine := is_multiplayer_authority()
	camera.current = mine
	person.visible = not mine
	name_tag.visible = not mine
	name_tag.text = str(Net.players.get(name.to_int(), "Jogador"))
	Net.players_changed.connect(func(): name_tag.text = str(Net.players.get(name.to_int(), "Jogador")))
	print("[Marcado] boneco ", name, " criado. Eu controlo este? ", mine)
	_last_pos = global_position
	camera.fov = Settings.get_value("fov")
	Settings.changed.connect(func(): camera.fov = Settings.get_value("fov"))
	if mine:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hud = preload("res://scripts/hud.gd").new()
		add_child(hud)
		heart_audio = AudioStreamPlayer.new()
		heart_audio.stream = SFX.get_sound("heartbeat")
		heart_audio.volume_db = -4.0
		add_child(heart_audio)
		chase_audio = AudioStreamPlayer.new()
		chase_audio.stream = SFX.get_sound("chase_loop")
		chase_audio.volume_db = -80.0
		add_child(chase_audio)
		_add_dust()
		var w := _world()
		if w:
			on_round_state(w.fuses_taken.count(true), w.captures, w.MAX_CAPTURES, w.ended, w.fuse_count, w.FLOORS_DATA.FLOORS[w.floor_idx].label, w.FLOORS_DATA.FLOORS[w.floor_idx].name)


func _input(event: InputEvent) -> void:
	# _input (e não _unhandled_input) para que nenhum elemento da tela "engula" o movimento do mouse.
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not preload("res://scripts/cutscene.gd").active:
		var sens: float = MOUSE_SENS * float(Settings.get_value("sensitivity"))
		var inv := -1.0 if Settings.get_value("invert_y") else 1.0
		rotate_y(-event.relative.x * sens)
		head_pitch = clamp(head_pitch - event.relative.y * sens * inv, deg_to_rad(-85), deg_to_rad(85))
		return
	if _settings_open():
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("release_mouse"):
		_open_settings()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9 and OS.is_debug_build():
		var wf := _world()
		if wf:
			wf.debug_skip_floor.rpc_id(1) # atalho de teste: pula para o próximo andar
	elif event.is_action_pressed("uv_light") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		_toggle_uv()
	elif event.is_action_pressed("throw"):
		_throw_bottle()
	elif event.is_action_pressed("flashlight"):
		flashlight_on = not flashlight_on
	elif event.is_action_pressed("crouch") and Settings.get_value("crouch_toggle"):
		_crouch_toggled = not _crouch_toggled
	elif event.is_action_pressed("sprint") and Settings.get_value("sprint_toggle"):
		_sprint_toggled = not _sprint_toggled
	elif event.is_action_pressed("interact"):
		_interact()


func _settings_open() -> bool:
	return hud != null and hud.has_node("SettingsMenu")


func _open_settings() -> void:
	if _settings_open():
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var menu: CanvasLayer = preload("res://scripts/settings_menu.gd").new()
	menu.name = "SettingsMenu"
	menu.closed.connect(func(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	hud.add_child(menu)


func _interact() -> void:
	var w := _world()
	if w == null:
		return
	if is_hidden:
		# Sair do armário
		is_hidden = false
		global_position = w.closets[_closet].exit
		velocity = Vector3.ZERO
		_closet = -1
		return
	if is_rat:
		if _aim_gap >= 0:
			_traverse_gap(w, _aim_gap)
		elif _aim_bed:
			w.request_bed.rpc_id(1)
		return
	if _aim_bed:
		w.request_bed.rpc_id(1)
	elif _aim_rat != 0:
		w.request_carry.rpc_id(1, _aim_rat)
	elif _aim_gap >= 0:
		_traverse_gap(w, _aim_gap)
	elif _aim_door >= 0:
		w.request_door.rpc_id(1, _aim_door)
	elif _aim_button:
		w.request_ride.rpc_id(1)
	elif _aim_inspect != "":
		show_message(_aim_inspect, 5.0)
	elif _aim_note >= 0:
		_read_note(w, _aim_note)
	elif hud and hud.note_open():
		hud.hide_note()
	elif _aim_station > 0:
		_held_station = _aim_station
		w.tasks.press.rpc_id(1, _aim_station)
	elif _aim_fuse >= 0:
		w.request_fuse.rpc_id(1, _aim_fuse)
	elif _aim_closet >= 0:
		_closet = _aim_closet
		if _closet in w.scratch_closets and not _scratch_told:
			_scratch_told = true
			show_message(w.LORE.SCRATCH_TEXT, 6.0)
		is_hidden = true
		w.report_noise.rpc_id(1, w.closets[_closet].pos, 8.0) # a porta do armário range
		global_position = w.closets[_closet].pos
		velocity = Vector3.ZERO


## Lê um bilhete: o capítulo depende de quantos eu já li, então a história aparece em ordem.
func _read_note(w: Node, index: int) -> void:
	var key: int = w.floor_idx * 100 + index
	if not notes_seen.has(key):
		notes_seen[key] = notes_seen.size()
	var names: Array = Net.players.values()
	var who := "alguém"
	if names.size() > 0:
		who = str(names[randi() % names.size()])
	hud.show_note(w.LORE.note_text(int(notes_seen[key]), who))
	w.on_note_read(notes_seen.size())
	if notes_seen.size() == w.total_notes():
		show_message(w.LORE.ALL_READ, 5.0)


func _physics_process(delta: float) -> void:
	if is_multiplayer_authority():
		_local_movement(delta)
	_apply_visual_state(delta)


func _local_movement(delta: float) -> void:
	_update_uv(delta)
	_bottle_cd -= delta
	_noise_cd -= delta
	if dying or _traversing:
		velocity = Vector3.ZERO
		return
	if is_rat:
		_rat_movement(delta)
		return
	if preload("res://scripts/cutscene.gd").active:
		velocity = Vector3.ZERO # durante uma cena o jogador fica parado
		return
	if is_hidden:
		# Dentro do armário: não anda, só olha pela fresta.
		camera.position = camera.position.lerp(Vector3.ZERO, delta * 8.0)
		_update_look(delta)
		_update_aim()
		if hud:
			hud.set_stamina(stamina / STAMINA_MAX, exhausted)
			hud.set_hidden(true)
		stamina = min(stamina + STAMINA_REGEN * delta, STAMINA_MAX)
		return
	if hud:
		hud.set_hidden(false)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var moving := input.length() > 0.1

	# Agachar: continua agachado se tiver teto em cima.
	var crouch_input := _crouch_toggled if Settings.get_value("crouch_toggle") else Input.is_action_pressed("crouch")
	var want_crouch := crouch_input or (crouch_amount > 0.5 and _ceiling_above())
	crouch_amount = move_toward(crouch_amount, 1.0 if want_crouch else 0.0, delta * 6.0)

	# Correr com estamina. Não corre agachado nem para trás.
	var sprint_input := _sprint_toggled if Settings.get_value("sprint_toggle") else Input.is_action_pressed("sprint")
	if Settings.get_value("sprint_toggle") and (not moving or exhausted):
		_sprint_toggled = false # para de correr sozinho ao parar ou cansar
	if crouch_input and Settings.get_value("crouch_toggle") and sprint_input:
		_crouch_toggled = false # correr levanta
		crouch_input = false
	var wants_sprint := sprint_input and moving and input.y < 0.1 and crouch_amount < 0.3
	is_sprinting = wants_sprint and not exhausted and stamina > 0.0
	if is_sprinting:
		stamina = max(stamina - STAMINA_DRAIN * delta, 0.0)
		_regen_timer = 0.0
		if stamina <= 0.0:
			exhausted = true
	else:
		_regen_timer += delta
		if _regen_timer >= STAMINA_REGEN_DELAY:
			stamina = min(stamina + STAMINA_REGEN * delta, STAMINA_MAX)
		if exhausted and stamina >= STAMINA_RECOVER_AT:
			exhausted = false

	var speed := WALK_SPEED
	if crouch_amount > 0.5:
		speed = CROUCH_SPEED
	elif is_sprinting:
		speed = SPRINT_SPEED
	if exhausted:
		speed *= 0.8 # cansado anda mais devagar

	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, ACCEL * delta * speed)
	velocity.z = move_toward(velocity.z, target.z, ACCEL * delta * speed)
	move_and_slide()

	_head_bob(delta, moving and is_on_floor())
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 1.5, 0.0)
		camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.08
	_update_look(delta)
	_update_aim()

	if hud:
		hud.set_stamina(stamina / STAMINA_MAX, exhausted)
		var mouse_ok := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		hud.set_debug("v%s | jogador %s | controla: %s | no chão: %s | mouse preso: %s\nteclas WASD: (%.1f, %.1f) | posição: (%.1f, %.1f, %.1f)" % [
			Net.VERSION, name, "sim" if is_multiplayer_authority() else "NÃO",
			"sim" if is_on_floor() else "não", "sim" if mouse_ok else "não (clique na tela)",
			input.x, input.y, global_position.x, global_position.y, global_position.z])


func _head_bob(delta: float, moving: bool) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if moving and horizontal_speed > 0.5:
		var freq := BOB_FREQ_SPRINT if is_sprinting else BOB_FREQ_WALK
		var amp := BOB_AMP_SPRINT if is_sprinting else BOB_AMP_WALK
		if crouch_amount > 0.5:
			amp *= 0.5
		_bob_time += delta * freq * TAU * 0.5
		# Sobe e desce duas vezes por ciclo (um passo de cada pé) e balança de lado uma vez.
		camera.position.y = sin(_bob_time * 2.0) * amp
		camera.position.x = cos(_bob_time) * amp * 0.6
		camera.rotation.z = -cos(_bob_time) * BOB_ROLL * (2.0 if is_sprinting else 1.0)
	else:
		camera.position = camera.position.lerp(Vector3.ZERO, delta * 8.0)
		camera.rotation.z = lerp(camera.rotation.z, 0.0, delta * 8.0)


## Desenho de lanterna barata: centro forte, anel e borda irregular.
static func _flashlight_cookie() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) / 2.0
	for y in size:
		for x in size:
			var r := (Vector2(x, y) - c).length() / (size / 2.0)
			var v := 0.0
			if r < 1.0:
				v = 0.55 + 0.45 * (1.0 - smoothstep(0.0, 0.35, r)) # miolo
				v += 0.15 * exp(-pow((r - 0.62) * 12.0, 2.0)) # anel
				v *= 1.0 - smoothstep(0.8, 1.0, r)
				# borda levemente irregular (só perto da borda, para não fazer "estrela" no meio)
				v *= 1.0 - 0.1 * smoothstep(0.55, 0.9, r) * (0.5 + 0.5 * sin(atan2(y - c.y, x - c.x) * 7.0))
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return ImageTexture.create_from_image(img)


func _world() -> Node:
	var w := get_parent().get_parent() if get_parent() else null
	return w if w and w.has_method("request_fuse") else null


## Diz ao anfitrião se este jogador está olhando para o monstro.
func _update_look(delta: float) -> void:
	_look_timer -= delta
	if _look_timer > 0.0:
		return
	_look_timer = 0.1
	var kind := _look_kind()
	var uv_hit := uv_on and kind != 0
	if uv_hit != _uv_reported:
		_uv_reported = uv_hit
		var wu := _world()
		if wu:
			wu.report_uv.rpc_id(1, uv_hit)
	if kind != _last_look_kind:
		_last_look_kind = kind
		var w := _world()
		if w:
			w.report_look.rpc_id(1, kind)


## Rato, morte e travessia não atualizam o olhar: avisa o anfitrião que parei de olhar.
func _stop_looking() -> void:
	if not is_multiplayer_authority():
		return
	var w := _world()
	if w == null:
		return
	if _last_look_kind != 0:
		_last_look_kind = 0
		w.report_look.rpc_id(1, 0)
	if _uv_reported:
		_uv_reported = false
		w.report_uv.rpc_id(1, false)


func _look_kind() -> int:
	if is_rat:
		return 0 # o monstro não liga para ratos
	if is_hidden:
		return 0
	var w := _world()
	if w == null or w.monster == null:
		return 0
	var m: Node3D = w.monster
	var target: Vector3 = m.look_point()
	var from := camera.global_position
	var to_m := target - from
	var dist := to_m.length()
	var max_dist := LOOK_FAR if (flashlight_on or uv_on) else LOOK_DARK
	if dist > max_dist:
		return 0
	if (-camera.global_basis.z).dot(to_m.normalized()) < LOOK_ANGLE:
		return 0
	var q := PhysicsRayQueryParameters3D.create(from, target)
	q.collide_with_areas = true
	q.collision_mask = 1 | 2 # paredes e monstro (bilhetes e armários não bloqueiam o olhar)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit.collider != m and hit.collider != m.look_area):
		return 0
	return 1 if dist <= LOOK_NEAR else 2


## Mostra "E - pegar fusível" quando a mira está num fusível perto.
func _update_aim() -> void:
	_aim_fuse = -1
	_aim_station = 0
	var ws := _world()
	if _held_station > 0 and (not Input.is_action_pressed("interact") or is_rat or is_hidden or dying):
		_held_station = 0
		if ws:
			ws.tasks.release.rpc_id(1)
	_aim_closet = -1
	_aim_note = -1
	_aim_inspect = ""
	_aim_button = false
	_aim_door = -1
	_aim_gap = -1
	_aim_rat = 0
	_aim_bed = false
	var key := Settings.bind_text("interact")
	if is_hidden:
		if hud:
			hud.set_prompt("%s  sair do armário" % key)
		return
	var from := camera.global_position
	var to := from + (-camera.global_basis.z) * INTERACT_DIST
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = true
	q.collision_mask = 1 | 4
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("fuse_index"):
		var w := _world()
		var idx: int = hit.collider.get_meta("fuse_index")
		if w and not w.fuses_taken[idx] and w.ended == "":
			_aim_fuse = idx
	elif not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("station") and not is_rat:
		_aim_station = hit.collider.get_meta("station")
	elif not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("bed"):
		_aim_bed = true
	elif not hit.is_empty() and hit.collider != self and hit.collider.get("is_rat") == true and not is_rat:
		_aim_rat = hit.collider.name.to_int()
	elif not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("gap_index"):
		_aim_gap = hit.collider.get_meta("gap_index")
	elif not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("door_index"):
		_aim_door = hit.collider.get_meta("door_index")
	elif not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("elevator_button"):
		_aim_button = true
	elif not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("inspect"):
		_aim_inspect = hit.collider.get_meta("inspect")
	elif not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("note_index"):
		_aim_note = hit.collider.get_meta("note_index")
	elif not hit.is_empty() and hit.collider is Area3D and hit.collider.has_meta("closet_index"):
		_aim_closet = hit.collider.get_meta("closet_index")
	if hud:
		if ws and (_held_station > 0 or _aim_station > 0):
			hud.set_prompt(ws.tasks.prompt(_held_station if _held_station > 0 else _aim_station, key, _held_station > 0))
		elif _aim_bed:
			hud.set_prompt(_bed_prompt(key))
		elif _aim_rat != 0:
			hud.set_prompt("%s  pegar o rato (%s)" % [key, Net.players.get(_aim_rat, "amigo")])
		elif _aim_gap >= 0:
			var wg := _world()
			var squeeze: bool = wg != null and wg.gaps[_aim_gap].kind == "Z"
			hud.set_prompt("%s  %s" % [key, "passar pela fresta (de lado)" if squeeze else "passar pelo buraco (agachado)"])
		elif _aim_door >= 0:
			var wd := _world()
			hud.set_prompt("%s  %s a porta" % [key, "fechar" if wd and wd.is_door_open(_aim_door) else "abrir"])
		elif _aim_button:
			hud.set_prompt("%s  apertar o botão do elevador" % key)
		elif _aim_inspect != "":
			hud.set_prompt("%s  examinar" % key)
		elif _aim_note >= 0:
			hud.set_prompt("%s  ler bilhete" % key)
		elif _aim_fuse >= 0:
			hud.set_prompt("%s  pegar fusível" % key)
		elif _aim_closet >= 0:
			hud.set_prompt("%s  esconder no armário" % key)
		else:
			hud.set_prompt("")


# --- Chamado pelo mundo e pelo monstro ---

@rpc("any_peer", "call_local", "reliable")
func teleport(pos: Vector3, yaw := -1.5707963) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 1 and sender != 0:
		return
	if is_multiplayer_authority():
		is_hidden = false
		_closet = -1
		global_position = pos
		velocity = Vector3.ZERO
		rotation.y = yaw
		head_pitch = 0.0
		stamina = STAMINA_MAX
		exhausted = false


func on_mark_changed(is_me: bool, big: bool, who: String) -> void:
	if not hud:
		return
	if is_me:
		_shake = 1.0 if big else 0.6
		hud.jumpscare(big)
		_jumpscare_3d(big)
		show_message("VOCÊ FOI MARCADO! Fuja ou faça alguém olhar para ele.", 3.5)
	else:
		show_message("%s foi marcado!" % who, 2.5)


## Susto: o rosto do monstro surge colado na câmera, gritando, por um instante.
func _jumpscare_3d(big: bool) -> void:
	var face: Node3D = preload("res://scripts/monster_rig.gd").new()
	face.scream_pose()
	face.rotation.y = PI # virado para a câmera
	face.position = Vector3(0, -0.95, -0.85 if big else -1.15)
	camera.add_child(face)
	var light := OmniLight3D.new()
	light.position = Vector3(0, -0.45, -0.35) # luz de baixo para cima, como lanterna no queixo
	light.omni_range = 1.4
	light.light_energy = 0.7
	light.light_color = Color(1.0, 0.8, 0.65)
	camera.add_child(light)
	var tw := create_tween()
	tw.tween_property(face, "position:z", face.position.z + 0.2, 0.08)
	tw.tween_interval(0.45 if big else 0.25)
	tw.tween_callback(func():
		face.queue_free()
		light.queue_free())


func on_unmarked(reason: String) -> void:
	if reason == "despistou":
		show_message("Você despistou o monstro.", 2.5)


var _round_t0: int = Time.get_ticks_msec()


func on_round_state(found: int, caps: int, max_caps: int, end_result: String, total := 5, label := "FUSÍVEIS", floor_name := "1º ANDAR") -> void:
	if not hud:
		return
	hud.set_fuses(found, total, label, floor_name)
	hud.set_captures(caps, max_caps)
	var lore := preload("res://scripts/lore.gd")
	var cutscene := preload("res://scripts/cutscene.gd")
	if end_result == _last_end:
		return
	_last_end = end_result
	if end_result == "":
		_round_t0 = Time.get_ticks_msec()
		if is_instance_valid(cutscene.current):
			cutscene.current.finish()
		hud.set_center("")
		return
	var secs := int((Time.get_ticks_msec() - _round_t0) / 1000)
	var resumo := "\n\nTempo: %d:%02d  |  Capturas: %d/%d  |  Bilhetes lidos: %d" % [secs / 60, secs % 60, caps, max_caps, notes_seen.size()]
	var again := resumo + "\n\nAnfitrião: aperte R para jogar de novo"
	var final_text: String = {"win": lore.END_WIN, "bad": lore.END_BAD, "lose": lore.END_LOSE}[end_result] + again
	var scene = cutscene.play(_world(), lore.ENDING_LINES[end_result], {"final": final_text}) if _world() else null
	hud.set_center("" if scene else final_text)


func show_message(text: String, secs: float) -> void:
	if hud:
		hud.show_message(text, secs)


func _ceiling_above() -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * CROUCH_HEIGHT
	var to := global_position + Vector3.UP * (STAND_HEIGHT + 0.05)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	return not space.intersect_ray(q).is_empty()


func _apply_visual_state(delta: float) -> void:
	# Roda em todos os computadores, para todo mundo ver lanterna e agachamento iguais.
	head.rotation.x = head_pitch
	flashlight.visible = (flashlight_on or uv_on) and not is_hidden and not is_rat
	# Luz roxa: cor e força diferentes, para todo mundo ver quem está usando.
	flashlight.light_color = UV_COLOR if uv_on else Color(1.0, 0.93, 0.78)
	flashlight.light_energy = 6.0 if uv_on else 4.0
	body_shape.disabled = is_hidden or _traversing or carried_by != 0 or on_bed
	if not is_multiplayer_authority():
		person.visible = not is_hidden and not is_rat
		rat_node.visible = is_rat
		name_tag.visible = not is_hidden
	var h: float = lerp(STAND_HEIGHT, CROUCH_HEIGHT, crouch_amount)
	if is_rat:
		h = 0.32
	capsule.height = h
	body_shape.position.y = h / 2.0
	(body_mesh.mesh as CapsuleMesh).height = h
	body_mesh.position.y = h / 2.0
	head.position.y = 0.2 if is_rat else lerp(STAND_EYES, CROUCH_EYES, crouch_amount)
	capsule.radius = 0.15 if is_rat else 0.35
	if is_rat and is_multiplayer_authority():
		person.visible = false
	name_tag.position.y = h + 0.3

	# Passos: todo mundo ouve os passos de todo mundo (agachado faz menos barulho).
	var moved := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length()
	_last_pos = global_position
	person.animate(moved / maxf(delta, 0.001) if moved < 1.0 else 0.0, crouch_amount, is_sprinting, delta)
	if moved < 1.0: # ignora teletransporte
		_step_dist += moved
	var stride := 1.05 if is_sprinting else 0.75
	if _step_dist >= stride:
		_step_dist = 0.0
		step_audio.volume_db = -14.0 if crouch_amount > 0.5 else (-2.0 if is_sprinting else -7.0)
		step_audio.pitch_scale = randf_range(0.85, 1.15)
		step_audio.play()
		# correr faz barulho: o monstro ouve de longe (andando ou agachado, não)
		if is_multiplayer_authority() and is_sprinting and _noise_cd <= 0.0:
			_noise_cd = 0.6
			var wn := _world()
			if wn:
				wn.report_noise.rpc_id(1, global_position, 11.0)

	# Marca: nome vermelho para os outros, coração e borda vermelha para o marcado.
	var w := _world()
	var marked: bool = w != null and w.monster != null and w.monster.marked_peer == name.to_int()
	name_tag.modulate = Color(1, 0.25, 0.2, 0.9) if marked else Color(1, 1, 1, 0.7)
	if is_multiplayer_authority() and hud:
		_update_tension(delta, w, marked)
		hud.set_marked(marked)
		Settings.set_muffled(is_hidden)

	# Lanterna balança um pouco atrasada em relação à câmera (sensação de mão segurando).
	_flash_rot = _flash_rot.lerp(Vector3(head.rotation.x, 0, 0), clampf(delta * 12.0, 0.0, 1.0))
	flashlight.rotation.x = (_flash_rot.x - head.rotation.x) + sin(Time.get_ticks_msec() * 0.0013) * 0.012
	flashlight.rotation.y = sin(Time.get_ticks_msec() * 0.0009) * 0.015


## Coração mais forte quanto mais perto o monstro; música quando há perseguição.
func _update_tension(delta: float, w: Node, marked: bool) -> void:
	var dist := 99.0
	var chasing := false
	if w and w.monster:
		dist = w.monster.global_position.distance_to(global_position)
		chasing = w.monster.state == 4 and w.monster.marked_peer != 0 # CHASE
	var near := clampf(1.0 - (dist - 2.0) / 10.0, 0.0, 1.0)
	var heart_level := 1.0 if marked else near
	if heart_level > 0.05:
		if not heart_audio.playing:
			heart_audio.play()
		heart_audio.volume_db = lerpf(-24.0, 0.0, heart_level)
		heart_audio.pitch_scale = lerpf(0.9, 1.35, heart_level)
	elif heart_audio.playing:
		heart_audio.stop()
	var target_db := -80.0
	if chasing:
		target_db = -3.0 if marked else -12.0
	if target_db > -79.0 and not chase_audio.playing:
		chase_audio.play()
	chase_audio.volume_db = move_toward(chase_audio.volume_db, target_db, delta * (60.0 if target_db > chase_audio.volume_db else 15.0))
	if chase_audio.volume_db <= -79.0 and chase_audio.playing:
		chase_audio.stop()
	if hud:
		hud.set_tension(maxf(near, 1.0 if marked else 0.0))


## Poeira flutuando no ar, visível na luz da lanterna.
func _add_dust() -> void:
	var dust := CPUParticles3D.new()
	dust.amount = 90
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.0, 1.5, 3.0)
	dust.gravity = Vector3(0, -0.02, 0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.08
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 180.0
	dust.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.012)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.9, 0.85, 0.75, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	dust.mesh = q
	dust.position = Vector3(0, 0, -2.0)
	camera.add_child(dust)


# --- Luz especial (roxa) ---

func _toggle_uv() -> void:
	if uv_on:
		uv_on = false
	elif uv_charge >= UV_MIN and not is_hidden and not dying:
		uv_on = true
		_shake = maxf(_shake, 0.1)
	elif hud:
		show_message("A luz roxa está recarregando...", 1.5)


func _update_uv(delta: float) -> void:
	if uv_on:
		uv_charge = maxf(0.0, uv_charge - UV_DRAIN * delta)
		if uv_charge <= 0.0 or is_hidden or dying:
			uv_on = false
	else:
		uv_charge = minf(1.0, uv_charge + UV_RECHARGE * delta)
	if hud:
		hud.set_uv(uv_charge, uv_on, uv_charge >= UV_MIN)


# --- Morte (o monstro pegou este jogador) ---

## Roda em todos os computadores. Quem morreu vê a cena de fora do corpo, os outros veem o boneco caindo.
func play_death(monster_pos: Vector3, secs: float) -> void:
	if dying:
		return
	if is_multiplayer_authority() and is_hidden:
		# puxado de dentro do armário
		var wc := _world()
		is_hidden = false
		if wc and _closet >= 0:
			global_position = wc.closets[_closet].exit
		_closet = -1
	_traversing = false
	dying = true
	_stop_looking()
	uv_on = false
	velocity = Vector3.ZERO
	var face := Vector3(monster_pos.x, global_position.y, monster_pos.z)
	if is_multiplayer_authority() and face.distance_to(global_position) > 0.1:
		look_at(face, Vector3.UP) # vira para o monstro
	person.visible = true
	person.die()
	name_tag.visible = false
	if is_multiplayer_authority():
		_death_camera(monster_pos, secs)
	get_tree().create_timer(secs + 0.2).timeout.connect(_end_death)


func _death_camera(monster_pos: Vector3, secs: float) -> void:
	if hud:
		hud.death_fx(secs)
	if heart_audio:
		heart_audio.stop()
	_death_cam = Camera3D.new()
	_death_cam.fov = 60.0
	get_parent().get_parent().add_child(_death_cam) # fora de "Players": lá só entram jogadores
	var body := global_position
	var mid := (body + Vector3(monster_pos.x, 0, monster_pos.z)) / 2.0
	var side := (Vector3(monster_pos.x, 0, monster_pos.z) - Vector3(body.x, 0, body.z)).normalized().cross(Vector3.UP)
	if side.length() < 0.1:
		side = Vector3.RIGHT
	# Começa nos olhos do jogador e se afasta devagar, girando em volta da cena.
	_death_cam.global_position = camera.global_position
	_death_cam.look_at(mid + Vector3(0, 1.3, 0), Vector3.UP)
	_death_cam.current = true
	var tw := _death_cam.create_tween()
	var steps := 24
	for k in steps:
		var a := float(k + 1) / steps
		var orbit := side.rotated(Vector3.UP, a * 1.1)
		var pos := mid + orbit * lerpf(0.6, 2.3, minf(a * 1.6, 1.0)) + Vector3(0, lerpf(1.6, 2.4, a), 0)
		tw.tween_callback(func():
			if is_instance_valid(_death_cam):
				_death_cam.global_position = _death_cam.global_position.lerp(pos, 0.6)
				_death_cam.look_at(mid + Vector3(0, lerpf(1.2, 0.5, a), 0), Vector3.UP)
				_death_cam.rotation.z = randf_range(-0.03, 0.03) * (1.0 - a))
		tw.tween_interval(secs / steps)


func _end_death() -> void:
	dying = false
	person.revive()
	if is_instance_valid(_death_cam):
		_death_cam.queue_free()
	_death_cam = null
	if is_multiplayer_authority():
		camera.current = true
		person.visible = false
	else:
		person.visible = not is_hidden and not is_rat
		rat_node.visible = is_rat
		name_tag.visible = not is_hidden


# --- Frestas, buracos e garrafas (inspirado no The Outlast Trials) ---

## Atravessa uma fresta (de lado, espremido) ou um buraco (agachado). Leva uns 2 segundos e
## não dá para fazer mais nada no meio; o monstro não consegue passar atrás.
func _traverse_gap(w: Node, i: int) -> void:
	if _traversing or dying or i < 0 or i >= w.gaps.size():
		return
	_stop_looking()
	var g: Dictionary = w.gaps[i]
	var from: Vector3 = g.a
	var to: Vector3 = g.b
	if global_position.distance_to(g.b) < global_position.distance_to(g.a):
		from = g.b
		to = g.a
	var squeeze: bool = g.kind == "Z"
	_traversing = true
	uv_on = false
	velocity = Vector3.ZERO
	var mid: Vector3 = g.pos
	var dir := (to - from).normalized()
	look_at(global_position + dir, Vector3.UP)
	head_pitch = 0.0
	var a := AudioStreamPlayer3D.new()
	a.stream = SFX.get_sound("raspar")
	a.bus = "Mundo"
	a.unit_size = 3.0
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)
	if w.has_method("report_noise"):
		w.report_noise.rpc_id(1, mid, 4.0)
	var y := global_position.y
	var tw := create_tween()
	tw.tween_property(self, "global_position", Vector3(from.x, y, from.z), 0.25)
	if squeeze:
		# vira de lado e vai se espremendo, com a câmera inclinada
		tw.parallel().tween_property(camera, "rotation:z", 0.35, 0.3)
		tw.tween_property(self, "global_position", Vector3(mid.x, y, mid.z), 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func(): _shake = maxf(_shake, 0.15))
		tw.tween_property(self, "global_position", Vector3(to.x, y, to.z), 0.9).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(camera, "rotation:z", 0.0, 0.9)
	else:
		# abaixa até o chão e passa engatinhando
		crouch_amount = 1.0
		tw.tween_property(self, "global_position", Vector3(mid.x, y, mid.z), 1.0)
		tw.tween_property(self, "global_position", Vector3(to.x, y, to.z), 1.0)
	tw.tween_callback(func():
		_traversing = false
		velocity = Vector3.ZERO)


## Joga uma garrafa onde está mirando: ela quebra e o monstro vai ver o barulho.
func _throw_bottle() -> void:
	var w := _world()
	if w == null or dying or is_hidden or _traversing:
		return
	if _bottle_cd > 0.0:
		show_message("Procurando outra garrafa... (%d s)" % ceili(_bottle_cd), 1.2)
		return
	_bottle_cd = 10.0
	var from := camera.global_position + (-camera.global_basis.z) * 0.4 + Vector3(0, -0.1, 0)
	var to := camera.global_position + (-camera.global_basis.z) * 16.0
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, to)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		to = hit.position + hit.normal * 0.1
	# cai no chão embaixo de onde bateu
	var down := PhysicsRayQueryParameters3D.create(to, to + Vector3(0, -4, 0))
	down.exclude = [get_rid()]
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(down)
	if not floor_hit.is_empty():
		to = floor_hit.position + Vector3(0, 0.05, 0)
	w.throw_bottle.rpc(from, to)


# --- Rato (como no Devour: quem é pego vira rato e pode ser trazido de volta) ---

## Ratinho cinza feito por código: corpo, cabeça, orelhas rosadas, olhos e rabo comprido.
func _build_rat() -> void:
	rat_node = Node3D.new()
	rat_node.name = "Rato"
	rat_node.visible = false
	add_child(rat_node)
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.28, 0.26, 0.25)
	fur.roughness = 1.0
	var pink := StandardMaterial3D.new()
	pink.albedo_color = Color(0.7, 0.45, 0.45)
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.02, 0.02, 0.02)
	eye.roughness = 0.1
	var parts := [
		[_sphere(0.11), Vector3(0, 0.1, 0.02), Vector3(1.0, 0.85, 1.5), fur], # corpo
		[_sphere(0.07), Vector3(0, 0.13, -0.17), Vector3(1.0, 0.9, 1.3), fur], # cabeça
		[_sphere(0.025), Vector3(-0.045, 0.2, -0.15), Vector3(1.0, 1.0, 0.4), pink], # orelhas
		[_sphere(0.025), Vector3(0.045, 0.2, -0.15), Vector3(1.0, 1.0, 0.4), pink],
		[_sphere(0.012), Vector3(-0.03, 0.15, -0.24), Vector3.ONE, eye], # olhos
		[_sphere(0.012), Vector3(0.03, 0.15, -0.24), Vector3.ONE, eye],
		[_sphere(0.015), Vector3(0, 0.12, -0.27), Vector3.ONE, pink], # focinho
	]
	for pt in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = pt[0]
		mi.position = pt[1]
		mi.scale = pt[2]
		mi.material_override = pt[3]
		rat_node.add_child(mi)
	var tail := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.004
	cm.bottom_radius = 0.012
	cm.height = 0.3
	cm.radial_segments = 5
	tail.mesh = cm
	tail.material_override = pink
	tail.position = Vector3(0, 0.07, 0.3)
	tail.rotation.x = PI / 2.0 - 0.25
	rat_node.add_child(tail)
	# luz fraquinha para o rato enxergar o chão (só no computador dele)
	_rat_light = OmniLight3D.new()
	_rat_light.position = Vector3(0, 0.6, -0.3)
	_rat_light.omni_range = 3.0
	_rat_light.light_energy = 0.0
	_rat_light.light_color = Color(0.7, 0.75, 0.9)
	add_child(_rat_light)


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	return s


## Rato: anda rápido e baixinho, não corre nem agacha. No colo de alguém ou na cama, fica parado.
func _rat_movement(delta: float) -> void:
	_rat_light.light_energy = 0.35
	var w := _world()
	if carried_by != 0 and w:
		var c: Node3D = w.get_player(carried_by)
		if c:
			global_position = c.global_position + (-c.global_basis.z) * 0.35 + Vector3(0, 1.0, 0)
			velocity = Vector3.ZERO
			_update_aim()
			return
	if on_bed and w and not w.bed_info().is_empty():
		global_position = w.bed_info().top
		velocity = Vector3.ZERO
		_update_aim()
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	velocity.x = move_toward(velocity.x, dir.x * RAT_SPEED, ACCEL * delta * RAT_SPEED)
	velocity.z = move_toward(velocity.z, dir.z * RAT_SPEED, ACCEL * delta * RAT_SPEED)
	move_and_slide()
	camera.position = camera.position.lerp(Vector3.ZERO, delta * 8.0)
	_update_aim()
	if hud:
		hud.set_stamina(1.0, false)


## O anfitrião manda: vira rato (on = true) ou volta a ser gente (on = false) no lugar `pos`.
@rpc("any_peer", "call_local", "reliable")
func set_rat(on: bool, pos: Vector3) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != 1 and sender != 0:
		return
	if not is_multiplayer_authority():
		return
	is_rat = on
	_stop_looking()
	carried_by = 0
	on_bed = false
	uv_on = false
	velocity = Vector3.ZERO
	_rat_light.light_energy = 0.0
	if on:
		is_hidden = false
		_closet = -1
		show_message("Você virou um rato! Vá até a CAMA ELÉTRICA (ou peça para alguém te levar) e um amigo liga a cama.", 6.0)
	else:
		global_position = pos
		stamina = STAMINA_MAX
		exhausted = false
		_shake = 0.8
		show_message("Você voltou! O choque fez barulho: o monstro está vindo.", 4.0)


func _bed_prompt(key: String) -> String:
	var w := _world()
	if w == null:
		return ""
	var bed: Dictionary = w.bed_info()
	if bed.is_empty():
		return ""
	if is_rat:
		return "%s  subir na cama elétrica" % key if bed.rat == 0 else ""
	if bed.rat == 0:
		return "%s  colocar o rato na cama" % key if w.carrier_of(name.to_int()) != 0 else "Cama elétrica: traga um rato até aqui"
	if bed.charging:
		return "Ligando... aguente firme"
	return "%s  ligar a cama elétrica" % key
