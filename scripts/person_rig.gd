extends Node3D
## Corpo de um eletricista (o que os outros jogadores veem): capacete amarelo, macacão colorido,
## braços e pernas que balançam ao andar. Tudo feito por código.

var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _head: Node3D
var _t := 0.0
var _swing := 0.0


func setup(shirt: Color) -> void:
	var skin := _mat(Color(0.72, 0.56, 0.45))
	var cloth := _mat(shirt)
	var pants := _mat(shirt.darkened(0.35))
	var hat := _mat(Color(0.95, 0.78, 0.1))
	var boot := _mat(Color(0.1, 0.09, 0.08))
	# pernas
	for side in [-1.0, 1.0]:
		var hip := _pivot(self, Vector3(side * 0.12, 0.86, 0))
		_capsule(hip, 0.075, 0.82, Vector3(0, -0.4, 0), pants)
		_box(hip, Vector3(0.14, 0.08, 0.26), Vector3(0, -0.84, -0.05), boot)
		_legs.append(hip)
	# tronco e cabeça
	_capsule(self, 0.2, 0.62, Vector3(0, 1.17, 0), cloth)
	_box(self, Vector3(0.44, 0.08, 0.26), Vector3(0, 0.9, 0), _mat(Color(0.3, 0.25, 0.15))) # cinto de ferramentas
	_head = _pivot(self, Vector3(0, 1.52, 0))
	var skull := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	skull.mesh = sm
	skull.material_override = skin
	skull.position = Vector3(0, 0.08, 0)
	_head.add_child(skull)
	var cap := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.125
	cm.height = 0.13
	cap.mesh = cm
	cap.material_override = hat
	cap.position = Vector3(0, 0.15, 0)
	_head.add_child(cap)
	_box(_head, Vector3(0.28, 0.025, 0.3), Vector3(0, 0.12, -0.04), hat) # aba do capacete
	# braços
	for side in [-1.0, 1.0]:
		var sh := _pivot(self, Vector3(side * 0.26, 1.4, 0))
		_capsule(sh, 0.055, 0.58, Vector3(0, -0.27, 0), cloth)
		_capsule(sh, 0.05, 0.12, Vector3(0, -0.6, 0), skin)
		_arms.append(sh)
	_usar_modelo()


## speed em m/s; crouch 0..1; se está vivo e andando as pernas e braços balançam.
func animate(speed: float, crouch: float, sprinting: bool, delta: float) -> void:
	if _dead:
		return
	if _anim:
		var moving_m := speed > 0.3
		if crouch > 0.5:
			_tocar(_A_AGACHADO, clampf(speed / 1.5, 0.0, 1.3) if moving_m else 0.0)
		elif moving_m and sprinting:
			_tocar(_A_CORRER, clampf(speed / 5.5, 0.7, 1.3))
		elif moving_m:
			_tocar(_A_ANDAR, clampf(speed / 1.8, 0.6, 1.6))
		else:
			_tocar(_A_PARADO, 1.0)
		return
	var moving := speed > 0.3
	_t += delta * (4.0 + speed * 1.6)
	var target := clampf(speed / 3.0, 0.0, 1.0) * (0.9 if sprinting else 0.6) if moving else 0.0
	_swing = lerpf(_swing, target, clampf(delta * 10.0, 0.0, 1.0))
	var s := sin(_t) * _swing
	_legs[0].rotation.x = s
	_legs[1].rotation.x = -s
	_arms[0].rotation.x = -s * 0.8
	_arms[1].rotation.x = s * 0.8
	# respiração parado
	var breath := sin(Time.get_ticks_msec() / 1000.0 * 1.8) * 0.02 * (1.0 - _swing)
	_arms[0].rotation.z = 0.06 + breath
	_arms[1].rotation.z = -0.06 - breath
	scale.y = lerpf(1.0, 0.68, crouch)
	_head.rotation.x = lerpf(0.0, 0.25, crouch)


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _capsule(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = height
	m.mesh = c
	m.material_override = mat
	m.position = pos
	parent.add_child(m)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = pos
	parent.add_child(m)


# --- Modelo 3D do Hyper3D (assets/modelos/jogador.glb): eletricista com esqueleto e animações ---

const _A_PARADO := "human_000093"
const _A_ANDAR := "human_000089"
const _A_CORRER := "human_000067"
const _A_AGACHADO := "human_000073"
const _A_MORRER := "human_000014" # dá dois passos para trás e cai para a frente (4,4 s)

var _anim: AnimationPlayer
var _modelo: Node3D
var _dead := false


func _usar_modelo() -> void:
	var M = preload("res://scripts/modelos.gd")
	_modelo = M.criar("jogador", Vector3(3.0, 1.78, 3.0), 180.0) # a altura manda (1,78 m)
	if _modelo == null:
		return
	for n in find_children("*", "MeshInstance3D", true, false):
		n.visible = false
	add_child(_modelo)
	_anim = M.animador(_modelo)
	if _anim:
		for nome in _anim.get_animation_list():
			_anim.get_animation(nome).loop_mode = Animation.LOOP_NONE if nome == _A_MORRER else Animation.LOOP_LINEAR
		_tocar(_A_PARADO, 1.0)


func _tocar(nome: String, velocidade: float) -> void:
	if _anim == null or not _anim.has_animation(nome):
		return
	if _anim.current_animation != nome:
		_anim.play(nome, 0.2)
	_anim.speed_scale = velocidade


## O monstro pegou: toca a animação de morte (ou, sem modelo, o boneco tomba para a frente).
func die() -> void:
	_dead = true
	scale.y = 1.0
	if _anim and _anim.has_animation(_A_MORRER):
		_anim.play(_A_MORRER, 0.1)
		_anim.speed_scale = 1.0
		return
	var tw := create_tween()
	tw.tween_property(self, "rotation:x", -0.25, 0.4)
	tw.tween_property(self, "rotation:x", 1.45, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func revive() -> void:
	_dead = false
	rotation.x = 0.0
	if _anim:
		_tocar(_A_PARADO, 1.0)
