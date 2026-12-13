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


## speed em m/s; crouch 0..1; se está vivo e andando as pernas e braços balançam.
func animate(speed: float, crouch: float, sprinting: bool, delta: float) -> void:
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
