extends Node3D
## O bairro em volta do Edifício Santa Luzia, visto pelas janelas, de noite e com neblina:
## ruas com asfalto remendado, faixas de pedestre, bueiros, calçadas de lajota com meio-fio,
## postes de concreto com fios entre eles, árvores de copa cheia, carros parados, lixeiras,
## orelhão e banco de ponto de ônibus; prédios com lojas fechadas (portas de aço) no térreo,
## sacadas, aparelhos de ar-condicionado, platibanda, caixa d'água e antenas; casas com
## telhado de duas águas, muro e portão; uma pracinha; a lua atrás da neblina.
##
## Feito para pesar pouco numa placa simples:
## - materiais "sem sombreamento" (unshaded): nenhuma luz de verdade é calculada lá fora;
##   o clima vem das cores, das janelas acesas e de "poças de luz" falsas sob os postes;
## - detalhes pintados em texturas pequenas feitas por código (janelas, lajotas, asfalto);
## - peças repetidas em MultiMesh: poucas chamadas de desenho;
## - nada projeta sombra e nada tem colisão (ninguém sai do prédio).
## Fica no mundo o jogo todo; ao trocar de andar só desce (o chão fica 3,4 m abaixo por andar).

const FLOOR_STEP := 3.4
const ROAD := 9.0
## Luar: as cores lá fora ficam mais claras e azuladas do que dentro do prédio.
const MOON := 2.8
const MOON_TINT := Color(0.75, 0.85, 1.15)

var foot_x := 69.0 # tamanho do prédio (o mapa do andar), em metros
var foot_z := 40.5
var _mm := {} # tipo -> [mesh, material, transforms]
var _skirt: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _parks: Array = []
var _box_mesh := BoxMesh.new()
var _cyl := CylinderMesh.new()
var _ball := SphereMesh.new()
var _prism := PrismMesh.new()


func build(size_x: float, size_z: float) -> void:
	name = "Bairro"
	foot_x = size_x + 3.0 # inclui a cabine do elevador no lado leste
	foot_z = size_z
	_rng.seed = 2024
	_cyl.top_radius = 1.0
	_cyl.bottom_radius = 1.0
	_cyl.height = 1.0
	_cyl.radial_segments = 8
	_cyl.rings = 1
	_ball.radius = 1.0
	_ball.height = 2.0
	_ball.radial_segments = 8
	_ball.rings = 5
	_ground()
	_streets()
	_blocks()
	_trees_and_lights()
	_street_furniture()
	_cars()
	_make_moon()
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

static func _moonlit(c: Color) -> Color:
	return Color(minf(c.r * MOON * MOON_TINT.r, 1.0), minf(c.g * MOON * MOON_TINT.g, 1.0), minf(c.b * MOON * MOON_TINT.b, 1.0))


func _flat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = _moonlit(c)
	_mats[key] = m
	return m


func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func _tex_mat(img: Image, meters: float) -> StandardMaterial3D:
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / meters
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _noise_img(size: int, seed: int, freq: float) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 4
	return n.get_seamless_image(size, size, false, false, 0.1, true)


## Fachada: 4 x 4 janelas (3 m por andar) com batente claro, peitoril, cortinas, grades,
## algumas acesas (luz amarela ou de televisão) e manchas de sujeira escorrendo.
func _facade(seed: int, wall: Color) -> StandardMaterial3D:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var dirt := _noise_img(size, seed, 0.03)
	var tile_img := _pastilha_img() # pastilhas de fachada (foto da Biblioteca) em metade dos prédios
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var base := _moonlit(wall)
	for y in size:
		for x in size:
			var d := dirt.get_pixel(x, y).r
			var streak := 0.9 + 0.1 * sin(x * 0.7 + d * 6.0)
			var px := base * (0.75 + 0.4 * d) * streak
			if tile_img and seed % 2 == 1:
				px = tile_img.get_pixel(x % tile_img.get_width(), y % tile_img.get_height()) * _moonlit(wall * 2.2) * (0.8 + 0.3 * d)
			img.set_pixel(x, y, px)
	var cell := size / 4
	for wy in 4:
		for wx in 4:
			var x0 := wx * cell + 14
			var x1 := wx * cell + cell - 14
			var y0 := wy * cell + 16
			var y1 := wy * cell + cell - 14
			var lit := r.randf() < 0.22
			var glass := Color(0.035, 0.04, 0.055)
			if lit:
				glass = Color(0.95, 0.72, 0.38) * r.randf_range(0.55, 1.0)
				if r.randf() < 0.25:
					glass = Color(0.4, 0.55, 0.9) * 0.7 # luz de televisão
			var curtain := r.randf() < 0.5
			var bars := r.randf() < 0.2
			var frame := _moonlit(wall.lightened(0.12))
			for y in range(y0 - 3, y1 + 3):
				for x in range(x0 - 3, x1 + 3):
					var inside := x >= x0 and x < x1 and y >= y0 and y < y1
					var c := frame
					if inside:
						c = glass
						if curtain and (x < x0 + (x1 - x0) / 3 or x > x1 - (x1 - x0) / 4):
							c = glass * 0.55 + Color(0.08, 0.05, 0.04) # cortina meio fechada
						if (x - x0) == (x1 - x0) / 2:
							c = frame * 0.8 # divisão da janela
						if bars and (x - x0) % 6 == 0:
							c = Color(0.02, 0.02, 0.02)
					img.set_pixel(x, y, c)
			for x in range(x0 - 5, x1 + 5):
				for y in range(y1 + 3, y1 + 6):
					img.set_pixel(x, y, frame * 1.1) # peitoril
	return _tex_mat(img, 12.0)


## Porta de aço de loja fechada (listras horizontais) com letreiro apagado.
func _shop_mat(seed: int) -> StandardMaterial3D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var steel := _moonlit(Color(0.16, 0.16, 0.17))
	var sign := _moonlit(Color(r.randf_range(0.1, 0.3), r.randf_range(0.05, 0.15), r.randf_range(0.05, 0.2)))
	var lit := r.randf() < 0.3
	for y in size:
		for x in size:
			var c := steel * (0.85 + 0.15 * float((y / 3) % 2))
			if y < 28:
				c = sign if not lit else Color(0.9, 0.3, 0.2) * (0.6 + 0.4 * float((x / 9) % 2))
			elif x % 64 < 2:
				c = steel * 0.5
			img.set_pixel(x, y, c)
	return _tex_mat(img, 4.0)


func _pool_mat() -> StandardMaterial3D:
	# "Poça" de luz amarela no chão, embaixo de cada poste (desenhada, sem luz de verdade).
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size / 2.0, y - size / 2.0).length() / (size / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.75, 0.4, a * a * 0.5))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# --- Ajudantes ---

## Caixa parada: vai junto com as outras do mesmo material num MultiMesh (menos chamadas de desenho).
func _box(center: Vector3, size: Vector3, mat: Material, batch := true) -> MeshInstance3D:
	if batch:
		_ibox("b%d" % mat.get_instance_id(), mat, center, size)
		return null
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


## Caixa repetida (MultiMesh): tamanho e giro no eixo Y.
func _ibox(kind: String, mat: Material, center: Vector3, size: Vector3, yaw := 0.0) -> void:
	_inst(kind, _box_mesh, mat, Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), center))


func _icyl(kind: String, mat: Material, a: Vector3, b: Vector3, r: float) -> void:
	var dir := b - a
	var len := dir.length()
	if len < 0.01:
		return
	var y := dir / len
	var x := Vector3.UP if absf(y.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	_inst(kind, _cyl, mat, Transform3D(Basis(x * r, y * len, z * r), (a + b) / 2.0))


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


## Tamanho de uma caixa alinhada com a rua: `a` ao longo da rua, `o` para fora.
func _sz(along: Vector3, out: Vector3, a: float, h: float, o: float) -> Vector3:
	return Vector3(absf(along.x) * a + absf(out.x) * o, h, absf(along.z) * a + absf(out.z) * o)


# --- Chão, ruas e calçadas ---

func _ground() -> void:
	var img := _noise_img(64, 5, 0.08)
	var grass := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v := img.get_pixel(x, y).r
			grass.set_pixel(x, y, _moonlit(Color(0.025, 0.04, 0.028)) * (0.7 + 0.6 * v))
	_box(Vector3(foot_x / 2.0, -0.15, foot_z / 2.0), Vector3(420, 0.2, 420), _tex_mat(grass, 6.0))


func _asphalt_mat() -> StandardMaterial3D:
	var photo := _photo("asfalto_cor", 6.0, 0.16)
	if photo:
		return photo
	var size := 128
	var n := _noise_img(size, 21, 0.05)
	var fine := _noise_img(size, 22, 0.4)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var base := _moonlit(Color(0.045, 0.047, 0.055))
	for y in size:
		for x in size:
			var v := n.get_pixel(x, y).r
			var c := base * (0.8 + 0.35 * fine.get_pixel(x, y).r)
			if v > 0.68:
				c = base * 0.7 # remendo
			elif v < 0.2:
				c = base * 1.25 # gasto
			img.set_pixel(x, y, c)
	return _tex_mat(img, 8.0)


func _sidewalk_mat() -> StandardMaterial3D:
	var photo := _photo("calcada_cor", 2.5, 0.2)
	if photo:
		return photo
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var n := _noise_img(size, 31, 0.1)
	var base := _moonlit(Color(0.11, 0.11, 0.115))
	for y in size:
		for x in size:
			var c := base * (0.85 + 0.25 * n.get_pixel(x, y).r)
			if x % 32 == 0 or y % 32 == 0:
				c = base * 0.55 # junta das lajotas
			img.set_pixel(x, y, c)
	return _tex_mat(img, 1.2)


## Calçada em volta do prédio, as quatro ruas, faixas, bueiros e as calçadas do outro lado.
func _streets() -> void:
	var asphalt := _asphalt_mat()
	var walk := _sidewalk_mat()
	var curb := _flat(Color(0.16, 0.16, 0.16))
	var x0 := -4.0
	var x1 := foot_x + 4.0
	var z0 := -4.0
	var z1 := foot_z + 4.0
	var far := 200.0
	# calçada colada no prédio (um anel)
	_box(Vector3(foot_x / 2.0, 0.06, -2.0), Vector3(foot_x + 8.0, 0.12, 4.0), walk)
	_box(Vector3(foot_x / 2.0, 0.06, foot_z + 2.0), Vector3(foot_x + 8.0, 0.12, 4.0), walk)
	_box(Vector3(-2.0, 0.06, foot_z / 2.0), Vector3(4.0, 0.12, foot_z), walk)
	_box(Vector3(foot_x + 2.0, 0.06, foot_z / 2.0), Vector3(4.0, 0.12, foot_z), walk)
	# ruas atravessando o bairro
	_box(Vector3(foot_x / 2.0, -0.02, z0 - ROAD / 2.0), Vector3(far * 2, 0.06, ROAD), asphalt)
	_box(Vector3(foot_x / 2.0, -0.02, z1 + ROAD / 2.0), Vector3(far * 2, 0.06, ROAD), asphalt)
	_box(Vector3(x0 - ROAD / 2.0, -0.019, foot_z / 2.0), Vector3(ROAD, 0.06, far * 2), asphalt)
	_box(Vector3(x1 + ROAD / 2.0, -0.019, foot_z / 2.0), Vector3(ROAD, 0.06, far * 2), asphalt)
	# meio-fio dos dois lados de cada rua
	for z in [z0, z1, z0 - ROAD, z1 + ROAD]:
		_box(Vector3(foot_x / 2.0, 0.07, z), Vector3(far * 2, 0.14, 0.2), curb)
	for x in [x0, x1, x0 - ROAD, x1 + ROAD]:
		_box(Vector3(x, 0.071, foot_z / 2.0), Vector3(0.2, 0.14, far * 2), curb)
	# faixas tracejadas no meio e faixas de pedestre nas esquinas
	var paint := _flat(Color(0.42, 0.4, 0.3))
	var s := -far
	while s < far:
		for zc in [z0 - ROAD / 2.0, z1 + ROAD / 2.0]:
			if absf(foot_x / 2.0 + s - x0 + ROAD / 2.0) > ROAD and absf(foot_x / 2.0 + s - x1 - ROAD / 2.0) > ROAD:
				_ibox("faixa", paint, Vector3(foot_x / 2.0 + s, 0.015, zc), Vector3(2.0, 0.01, 0.15))
		for xc in [x0 - ROAD / 2.0, x1 + ROAD / 2.0]:
			if absf(foot_z / 2.0 + s - z0 + ROAD / 2.0) > ROAD and absf(foot_z / 2.0 + s - z1 - ROAD / 2.0) > ROAD:
				_ibox("faixa", paint, Vector3(xc, 0.016, foot_z / 2.0 + s), Vector3(0.15, 0.01, 2.0))
		s += 5.0
	for cx in [x0 - ROAD / 2.0, x1 + ROAD / 2.0]:
		for cz in [z0 - ROAD / 2.0, z1 + ROAD / 2.0]:
			# zebra nas quatro saídas de cada cruzamento
			for k in 8:
				var off := -3.5 + k * 1.0
				_ibox("faixa", paint, Vector3(cx + off, 0.017, cz + (ROAD / 2.0 + 1.6) * (1 if cz > foot_z / 2.0 else -1)), Vector3(0.5, 0.01, 2.6))
				_ibox("faixa", paint, Vector3(cx + (ROAD / 2.0 + 1.6) * (1 if cx > foot_x / 2.0 else -1), 0.017, cz + off), Vector3(2.6, 0.01, 0.5))
	# bueiros e tampas de esgoto
	var iron := _flat(Color(0.03, 0.03, 0.03))
	for k in 14:
		var along := _rng.randf_range(-40.0, foot_x + 40.0)
		_icyl("bueiro", iron, Vector3(along, 0.01, z0 - ROAD / 2.0 + _rng.randf_range(-2, 2)), Vector3(along, 0.025, z0 - ROAD / 2.0), 0.4)
		_ibox("bueiro_g", iron, Vector3(_rng.randf_range(-30.0, foot_x + 30.0), 0.015, z1 + 0.35), Vector3(0.9, 0.02, 0.35))
	# calçadas do outro lado das ruas
	var ox := x0 - ROAD
	var ox2 := x1 + ROAD
	var oz := z0 - ROAD
	var oz2 := z1 + ROAD
	_box(Vector3(foot_x / 2.0, 0.06, oz - 2.0), Vector3(far * 2, 0.12, 4.0), walk)
	_box(Vector3(foot_x / 2.0, 0.06, oz2 + 2.0), Vector3(far * 2, 0.12, 4.0), walk)
	_box(Vector3(ox - 2.0, 0.061, foot_z / 2.0), Vector3(4.0, 0.12, far * 2), walk)
	_box(Vector3(ox2 + 2.0, 0.061, foot_z / 2.0), Vector3(4.0, 0.12, far * 2), walk)


# --- Quarteirões ---

## Prédios com loja no térreo, sacadas e coisas no telhado; casas com telhado de duas águas,
## muro e portão; uma pracinha. Mais longe, só silhuetas.
func _blocks() -> void:
	var facades := [
		_facade(11, Color(0.09, 0.085, 0.08)),
		_facade(12, Color(0.07, 0.075, 0.085)),
		_facade(13, Color(0.1, 0.08, 0.07)),
		_facade(14, Color(0.075, 0.07, 0.065)),
		_facade(15, Color(0.11, 0.1, 0.085)),
	]
	var shops := [_shop_mat(1), _shop_mat(2), _shop_mat(3), _shop_mat(4)]
	var roof := _flat(Color(0.03, 0.03, 0.035))
	var tile_roof := _flat(Color(0.12, 0.05, 0.035))
	var wall_low := _flat(Color(0.12, 0.11, 0.1))
	var gate := _flat(Color(0.05, 0.05, 0.05))
	var concrete := _flat(Color(0.09, 0.09, 0.09))
	var rail := _flat(Color(0.04, 0.04, 0.045))
	var ac := _flat(Color(0.2, 0.2, 0.19))
	var edge_n := -4.0 - ROAD - 4.0
	var edge_s := foot_z + 4.0 + ROAD + 4.0
	var edge_w := -4.0 - ROAD - 4.0
	var edge_e := foot_x + 4.0 + ROAD + 4.0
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
		var yaw := atan2(out.x, out.z) # para girar peças que encaram a rua
		var t: float = side[3]
		while t < side[4]:
			var w := _rng.randf_range(9.0, 18.0)
			var kind := _rng.randf()
			var lot := base + along * (t + w / 2.0)
			if kind < 0.12 and not park_done:
				park_done = true
				_box(lot + out * 9.0 + Vector3(0, 0.05, 0), _sz(along, out, w, 0.1, 18.0), _flat(Color(0.03, 0.06, 0.035)))
				# caminho de terra e bancos
				_box(lot + out * 9.0 + Vector3(0, 0.07, 0), _sz(along, out, 1.6, 0.1, 18.0), _flat(Color(0.08, 0.07, 0.05)))
				for k in 3:
					var bp := lot + out * (4.0 + k * 5.0) + along * 1.6
					_ibox("banco", _flat(Color(0.12, 0.08, 0.05)), bp + Vector3(0, 0.45, 0), _sz(along, out, 0.45, 0.06, 1.6))
					_ibox("banco", _flat(Color(0.12, 0.08, 0.05)), bp + Vector3(0, 0.7, 0) + along * 0.2, _sz(along, out, 0.06, 0.4, 1.6))
				_parks.append([lot + out * 9.0, along, out, w])
			elif kind < 0.45:
				_house(lot, along, out, w, facades[_rng.randi() % facades.size()], tile_roof, wall_low, gate)
			else:
				_building(lot, along, out, w, yaw, facades[_rng.randi() % facades.size()], shops[_rng.randi() % shops.size()], roof, concrete, rail, ac)
			t += w + _rng.randf_range(0.5, 3.0)
	# silhuetas bem longe (a neblina quase apaga)
	for k in 24:
		var ang := float(k) / 24.0 * TAU
		var dist := _rng.randf_range(110.0, 150.0)
		var h := _rng.randf_range(15.0, 45.0)
		var c := Vector3(foot_x / 2.0, h / 2.0, foot_z / 2.0) + Vector3(cos(ang), 0, sin(ang)) * dist
		_box(c, Vector3(_rng.randf_range(12, 30), h, _rng.randf_range(12, 30)), facades[k % facades.size()])


func _house(lot: Vector3, along: Vector3, out: Vector3, w: float, facade: Material, tile_roof: Material, wall_low: Material, gate: Material) -> void:
	var h := _rng.randf_range(3.0, 5.5)
	var d := _rng.randf_range(8.0, 11.0)
	var c := lot + out * (3.5 + d / 2.0) + Vector3(0, h / 2.0, 0)
	_box(c, _sz(along, out, w - 1.6, h, d), facade)
	# telhado de duas águas (prisma), com a cumeeira paralela à rua
	var roof_h := _rng.randf_range(1.4, 2.2)
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(d + 0.8, roof_h, w - 1.0)
	mi.mesh = pm
	mi.material_override = tile_roof
	mi.position = c + Vector3(0, h / 2.0 + roof_h / 2.0, 0)
	mi.rotation.y = atan2(along.x, along.z) # o comprimento do prisma (z) vai ao longo da rua
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# muro com portão e pilares
	_box(lot + out * 0.4 + Vector3(0, 0.9, 0) - along * 1.0, _sz(along, out, w - 3.6, 1.8, 0.2), wall_low)
	_box(lot + along * (w / 2.0 - 1.4) + out * 0.4 + Vector3(0, 0.95, 0), _sz(along, out, 2.0, 1.9, 0.06), gate)
	for s in [-1.0, 1.0]:
		_ibox("pilar", wall_low, lot + along * (w / 2.0 - 1.4 + s * 1.1) + out * 0.4 + Vector3(0, 1.0, 0), Vector3(0.35, 2.0, 0.35))
	# luz acesa na varanda de algumas casas
	if _rng.randf() < 0.4:
		_ibox("luz_janela", _glow(Color(0.9, 0.7, 0.4)), c - out * (d / 2.0 + 0.02) + Vector3(0, h * 0.1, 0) + along * _rng.randf_range(-2, 2), _sz(along, out, 0.9, 1.1, 0.02))


func _building(lot: Vector3, along: Vector3, out: Vector3, w: float, yaw: float, facade: Material, shop: Material, roof: Material, concrete: Material, rail: Material, ac: Material) -> void:
	var floors := _rng.randi_range(3, 10)
	var h := floors * 2.7
	var d := _rng.randf_range(10.0, 16.0)
	var front := lot + out * 2.0 # fachada da frente (virada para a rua)
	var c := front + out * (d / 2.0) + Vector3(0, h / 2.0, 0)
	_box(c, _sz(along, out, w - 1.5, h, d), facade)
	# térreo: loja com porta de aço, um pouco para dentro, com marquise
	_box(front + out * 0.3 + Vector3(0, 1.6, 0), _sz(along, out, w - 1.6, 3.2, 0.62), shop)
	_ibox("marquise", concrete, front - out * 0.5 + Vector3(0, 3.25, 0), _sz(along, out, w - 1.5, 0.15, 1.4))
	# sacadas em alguns andares (laje + grade), viradas para a rua
	if _rng.randf() < 0.6:
		var cols := maxi(1, int((w - 2.0) / 4.0))
		for f in range(1, floors):
			for k in cols:
				if _rng.randf() < 0.75:
					var bp := front + along * (-(w - 2.0) / 2.0 + 2.0 + k * 4.0) - out * 0.6 + Vector3(0, f * 2.7, 0)
					_ibox("sacada", concrete, bp, _sz(along, out, 2.6, 0.15, 1.2))
					_ibox("grade", rail, bp - out * 0.58 + Vector3(0, 0.55, 0), _sz(along, out, 2.6, 0.95, 0.05))
	# aparelhos de ar-condicionado pendurados
	for k in _rng.randi_range(1, 4):
		var ap := front + along * _rng.randf_range(-w / 2.0 + 1.5, w / 2.0 - 1.5) - out * 0.25 + Vector3(0, 3.0 * _rng.randi_range(1, floors - 1) + 1.0, 0)
		_ibox("ar", ac, ap, _sz(along, out, 0.8, 0.5, 0.45))
	# platibanda, caixa d'água e antenas no telhado
	_box(c + Vector3(0, h / 2.0 + 0.4, 0), _sz(along, out, w - 1.3, 0.8, d + 0.2), roof)
	if _rng.randf() < 0.7:
		var tp := c + Vector3(0, h / 2.0 + 1.8, 0) + along * _rng.randf_range(-2, 2)
		_ibox("caixa_dagua", concrete, tp, Vector3(2.6, 2.0, 2.6))
		_ibox("caixa_dagua", roof, tp + Vector3(0, 1.1, 0), Vector3(2.8, 0.2, 2.8))
	for k in _rng.randi_range(0, 3):
		var ant := c + Vector3(0, h / 2.0 + 0.8, 0) + along * _rng.randf_range(-w / 3.0, w / 3.0) + out * _rng.randf_range(-d / 3.0, d / 3.0)
		_icyl("antena", rail, ant, ant + Vector3(0, _rng.randf_range(1.5, 3.5), 0), 0.03)


# --- Árvores, postes e fios ---

## Árvores de copa cheia (três bolas) nas calçadas e na praça; postes de concreto com
## lâmpada acesa, poça de luz no chão e fios de um poste ao outro.
func _trees_and_lights() -> void:
	var trunk_mat := _flat(Color(0.06, 0.045, 0.035))
	var leaf_mats := [_flat(Color(0.025, 0.05, 0.03)), _flat(Color(0.035, 0.06, 0.03)), _flat(Color(0.02, 0.045, 0.035))]
	var pole_mat := _flat(Color(0.12, 0.12, 0.12))
	var wire_mat := _flat(Color(0.01, 0.01, 0.01))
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
	# linhas de calçada: [começo, direção, para onde fica a rua, passo]
	var lines := [
		[Vector3(-30, 0, z0 + 1.0), Vector3(1, 0, 0), Vector3(0, 0, -1), foot_x + 60.0],
		[Vector3(-26, 0, z0 - ROAD - 1.0), Vector3(1, 0, 0), Vector3(0, 0, 1), foot_x + 60.0],
		[Vector3(-30, 0, z1 - 1.0), Vector3(1, 0, 0), Vector3(0, 0, 1), foot_x + 60.0],
		[Vector3(-26, 0, z1 + ROAD + 1.0), Vector3(1, 0, 0), Vector3(0, 0, -1), foot_x + 60.0],
		[Vector3(x0 + 1.0, 0, -24), Vector3(0, 0, 1), Vector3(-1, 0, 0), foot_z + 48.0],
		[Vector3(x0 - ROAD - 1.0, 0, -20), Vector3(0, 0, 1), Vector3(1, 0, 0), foot_z + 48.0],
		[Vector3(x1 - 1.0, 0, -24), Vector3(0, 0, 1), Vector3(1, 0, 0), foot_z + 48.0],
		[Vector3(x1 + ROAD + 1.0, 0, -20), Vector3(0, 0, 1), Vector3(-1, 0, 0), foot_z + 48.0],
	]
	for ln in lines:
		var start: Vector3 = ln[0]
		var dir: Vector3 = ln[1]
		var to_road: Vector3 = ln[2]
		var length: float = ln[3]
		var prev_top := Vector3.INF
		var s := 0.0
		var i := 0
		while s < length:
			var p := start + dir * s
			if i % 3 == 0:
				# poste de concreto com braço, lâmpada e cruzeta dos fios
				var h := 7.0
				_icyl("poste", pole_mat, p, p + Vector3(0, h, 0), 0.11)
				var arm_end := p + to_road * 1.6 + Vector3(0, h - 0.6, 0)
				_icyl("poste", pole_mat, p + Vector3(0, h - 0.4, 0), arm_end, 0.05)
				_ibox("cruzeta", pole_mat, p + Vector3(0, h - 0.15, 0), Vector3(absf(to_road.x) * 1.4 + 0.1, 0.1, absf(to_road.z) * 1.4 + 0.1))
				var on := _rng.randf() < 0.75 # alguns postes queimados
				_inst("lampada_on" if on else "lampada_off", _ball, lamp_on if on else lamp_off, Transform3D(Basis().scaled(Vector3(0.28, 0.13, 0.18)), arm_end - Vector3(0, 0.1, 0)))
				if on:
					_inst("poca", pool, pool_mat, Transform3D(Basis().scaled(Vector3(10, 1, 10)), Vector3(arm_end.x, 0.14, arm_end.z)))
				# fios (três, caídos no meio) até o poste anterior
				var top := p + Vector3(0, h - 0.1, 0)
				if prev_top != Vector3.INF:
					for k in 3:
						var off := to_road * (-0.6 + k * 0.6)
						_wire(wire_mat, prev_top + off, top + off, 0.9 + k * 0.1)
				prev_top = top
			elif _rng.randf() < 0.75:
				_tree(p - to_road * 0.3, trunk_mat, leaf_mats[i % 3], 1.0)
			i += 1
			s += 8.0
	for pk in _parks:
		var c: Vector3 = pk[0]
		var along: Vector3 = pk[1]
		var out: Vector3 = pk[2]
		var w: float = pk[3]
		for k in 8:
			var tp := c + along * _rng.randf_range(-w / 2.0 + 1.0, w / 2.0 - 1.0) + out * _rng.randf_range(-7.0, 7.0)
			_tree(tp, trunk_mat, leaf_mats[k % 3], 1.3)


func _tree(p: Vector3, trunk_mat: Material, leaf_mat: Material, size: float) -> void:
	var th := _rng.randf_range(1.8, 3.0) * size
	_icyl("tronco", trunk_mat, p, p + Vector3(0, th, 0), 0.15 * size)
	# galhos e copa: três bolas de folhas, uma maior no meio
	var top := p + Vector3(0, th, 0)
	var cr := _rng.randf_range(1.4, 2.2) * size
	_inst("copa", _ball, leaf_mat, Transform3D(Basis().scaled(Vector3(cr, cr * 0.85, cr)), top + Vector3(0, cr * 0.6, 0)))
	for k in 2:
		var ang := _rng.randf() * TAU
		var o := Vector3(cos(ang), 0, sin(ang)) * cr * 0.7
		var r := cr * _rng.randf_range(0.55, 0.75)
		_inst("copa", _ball, leaf_mat, Transform3D(Basis().scaled(Vector3(r, r * 0.8, r)), top + o + Vector3(0, cr * _rng.randf_range(0.2, 0.9), 0)))


## Fio entre dois postes, caindo no meio (quatro trechos retos).
func _wire(mat: Material, a: Vector3, b: Vector3, sag: float) -> void:
	var pts: Array[Vector3] = []
	for k in 5:
		var t := k / 4.0
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	for k in 4:
		_icyl("fio", mat, pts[k], pts[k + 1], 0.012)


# --- Coisas da rua ---

## Lixeiras, hidrantes, orelhão e ponto de ônibus.
func _street_furniture() -> void:
	var z0 := -4.0
	var z1 := foot_z + 4.0
	var x1 := foot_x + 4.0
	var bin := _flat(Color(0.05, 0.12, 0.06))
	var red := _flat(Color(0.25, 0.04, 0.03))
	var blue := _flat(Color(0.05, 0.12, 0.25))
	var glass := _flat(Color(0.06, 0.07, 0.09))
	for k in 10:
		var x := _rng.randf_range(-20.0, foot_x + 20.0)
		var z := z0 - ROAD - 0.8 if k % 2 == 0 else z1 + ROAD + 0.8
		_icyl("lixeira", bin, Vector3(x, 0.12, z), Vector3(x, 0.95, z), 0.28)
	for k in 6:
		var x := _rng.randf_range(-10.0, foot_x + 10.0)
		var z := z0 - ROAD - 0.5 if k % 2 == 0 else z1 + ROAD + 0.5
		_icyl("hidrante", red, Vector3(x, 0.12, z), Vector3(x, 0.8, z), 0.12)
	# orelhão (concha azul) e ponto de ônibus com cobertura
	var o := Vector3(foot_x * 0.3, 0.12, z1 + ROAD + 1.2)
	_icyl("poste", _flat(Color(0.12, 0.12, 0.12)), o, o + Vector3(0, 2.2, 0), 0.06)
	_inst("orelhao", _ball, blue, Transform3D(Basis().scaled(Vector3(0.55, 0.65, 0.5)), o + Vector3(0, 2.0, 0.25)))
	var bs := Vector3(x1 + ROAD + 2.0, 0.12, foot_z * 0.5)
	_ibox("ponto", glass, bs + Vector3(0.6, 1.25, 0), Vector3(0.06, 2.3, 3.6))
	_ibox("ponto", _flat(Color(0.1, 0.1, 0.1)), bs + Vector3(0.1, 2.45, 0), Vector3(1.6, 0.1, 3.8))
	_ibox("banco", _flat(Color(0.12, 0.08, 0.05)), bs + Vector3(0.35, 0.45, 0), Vector3(0.45, 0.06, 2.6))


## Carros parados na rua: carroceria, cabine com vidro, rodas, faróis e lanterna de trás.
func _cars() -> void:
	var colors := [Color(0.08, 0.08, 0.09), Color(0.14, 0.03, 0.03), Color(0.05, 0.07, 0.12), Color(0.13, 0.13, 0.12), Color(0.05, 0.09, 0.06)]
	var glass := _flat(Color(0.02, 0.025, 0.035))
	var tail := _glow(Color(0.6, 0.05, 0.03))
	var head := _flat(Color(0.3, 0.3, 0.28))
	var tire := _flat(Color(0.015, 0.015, 0.015))
	var z0 := -4.0
	var z1 := foot_z + 4.0
	var spots := []
	for k in 9:
		var x := _rng.randf_range(-20.0, foot_x + 20.0)
		if k % 2 == 0:
			spots.append([Vector3(x, 0, z0 - ROAD + 1.3), 0.0])
		else:
			spots.append([Vector3(x, 0, z1 + ROAD - 1.3), PI])
	spots.append([Vector3(-4.0 - ROAD + 1.3, 0, 14.0), PI / 2.0])
	spots.append([Vector3(foot_x + 4.0 + ROAD - 1.3, 0, 30.0), -PI / 2.0])
	for k in spots.size():
		var p: Vector3 = spots[k][0]
		var yaw: float = spots[k][1]
		var b := Basis(Vector3.UP, yaw)
		var body := _flat(colors[k % colors.size()])
		_ibox("carro_%d" % (k % colors.size()), body, p + Vector3(0, 0.6, 0), Vector3(4.2, 0.62, 1.78), yaw)
		_ibox("carro_%d" % (k % colors.size()), body, p + b * Vector3(-0.3, 1.1, 0), Vector3(2.3, 0.42, 1.6), yaw)
		_ibox("vidro", glass, p + b * Vector3(-0.3, 1.1, 0), Vector3(2.36, 0.32, 1.64), yaw)
		for xx in [-1.35, 1.3]:
			for zz in [-0.82, 0.82]:
				var wp := p + b * Vector3(xx, 0.33, zz)
				_icyl("pneu", tire, wp - b * Vector3(0, 0, 0.12), wp + b * Vector3(0, 0, 0.12), 0.33)
		for zz in [-0.6, 0.6]:
			_ibox("farol", head, p + b * Vector3(2.1, 0.7, zz), Vector3(0.04, 0.14, 0.3), yaw)
			_ibox("lanterna" if k % 3 == 0 else "farol", tail if k % 3 == 0 else head, p + b * Vector3(-2.11, 0.72, zz), Vector3(0.04, 0.12, 0.28), yaw)


## Lua cheia atrás da neblina.
func _make_moon() -> void:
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
		var mi := _box(s[0], s[1], mat, false)
		mi.visible = false
		_skirt.append(mi)


## Foto da Biblioteca 3D (ambientCG CC0 / imagens do jogo) escurecida para a noite, sem sombreamento.
func _photo(nome: String, meters: float, darken: float) -> StandardMaterial3D:
	var path := "res://assets/texturas/bib/%s.jpg" % nome
	if not ResourceLoader.exists(path):
		return null
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load(path)
	m.albedo_color = _moonlit(Color(darken, darken, darken))
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / meters
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static var _pastilha: Image

static func _pastilha_img() -> Image:
	if _pastilha == null:
		var path := "res://assets/texturas/bib/pastilha_fachada.jpg"
		if ResourceLoader.exists(path):
			var t: Texture2D = load(path)
			_pastilha = t.get_image()
			if _pastilha.is_compressed():
				_pastilha.decompress()
			_pastilha.resize(128, 128)
	return _pastilha
