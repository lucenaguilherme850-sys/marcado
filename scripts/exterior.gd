extends Node3D
## O bairro em volta do Edifício Santa Luzia, visto pelas janelas: ruas, calçadas, postes,
## árvores, carros parados, prédios e casas com algumas janelas acesas, de noite e com neblina.
##
## Feito para pesar pouco numa placa simples:
## - materiais "sem sombreamento" (unshaded): nenhuma luz de verdade é calculada lá fora;
##   o clima vem das cores escuras, das janelas acesas e de "poças de luz" falsas sob os postes;
## - peças repetidas (árvores, postes, faixas da rua) em MultiMesh: poucas chamadas de desenho;
## - nada projeta sombra e nada tem colisão (ninguém sai do prédio).
## Fica no mundo o jogo todo; ao trocar de andar só desce (o chão fica 3,4 m abaixo por andar).

const FLOOR_STEP := 3.4

var foot_x := 69.0 # tamanho do prédio (o mapa do andar), em metros
var foot_z := 40.5
var _mm := {} # tipo -> [mesh, material, transforms]
var _skirt: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()


func build(size_x: float, size_z: float) -> void:
	name = "Bairro"
	foot_x = size_x + 3.0 # inclui a cabine do elevador no lado leste
	foot_z = size_z
	_rng.seed = 2024
	_ground()
	_streets()
	_blocks()
	_trees_and_lights()
	_cars()
	_moon()
	_facade_skirt()
	_flush()


## Desce o bairro conforme o andar (no 1º andar a rua fica no nível do chão).
func set_floor(i: int) -> void:
	position.y = -FLOOR_STEP * i
	for s in _skirt:
		s.visible = i > 0
		s.scale.y = maxf(0.01, FLOOR_STEP * i)
		s.position.y = FLOOR_STEP * i / 2.0


# --- Materiais ---

static var _mats := {}

## Luar: as cores lá fora ficam mais claras e azuladas do que dentro do prédio, para o bairro aparecer pela janela.
const MOON := 2.8
const MOON_TINT := Color(0.75, 0.85, 1.15)

func _flat(c: Color) -> StandardMaterial3D:
	c = Color(minf(c.r * MOON * MOON_TINT.r, 1.0), minf(c.g * MOON * MOON_TINT.g, 1.0), minf(c.b * MOON * MOON_TINT.b, 1.0))
	var key := c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	_mats[key] = m
	return m


func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


## Fachada com janelas: cada textura tem 4 x 4 janelas (3 m de andar), algumas acesas.
func _facade(seed: int, wall: Color) -> StandardMaterial3D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	img.fill(Color(wall.r * MOON * MOON_TINT.r, wall.g * MOON * MOON_TINT.g, wall.b * MOON * MOON_TINT.b))
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var cell := size / 4
	for wy in 4:
		for wx in 4:
			var lit := r.randf() < 0.25
			var col := Color(0.95, 0.72, 0.38) * r.randf_range(0.6, 1.0) if lit else Color(0.03, 0.035, 0.05)
			if lit and r.randf() < 0.25:
				col = Color(0.45, 0.6, 0.9) * 0.7 # luz de televisão
			for y in range(wy * cell + 9, wy * cell + cell - 7):
				for x in range(wx * cell + 8, wx * cell + cell - 8):
					img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 12.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _pool_mat() -> StandardMaterial3D:
	# "Poça" de luz amarela no chão, embaixo de cada poste (desenhada, sem luz de verdade).
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size / 2.0, y - size / 2.0).length() / (size / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.75, 0.4, a * a * 0.55))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# --- Ajudantes ---

func _box(center: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _inst(kind: String, mesh: Mesh, mat: Material, t: Transform3D) -> void:
	if not _mm.has(kind):
		_mm[kind] = [mesh, mat, []]
	_mm[kind][2].append(t)


func _flush() -> void:
	for kind in _mm:
		var data: Array = _mm[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = data[0]
		mm.instance_count = data[2].size()
		for i in data[2].size():
			mm.set_instance_transform(i, data[2][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Bairro_" + kind
		mi.multimesh = mm
		mi.material_override = data[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# --- Peças ---

func _ground() -> void:
	# Terra e grama escura em volta de tudo (fica um pouco abaixo da rua).
	_box(Vector3(foot_x / 2.0, -0.15, foot_z / 2.0), Vector3(420, 0.2, 420), _flat(Color(0.035, 0.045, 0.035)))


## Calçada em volta do prédio, as quatro ruas e as calçadas do outro lado.
func _streets() -> void:
	var asphalt := _flat(Color(0.045, 0.047, 0.055))
	var walk := _flat(Color(0.11, 0.11, 0.115))
	var curb := _flat(Color(0.16, 0.16, 0.16))
	var x0 := -4.0
	var x1 := foot_x + 4.0
	var z0 := -4.0
	var z1 := foot_z + 4.0
	# calçada colada no prédio (um anel)
	_box(Vector3(foot_x / 2.0, 0.06, -2.0), Vector3(foot_x + 8.0, 0.12, 4.0), walk)
	_box(Vector3(foot_x / 2.0, 0.06, foot_z + 2.0), Vector3(foot_x + 8.0, 0.12, 4.0), walk)
	_box(Vector3(-2.0, 0.06, foot_z / 2.0), Vector3(4.0, 0.12, foot_z), walk)
	_box(Vector3(foot_x + 2.0, 0.06, foot_z / 2.0), Vector3(4.0, 0.12, foot_z), walk)
	# ruas (9 m) atravessando o bairro todo
	var road := 9.0
	var far := 200.0
	_box(Vector3(foot_x / 2.0, -0.02, z0 - road / 2.0), Vector3(far * 2, 0.06, road), asphalt)
	_box(Vector3(foot_x / 2.0, -0.02, z1 + road / 2.0), Vector3(far * 2, 0.06, road), asphalt)
	_box(Vector3(x0 - road / 2.0, -0.019, foot_z / 2.0), Vector3(road, 0.06, far * 2), asphalt)
	_box(Vector3(x1 + road / 2.0, -0.019, foot_z / 2.0), Vector3(road, 0.06, far * 2), asphalt)
	# meio-fio
	for z in [z0, z1]:
		_box(Vector3(foot_x / 2.0, 0.07, z), Vector3(foot_x + 8.0, 0.14, 0.2), curb)
	for x in [x0, x1]:
		_box(Vector3(x, 0.071, foot_z / 2.0), Vector3(0.2, 0.14, foot_z + 8.0), curb)
	# faixas tracejadas no meio das ruas
	var dash := BoxMesh.new()
	dash.size = Vector3(1.0, 0.01, 1.0)
	var paint := _flat(Color(0.42, 0.4, 0.3))
	var s := -far
	while s < far:
		for zc in [z0 - road / 2.0, z1 + road / 2.0]:
			_inst("faixa", dash, paint, Transform3D(Basis().scaled(Vector3(2.0, 1, 0.15)), Vector3(foot_x / 2.0 + s, 0.015, zc)))
		for xc in [x0 - road / 2.0, x1 + road / 2.0]:
			_inst("faixa", dash, paint, Transform3D(Basis().scaled(Vector3(0.15, 1, 2.0)), Vector3(xc, 0.016, foot_z / 2.0 + s)))
		s += 5.0
	# calçadas do outro lado das ruas
	var ox := x0 - road
	var ox2 := x1 + road
	var oz := z0 - road
	var oz2 := z1 + road
	_box(Vector3(foot_x / 2.0, 0.06, oz - 2.0), Vector3(far * 2, 0.12, 4.0), walk)
	_box(Vector3(foot_x / 2.0, 0.06, oz2 + 2.0), Vector3(far * 2, 0.12, 4.0), walk)
	_box(Vector3(ox - 2.0, 0.061, foot_z / 2.0), Vector3(4.0, 0.12, far * 2), walk)
	_box(Vector3(ox2 + 2.0, 0.061, foot_z / 2.0), Vector3(4.0, 0.12, far * 2), walk)


## Quarteirões do outro lado das ruas: prédios de alturas diferentes, casas baixas com muro
## e uma pracinha. Mais longe, só silhuetas.
func _blocks() -> void:
	var facades := [
		_facade(11, Color(0.09, 0.085, 0.08)),
		_facade(12, Color(0.07, 0.075, 0.085)),
		_facade(13, Color(0.1, 0.08, 0.07)),
		_facade(14, Color(0.06, 0.06, 0.065)),
	]
	var roof := _flat(Color(0.03, 0.03, 0.035))
	var wall_low := _flat(Color(0.12, 0.11, 0.1))
	var gate := _flat(Color(0.05, 0.05, 0.05))
	var road := 9.0
	var edge_n := -4.0 - road - 4.0 # onde começam os lotes do lado norte
	var edge_s := foot_z + 4.0 + road + 4.0
	var edge_w := -4.0 - road - 4.0
	var edge_e := foot_x + 4.0 + road + 4.0
	# quatro fileiras de lotes (norte, sul, oeste, leste), de -60 a +60 m além do prédio
	var sides := [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, edge_n), -50.0, foot_x + 50.0],
		[Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, edge_s), -50.0, foot_x + 50.0],
		[Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(edge_w, 0, 0), -40.0, foot_z + 40.0],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(edge_e, 0, 0), -40.0, foot_z + 40.0],
	]
	var park_done := false
	for side in sides:
		var along: Vector3 = side[0]
		var out: Vector3 = side[1]
		var base: Vector3 = side[2]
		var t: float = side[3]
		while t < side[4]:
			var w := _rng.randf_range(9.0, 18.0)
			var kind := _rng.randf()
			var lot_center := base + along * (t + w / 2.0)
			if kind < 0.12 and not park_done:
				# pracinha: grama, bancos e árvores (as árvores entram em _trees_and_lights)
				park_done = true
				_box(lot_center + out * 9.0 + Vector3(0, 0.05, 0), _sz(along, out, w, 0.1, 18.0), _flat(Color(0.03, 0.06, 0.035)))
				for k in 3:
					var bp := lot_center + out * (4.0 + k * 5.0) + Vector3(0, 0.25, 0)
					_box(bp, _sz(along, out, 1.6, 0.08, 0.45), _flat(Color(0.12, 0.08, 0.05)))
				_parks.append([lot_center + out * 9.0, along, out, w])
			elif kind < 0.45:
				# casa baixa com muro e portão
				var h := _rng.randf_range(3.0, 6.5)
				var d := _rng.randf_range(8.0, 12.0)
				var c := lot_center + out * (3.0 + d / 2.0) + Vector3(0, h / 2.0, 0)
				_box(c, _sz(along, out, w - 1.0, h, d), facades[_rng.randi() % 4])
				_box(c + Vector3(0, h / 2.0 + 0.6, 0), _sz(along, out, w - 0.6, 1.2, d + 0.4), roof) # telhado
				# muro na frente, com portão escuro
				_box(lot_center + out * 0.4 + Vector3(0, 0.9, 0), _sz(along, out, w - 2.4, 1.8, 0.2), wall_low)
				_box(lot_center + along * (w / 2.0 - 1.0) + out * 0.4 + Vector3(0, 0.9, 0), _sz(along, out, 1.8, 1.8, 0.08), gate)
			else:
				# prédio de 3 a 10 andares
				var floors := _rng.randi_range(3, 10)
				var h := floors * 3.0
				var d := _rng.randf_range(10.0, 16.0)
				var c := lot_center + out * (2.0 + d / 2.0) + Vector3(0, h / 2.0, 0)
				_box(c, _sz(along, out, w - 1.5, h, d), facades[_rng.randi() % 4])
				_box(c + Vector3(0, h / 2.0 + 0.4, 0), _sz(along, out, w - 1.3, 0.8, d + 0.2), roof)
				# caixa d'água no telhado
				if _rng.randf() < 0.6:
					_box(c + Vector3(0, h / 2.0 + 1.8, 0) + along * _rng.randf_range(-2, 2), Vector3(2.4, 2.2, 2.4), roof)
			t += w + _rng.randf_range(0.5, 3.0)
	# silhuetas bem longe (a neblina quase apaga)
	for k in 24:
		var ang := float(k) / 24.0 * TAU
		var dist := _rng.randf_range(110.0, 150.0)
		var h := _rng.randf_range(15.0, 45.0)
		var c := Vector3(foot_x / 2.0, h / 2.0, foot_z / 2.0) + Vector3(cos(ang), 0, sin(ang)) * dist
		_box(c, Vector3(_rng.randf_range(12, 30), h, _rng.randf_range(12, 30)), facades[k % 4])


var _parks: Array = []

## Tamanho de uma caixa alinhada com a rua: `a` ao longo da rua, `o` para fora.
func _sz(along: Vector3, out: Vector3, a: float, h: float, o: float) -> Vector3:
	return Vector3(absf(along.x) * a + absf(out.x) * o, h, absf(along.z) * a + absf(out.z) * o)


## Árvores nas calçadas e na praça; postes com lâmpada acesa e poça de luz no chão.
func _trees_and_lights() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.18
	trunk.height = 1.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var crown := SphereMesh.new()
	crown.radius = 1.0
	crown.height = 2.0
	crown.radial_segments = 8
	crown.rings = 5
	var trunk_mat := _flat(Color(0.06, 0.045, 0.035))
	var leaf_mats := [_flat(Color(0.025, 0.05, 0.03)), _flat(Color(0.035, 0.06, 0.03)), _flat(Color(0.02, 0.04, 0.035))]
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.09
	pole.height = 1.0
	pole.radial_segments = 6
	pole.rings = 1
	var pole_mat := _flat(Color(0.08, 0.08, 0.085))
	var lamp := SphereMesh.new()
	lamp.radius = 0.22
	lamp.height = 0.3
	lamp.radial_segments = 8
	lamp.rings = 4
	var lamp_on := _glow(Color(1.0, 0.82, 0.5))
	var lamp_off := _flat(Color(0.15, 0.14, 0.12))
	var pool := QuadMesh.new()
	pool.size = Vector2(1, 1)
	pool.orientation = PlaneMesh.FACE_Y
	var pool_mat := _pool_mat()
	var x0 := -4.0
	var x1 := foot_x + 4.0
	var z0 := -4.0
	var z1 := foot_z + 4.0
	var road := 9.0
	# pontos ao longo das calçadas: dos dois lados de cada rua
	var spots: Array = []
	var s := -30.0
	while s < foot_x + 30.0:
		spots.append([Vector3(s, 0, z0 + 1.2), Vector3(0, 0, -1)])
		spots.append([Vector3(s + 4.0, 0, z0 - road - 1.2), Vector3(0, 0, 1)])
		spots.append([Vector3(s, 0, z1 - 1.2), Vector3(0, 0, 1)])
		spots.append([Vector3(s + 4.0, 0, z1 + road + 1.2), Vector3(0, 0, -1)])
		s += 8.0
	s = -24.0
	while s < foot_z + 24.0:
		spots.append([Vector3(x0 + 1.2, 0, s), Vector3(-1, 0, 0)])
		spots.append([Vector3(x0 - road - 1.2, 0, s + 4.0), Vector3(1, 0, 0)])
		spots.append([Vector3(x1 - 1.2, 0, s), Vector3(1, 0, 0)])
		spots.append([Vector3(x1 + road + 1.2, 0, s + 4.0), Vector3(-1, 0, 0)])
		s += 8.0
	var i := 0
	for sp in spots:
		var p: Vector3 = sp[0]
		var to_road: Vector3 = sp[1]
		# na calçada colada no prédio, nada na frente das janelas de perto: só árvores pequenas
		if i % 3 == 0:
			# poste
			var h := 5.5
			_inst("poste", pole, pole_mat, Transform3D(Basis().scaled(Vector3(1, h, 1)), p + Vector3(0, h / 2.0, 0)))
			var arm_end := p + to_road * 1.2 + Vector3(0, h, 0)
			_inst("braco", pole, pole_mat, Transform3D(Basis(Vector3.UP.cross(to_road).normalized(), -to_road, Vector3.UP).scaled_local(Vector3(0.6, 1.2, 0.6)), p + to_road * 0.6 + Vector3(0, h, 0)))
			var on := _rng.randf() < 0.7 # alguns postes queimados
			_inst("lampada_on" if on else "lampada_off", lamp, lamp_on if on else lamp_off, Transform3D(Basis(), arm_end - Vector3(0, 0.1, 0)))
			if on:
				_inst("poca", pool, pool_mat, Transform3D(Basis().scaled(Vector3(9, 1, 9)), Vector3(arm_end.x, 0.13 if absf(to_road.x) + absf(to_road.z) > 0 else 0.13, arm_end.z)))
		elif _rng.randf() < 0.8:
			# árvore
			var th := _rng.randf_range(1.8, 3.2)
			var cr := _rng.randf_range(1.4, 2.6)
			var tp := p - to_road * 0.2
			_inst("tronco", trunk, trunk_mat, Transform3D(Basis().scaled(Vector3(1, th, 1)), tp + Vector3(0, th / 2.0, 0)))
			var k := "copa%d" % (i % 3)
			_inst(k, crown, leaf_mats[i % 3], Transform3D(Basis().scaled(Vector3(cr, cr * _rng.randf_range(0.8, 1.2), cr)), tp + Vector3(0, th + cr * 0.7, 0)))
		i += 1
	# árvores da praça
	for pk in _parks:
		var c: Vector3 = pk[0]
		var along: Vector3 = pk[1]
		var out: Vector3 = pk[2]
		var w: float = pk[3]
		for k in 7:
			var tp := c + along * _rng.randf_range(-w / 2.0 + 1.0, w / 2.0 - 1.0) + out * _rng.randf_range(-7.0, 7.0)
			var th := _rng.randf_range(2.0, 3.5)
			var cr := _rng.randf_range(1.8, 3.0)
			_inst("tronco", trunk, trunk_mat, Transform3D(Basis().scaled(Vector3(1.2, th, 1.2)), tp + Vector3(0, th / 2.0, 0)))
			_inst("copa%d" % (k % 3), crown, leaf_mats[k % 3], Transform3D(Basis().scaled(Vector3(cr, cr, cr)), tp + Vector3(0, th + cr * 0.7, 0)))


## Carros parados na rua, alguns com a lanterna de trás vermelha.
func _cars() -> void:
	var colors := [Color(0.08, 0.08, 0.09), Color(0.12, 0.03, 0.03), Color(0.05, 0.07, 0.1), Color(0.11, 0.11, 0.1)]
	var glass := _flat(Color(0.02, 0.025, 0.035))
	var tail := _glow(Color(0.6, 0.05, 0.03))
	var spots := [
		[Vector3(12.0, 0, -6.0), 0.0], [Vector3(41.0, 0, -6.2), 0.0], [Vector3(30.0, 0, foot_z + 6.0), PI],
		[Vector3(58.0, 0, foot_z + 6.1), PI], [Vector3(-6.0, 0, 14.0), PI / 2.0], [Vector3(foot_x + 6.0, 0, 30.0), -PI / 2.0],
	]
	for k in spots.size():
		var p: Vector3 = spots[k][0]
		var yaw: float = spots[k][1]
		var root := Node3D.new()
		root.position = p
		root.rotation.y = yaw
		add_child(root)
		var body := _box(Vector3(0, 0.55, 0), Vector3(4.2, 0.7, 1.8), _flat(colors[k % colors.size()]))
		body.reparent(root, false)
		var cab := _box(Vector3(-0.2, 1.15, 0), Vector3(2.2, 0.55, 1.6), glass)
		cab.reparent(root, false)
		for zz in [-0.6, 0.6]:
			var t := _box(Vector3(-2.11, 0.7, zz), Vector3(0.04, 0.12, 0.3), tail if k % 2 == 0 else glass)
			t.reparent(root, false)
		for xx in [-1.3, 1.3]:
			for zz in [-0.85, 0.85]:
				var wheel := _box(Vector3(xx, 0.32, zz), Vector3(0.64, 0.64, 0.22), _flat(Color(0.02, 0.02, 0.02)))
				wheel.reparent(root, false)


## Lua cheia atrás da neblina.
func _moon() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 6.0
	sm.height = 12.0
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.75, 0.78, 0.85)
	m.disable_fog = true
	mi.material_override = m
	mi.position = Vector3(foot_x / 2.0 - 120.0, 140.0, -160.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Fachada do próprio prédio abaixo do andar atual (nos andares de cima, olhando para baixo).
func _facade_skirt() -> void:
	var mat := _facade(99, Color(0.1, 0.095, 0.085))
	var sides := [
		[Vector3(foot_x / 2.0, 0, -0.15), Vector3(foot_x + 0.3, 1, 0.3)],
		[Vector3(foot_x / 2.0, 0, foot_z + 0.15), Vector3(foot_x + 0.3, 1, 0.3)],
		[Vector3(-0.15, 0, foot_z / 2.0), Vector3(0.3, 1, foot_z)],
		[Vector3(foot_x + 0.15, 0, foot_z / 2.0), Vector3(0.3, 1, foot_z)],
	]
	for s in sides:
		var mi := _box(s[0], s[1], mat)
		mi.visible = false
		_skirt.append(mi)
