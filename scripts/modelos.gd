extends RefCounted
## Modelos 3D opcionais (gerados no Hyper3D) que ficam em res://assets/modelos/.
## Se o arquivo existir, o jogo usa o modelo; se não existir, continua com as peças feitas por código.

const PASTA := "res://assets/modelos/"

static var _cache: Dictionary = {}


static func existe(nome: String) -> bool:
	return ResourceLoader.exists(PASTA + nome + ".glb")


## Cria o modelo já ajustado para caber em `tamanho` (largura, altura, profundidade),
## com a base no chão (y = 0) e centrado em x/z. Devolve null se o arquivo não existir.
## `girar` gira o modelo em graus no eixo Y antes de medir (os modelos do Hyper3D olham para +Z).
static func criar(nome: String, tamanho: Vector3, girar := 0.0, esticar := false) -> Node3D:
	if not existe(nome):
		return null
	var cena: PackedScene = _cache.get(nome)
	if cena == null:
		cena = load(PASTA + nome + ".glb")
		_cache[nome] = cena
	if cena == null:
		return null
	var modelo: Node3D = cena.instantiate()
	var suporte := Node3D.new()
	suporte.name = "Modelo_" + nome
	suporte.add_child(modelo)
	modelo.rotation.y = deg_to_rad(girar)
	var caixa := _medir(modelo, Transform3D(Basis(Vector3.UP, deg_to_rad(girar)), Vector3.ZERO))
	if caixa.size.x <= 0.0001 or caixa.size.y <= 0.0001:
		return suporte
	var escala := Vector3.ONE
	if esticar:
		escala = Vector3(tamanho.x / caixa.size.x, tamanho.y / caixa.size.y, tamanho.z / maxf(caixa.size.z, 0.0001))
	else:
		var s := minf(minf(tamanho.x / caixa.size.x, tamanho.y / caixa.size.y), tamanho.z / maxf(caixa.size.z, 0.0001))
		escala = Vector3(s, s, s)
	# escala nos eixos do suporte (depois de girar): antes, ao esticar um modelo girado, a escala ia
	# para os eixos errados e a porta ficava fina como uma tábua no meio do vão
	modelo.basis = Basis.from_scale(escala) * Basis(Vector3.UP, deg_to_rad(girar))
	var centro := caixa.get_center()
	modelo.position = Vector3(-centro.x * escala.x, -caixa.position.y * escala.y, -centro.z * escala.z)
	return suporte


## Primeiro AnimationPlayer dentro do modelo (para o monstro com esqueleto).
static func animador(no: Node) -> AnimationPlayer:
	if no is AnimationPlayer:
		return no
	for filho in no.get_children():
		var a := animador(filho)
		if a:
			return a
	return null


static func _medir(no: Node, xf: Transform3D) -> AABB:
	var caixa := AABB()
	var primeiro := true
	var pilha: Array = [[no, xf]]
	while not pilha.is_empty():
		var par: Array = pilha.pop_back()
		var n: Node = par[0]
		var t: Transform3D = par[1]
		if n is MeshInstance3D and n.mesh:
			var c: AABB = t * n.mesh.get_aabb()
			if primeiro:
				caixa = c
				primeiro = false
			else:
				caixa = caixa.merge(c)
		for f in n.get_children():
			var ft: Transform3D = t
			if f is Node3D:
				ft = t * f.transform
			pilha.append([f, ft])
	return caixa
