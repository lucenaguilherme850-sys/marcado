extends SceneTree
## Desenha os 3 andares do Edifício Santa Luzia e escreve scripts/floors.gd.
## Uso: Godot --headless --path . -s tools/make_floors.gd
##
## Todos os andares têm o mesmo "esqueleto" de prédio: o elevador de carga no lado leste,
## a escada lacrada ao lado dele e um corredor em volta. O que muda é o que tem em cada andar:
##   1º andar: apartamentos (sala + quarto) e quitinetes, com o saguão de entrada no oeste.
##   2º andar: escritório da administração (salão com mesas, salas de reunião, arquivo, copa).
##   Último andar: a cobertura da síndica, o salão de festas, a casa de máquinas e o depósito.
##
## Legenda do mapa (cada letra é um quadrado de 1,5 m):
##   # parede  . chão  S saguão  G portão  D porta  E elevador  X área do elevador  T escada lacrada
##   L lâmpada  F caixa (pode ter fusível)  H armário (esconderijo)
##   s sofá  b cama  m mesa (com cadeiras)  e estante  c caixas  g geladeira  P móvel qualquer
##   f cozinha (pia e fogão)  w banheiro (vaso e pia)
##   1 a 5 estação de tarefa em equipe (andares 4 a 6)
##   Z fresta na parede (passa de lado)  B buraco na parede (passa agachado)  K cama elétrica
## Os móveis ficam encostados na parede mais próxima, virados para dentro do cômodo.

const W := 46
const H := 27
const WALKABLE := ".SGDXL"

var g: Array = []


func _initialize() -> void:
	var maps := [_floor1(), _floor2(), _floor3(), _floor4(), _floor5(), _floor6()]
	var starts := [Vector2i(40, 7), Vector2i(2, 2), Vector2i(3, 3), Vector2i(3, 23), Vector2i(2, 13), Vector2i(2, 24)]
	for i in 6:
		maps[i] = _kitchens_baths(maps[i])
	var ok := true
	for i in 6:
		ok = _check(i, maps[i], starts[i]) and ok
	if not ok:
		print("ERRO: algum andar ficou com problema, nada foi escrito")
		quit(1)
		return
	var out := FileAccess.open("res://scripts/floors.gd", FileAccess.WRITE)
	out.store_string(_template() % maps)
	out.close()
	print("scripts/floors.gd escrito")
	quit(0)


## Troca metade das geladeiras (g) por pia com fogão (f). Regra fixa, então o mapa sai sempre igual.
func _kitchens_baths(text: String) -> String:
	var rows := text.split("\n")
	var gi := 0
	for y in rows.size():
		var r: String = rows[y]
		for x in r.length():
			var ch := r[x]
			if ch == "g":
				if gi % 2 == 0:
					r = r.substr(0, x) + "f" + r.substr(x + 1)
				gi += 1
		rows[y] = r
	return "\n".join(rows)


# --- Ferramentas de desenho ---

func _blank() -> void:
	g = []
	for y in H:
		var row := []
		row.resize(W)
		row.fill("#")
		g.append(row)


func _rect(x0: int, y0: int, x1: int, y1: int, ch := ".") -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			g[y][x] = ch


func _put(cells: Array, ch: String) -> void:
	for c in cells:
		g[c.y][c.x] = ch


func _at(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= W or y >= H:
		return "#"
	return g[y][x]


## Esqueleto comum: elevador de carga (leste) e a escada lacrada ao lado.
func _core() -> void:
	_rect(42, 6, 44, 20)
	_rect(43, 12, 44, 14, "X")
	_rect(45, 12, 45, 14, "E")
	g[6][45] = "T"


## Mobília de um cômodo: cada letra vai para um quadrado encostado na parede,
## longe da frente das portas e espalhado pelo cômodo. "m" (mesa) vai para o meio.
func _furnish(x0: int, y0: int, x1: int, y1: int, items: String, light := true) -> void:
	var edge: Array[Vector2i] = []
	# volta no sentido horário pelas bordas do cômodo
	for x in range(x0, x1 + 1):
		edge.append(Vector2i(x, y0))
	for y in range(y0 + 1, y1 + 1):
		edge.append(Vector2i(x1, y))
	for x in range(x1 - 1, x0 - 1, -1):
		edge.append(Vector2i(x, y1))
	for y in range(y1 - 1, y0, -1):
		edge.append(Vector2i(x0, y))
	var free: Array[Vector2i] = []
	for c in edge:
		if _at(c.x, c.y) != ".":
			continue
		var near_door := false
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _at(c.x + d.x, c.y + d.y) == "D":
				near_door = true
		if not near_door:
			free.append(c)
	var wall_items := items.replace("m", "")
	var n := wall_items.length()
	var used := {}
	for k in n:
		if free.is_empty():
			break
		var idx := int(float(k) * free.size() / n) % free.size()
		while used.has(idx):
			idx = (idx + 1) % free.size()
		used[idx] = true
		var c: Vector2i = free[idx]
		g[c.y][c.x] = wall_items[k]
	var cx := (x0 + x1) / 2
	var cy := (y0 + y1) / 2
	if "m" in items and x1 - x0 >= 2 and y1 - y0 >= 2:
		g[cy][cx] = "m"
	if light:
		for c in [Vector2i(cx + 1, cy), Vector2i(cx, cy + 1), Vector2i(cx - 1, cy), Vector2i(cx, cy - 1)]:
			if _at(c.x, c.y) == ".":
				g[c.y][c.x] = "L"
				break


func _lights(cells: Array) -> void:
	for c in cells:
		if _at(c.x, c.y) == ".":
			g[c.y][c.x] = "L"


func _text() -> String:
	var lines: PackedStringArray = []
	for row in g:
		lines.append("".join(PackedStringArray(row)))
	return "\n".join(lines)


# --- 1º andar: apartamentos ---

func _floor1() -> String:
	_blank()
	_core()
	# saguão de entrada com o portão
	_rect(1, 10, 6, 16, "S")
	_put([Vector2i(7, 12), Vector2i(7, 13), Vector2i(7, 14)], "G")
	# corredores em anel + corredor do meio
	_rect(8, 6, 44, 7)
	_rect(8, 19, 44, 20)
	_rect(8, 6, 9, 20)
	_rect(25, 8, 26, 18)
	# apartamentos do lado norte (linhas 1-4) e do lado sul (linhas 22-25): sala + quarto
	for side in [[1, 4, 5, 3], [22, 25, 21, 23]]:
		var y0: int = side[0]
		var y1: int = side[1]
		var front: int = side[2] # parede com a porta de entrada
		var inner: int = side[3] # linha da porta entre sala e quarto
		# apto 1: quarto 1-4 | sala 6-10
		_rect(1, y0, 4, y1); _rect(6, y0, 10, y1); g[inner][5] = "D"; g[front][8] = "D"
		# apto 2: sala 12-17 | quarto 19-21
		_rect(12, y0, 17, y1); _rect(19, y0, 21, y1); g[inner][18] = "D"; g[front][14] = "D"
		# apto 3: sala 23-28 | quarto 30-32
		_rect(23, y0, 28, y1); _rect(30, y0, 32, y1); g[inner][29] = "D"; g[front][24] = "D"
		# apto 4: sala 34-37 | quarto 39-41
		_rect(34, y0, 37, y1); _rect(39, y0, 41, y1); g[inner][38] = "D"; g[front][36] = "D"
		_kitchen_bath(15, y0, y1, inner)
		_kitchen_bath(26, y0, y1, inner)
		_furnish(1, y0, 4, y1, "bHF")
		_furnish(6, y0, 10, y1, "sgem")
		_furnish(12, y0, 14, y1, "se")
		_furnish(19, y0, 21, y1, "bH", false)
		_furnish(23, y0, 25, y1, "sF")
		_furnish(30, y0, 32, y1, "bH", false)
		_furnish(34, y0, 37, y1, "sem")
		_furnish(39, y0, 41, y1, "bHF", false)
	# quitinetes no miolo (um cômodo só), com a porta para o corredor
	var kit := [[11, 16, 9, 12, 13, 8], [18, 23, 9, 12, 20, 8], [28, 33, 9, 12, 30, 8], [35, 40, 9, 12, 37, 8],
		[11, 16, 14, 17, 13, 18], [18, 23, 14, 17, 20, 18], [28, 33, 14, 17, 30, 18], [35, 40, 14, 17, 37, 18]]
	var kit_items := ["bsHF", "bemc", "bgHs", "bcF", "beHF", "bsgm", "bHcs", "beF"]
	for i in kit.size():
		var k: Array = kit[i]
		_rect(k[0], k[2], k[1], k[3])
		g[k[5]][k[4]] = "D"
	for i in kit.size():
		var k: Array = kit[i]
		_furnish(k[0], k[2], k[1], k[3], kit_items[i])
	# lâmpadas dos corredores
	_lights([Vector2i(12, 6), Vector2i(20, 7), Vector2i(28, 6), Vector2i(36, 7), Vector2i(12, 20), Vector2i(20, 19),
		Vector2i(28, 20), Vector2i(36, 19), Vector2i(8, 9), Vector2i(9, 16), Vector2i(26, 13), Vector2i(42, 9), Vector2i(42, 17)])
	_place_bed(37, 10) # cama elétrica numa quitinete
	_add_gaps(5)
	return _text()


## Cozinha e banheiro fechados no canto de uma sala: parede em x, banheiro (uma fileira) longe
## da porta do quarto e cozinha (duas fileiras) passando para o quarto.
func _kitchen_bath(x: int, y0: int, y1: int, inner: int) -> void:
	var north := y0 < 10
	var bath := y0 if north else y1
	var mid := y0 + 1 if north else y1 - 1
	var far := y1 if north else y0 # fileira da cozinha com os móveis
	_rect(x, y0, x, y1, "#")
	_rect(x + 1, mid, x + 2, mid, "#")
	g[bath][x] = "D"
	g[inner][x] = "D"
	g[bath][x + 2] = "w"
	g[far][x + 1] = "g"
	g[far][x + 2] = "f"


# --- 2º andar: escritório da administração ---

func _floor2() -> String:
	_blank()
	_core()
	_rect(2, 6, 44, 7)
	_rect(2, 19, 44, 20)
	_rect(2, 6, 3, 20)
	# salas do lado norte: diretoria, reunião, contabilidade, arquivo
	_rect(1, 1, 10, 4); g[5][6] = "D"
	_rect(12, 1, 21, 4); g[5][16] = "D"
	_rect(23, 1, 32, 4); g[5][27] = "D"
	_rect(34, 1, 44, 4); g[5][38] = "D"
	_furnish(1, 1, 10, 4, "esHFem")
	_furnish(12, 1, 21, 4, "ecH", false)
	for x in range(14, 19): g[2][x] = "m" # mesa comprida de reunião
	g[3][16] = "L"
	_furnish(23, 1, 32, 4, "eHFcem")
	_furnish(34, 1, 44, 4, "eeeeFeHc")
	_offices()
	# salas do lado sul: copa, almoxarifado, quadro de força, depósito
	_rect(1, 22, 10, 25); g[21][6] = "D"
	_rect(12, 22, 21, 25); g[21][16] = "D"
	_rect(23, 22, 32, 25); g[21][27] = "D"
	_rect(34, 22, 44, 25); g[21][38] = "D"
	_furnish(1, 22, 10, 25, "ggcHm")
	_furnish(12, 22, 21, 25, "eceFcH")
	_furnish(23, 22, 32, 25, "FeFcH")
	_furnish(34, 22, 44, 25, "ccHceFc")
	_lights([Vector2i(8, 6), Vector2i(20, 7), Vector2i(30, 6), Vector2i(38, 7), Vector2i(8, 20), Vector2i(22, 19),
		Vector2i(32, 20), Vector2i(2, 13), Vector2i(43, 9), Vector2i(43, 17)])
	_place_bed(16, 23) # cama elétrica no almoxarifado
	_add_gaps(5)
	return _text()


## Miolo do 2º andar: oito salas com divisórias e um corredor interno (linha 13).
func _offices() -> void:
	var rooms := [[5, 12], [14, 21], [23, 30], [32, 40]]
	_rect(5, 13, 40, 13)
	_put([Vector2i(4, 13), Vector2i(41, 13)], "D")
	var north := ["esmm", "mmee", "meHm", "ssFm"]
	var south := ["eeFe", "mHme", "ccFm", "mmeH"]
	for i in 4:
		var r: Array = rooms[i]
		var door: int = (r[0] + r[1]) / 2
		_rect(r[0], 9, r[1], 11)
		_rect(r[0], 15, r[1], 17)
		g[12][door] = "D"
		g[14][door] = "D"
		_furnish(r[0], 9, r[1], 11, north[i])
		_furnish(r[0], 15, r[1], 17, south[i])
	# duas salas também abrem direto para o corredor de fora
	_put([Vector2i(12, 8), Vector2i(32, 8), Vector2i(12, 18), Vector2i(32, 18)], "D")
	_lights([Vector2i(9, 13), Vector2i(20, 13), Vector2i(30, 13), Vector2i(37, 13)])


# --- Andares 4 a 6: tarefas em equipe (estações marcadas com números) ---

func _flip(text: String) -> String:
	var rows := text.split("\n")
	rows.reverse()
	return "\n".join(rows)


func _load_text(text: String) -> void:
	g = []
	for line in text.split("\n"):
		var row := []
		for x in line.length():
			row.append(line[x])
		g.append(row)


## Põe a estação no chão livre mais perto de `at`, sem tapar porta.
func _station(ch: String, at: Vector2i) -> void:
	for radius in range(0, 8):
		for y in range(at.y - radius, at.y + radius + 1):
			for x in range(at.x - radius, at.x + radius + 1):
				if _at(x, y) != "." and _at(x, y) != "L":
					continue
				var free := true
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if _at(x + d.x, y + d.y) in "DXTEZB12345":
						free = false
				if free:
					g[y][x] = ch
					return
	print("sem lugar para a estação ", ch)


func _floor4() -> String: # casa de bombas
	_load_text(_flip(_floor3()))
	_station("1", Vector2i(37, 13)) # manômetro
	_station("2", Vector2i(31, 13)) # bomba
	_station("3", Vector2i(34, 10)) # purga
	return _text()


func _floor5() -> String: # a escada lacrada
	_load_text(_floor1().replace("S", ".").replace("G", "."))
	_station("1", Vector2i(43, 8)) # marreta A
	_station("2", Vector2i(43, 10)) # marreta B
	_station("3", Vector2i(43, 6)) # pé de cabra
	return _text()


func _floor6() -> String: # sala de relés
	_load_text(_flip(_floor2()))
	_station("1", Vector2i(6, 3))
	_station("2", Vector2i(38, 3))
	_station("3", Vector2i(6, 23))
	_station("4", Vector2i(38, 23))
	_station("5", Vector2i(22, 13)) # quadro de avisos com o código
	return _text()


# --- Último andar: cobertura da síndica, salão de festas, casa de máquinas ---

func _floor3() -> String:
	_blank()
	_core()
	# hall do andar: corredores em volta do salão de festas
	_rect(24, 6, 44, 7)
	_rect(24, 19, 44, 20)
	_rect(24, 6, 25, 20)
	# casa de máquinas (norte) e depósito/lavanderia (sul)
	_rect(26, 1, 41, 4); g[5][33] = "D"
	_furnish(26, 1, 41, 4, "ccFeFcHcF")
	_rect(26, 22, 41, 25); g[21][33] = "D"
	_furnish(26, 22, 41, 25, "eecHcFce")
	# salão de festas no meio
	_rect(27, 9, 40, 17); _put([Vector2i(30, 8), Vector2i(37, 18), Vector2i(26, 13)], "D")
	for c in [Vector2i(30, 11), Vector2i(34, 11), Vector2i(30, 15), Vector2i(34, 15), Vector2i(38, 13)]:
		g[c.y][c.x] = "m"
	_furnish(27, 9, 40, 17, "ssHFcsH")
	# cobertura da síndica (oeste): corredor interno, quarto, sala, quarto 2, escritório e cozinha
	_rect(1, 12, 22, 13) # corredor interno
	g[13][23] = "D" # porta de entrada
	_rect(1, 1, 10, 10); g[11][6] = "D" # quarto da síndica
	_rect(12, 1, 22, 10); g[11][17] = "D"; g[6][23] = "D" # sala, com saída para o hall
	_rect(1, 15, 7, 25); g[14][4] = "D" # quarto de hóspedes
	_rect(9, 15, 15, 25); g[14][12] = "D" # escritório
	_rect(17, 15, 22, 25); g[14][19] = "D"; g[20][23] = "D" # cozinha, com porta de serviço
	_furnish(1, 1, 10, 10, "bHeFs")
	_furnish(12, 1, 22, 10, "sseHcm")
	g[7][17] = "m"
	_furnish(1, 15, 7, 25, "bHcF")
	_furnish(9, 15, 15, 25, "eeFHcm")
	_furnish(17, 15, 22, 25, "ggFcHm")
	_lights([Vector2i(5, 12), Vector2i(14, 13), Vector2i(21, 12), Vector2i(30, 6), Vector2i(38, 7), Vector2i(30, 20),
		Vector2i(38, 19), Vector2i(24, 13), Vector2i(43, 9), Vector2i(43, 17)])
	_place_bed(12, 17) # cama elétrica no escritório da síndica
	_add_gaps(5)
	return _text()


# --- Conferência ---

func _check(i: int, text: String, start: Vector2i) -> bool:
	var rows := text.split("\n")
	var grid: Array = []
	for r in rows:
		grid.append(r)
	var ok := rows.size() == H
	for r in rows:
		ok = ok and r.length() == W
	var reach := {}
	var q: Array[Vector2i] = [Vector2i(43, 13)]
	reach[q[0]] = true
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= W or n.y >= H or reach.has(n):
				continue
			if rows[n.y][n.x] in WALKABLE:
				reach[n] = true
				q.append(n)
	var counts := {}
	for y in H:
		for x in W:
			var ch: String = rows[y][x]
			counts[ch] = counts.get(ch, 0) + 1
			if ch in WALKABLE and not reach.has(Vector2i(x, y)):
				print("andar %d: chão sem acesso em %d,%d (%s)" % [i + 1, x, y, ch])
				ok = false
			if ch in "FH12345":
				var any := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if reach.has(Vector2i(x, y) + d):
						any = true
				if not any:
					print("andar %d: %s sem acesso em %d,%d" % [i + 1, ch, x, y])
					ok = false
	if not reach.has(start):
		print("andar %d: monstro nasce fora do mapa" % (i + 1))
		ok = false
	print("andar %d: caixas F=%d armários H=%d portas D=%d lâmpadas L=%d  %s" % [i + 1, counts.get("F", 0), counts.get("H", 0), counts.get("D", 0), counts.get("L", 0), "OK" if ok else "COM PROBLEMA"])
	print(text)
	return ok


func _template() -> String:
	return '''extends RefCounted
## Os andares do prédio. Gerado por tools/make_floors.gd (rode de novo depois de mudar o desenho lá).
## Legenda: # parede  . chão  S saguão  G portão  D porta  E elevador  X área do elevador
##          F caixa de fusível  H armário  L lâmpada  T escada lacrada com tijolos
##          s sofá  b cama  m mesa  e estante  c caixas  g geladeira  P móvel qualquer
##          Z fresta (passa de lado)  B buraco (passa agachado)  K cama elétrica

const FLOORS := [
	{
		"name": "1º ANDAR", "label": "FUSÍVEIS", "item": "fusível", "fuses": 5, "notes": 5,
		"monster_start": Vector2i(40, 7), "dead_lights": 0.15,
		"wall": Color(0.46, 0.44, 0.38), "floor": Color(0.24, 0.22, 0.2), "ceiling": Color(0.3, 0.29, 0.27), "light": Color(1.0, 0.82, 0.6), "fog": 0.035,
		"map": """
%s
""",
	},
	{
		"name": "2º ANDAR", "label": "DISJUNTORES", "item": "disjuntor", "fuses": 4, "notes": 4,
		"monster_start": Vector2i(2, 2), "dead_lights": 0.3,
		"wall": Color(0.36, 0.42, 0.38), "floor": Color(0.17, 0.2, 0.19), "ceiling": Color(0.26, 0.29, 0.28), "light": Color(0.82, 0.95, 0.85), "fog": 0.042,
		"map": """
%s
""",
	},
	{
		"name": "3º ANDAR", "label": "FUSÍVEIS-MESTRES", "item": "fusível-mestre", "fuses": 3, "notes": 4,
		"monster_start": Vector2i(3, 3), "dead_lights": 0.45,
		"wall": Color(0.43, 0.33, 0.29), "floor": Color(0.26, 0.18, 0.12), "ceiling": Color(0.24, 0.2, 0.18), "light": Color(1.0, 0.68, 0.42), "fog": 0.05,
		"map": """
%s
""",
	},
	{
		"name": "CASA DE BOMBAS", "label": "PRESSÃO", "item": "nível de água", "fuses": 3, "notes": 3, "task": "bombas",
		"monster_start": Vector2i(3, 23), "dead_lights": 0.4,
		"wall": Color(0.36, 0.42, 0.38), "floor": Color(0.17, 0.2, 0.19), "ceiling": Color(0.26, 0.29, 0.28), "light": Color(0.75, 0.88, 1.0), "fog": 0.06,
		"map": """
%s
""",
	},
	{
		"name": "ESCADA LACRADA", "label": "TIJOLOS", "item": "fileira de tijolos", "fuses": 3, "notes": 3, "task": "escada",
		"monster_start": Vector2i(2, 13), "dead_lights": 0.45,
		"wall": Color(0.46, 0.44, 0.38), "floor": Color(0.24, 0.22, 0.2), "ceiling": Color(0.3, 0.29, 0.27), "light": Color(1.0, 0.72, 0.5), "fog": 0.055,
		"map": """
%s
""",
	},
	{
		"name": "SALA DE RELÉS", "label": "CIRCUITOS", "item": "circuito", "fuses": 2, "notes": 3, "task": "reles",
		"monster_start": Vector2i(2, 24), "dead_lights": 0.45,
		"wall": Color(0.43, 0.33, 0.29), "floor": Color(0.26, 0.18, 0.12), "ceiling": Color(0.24, 0.2, 0.18), "light": Color(0.85, 0.7, 1.0), "fog": 0.055,
		"map": """
%s
""",
	},
]
'''


# --- Frestas e buracos na parede (atalhos que só os jogadores usam) ---

## Escolhe paredes finas entre dois chãos que, a pé, ficam longe um do outro: vira uma fresta
## ("Z", passa de lado) ou um buraco embaixo ("B", passa agachado). O monstro não passa por elas.
func _add_gaps(count: int) -> void:
	var cands := []
	for y in range(2, H - 2):
		for x in range(2, W - 3):
			if g[y][x] != "#":
				continue
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var a: Vector2i = Vector2i(x, y) + d
				var b: Vector2i = Vector2i(x, y) - d
				var p: Vector2i = Vector2i(d.y, d.x)
				if not (_at(a.x, a.y) in ".L" and _at(b.x, b.y) in ".L"):
					continue
				if _at(x + p.x, y + p.y) != "#" or _at(x - p.x, y - p.y) != "#":
					continue
				var dist: int = _walk_dist(a, b)
				if dist > 9:
					cands.append([dist, Vector2i(x, y)])
	cands.sort_custom(func(u, v): return u[0] > v[0])
	var picked: Array[Vector2i] = []
	for cd in cands:
		if picked.size() >= count:
			break
		var c: Vector2i = cd[1]
		var ok := true
		for q in picked:
			if absi(q.x - c.x) + absi(q.y - c.y) < 9:
				ok = false
		if ok:
			picked.append(c)
	for i in picked.size():
		g[picked[i].y][picked[i].x] = "Z" if i % 2 == 0 else "B"


func _walk_dist(a: Vector2i, b: Vector2i) -> int:
	var dist := {a: 0}
	var q: Array[Vector2i] = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == b:
			return dist[c]
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if dist.has(n) or not _at(n.x, n.y) in WALKABLE:
				continue
			dist[n] = dist[c] + 1
			q.append(n)
	return 999


## Cama elétrica ("K"): no meio de um cômodo, com chão livre em volta para chegar com o rato.
func _place_bed(x: int, y: int) -> void:
	g[y][x] = "K"
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not _at(x + d.x, y + d.y) in ".L#D":
			g[y + d.y][x + d.x] = "."
