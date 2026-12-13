extends SceneTree
## Gera as texturas do prédio (parede, piso e teto) em assets/texturas/.
## Uso: Godot --headless --path . -s tools/make_textures.gd
## Tudo é feito por código (ruído), sem baixar nada. Cada textura cobre 3 m x 3 m do mundo.

const SIZE := 1024
const OUT := "res://assets/texturas/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_wall()
	_floor()
	_ceiling()
	print("texturas prontas em ", OUT)
	quit(0)


func _noise(seed: int, freq: float, octaves := 4) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	return n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)


func _v(img: Image, x: int, y: int) -> float:
	return img.get_pixel(posmod(x, SIZE), posmod(y, SIZE)).r


## Parede de corredor de prédio antigo: reboco pintado, barra escura até 1,1 m,
## tinta descascando, manchas de umidade descendo do teto e sujeira perto do chão.
func _wall() -> void:
	var grain := _noise(11, 0.09, 3)
	var mottle := _noise(12, 0.006, 5)
	var chip := _noise(13, 0.008, 6)
	var damp := _noise(14, 0.004, 4)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(SIZE * SIZE)
	var paint := Color(0.86, 0.82, 0.72)
	var lower := Color(0.52, 0.47, 0.4)
	var concrete := Color(0.55, 0.53, 0.5)
	var barra_y := int(SIZE * (1.0 - 1.1 / 3.0)) # 1,1 m do chão (a imagem vai do teto ao chão)
	for y in SIZE:
		var t := float(y) / SIZE # 0 = teto, 1 = chão
		for x in SIZE:
			var g := _v(grain, x, y)
			var m := _v(mottle, x, y)
			var c := _v(chip, x, y)
			var h := 0.5 + (g - 0.5) * 0.25
			var col := paint if y < barra_y else lower
			# filete de tinta escura separando a barra
			if absi(y - barra_y) <= 3:
				col = Color(0.3, 0.26, 0.22)
				h += 0.08
			col = col * (0.85 + 0.3 * m)
			# tinta descascando: aparece o reboco cinza, mais fundo
			var chip_amt := smoothstep(0.8, 0.83, c + (m - 0.5) * 0.12)
			if chip_amt > 0.0:
				col = col.lerp(concrete * (0.8 + 0.4 * g), chip_amt)
				h -= 0.25 * chip_amt
			# umidade: manchas que escorrem do teto (fracas, irregulares)
			var d := _v(damp, x, int(y * 0.35))
			var wet := smoothstep(0.62, 0.8, d) * (1.0 - t * 1.3)
			if wet > 0.0:
				col = col.lerp(Color(0.45, 0.4, 0.3), clampf(wet, 0.0, 0.45))
			# sujeira de anos perto do chão
			col = col * (1.0 - 0.45 * smoothstep(0.82, 1.0, t) * (0.6 + 0.4 * m))
			col = col * (0.93 + 0.14 * g)
			albedo.set_pixel(x, y, Color(clampf(col.r, 0, 1), clampf(col.g, 0, 1), clampf(col.b, 0, 1)))
			height[y * SIZE + x] = h
	albedo.save_png(OUT + "parede_cor.png")
	_normal_from(height, 2.5).save_png(OUT + "parede_normal.png")


## Piso de granilite com rejunte a cada 37,5 cm, gasto e manchado.
func _floor() -> void:
	var grain := _noise(21, 0.35, 2)
	var mottle := _noise(22, 0.008, 5)
	var stain := _noise(23, 0.005, 4)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(SIZE * SIZE)
	var tile := SIZE / 8 # 8 placas por 3 m = 37,5 cm
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var shades := []
	for i in 64:
		shades.append(r.randf_range(0.88, 1.08))
	for y in SIZE:
		for x in SIZE:
			var g := _v(grain, x, y)
			var m := _v(mottle, x, y)
			var s := _v(stain, x, y)
			var tx := x % tile
			var ty := y % tile
			var grout := tx < 3 or ty < 3
			var shade: float = shades[(y / tile) * 8 + (x / tile)]
			var col := Color(0.62, 0.6, 0.56) * shade * (0.85 + 0.3 * m)
			# pedrinhas do granilite
			if g > 0.72:
				col = col * 0.55
			elif g < 0.22:
				col = col * 1.15
			var h := 0.6
			if grout:
				col = Color(0.22, 0.2, 0.18)
				h = 0.2
			col = col.lerp(Color(0.2, 0.17, 0.13), smoothstep(0.6, 0.85, s) * 0.6)
			albedo.set_pixel(x, y, Color(clampf(col.r, 0, 1), clampf(col.g, 0, 1), clampf(col.b, 0, 1)))
			height[y * SIZE + x] = h + (g - 0.5) * 0.05
	albedo.save_png(OUT + "piso_cor.png")
	_normal_from(height, 3.0).save_png(OUT + "piso_normal.png")


## Teto de laje rebocada com manchas de infiltração.
func _ceiling() -> void:
	var grain := _noise(31, 0.08, 3)
	var mottle := _noise(32, 0.007, 5)
	var damp := _noise(33, 0.004, 4)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var g := _v(grain, x, y)
			var m := _v(mottle, x, y)
			var d := _v(damp, x, y)
			var col := Color(0.8, 0.78, 0.72) * (0.85 + 0.25 * m) * (0.94 + 0.12 * g)
			var ring := smoothstep(0.6, 0.66, d) - smoothstep(0.66, 0.7, d) * 0.5
			col = col.lerp(Color(0.42, 0.35, 0.24), clampf(ring, 0.0, 1.0) * 0.6)
			albedo.set_pixel(x, y, Color(clampf(col.r, 0, 1), clampf(col.g, 0, 1), clampf(col.b, 0, 1)))
	albedo.save_png(OUT + "teto_cor.png")


func _normal_from(h: PackedFloat32Array, strength: float) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var l := h[y * SIZE + posmod(x - 1, SIZE)]
			var rr := h[y * SIZE + posmod(x + 1, SIZE)]
			var u := h[posmod(y - 1, SIZE) * SIZE + x]
			var dn := h[posmod(y + 1, SIZE) * SIZE + x]
			var n := Vector3((l - rr) * strength, (u - dn) * strength, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return img
