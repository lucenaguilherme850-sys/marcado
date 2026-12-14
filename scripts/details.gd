extends RefCounted
## Detalhes da arquitetura do prédio (só visual: nada disso tem colisão nem muda o caminho do monstro).
## Rodapés e sancas em todas as paredes, vigas no teto com pilastras, canos e dutos,
## fiação com caixas de passagem, prumadas nos cantos, janelas tapadas com tábuas nas paredes
## de fora, quadros de luz e extintores nos corredores.
##
## Para a placa de vídeo simples: tudo vai em MultiMesh (poucas chamadas de desenho), dividido
## em pedaços do mapa (cada pedaço recebe só as lâmpadas de perto) e sem projetar sombra.
## Nenhuma peça fica no mesmo plano de outra (sem "listras" de z-fighting).

const CHUNK := Vector2(18.0, 13.5) # tamanho de cada pedaço do mapa, em metros
const OPEN := ".SLXPsmecgbFH" # quadrados que não são parede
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
	_flush()


func _make_mats() -> void:
	var f: int = w.floor_idx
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
		"wire": box, "box": box, "wood": box, "frame": box, "glow": box, "riser": cyl}
	for key in groups:
		var kind: String = groups[key][0]
		var list: Array = groups[key][1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = shapes[kind]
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
	return w.cell_to_world(c) + Vector3(d.x, 0, d.y) * (cell / 2.0) + Vector3(0, y, 0)


# --- Peças ---

## Rodapé escuro e sanca clara em volta de todas as paredes (agora também nas paredes norte-sul).
func _moldings() -> void:
	for f in _faces():
		var c: Vector2i = f[0]
		var d: Vector2i = f[1]
		var n := -Vector3(d.x, 0, d.y)
		_wall_box("base", _face_center(c, d, 0.07), n, Vector3(cell + 0.06, 0.14, 0.03), 0.017)
		_wall_box("crown", _face_center(c, d, wall_h - 0.06), n, Vector3(cell + 0.1, 0.12, 0.06), 0.032)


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
					var center := Vector3(X, wall_h / 2.0, y * cell + cell / 2.0 + dy * cell / 2.0)
					if not _near_avoid(center, 0.9):
						_wall_box("wall", center, Vector3(0, 0, -dy), Vector3(0.5, wall_h, 0.12), 0.06)


## Canos (ou duto de ar, no escritório) correndo perto do teto, nas paredes norte e oeste de cada cômodo.
func _pipes() -> void:
	var f: int = w.floor_idx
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
					var a: Vector3 = w.cell_to_world(c0) + dv * (cell / 2.0) - along * (cell / 2.0)
					var b: Vector3 = w.cell_to_world(c1) + dv * (cell / 2.0) + along * (cell / 2.0)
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
				var p: Vector3 = w.cell_to_world(c) + Vector3(-cell / 2.0 + 0.12, 0, -cell / 2.0 + 0.12)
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
