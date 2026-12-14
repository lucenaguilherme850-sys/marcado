extends SceneTree
## Tarefas em equipe (andares 4 a 6): godot --headless --path . -s res://tests/tasks_test.gd
## Anfitrião com 4 bonecos; aperta e segura as estações como os jogadores fariam.

var t := 0.0
var step := 0
var main: Node
var w: Node
var tk: Node
var ok := true
var limit := 0.0


func _initialize() -> void:
	preload("res://scripts/cutscene.gd").disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(cond: bool, label: String) -> void:
	print(("[OK]   " if cond else "[FALHOU] ") + label)
	if not cond:
		ok = false


func _go(floor_i: int) -> void:
	w._load_floor(floor_i)
	w.start_round()
	w.monster.vanish() # sem monstro: aqui só se testa a tarefa
	tk = w.tasks
	for id in [1, 2, 3, 4]:
		w.get_player(id).set_physics_process(false)


func _hold(id: int, n: int) -> void:
	var p: Node3D = w.get_player(id)
	p.global_position = tk.stations[n] + Vector3(0.6, 0.1, 0)
	if not tk.holders.has(n):
		tk.holders[n] = {}
	tk.holders[n][id] = 0.0


func _process(delta: float) -> bool:
	t += delta
	if w and w.monster and w.monster.state != 0:
		w.monster.vanish()
	match step:
		0:
			if t > 0.5:
				main._solo_check.button_pressed = true
				main._on_host_pressed()
				main._request_start()
				w = main.world
				for id in [2, 3, 4]:
					w.spawn_player(id)
				step = 1
		1:
			check(w.FLOORS_DATA.FLOORS.size() == 6, "o prédio tem 6 andares")
			_go(3)
			check(tk.kind == "bombas" and tk.stations.size() == 3, "casa de bombas tem 3 estações")
			w.request_fuse(0)
			check(w.fuses_taken.count(true) == 0, "andar de tarefa não deixa pegar fusível")
			_hold(1, 1)
			_hold(2, 2)
			_hold(3, 3)
			tk.pressure = 60.0
			tk.holders[2].clear()
			tk.holders[3].clear()
			tk.progress = 0.99
			limit = t + 3.0
			step = 2
		2:
			if w.fuses_taken.count(true) == 1:
				check(true, "manômetro lido com pressão certa fecha a etapa 1")
				tk.pressure = 95.0
				tk.progress = 0.5
				limit = t + 1.0
				step = 3
			elif t > limit:
				check(false, "etapa das bombas (pressão %.1f, %.2f)" % [tk.pressure, tk.progress])
				step = 4
		3:
			if tk.progress == 0.0 and tk.pressure < 40.0:
				check(true, "pressão alta demais estoura e zera a etapa")
				step = 4
			elif t > limit:
				check(false, "estouro")
				step = 4
		4:
			_go(4)
			check(tk.kind == "escada" and tk.stations.size() == 3, "escada tem 3 estações")
			_hold(3, 3)
			for id in [1, 2]:
				w.get_player(id).global_position = tk.stations[id] + Vector3(0.6, 0.1, 0)
			tk._hammer(1)
			tk._hammer(1)
			check(tk.hits == 0, "marreta repetida não conta")
			tk.last_hammer = 0
			for k in tk.HITS:
				tk._hammer(1 + k % 2)
			check(w.fuses_taken.count(true) == 1, "marretadas alternadas tiram a fileira")
			tk.holders.clear()
			tk._hammer(1)
			check(tk.hits == 0, "sem pé de cabra o tijolo não sai")
			step = 5
		5:
			_go(5)
			check(tk.kind == "reles" and tk.stations.size() == 5, "relés têm 4 painéis e o quadro")
			tk.values = tk.code.duplicate()
			for id in [1, 2, 3]:
				_hold(id, id)
			limit = t + 2.0
			step = 6
		6:
			if t > limit:
				check(w.fuses_taken.count(true) == 0, "com 3 de 4 não liga")
				_hold(4, 4)
				limit = t + 3.0
				step = 7
		7:
			if w.fuses_taken.count(true) == 1:
				check(true, "os quatro segurando com o código certo ligam o circuito")
				tk.values = [0, 0, 0, 0]
				for id in [1, 2, 3, 4]:
					_hold(id, id)
				limit = t + 3.0
				step = 8
			elif t > limit:
				check(false, "circuito")
				step = 9
		8:
			if tk.holders.is_empty():
				check(w.fuses_taken.count(true) == 1, "código errado não liga")
				step = 9
			elif t > limit:
				check(false, "alarme de código errado")
				step = 9
		9:
			print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
			quit(0 if ok else 1)
	return false
