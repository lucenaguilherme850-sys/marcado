extends Node3D
## Corpo 3D do monstro, feito de peças simples e animado por código (sem arquivos de modelo).
## Magro, curvado, braços e pernas compridos, cabeça alongada, olhos que brilham e mandíbula que abre.
## Para trocar por um modelo de verdade no futuro (Blender ou Hyper3D), basta substituir este nó.

const SKIN := Color(0.78, 0.74, 0.67)
const SKIN_DARK := Color(0.42, 0.38, 0.34)
const EYE := Color(1.0, 0.95, 0.75)

var spine: Node3D
var neck: Node3D
var jaw: Node3D
var shoulders: Array[Node3D] = []
var elbows: Array[Node3D] = []
var hips: Array[Node3D] = []
var knees: Array[Node3D] = []
var eye_mat: StandardMaterial3D
var eye_lights: Array[OmniLight3D] = []
var possessed := false

var _t := 0.0
var _twitch := 0.0
var _twitch_target := Vector3.ZERO
var _targets: Dictionary = {}

var _skin := _material(SKIN, 0.55)
var _skin_dark := _material(SKIN_DARK, 0.8)


func _init() -> void:
	name = "Rig"
	position.y = 1.2
	var pelvis := Node3D.new()
	pelvis.position = Vector3(0, -0.1, 0)
	add_child(pelvis)
	_capsule(pelvis, 0.13, 0.32, Vector3.ZERO, _skin_dark, Vector3(0, 0, PI / 2.0))

	spine = _pivot(pelvis, Vector3.ZERO)
	_capsule(spine, 0.15, 0.78, Vector3(0, 0.38, 0), _skin)
	# Costelas aparentes
	for i in 4:
		_capsule(spine, 0.022, 0.3, Vector3(0, 0.3 + i * 0.09, -0.12), _skin_dark, Vector3(0, 0, PI / 2.0))

	neck = _pivot(spine, Vector3(0, 0.74, 0))
	_capsule(neck, 0.05, 0.2, Vector3(0, 0.08, 0), _skin)
	# Cabeça: crânio comprido em forma de ovo, testa saliente, órbitas fundas
	var skull := MeshInstance3D.new()
	var sk := SphereMesh.new()
	sk.radius = 0.13
	sk.height = 0.44
	skull.mesh = sk
	skull.material_override = _skin
	skull.position = Vector3(0, 0.33, -0.01)
	skull.scale = Vector3(0.9, 1.0, 1.0)
	neck.add_child(skull)
	_capsule(neck, 0.028, 0.22, Vector3(0, 0.41, -0.1), _skin_dark, Vector3(0, 0, PI / 2.0))
	for x in [-0.07, 0.07]:
		_capsule(neck, 0.025, 0.1, Vector3(x, 0.29, -0.1), _skin_dark, Vector3(0, 0, PI / 2.0)) # maçãs do rosto
	eye_mat = StandardMaterial3D.new()
	eye_mat.albedo_color = EYE
	eye_mat.emission_enabled = true
	eye_mat.emission = EYE
	eye_mat.emission_energy_multiplier = 2.0
	for x in [-0.05, 0.05]:
		var socket := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.048
		sm.height = 0.08
		socket.mesh = sm
		socket.material_override = _material(Color(0.03, 0.02, 0.02), 1.0)
		socket.position = Vector3(x, 0.355, -0.095)
		neck.add_child(socket)
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.013
		em.height = 0.026
		eye.mesh = em
		eye.material_override = eye_mat
		eye.position = Vector3(x, 0.355, -0.14)
		neck.add_child(eye)
	# Boca: fundo escuro, fileira de dentes finos em cima e mandíbula que abre
	var mouth := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.15, 0.17, 0.08)
	mouth.mesh = mm
	mouth.material_override = _material(Color(0.06, 0.01, 0.01), 1.0)
	mouth.position = Vector3(0, 0.17, -0.08)
	neck.add_child(mouth)
	var tooth_mat := _material(Color(0.86, 0.83, 0.72), 0.4)
	for i in 7:
		var tooth := MeshInstance3D.new()
		var tb := CylinderMesh.new()
		tb.top_radius = 0.007
		tb.bottom_radius = 0.0
		tb.height = 0.06
		tooth.mesh = tb
		tooth.material_override = tooth_mat
		tooth.position = Vector3(-0.06 + i * 0.02, 0.23, -0.125)
		neck.add_child(tooth)
	jaw = _pivot(neck, Vector3(0, 0.25, -0.01))
	var jm := MeshInstance3D.new()
	var jb := BoxMesh.new()
	jb.size = Vector3(0.14, 0.035, 0.15)
	jm.mesh = jb
	jm.material_override = _skin
	jm.position = Vector3(0, -0.1, -0.07)
	jaw.add_child(jm)
	for i in 6:
		var tooth := MeshInstance3D.new()
		var tb := CylinderMesh.new()
		tb.top_radius = 0.0
		tb.bottom_radius = 0.007
		tb.height = 0.05
		tooth.mesh = tb
		tooth.material_override = tooth_mat
		tooth.position = Vector3(-0.05 + i * 0.02, -0.06, -0.135)
		jaw.add_child(tooth)

	# Braços compridos com dedos longos
	for side in [-1.0, 1.0]:
		var sh := _pivot(spine, Vector3(side * 0.2, 0.66, 0))
		_capsule(sh, 0.045, 0.6, Vector3(0, -0.3, 0), _skin)
		var el := _pivot(sh, Vector3(0, -0.6, 0))
		_capsule(el, 0.04, 0.6, Vector3(0, -0.3, 0), _skin)
		var hand := _pivot(el, Vector3(0, -0.6, 0))
		for f in 3:
			var ang := (f - 1) * 0.25
			_capsule(hand, 0.014, 0.26, Vector3(sin(ang) * 0.13, -0.12, -0.02), _skin_dark, Vector3(0, 0, ang))
		shoulders.append(sh)
		elbows.append(el)

	# Pernas finas
	for side in [-1.0, 1.0]:
		var hip := _pivot(pelvis, Vector3(side * 0.11, 0, 0))
		_capsule(hip, 0.06, 0.56, Vector3(0, -0.28, 0), _skin)
		var knee := _pivot(hip, Vector3(0, -0.56, 0))
		_capsule(knee, 0.045, 0.56, Vector3(0, -0.28, 0), _skin)
		var foot := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.08, 0.04, 0.22)
		foot.mesh = fb
		foot.material_override = _skin_dark
		foot.position = Vector3(0, -0.56, -0.06)
		knee.add_child(foot)
		hips.append(hip)
		knees.append(knee)
	_usar_modelo()


## Modelo do Hyper3D (assets/modelos/monstro.glb), se existir: esconde as peças feitas por código
## e usa o corpo com esqueleto e animações (parado, andar de monstro e corrida).
var _modelo_anim: AnimationPlayer
const _ANIM_PARADO := "human_000071"
const _ANIM_ANDAR := "human_000187"
const _ANIM_CORRER := "human_000118"


## Fase 2: olhos vermelhos (também nos olhos feitos por código, que usam o mesmo material).
func set_possessed(on: bool) -> void:
	possessed = on
	var c := Color(1.0, 0.08, 0.05) if on else EYE
	if eye_mat:
		eye_mat.albedo_color = c
		eye_mat.emission = c
	for l in eye_lights:
		l.light_color = c


func _usar_modelo() -> void:
	var M = preload("res://scripts/modelos.gd")
	var modelo: Node3D = M.criar("monstro", Vector3(1.4, 2.3, 1.4), 180.0)
	if modelo == null:
		return
	for n in find_children("*", "MeshInstance3D", true, false):
		n.visible = false
	modelo.position.y = -position.y
	add_child(modelo)
	_olhos_no_modelo(modelo)
	_modelo_anim = M.animador(modelo)
	if _modelo_anim:
		for nome in _modelo_anim.get_animation_list():
			_modelo_anim.get_animation(nome).loop_mode = Animation.LOOP_LINEAR


## Olhos que brilham presos ao osso da cabeça do modelo. Usam o mesmo material dos olhos
## feitos por código, então o brilho continua mudando com o estado (mais forte no grito e na caça).
func _olhos_no_modelo(modelo: Node3D) -> void:
	var achados := modelo.find_children("*", "Skeleton3D", true, false)
	if achados.is_empty():
		return
	var sk: Skeleton3D = achados[0]
	var cabeca := sk.find_bone("Head")
	if cabeca < 0:
		return
	var preso := BoneAttachment3D.new()
	preso.bone_name = "Head"
	sk.add_child(preso)
	var volta := sk.get_bone_global_rest(cabeca).affine_inverse()
	var bola := SphereMesh.new()
	bola.radius = 0.016
	bola.height = 0.022
	for x in [-0.036, 0.036]:
		var olho := MeshInstance3D.new()
		olho.mesh = bola
		olho.material_override = eye_mat
		olho.position = volta * Vector3(x, 0.815, 0.1)
		preso.add_child(olho)
	var luz := OmniLight3D.new()
	luz.light_color = EYE
	luz.light_energy = 0.6
	luz.omni_range = 1.2
	luz.shadow_enabled = false
	luz.position = volta * Vector3(0, 0.815, 0.16)
	preso.add_child(luz)
	eye_lights.append(luz)
	set_possessed(possessed)


func _tocar(nome: String, velocidade: float) -> void:
	if _modelo_anim == null or not _modelo_anim.has_animation(nome):
		return
	if _modelo_anim.current_animation != nome:
		_modelo_anim.play(nome, 0.25)
	_modelo_anim.speed_scale = velocidade


## Anima o corpo conforme o estado do monstro (mesmos números do enum de monster.gd).
func animate(state: int, speed: float, delta: float) -> void:
	if _modelo_anim:
		if state == 7: # pegando alguém: o corpo inteiro se debate em cima da vítima
			_tocar(_ANIM_PARADO, 2.6)
		elif state == 4 and speed > 0.2:
			_tocar(_ANIM_CORRER, clampf(speed / 5.0, 0.6, 1.4))
		elif state in [1, 6, 8] and speed > 0.2:
			_tocar(_ANIM_ANDAR, clampf(speed / 1.6, 0.6, 1.6))
		else:
			_tocar(_ANIM_PARADO, 0.3 if state == 5 else 1.0)
	_t += delta * (1.5 + speed * 2.0)
	var walk := sin(_t)
	var lean := -0.35
	var head := Vector3(0.2, 0, 0)
	var jaw_open := 0.05
	var sh_x := [-walk * 0.35, walk * 0.35]
	var sh_z := [-0.1, 0.1]
	var el_x := [0.35, 0.35]
	var hip_x := [walk * 0.45, -walk * 0.45]
	var hip_z := [0.0, 0.0]
	var knee_x := [-maxf(0.0, -walk) * 0.8, -maxf(0.0, walk) * 0.8]
	var eye_energy := 2.0
	var shake := 0.0
	var moving := speed > 0.2

	match state:
		0: # parado antes da partida
			sh_x = [0.0, 0.0]
			hip_x = [0.0, 0.0]
			knee_x = [0.0, 0.0]
		2: # grudado na parede: braços e pernas abertos, cabeça torta
			lean = 0.0
			sh_x = [0.0, 0.0]
			sh_z = [-1.75, 1.75]
			el_x = [0.0, 0.0]
			hip_x = [0.0, 0.0]
			hip_z = [-0.5, 0.5]
			knee_x = [0.0, 0.0]
			head = Vector3(0.1, sin(_t * 0.15) * 0.4, 0.35)
			eye_energy = 1.2
		3, 7: # grito (e pegando alguém): abre os braços, joga a cabeça para trás e escancara a boca
			lean = 0.15
			sh_x = [0.4, 0.4]
			sh_z = [-1.3, 1.3]
			el_x = [0.6, 0.6]
			hip_x = [0.0, 0.0]
			knee_x = [-0.3, -0.3]
			head = Vector3(-0.5, 0, 0)
			jaw_open = 0.75
			eye_energy = 6.0
			shake = 0.03
		4: # perseguição: curvado para frente, braços esticados
			lean = -0.75
			sh_x = [1.3 + walk * 0.35, 1.3 - walk * 0.35]
			sh_z = [-0.25, 0.25]
			el_x = [0.25, 0.25]
			hip_x = [walk * 0.8, -walk * 0.8]
			knee_x = [-maxf(0.0, -walk) * 1.2, -maxf(0.0, walk) * 1.2]
			head = Vector3(0.75, 0, 0)
			jaw_open = 0.35
			eye_energy = 5.0
		5: # atordoado: cobre o rosto e treme
			lean = -0.2
			sh_x = [2.2, 2.2]
			sh_z = [-0.3, 0.3]
			el_x = [2.0, 2.0]
			hip_x = [0.0, 0.0]
			knee_x = [-0.4, -0.4]
			head = Vector3(0.6, 0, 0)
			eye_energy = 0.5
			shake = 0.05
	if not moving and state in [1, 4, 6, 8]:
		sh_x = [0.1, 0.1]
		hip_x = [0.0, 0.0]
		knee_x = [0.0, 0.0]

	# Tiques: a cabeça dá trancos de vez em quando
	_twitch -= delta
	if _twitch <= 0.0:
		_twitch = randf_range(0.6, 2.5)
		_twitch_target = Vector3(randf_range(-0.25, 0.25), randf_range(-0.6, 0.6), randf_range(-0.5, 0.5))
		if state == 2:
			_twitch_target *= 0.3
	head += _twitch_target * (0.0 if state == 3 else 1.0)

	var k := clampf(delta * 10.0, 0.0, 1.0)
	spine.rotation.x = lerp_angle(spine.rotation.x, lean, k)
	neck.rotation = neck.rotation.lerp(head, clampf(delta * 18.0, 0.0, 1.0))
	jaw.rotation.x = lerp_angle(jaw.rotation.x, jaw_open, k)
	for i in 2:
		shoulders[i].rotation.x = lerp_angle(shoulders[i].rotation.x, sh_x[i], k)
		shoulders[i].rotation.z = lerp_angle(shoulders[i].rotation.z, sh_z[i], k)
		elbows[i].rotation.x = lerp_angle(elbows[i].rotation.x, el_x[i], k)
		hips[i].rotation.x = lerp_angle(hips[i].rotation.x, hip_x[i], k)
		hips[i].rotation.z = lerp_angle(hips[i].rotation.z, hip_z[i], k)
		knees[i].rotation.x = lerp_angle(knees[i].rotation.x, knee_x[i], k)
	eye_mat.emission_energy_multiplier = lerpf(eye_mat.emission_energy_multiplier, eye_energy, k)
	if shake > 0.0:
		spine.position = Vector3(randf_range(-shake, shake), randf_range(-shake, shake), 0)
	else:
		spine.position = Vector3.ZERO


## Pose fixa do susto (usada no rosto que aparece na frente da câmera).
func scream_pose() -> void:
	neck.rotation = Vector3(-0.3, 0, 0.15)
	jaw.rotation.x = 0.9
	eye_mat.emission_energy_multiplier = 8.0
	for i in 2:
		shoulders[i].rotation = Vector3(0.6, 0, -1.2 if i == 0 else 1.2)
		elbows[i].rotation.x = 1.0


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _capsule(parent: Node3D, radius: float, length: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = maxf(length, radius * 2.0)
	cm.radial_segments = 10
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)


static func _material(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.rim_enabled = true # contorno claro quando a luz bate de lado: ajuda a enxergar no escuro
	m.rim = 0.4
	m.rim_tint = 0.3
	return m
