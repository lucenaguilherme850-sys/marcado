extends Node3D
## Tarefas em equipe dos andares 4 a 6. O anfitrião decide tudo; os outros só mandam "apertei"
## e "soltei" e recebem o estado para mostrar na tela. Cada etapa pronta conta como um "item"
## do andar, então o elevador, o monstro e o HUD funcionam como nos outros andares.
##
## Casa de bombas: um lê o manômetro (só ele vê o número), um bombeia, um purga; o quarto vigia.
## Escada: um segura o pé de cabra e dois marretam alternados (A, B, A, B).
## Relés: cada um cuida de um painel, alguém lê o código no quadro, e os quatro seguram juntos.

const ROLES := {"bombas": 3, "escada": 3, "reles": 4} # quantos precisam segurar ao mesmo tempo
const LATCH := 15.0 # com pouca gente, a estação solta continua valendo por este tempo
const ZONE := Vector2(55.0, 65.0) # faixa certa de pressão
const HOLD_SECONDS := 12.0 # tempo na faixa para fechar uma etapa das bombas
const HITS := 6 # marretadas certas por fileira de tijolos
const TAP := 0.4 # toque mais curto que isto troca o valor do painel

var world: Node3D
var kind := "" # "" = andar sem tarefa
var stations: Dictionary = {} # número -> posição
var holders: Dictionary = {} # número -> {peer: segundos segurando}
var latched: Dictionary = {} # número -> segundos que ainda vale
var pressure := 30.0
var progress := 0.0 # 0..1 da etapa atual
var hits := 0
var last_hammer := 0
var values: Array = [0, 0, 0, 0]
var code: Array = [1, 2, 3, 4]
var stage := 0
var _sync := 0.0
var _noise := 0.0
var _all_held := 0.0
var _rng := RandomNumberGenerator.new()


## Chamado quando um andar é montado (em todos os computadores).
func setup(floor_data: Dictionary) -> void:
	kind = floor_data.get("task", "")
	stations.clear()
	reset()


func reset() -> void:
	holders.clear()
	latched.clear()
	pressure = 30.0
	progress = 0.0
	hits = 0
	last_hammer = 0
	values = [0, 0, 0, 0]
	stage = 0
	_all_held = 0.0
	_new_code()


func _new_code() -> void:
	_rng.randomize()
	code = []
	for k in 4:
		code.append(_rng.randi_range(1, 4))


## Peça visível de uma estação (número do mapa).
func make_station(n: int, p: Vector3) -> void:
	stations[n] = p
	var names := {
		"bombas": ["MANÔMETRO", "BOMBA", "PURGA"],
		"escada": ["MARRETA A", "MARRETA B", "PÉ DE CABRA"],
		"reles": ["PAINEL 1", "PAINEL 2", "PAINEL 3", "PAINEL 4", "QUADRO DE AVISOS"],
	}
	var body: StaticBody3D = world._solid(p + Vector3(0, 0.55, 0), Vector3(0.55, 1.1, 0.4))
	var metal: StandardMaterial3D = world._mat([Color(0.2, 0.32, 0.38), Color(0.36, 0.26, 0.16), Color(0.3, 0.32, 0.28)][["bombas", "escada", "reles"].find(kind)])
	metal.metallic = 0.4
	world._deco(body, Vector3.ZERO, Vector3(0.55, 1.1, 0.4), metal)
	for side in [-1.0, 1.0]:
		world._deco(body, Vector3(0, 0.3, side * 0.21), Vector3(0.34, 0.24, 0.02), world._mat_linen)
		world._deco(body, Vector3(0.12, -0.05, side * 0.23), Vector3(0.06, 0.2, 0.05), world._mat_baseboard)
	var sign := Label3D.new()
	sign.text = names[kind][n - 1]
	sign.font_size = 34
	sign.pixel_size = 0.004
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.modulate = Color(0.95, 0.85, 0.45, 0.9)
	sign.position = p + Vector3(0, 1.4, 0)
	world.level.add_child(sign)
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("station", n)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.75, 1.3, 0.6)
	cs.shape = bs
	area.add_child(cs)
	area.position = p + Vector3(0, 0.65, 0)
	world.level.add_child(area)


## Texto que aparece para quem está olhando ou segurando a estação.
func prompt(n: int, key: String, holding: bool) -> String:
	var total: int = world.fuse_count
	var etapa := "etapa %d/%d" % [mini(stage + 1, total), total]
	if stage >= total:
		return "Tarefa concluída. Corram para o elevador!"
	match kind:
		"bombas":
			var bar := "  %s %d%%" % [etapa, int(progress * 100.0)]
			if n == 1:
				return "Ponteiro: %d (certo: %d a %d)%s" % [int(pressure), int(ZONE.x), int(ZONE.y), bar] if holding else "%s  segurar: ler o manômetro" % key
			var what := "bombear" if n == 2 else "purgar (soltar pressão)"
			return "%s...%s" % [what.capitalize(), bar] if holding else "%s  segurar: %s" % [key, what]
		"escada":
			var info := "  %s, %d/%d marretadas" % [etapa, hits, HITS]
			if n == 3:
				return "Segurando o pé de cabra" + info if holding else "%s  segurar o pé de cabra" % key
			return "%s  marretar (alternem A e B)%s" % [key, info]
		"reles":
			if n == 5:
				return "Código: %d - %d - %d - %d" % code if holding else "%s  segurar: ler o quadro" % key
			return "Painel %d: %s  |  %s toque troca, segure junto com os outros para ligar" % [n, str(values[n - 1]) if values[n - 1] > 0 else "-", key]
	return ""


## Jogadores que ainda podem agir (rato não conta).
func _alive() -> int:
	var n := 0
	for pl in world.players_root.get_children():
		if not pl.is_rat:
			n += 1
	return n


func active(n: int) -> bool:
	return not holders.get(n, {}).is_empty() or latched.get(n, 0.0) > 0.0


@rpc("any_peer", "call_local", "reliable")
func press(n: int) -> void:
	if not _can_act() or not stations.has(n):
		return
	var peer := multiplayer.get_remote_sender_id()
	peer = peer if peer != 0 else 1
	var p: Node3D = world.get_player(peer)
	if p == null or p.is_rat or p.global_position.distance_to(stations[n]) > 3.0:
		return
	_release_all(peer) # uma estação por vez
	if not holders.has(n):
		holders[n] = {}
	holders[n][peer] = 0.0
	latched.erase(n)
	if kind == "escada" and n != 3:
		_hammer(n)


@rpc("any_peer", "call_local", "reliable")
func release() -> void:
	if not _can_act():
		return
	var peer := multiplayer.get_remote_sender_id()
	_release_all(peer if peer != 0 else 1)


func _release_all(peer: int) -> void:
	for n in holders.keys():
		if not holders[n].has(peer):
			continue
		var held: float = holders[n][peer]
		holders[n].erase(peer)
		if kind == "reles" and n <= 4 and held < TAP:
			values[n - 1] = values[n - 1] % 4 + 1
		elif holders[n].is_empty() and _alive() < ROLES[kind]:
			latched[n] = LATCH


func _can_act() -> bool:
	return world._is_host() and kind != "" and world.round_running and world.ended == "" and stage < world.fuse_count


func _hammer(n: int) -> void:
	var loud := 14.0 + hits * 2.0
	if not active(3) or n == last_hammer:
		hits = maxi(hits - 1, 0)
		world.make_noise(stations[n], loud + 10.0)
		world._announce.rpc("Fora do ritmo! O tijolo voltou para o lugar." if active(3) else "Sem o pé de cabra o tijolo não sai!")
		return
	last_hammer = n
	hits += 1
	world.make_noise(stations[n], loud)
	if hits >= HITS:
		hits = 0
		last_hammer = 0
		_stage_done()


func _stage_done() -> void:
	progress = 0.0
	var done := stage
	stage += 1
	if kind == "reles":
		values = [0, 0, 0, 0]
		_new_code()
	world._item_done(done, "A equipe fechou uma etapa")


func _process(delta: float) -> void:
	if world == null or kind == "" or not multiplayer.has_multiplayer_peer() or not _can_act():
		return
	for n in holders.keys():
		for peer in holders[n].keys():
			var p: Node3D = world.get_player(peer)
			if p == null or p.is_rat or p.global_position.distance_to(stations[n]) > 3.0:
				holders[n].erase(peer)
			else:
				holders[n][peer] += delta
	for n in latched.keys():
		latched[n] -= delta
		if latched[n] <= 0.0:
			latched.erase(n)
	_noise -= delta
	if kind == "bombas":
		_tick_pumps(delta)
	elif kind == "reles":
		_tick_relays(delta)
	elif kind == "escada" and not active(3) and hits > 0:
		hits = 0 # soltaram o pé de cabra: a fileira volta
		world._announce.rpc("O pé de cabra soltou e os tijolos voltaram!")
	_sync -= delta
	if _sync <= 0.0 and stage < world.fuse_count:
		_sync = 0.25
		_state.rpc(pressure, progress, hits, values, code, stage)


func _tick_pumps(delta: float) -> void:
	var rate := -1.5 # vazamento
	if active(2):
		rate += 7.0
		if _noise <= 0.0:
			_noise = 2.0
			world.make_noise(stations[2], 18.0)
	if active(3):
		rate -= 9.0
	pressure = clampf(pressure + rate * delta, 0.0, 100.0)
	if pressure > 92.0:
		pressure = 30.0
		progress = 0.0
		world.make_noise(stations[2], 40.0)
		world._announce.rpc("A caixa d'água estourou! Comecem a etapa de novo.")
	elif active(1) and pressure >= ZONE.x and pressure <= ZONE.y:
		progress += delta / HOLD_SECONDS
		if progress >= 1.0:
			_stage_done()


func _tick_relays(delta: float) -> void:
	var held := 0
	for n in [1, 2, 3, 4]:
		if latched.get(n, 0.0) > 0.0:
			held += 1
			continue
		for t in holders.get(n, {}).values():
			if t >= TAP:
				held += 1
				break
	if held < 4:
		_all_held = 0.0
		return
	_all_held += delta
	if _all_held < 1.0:
		return
	_all_held = 0.0
	holders.clear()
	latched.clear()
	if values == code:
		_stage_done()
	else:
		values = [0, 0, 0, 0]
		world.make_noise(stations[1], 45.0)
		world._announce.rpc("Código errado! O alarme disparou.")


@rpc("authority", "call_remote", "unreliable")
func _state(p: float, pr: float, h: int, v: Array, c: Array, s: int) -> void:
	pressure = p
	progress = pr
	hits = h
	values = v
	code = c
	stage = s
