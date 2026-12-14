extends RefCounted
## Detalhes da arquitetura do prédio (só visual: nada disso tem colisão nem muda o caminho do monstro).
## Rodapés e sancas em todas as paredes, vigas no teto com pilastras, canos e dutos,
## fiação com caixas de passagem, prumadas nos cantos, janelas tapadas com tábuas nas paredes
## de fora, quadros de luz e extintores nos corredores.
##
## Para a placa de vídeo simples: tudo vai em MultiMesh (poucas chamadas de desenho), dividido
## em pedaços do mapa (cada pedaço recebe só as lâmpadas de perto) e sem projetar sombra.
## Nenhuma peça fica no mesmo plano de outra (sem "listras" de z-fighting).

const CHUNK := Vector2(35.0, 21.0) # tamanho de cada pedaço do mapa, em metros
const OPEN := ".SLXPsmecgbfwFH12345" # quadrados que não são parede
const FLOOR := ".SLX" # chão livre (sem móvel encostado)

var w: Node3D
var cell: float
var wall_h: float
var groups := {} # "tipo|pedaço" -> [mesh, material, transforms]
var avoid: Array[Vector3] = [] # bilhetes e pichações: nada de detalhe na frente deles
var mats := {}


static func build(world: Node3D) -> void:
	var d = load("res://scripts/details.gd").new()
	d.w = world
	d.cell = world.CELL
	d.wall_h = world.WALL_H
	d._run()


func _run() -> void:
	for n in w.note_nodes:
		avoid.append(n.position)
	for g in w.level.find_children("Grafite*", "Label3D", true, false):
		avoid.append(g.position)
	_make_mats()
	_moldings()
	_beams()
	_pipes()
	_wiring()
	_risers()
	_windows()
	_panels()
	_switches()
	_pictures()
	_rugs()
	_debris()
	_cobwebs()
	_seventies()
	_curtains()
	_flush()


func _make_mats() -> void:
	var f: int = w.floor_idx % 3
	mats.base = _m(Color(0.09, 0.075, 0.06), 0.9)
	mats.crown = w._mat_ceiling
	mats.wall = w._mat_wall
	mats.beam = w._mat_ceiling
	mats.pipe = _m([Color(0.32, 0.22, 0.16), Color(0.3, 0.32, 0.3), Color(0.38, 0.2, 0.12)][f], 0.6, 0.5)
	mats.pipe2 = _m(Color(0.42, 0.4, 0.36), 0.5, 0.6)
	mats.duct = _m(Color(0.45, 0.46, 0.47), 0.45, 0.7)
	mats.wire = _m(Color(0.05, 0.05, 0.05), 0.8)
	mats.box = _m(Color(0.5, 0.49, 0.45), 0.7, 0.3)
	mats.wood = w._mat_wood
	mats.frame = _m(Color(0.13, 0.1, 0.08), 0.9)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.02, 0.025, 0.04)
	glow.emission_enabled = true
	glow.emission = Color(0.18, 0.24, 0.36) # luar entrando pelas frestas
	glow.emission_energy_multiplier = 0.6
	mats.glow = glow
	mats.plate = _m(Color(0.62, 0.6, 0.52), 0.6)
	mats.pframe = _m(Color(0.12, 0.08, 0.05), 0.7)
	mats.canvas0 = _m(Color(0.35, 0.3, 0.22), 0.9)
	mats.canvas1 = _m(Color(0.2, 0.25, 0.27), 0.9)
	mats.canvas2 = _m(Color(0.32, 0.2, 0.18), 0.9)
	mats.rug = _m([Color(0.3, 0.08, 0.06), Color(0.12, 0.14, 0.2), Color(0.22, 0.16, 0.08)][f], 1.0)
	mats.paper = _m(Color(0.62, 0.58, 0.48), 0.9)
	mats.curtain0 = _m(Color(0.32, 0.1, 0.08), 0.95)
	mats.curtain1 = _m(Color(0.45, 0.42, 0.34), 0.95)
	mats.rod = _m(Color(0.15, 0.13, 0.1), 0.5, 0.5)
	mats.web = _web_mat()


func _m(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


# --- Ajudantes ---

func _open(c: Vector2i) -> bool:
	return w.tile(c) in OPEN


func _free_floor(c: Vector2i) -> bool:
	return w.tile(c) in FLOOR


func _near_avoid(p: Vector3, dist: float) -> bool:
	for a in avoid:
		if Vector2(a.x - p.x, a.z - p.z).length() < dist:
			return true
	return false


## Caixa encostada numa parede: `center` no plano da parede, `n` aponta para dentro do cômodo.
## `size` = (ao longo da parede, altura, espessura); `off` = distância da parede até o meio da peça.
func _wall_box(kind: String, center: Vector3, n: Vector3, size: Vector3, off: float, tilt := 0.0) -> void:
	var along := Vector3.UP.cross(n).normalized()
	var b := Basis(along, Vector3.UP, n)
	if tilt != 0.0:
		b = b.rotated(n, tilt)
	b = b.scaled_local(size)
	_add(kind, Transform3D(b, center + n * off))


func _box_at(kind: String, center: Vector3, size: Vector3) -> void:
	_add(kind, Transform3D(Basis().scaled(size), center))


## Cilindro de `a` até `b` com raio `r`.
func _tube(kind: String, a: Vector3, b: Vector3, r: float) -> void:
	var dir := b - a
	var len := dir.length()
	if len < 0.01:
		return
	var y := dir / len
	var x := Vector3.UP if absf(y.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	_add(kind, Transform3D(Basis(x * r, y * len, z * r), (a + b) / 2.0))


func _add(kind: String, t: Transform3D) -> void:
	var ck := Vector2i(int(t.origin.x / CHUNK.x), int(t.origin.z / CHUNK.y))
	var key := "%s|%d,%d" % [kind, ck.x, ck.y]
	if not groups.has(key):
		groups[key] = [kind, []]
	groups[key][1].append(t)


func _flush() -> void:
	var box := BoxMesh.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	var shapes := {"base": box, "crown": box, "wall": box, "beam": box, "pipe": cyl, "pipe2": cyl, "duct": box,
		"wire": box, "box": box, "wood": box, "frame": box, "glow": box, "riser": cyl, "rod": cyl, "web": _web_quad()}
	for key in groups:
		var kind: String = groups[key][0]
		var list: Array = groups[key][1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = shapes.get(kind, box)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Detalhe_" + key.replace("|", "_").replace(",", "_")
		mi.multimesh = mm
		mi.material_override = mats["pipe" if kind == "riser" else kind]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.level.add_child(mi)


## Todas as faces de parede vistas de dentro: [quadrado, direção da parede]
func _faces() -> Array:
	var out := []
	for y in w.height:
		for x in w.width:
			var c := Vector2i(x, y)
			if not _open(c):
				continue
			for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				if w.tile(c + d) == "#":
					out.append([c, d])
	return out


func _face_center(c: Vector2i, d: Vector2i, y: float) -> Vector3:
	return w.cell_to_world(c) + Vector3(d.x, 0, d.y) * w.FACE + Vector3(0, y, 0)


## Quanto a face de parede (quadrado c, parede em d) passa (+) ou falta (-) da borda do
## quadrado no lado `side`: canto de dentro avança até a outra parede; ponta de parede acaba antes.
func _side_ext(c: Vector2i, d: Vector2i, side: Vector2i) -> float:
	if w.is_solid_tile(c + side):
		return w.INSET
	if not w.is_solid_tile(c + d + side):
		return -w.INSET
	return 0.0


# --- Peças ---

## Rodapé escuro e sanca clara em volta de todas as paredes (agora também nas paredes norte-sul).
func _moldings() -> void:
	for f in _faces():
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		var n := -Vector3(d.x, 0, d.y)
		var side := Vector2i(absi(d.y), absi(d.x))
		var e0 := _side_ext(c, d, -side)
		var e1 := _side_ext(c, d, side)
		var shift := Vector3(side.x, 0, side.y) * ((e1 - e0) / 2.0)
		var length := cell + e0 + e1
		_wall_box("base", _face_center(c, d, 0.07) + shift, n, Vector3(length + 0.02, 0.14, 0.03), 0.017)
		_wall_box("crown", _face_center(c, d, wall_h - 0.06) + shift, n, Vector3(length + 0.04, 0.12, 0.06), 0.032)


## Vigas de concreto atravessando o teto a cada 12 m, com pilastras onde encontram as paredes.
func _beams() -> void:
	var depth: float = w.height * cell
	for k in range(1, 6):
		var xb: int = k * 8
		var X := xb * cell
		_box_at("beam", Vector3(X, wall_h - 0.15, depth / 2.0), Vector3(0.36, 0.34, depth))
		for y in w.height:
			var a := Vector2i(xb - 1, y)
			var b := Vector2i(xb, y)
			if not (_free_floor(a) and _free_floor(b)):
				continue
			for dy in [-1, 1]:
				if w.tile(a + Vector2i(0, dy)) == "#" and w.tile(b + Vector2i(0, dy)) == "#" and not w.is_window(a + Vector2i(0, dy)) and not w.is_window(b + Vector2i(0, dy)):
					var center := Vector3(X, wall_h / 2.0, y * cell + cell / 2.0 + dy * w.FACE)
					if not _near_avoid(center, 0.9):
						_wall_box("wall", center, Vector3(0, 0, -dy), Vector3(0.5, wall_h, 0.12), 0.06)


## Canos (ou duto de ar, no escritório) correndo perto do teto, nas paredes norte e oeste de cada cômodo.
func _pipes() -> void:
	var f: int = w.floor_idx % 3
	for run in _runs(Vector2i(0, -1), 5) + _runs(Vector2i(-1, 0), 5):
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var n: Vector3 = run[2]
		if f == 1:
			# duto de ar retangular de chapa, com emendas
			var mid := (a + b) / 2.0 + n * 0.32 + Vector3(0, wall_h - 0.3, 0)
			var along := (b - a).normalized()
			var len := (b - a).length()
			var size := Vector3(absf(along.x) * len + absf(n.x) * 0.5, 0.3, absf(along.z) * len + absf(n.z) * 0.5)
			_box_at("duct", mid, size)
			var s := 0.0
			while s < len:
				var p := a + along * s + n * 0.32 + Vector3(0, wall_h - 0.3, 0)
				_box_at("pipe2", p, Vector3(absf(along.x) * 0.04 + absf(n.x) * 0.54, 0.34, absf(along.z) * 0.04 + absf(n.z) * 0.54))
				s += 1.2
		else:
			var r := 0.06 if f == 0 else 0.09
			var h := wall_h - 0.25
			_tube("pipe", a + n * 0.14 + Vector3(0, h, 0), b + n * 0.14 + Vector3(0, h, 0), r)
			_tube("pipe2", a + n * 0.3 + Vector3(0, h + 0.08, 0), b + n * 0.3 + Vector3(0, h + 0.08, 0), 0.035)
			# braçadeiras presas na parede
			var along := (b - a).normalized()
			var s := 0.6
			while s < (b - a).length():
				var p := a + along * s
				_box_at("pipe2", p + n * 0.17 + Vector3(0, h + 0.04, 0), Vector3(absf(along.x) * 0.04 + absf(n.x) * 0.34, 0.03, absf(along.z) * 0.04 + absf(n.z) * 0.34))
				s += 1.5


## Fiação aparente nas paredes sul e leste, com caixas de passagem.
func _wiring() -> void:
	for run in _runs(Vector2i(0, 1), 3) + _runs(Vector2i(1, 0), 3):
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var n: Vector3 = run[2]
		var h := wall_h - 0.5
		var along := (b - a).normalized()
		var len := (b - a).length()
		var mid := (a + b) / 2.0 + n * 0.03 + Vector3(0, h, 0)
		_box_at("wire", mid, Vector3(absf(along.x) * len + absf(n.x) * 0.03, 0.03, absf(along.z) * len + absf(n.z) * 0.03))
		var s := 2.25
		while s < len - 0.5:
			var p := a + along * s + Vector3(0, h, 0)
			_wall_box("box", p, n, Vector3(0.14, 0.14, 0.06), 0.04)
			s += 4.5


## Trechos seguidos de parede, todos do mesmo lado: [começo, fim, normal] (no chão, no plano da parede).
## Passa por cima de portas da mesma parede.
func _runs(d: Vector2i, min_len: int) -> Array:
	var out := []
	var horizontal := d.y != 0
	var lines: int = w.height if horizontal else w.width
	var span: int = w.width if horizontal else w.height
	for line in lines:
		var start := -1
		for i in span + 1:
			var c := Vector2i(i, line) if horizontal else Vector2i(line, i)
			var ok: bool = i < span and _open(c) and w.tile(c) != "S" and w.tile(c + d) in "#D"
			if ok and start < 0:
				start = i
			elif not ok and start >= 0:
				if i - start >= min_len:
					var c0 := Vector2i(start, line) if horizontal else Vector2i(line, start)
					var c1 := Vector2i(i - 1, line) if horizontal else Vector2i(line, i - 1)
					var dv := Vector3(d.x, 0, d.y)
					var along := Vector3(1, 0, 0) if horizontal else Vector3(0, 0, 1)
					var step := Vector2i(1, 0) if horizontal else Vector2i(0, 1)
					var a: Vector3 = w.cell_to_world(c0) + dv * w.FACE - along * (cell / 2.0 + _side_ext(c0, d, -step))
					var b: Vector3 = w.cell_to_world(c1) + dv * w.FACE + along * (cell / 2.0 + _side_ext(c1, d, step))
					out.append([a, b, -dv])
				start = -1
	return out


## Prumadas: canos subindo do chão ao teto em alguns cantos.
func _risers() -> void:
	for y in w.height:
		for x in w.width:
			var c := Vector2i(x, y)
			if not _free_floor(c) or w.tile(c) == "S" or (x * 3 + y * 5) % 7 != 0:
				continue
			if w.tile(c + Vector2i(0, -1)) == "#" and w.tile(c + Vector2i(-1, 0)) == "#":
				var p: Vector3 = w.cell_to_world(c) + Vector3(-w.FACE + 0.12, 0, -w.FACE + 0.12)
				if not _near_avoid(p, 0.8):
					_tube("pipe", p, p + Vector3(0, wall_h, 0), 0.055)


## Janelas de verdade nas paredes de fora: batente, peitoril e duas ou três tábuas pregadas,
## com frestas largas para ver o bairro lá fora.
func _windows() -> void:
	var bottom: float = w.WIN_BOTTOM
	var top: float = w.WIN_TOP
	var hh := top - bottom
	var mid_y := (bottom + top) / 2.0
	for f in _faces():
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		if not w.is_window(c + d):
			continue
		var n := -Vector3(d.x, 0, d.y)
		var center := _face_center(c, d, mid_y)
		var along := Vector3.UP.cross(n).normalized()
		# batente em volta do vão (por dentro)
		_wall_box("frame", center + Vector3(0, hh / 2.0 + 0.04, 0), n, Vector3(cell + 0.1, 0.08, 0.05), 0.025)
		_wall_box("frame", center - Vector3(0, hh / 2.0 + 0.03, 0), n, Vector3(cell + 0.16, 0.06, 0.18), 0.07) # peitoril
		for s in [-1.0, 1.0]:
			_wall_box("frame", center + along * s * (cell / 2.0 + 0.03), n, Vector3(0.08, hh + 0.12, 0.05), 0.025)
		# tábuas pregadas por fora do batente (variam de janela para janela)
		var kind := (c.x * 7 + c.y * 3) % 4
		var planks := [[-0.35, 0.06], [0.38, -0.04]]
		if kind == 1:
			planks = [[-0.42, 0.1], [0.05, -0.07], [0.45, 0.05]]
		elif kind == 2:
			planks = [[0.0, 0.62]] # uma tábua atravessada na diagonal
		elif kind == 3:
			planks = [[0.42, -0.08]] # quase toda aberta
		for pl in planks:
			var ln := cell + 0.2 if absf(pl[1]) < 0.3 else cell * 1.1
			_wall_box("wood", center + Vector3(0, pl[0], 0), n, Vector3(ln, 0.18, 0.03), 0.085, pl[1])


## Quadros de luz e extintores nos corredores (poucos, sempre nos mesmos lugares).
func _panels() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5150 + w.floor_idx
	var faces := _faces()
	var placed: Array[Vector3] = []
	var tries := 0
	while placed.size() < 8 and tries < 400:
		tries += 1
		var f: Array = faces[r.randi() % faces.size()]
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		if not _free_floor(c) or w.tile(c) in "SX" or w.is_window(c + d):
			continue
		var center := _face_center(c, d, 0.0)
		if _near_avoid(center, 1.5):
			continue
		var far := true
		for p in placed:
			if p.distance_to(center) < 6.0:
				far = false
		if not far:
			continue
		placed.append(center)
		avoid.append(center)
		var n := -Vector3(d.x, 0, d.y)
		if placed.size() % 2 == 0:
			# quadro de luz cinza, com o tubo dos fios subindo até a fiação
			_wall_box("box", center + Vector3(0, 1.55, 0), n, Vector3(0.38, 0.5, 0.1), 0.06)
			_wall_box("wire", center + Vector3(0, 2.15, 0), n, Vector3(0.04, 0.7, 0.04), 0.03)
		else:
			# extintor vermelho com a placa em cima
			var ext := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.08
			cm.bottom_radius = 0.09
			cm.height = 0.5
			cm.radial_segments = 10
			ext.mesh = cm
			var red := _m(Color(0.55, 0.06, 0.04), 0.5)
			ext.material_override = red
			ext.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ext.position = center + n * 0.13 + Vector3(0, 0.75, 0)
			w.level.add_child(ext)
			var sign := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.22, 0.3, 0.01)
			sign.mesh = sm
			sign.material_override = red
			sign.position = center + n * 0.012 + Vector3(0, 1.4, 0)
			sign.basis = Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n)
			w.level.add_child(sign)


# --- Detalhes de dentro dos cômodos ---

func _web_quad() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	return q


## Teia de aranha desenhada numa textura pequena (fios saindo do canto e anéis).
func _web_mat() -> StandardMaterial3D:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for k in 7:
		var ang := k / 6.0 * PI / 2.0
		for s in size:
			var x := int(cos(ang) * s)
			var y := int(sin(ang) * s)
			if x < size and y < size:
				img.set_pixel(x, y, Color(0.8, 0.8, 0.78, 0.55))
	for ring in [12, 22, 33, 45, 58]:
		for a in 90:
			var ang := a / 89.0 * PI / 2.0
			var rr: float = ring + sin(a * 0.7) * 1.5
			var x := int(cos(ang) * rr)
			var y := int(sin(ang) * rr)
			if x < size and y < size:
				img.set_pixel(x, y, Color(0.8, 0.8, 0.78, 0.4))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


## Interruptor ao lado de cada porta (dos dois lados) e tomadas baixas espalhadas pelas paredes.
func _switches() -> void:
	for y in w.height:
		for x in w.width:
			var c := Vector2i(x, y)
			if w.tile(c) != "D":
				continue
			for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if not w.tile(c + d) in OPEN:
					continue
				var n := Vector3(d.x, 0, d.y)
				var perp := Vector3(-n.z, 0, n.x)
				var center: Vector3 = w.cell_to_world(c) + n * (w.WALL_T / 2.0) + perp * 0.62 + Vector3(0, 1.15, 0)
				_wall_box("plate", center, n, Vector3(0.08, 0.12, 0.015), 0.008)
	var k := 0
	for f in _faces():
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		if not _free_floor(c) or w.is_window(c + d) or w.tile(c) == "S":
			continue
		k += 1
		if (c.x * 7 + c.y * 13 + k) % 9 != 0:
			continue
		var center := _face_center(c, d, 0.32)
		if _near_avoid(center, 0.6):
			continue
		_wall_box("plate", center, -Vector3(d.x, 0, d.y), Vector3(0.08, 0.08, 0.015), 0.008)


## Quadros velhos nas paredes dos cômodos (não nos corredores), alguns tortos.
func _pictures() -> void:
	if w.floor_idx % 3 == 1:
		return # no escritório, quadros de aviso entram nos quadros de luz
	var r := RandomNumberGenerator.new()
	r.seed = 909 + w.floor_idx
	for f in _faces():
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		if not _free_floor(c) or w.is_window(c + d) or w.tile(c) in "SX":
			continue
		if not _in_room(c) or r.randf() > 0.07:
			continue
		var center := _face_center(c, d, 1.6)
		if _near_avoid(center, 1.2):
			continue
		avoid.append(center)
		var n := -Vector3(d.x, 0, d.y)
		var tilt := r.randf_range(-0.12, 0.12) if r.randf() < 0.4 else 0.0
		var big := r.randf() < 0.4
		var sz := Vector2(0.7, 0.5) if big else Vector2(0.4, 0.5)
		_wall_box("pframe", center, n, Vector3(sz.x, sz.y, 0.04), 0.022, tilt)
		_wall_box("canvas%d" % (r.randi() % 3), center, n, Vector3(sz.x - 0.08, sz.y - 0.08, 0.01), 0.045, tilt)


## Um quadrado é "cômodo" se não for corredor: tem móvel por perto ou não forma uma faixa estreita.
func _in_room(c: Vector2i) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if w.tile(c + Vector2i(dx, dy)) in "PsmecgbfwHF":
				return true
	return false


## Tapete embaixo de cada mesa de sala (no escritório não).
func _rugs() -> void:
	if w.floor_idx % 3 == 1:
		return
	for y in w.height:
		for x in w.width:
			var c := Vector2i(x, y)
			if w.tile(c) != "m" or w.tile(c + Vector2i(1, 0)) == "m" or w.tile(c - Vector2i(1, 0)) == "m":
				continue
			_box_at("rug", w.cell_to_world(c) + Vector3(0, 0.006, 0), Vector3(2.2, 0.012, 1.7))


## Papéis, jornais velhos e cartas espalhados pelo chão.
func _debris() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 313 + w.floor_idx
	for y in w.height:
		for x in w.width:
			var c := Vector2i(x, y)
			if not w.tile(c) in ".L" or r.randf() > 0.12:
				continue
			for k in r.randi_range(1, 3):
				var p: Vector3 = w.cell_to_world(c) + Vector3(r.randf_range(-0.6, 0.6), 0.003 + k * 0.002, r.randf_range(-0.6, 0.6))
				var b := Basis(Vector3.UP, r.randf() * TAU).rotated(Vector3.RIGHT, r.randf_range(-0.03, 0.03))
				_add("paper", Transform3D(b.scaled_local(Vector3(r.randf_range(0.18, 0.32), 0.002, r.randf_range(0.22, 0.4))), p))


## Teias de aranha nos cantos do teto.
func _cobwebs() -> void:
	for y in w.height:
		for x in w.width:
			var c := Vector2i(x, y)
			if not _open(c) or (x * 5 + y * 11) % 6 != 0:
				continue
			for d in [[Vector2i(0, -1), Vector2i(-1, 0)], [Vector2i(0, -1), Vector2i(1, 0)], [Vector2i(0, 1), Vector2i(-1, 0)], [Vector2i(0, 1), Vector2i(1, 0)]]:
				var a: Vector2i = d[0]
				var b: Vector2i = d[1]
				if w.tile(c + a) == "#" and w.tile(c + b) == "#":
					var corner: Vector3 = w.cell_to_world(c) + Vector3(b.x, 0, a.y) * w.FACE + Vector3(0, wall_h, 0)
					# quadrado inclinado de 45 graus ligando as duas paredes e o teto
					var inward := -Vector3(b.x, 0, a.y).normalized()
					var size := 0.8
					var center := corner + inward * size * 0.35 - Vector3(0, size * 0.35, 0)
					var face := (inward + Vector3.UP).normalized()
					var side := Vector3(b.x, 0, -a.y).normalized().cross(Vector3.UP).normalized()
					var up := face.cross(side).normalized()
					_add("web", Transform3D(Basis(side * size, up * size, face), center))
					break


## Prédio brasileiro dos anos 70: pastilhas e cobogó nas paredes do corredor, área de serviço
## com tanque e varal, e vestígios de quem morava (nomes, calendário parado, brinquedos).
func _seventies() -> void:
	mats.pastilha = w._photo_mat("pastilha_fachada", 2.5)
	mats.cobogo = _m(Color(0.62, 0.36, 0.24), 0.9)
	mats.hole = _m(Color(0.02, 0.02, 0.025), 1.0)
	mats.cement = _m(Color(0.42, 0.41, 0.38), 0.95)
	mats.cloth = _m(Color(0.5, 0.48, 0.42), 1.0)
	mats.toy = _m(Color(0.55, 0.12, 0.1), 0.6)
	var n := 0
	var service := 0
	for f in _faces():
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		if not _free_floor(c) or w.is_window(c + d) or w.tile(c) == "S" or w.tile(c + d) != "#":
			continue
		var normal := -Vector3(d.x, 0, d.y)
		var along := Vector3.UP.cross(normal).normalized()
		var base := _face_center(c, d, 0.0)
		if _near_avoid(base, 1.2):
			continue
		n += 1
		if not _in_room(c):
			# corredor: faixa de pastilha até a meia parede em trechos alternados
			if posmod(c.x + c.y, 8) < 3:
				_wall_box("pastilha", base + Vector3(0, 0.62, 0), normal, Vector3(cell * 0.98, 0.96, 0.012), 0.012)
			if n % 29 == 0:
				_cobogo(base + Vector3(0, 1.75, 0), normal, along)
		elif n % 61 == 0 and service < 3:
			service += 1
			_wash_corner(base, normal, along)
		elif n % 47 == 0:
			# brinquedos esquecidos
			for k in 3:
				var p: Vector3 = base + normal * (0.25 + 0.12 * k) + along * (k - 1) * 0.22
				_box_at("toy" if k != 1 else "wood", p + Vector3(0, 0.05, 0), Vector3(0.1, 0.1, 0.1))
	_memories()


## Painel de cobogó: moldura de blocos vazados (fundo escuro).
func _cobogo(center: Vector3, n: Vector3, along: Vector3) -> void:
	_wall_box("hole", center, n, Vector3(0.62, 0.62, 0.01), 0.008)
	for k in 4:
		var o := -0.3 + 0.2 * k
		_wall_box("cobogo", center + along * o, n, Vector3(0.035, 0.63, 0.06), 0.035)
		_wall_box("cobogo", center + Vector3(0, o, 0), n, Vector3(0.63, 0.035, 0.06), 0.035)


## Área de serviço: tanque de cimento, torneira e varal com roupa.
func _wash_corner(base: Vector3, n: Vector3, along: Vector3) -> void:
	w._solid(base + n * 0.2 + Vector3(0, 0.47, 0), Vector3(0.62, 0.94, 0.62) if absf(n.x) + absf(n.z) == 0.0 else Vector3(0.4 + 0.22 * absf(n.z), 0.94, 0.4 + 0.22 * absf(n.x))) # o tanque tem corpo
	_wall_box("cement", base + Vector3(0, 0.78, 0), n, Vector3(0.62, 0.3, 0.4), 0.2)
	_wall_box("hole", base + Vector3(0, 0.935, 0), n, Vector3(0.5, 0.012, 0.28), 0.2)
	for s in [-0.22, 0.22]:
		_wall_box("cement", base + along * s + Vector3(0, 0.32, 0), n, Vector3(0.08, 0.64, 0.3), 0.15)
	_wall_box("rod", base + Vector3(0, 1.12, 0), n, Vector3(0.03, 0.2, 0.08), 0.06)
	_wall_box("wire", base + Vector3(0, 1.95, 0), n, Vector3(1.0, 0.012, 0.012), 0.16)
	for k in 3:
		_wall_box("cloth" if k != 1 else "canvas1", base + along * (-0.32 + 0.32 * k) + Vector3(0, 1.68 - 0.03 * k, 0), n, Vector3(0.24, 0.5 - 0.06 * k, 0.012), 0.16, 0.05 * (k - 1))


## Nomes nas portas, calendário parado, relógio e recorte de jornal.
func _memories() -> void:
	var names := ["Seu Antenor", "Dona Lourdes", "Fam. Prado", "Sr. Nogueira", "Dona Zuleica", "Otávio - zeladoria"]
	var texts := ["MARÇO 1979\n  D S T Q Q S S\n  . . . . 1 2 3", "03:00\nrelógio parado", "SÍNDICA NEGA\nDESAPARECIMENTOS", "Fui pra casa da minha filha.\nDesculpa a bagunça."]
	var placed := 0
	var door := 0
	for f in _faces():
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		if not _free_floor(c) or w.is_window(c + d) or w.tile(c) == "S":
			continue
		var n := -Vector3(d.x, 0, d.y)
		var along := Vector3.UP.cross(n).normalized()
		var base := _face_center(c, d, 0.0)
		var side := Vector2i(int(round(along.x)), int(round(along.z)))
		if w.tile(c + side + d) == "D" and not _in_room(c) and door < names.size() and w.tile(c + d) == "#":
			_label(names[(door + w.floor_idx) % names.size()], base + along * 0.3 + n * 0.02 + Vector3(0, 1.5, 0), n, 22, Color(0.85, 0.75, 0.45))
			door += 1
		elif _in_room(c) and placed < texts.size() and w.tile(c + d) == "#" and (c.x * 5 + c.y * 3) % 11 == 0 and not _near_avoid(base, 1.5):
			_wall_box("paper", base + Vector3(0, 1.45, 0), n, Vector3(0.52, 0.32, 0.006), 0.008)
			_label(texts[placed], base + n * 0.016 + Vector3(0, 1.45, 0), n, 16, Color(0.12, 0.08, 0.06))
			placed += 1


func _label(text: String, pos: Vector3, n: Vector3, size: int, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0025
	l.outline_size = 0
	l.modulate = color
	l.position = pos
	l.rotation.y = atan2(n.x, n.z)
	l.visibility_range_end = 12.0
	w.level.add_child(l)


## Cortinas rasgadas nas janelas dos cômodos, com o varão em cima.
func _curtains() -> void:
	var bottom: float = w.WIN_BOTTOM
	var top: float = w.WIN_TOP
	for f in _faces():
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		if not w.is_window(c + d) or not _in_room(c):
			continue
		var n := -Vector3(d.x, 0, d.y)
		var along := Vector3.UP.cross(n).normalized()
		var center := _face_center(c, d, 0.0)
		var kind := "curtain%d" % ((c.x + c.y) % 2)
		_tube("rod", center + n * 0.12 + Vector3(0, top + 0.18, 0) - along * 0.95, center + n * 0.12 + Vector3(0, top + 0.18, 0) + along * 0.95, 0.015)
		for s in [-1.0, 1.0]:
			var length: float = (top + 0.15) - (bottom - 0.25) - (0.5 if (c.x * 3 + c.y + int(s)) % 3 == 0 else 0.0)
			var cp: Vector3 = center + n * 0.12 + along * s * 0.72 + Vector3(0, top + 0.15 - length / 2.0, 0)
			_wall_box(kind, cp, n, Vector3(0.42, length, 0.03), 0.0, s * 0.04)
