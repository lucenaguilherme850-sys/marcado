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

const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 22.0 # por segundo correndo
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
var name_tag: Label3D
var hud: Node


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
	flashlight.light_color = Color(1.0, 0.95, 0.82)
	flashlight.shadow_enabled = true
	flashlight.position = Vector3(0.15, -0.15, 0.0)
	head.add_child(flashlight)

	name_tag = Label3D.new()
	name_tag.name = "NameTag"
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.position.y = STAND_HEIGHT + 0.3
	name_tag.font_size = 32
	name_tag.modulate = Color(1, 1, 1, 0.7)
	add_child(name_tag)

	# Sincronização: o dono do boneco envia, os outros recebem.
	var cfg := SceneReplicationConfig.new()
	for prop in [".:position", ".:rotation", ".:head_pitch", ".:flashlight_on", ".:crouch_amount", ".:is_sprinting"]:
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
	body_mesh.visible = not mine
	name_tag.visible = not mine
	name_tag.text = str(Net.players.get(name.to_int(), "Jogador"))
	Net.players_changed.connect(func(): name_tag.text = str(Net.players.get(name.to_int(), "Jogador")))
	print("[Marcado] boneco ", name, " criado. Eu controlo este? ", mine)
	if mine:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hud = preload("res://scripts/hud.gd").new()
		add_child(hud)


func _input(event: InputEvent) -> void:
	# _input (e não _unhandled_input) para que nenhum elemento da tela "engula" o movimento do mouse.
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		head_pitch = clamp(head_pitch - event.relative.y * MOUSE_SENS, deg_to_rad(-85), deg_to_rad(85))
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("flashlight"):
		flashlight_on = not flashlight_on


func _physics_process(delta: float) -> void:
	if is_multiplayer_authority():
		_local_movement(delta)
	_apply_visual_state(delta)


func _local_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var moving := input.length() > 0.1

	# Agachar: continua agachado se tiver teto em cima.
	var want_crouch := Input.is_action_pressed("crouch") or (crouch_amount > 0.5 and _ceiling_above())
	crouch_amount = move_toward(crouch_amount, 1.0 if want_crouch else 0.0, delta * 6.0)

	# Correr com estamina. Não corre agachado nem para trás.
	var wants_sprint := Input.is_action_pressed("sprint") and moving and input.y < 0.1 and crouch_amount < 0.3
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
	flashlight.visible = flashlight_on
	var h: float = lerp(STAND_HEIGHT, CROUCH_HEIGHT, crouch_amount)
	capsule.height = h
	body_shape.position.y = h / 2.0
	(body_mesh.mesh as CapsuleMesh).height = h
	body_mesh.position.y = h / 2.0
	head.position.y = lerp(STAND_EYES, CROUCH_EYES, crouch_amount)
	name_tag.position.y = h + 0.3
