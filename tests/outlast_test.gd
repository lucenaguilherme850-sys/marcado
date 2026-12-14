extends SceneTree
## Teste das ideias do The Outlast Trials: godot --headless --path . -s res://tests/outlast_test.gd
## Fresta/buraco na parede, barulho atraindo o monstro, garrafa e o monstro puxando do armário.

var t := 0.0
var step := 0
var main: Node
var w: Node
var p: Node3D
var ok := true
var g: Dictionary


func _initialize() -> void:
	preload("res://scripts/cutscene.gd").disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(cond: bool, label: String) -> void:
	print(("[OK]   " if cond else "[FALHOU] ") + label)
	if not cond:
		ok = false


func _process(delta: float) -> bool:
	t += delta
	if t > 40.0 and step < 99:
		check(false, "tempo esgotado no passo %d (monstro=%d)" % [step, w.monster.state if w else -1])
		print("RESULTADO: COM FALHAS")
		quit(1)
		return false
	match step:
		0:
			if t > 0.5:
				main._solo_check.button_pressed = true
				main._on_host_pressed()
				main._request_start()
				w = main.world
				p = w.get_player(1)
				check(w.gaps.size() >= 3, "frestas e buracos no andar (%d)" % w.gaps.size())
				g = w.gaps[0]
				w.monster.reset_idle(Vector3(-50, 0, -50)) # longe, parado
				p.global_position = g.a + Vector3(0, 0.1, 0)
				step = 1
				t = 0.0
		1:
			if t > 0.3:
				p._traverse_gap(w, 0)
				check(p._traversing, "começou a passar pela parede")
				step = 2
				t = 0.0
		2:
			if not p._traversing:
				var d := Vector2(p.global_position.x - g.b.x, p.global_position.z - g.b.z).length()
				check(d < 0.4, "atravessou para o outro lado (%.2f m)" % d)
				check(not w.astar.is_point_solid(w.world_to_cell(g.a)) and w.astar.is_point_solid(w.world_to_cell(g.pos)), "o monstro não passa pela fresta")
				# barulho: monstro vagando perto ouve e vai ver
				var m = w.monster
				m.position = w.cell_to_world(Vector2i(12, 7))
				m._enter_wander()
				w.make_noise(w.cell_to_world(Vector2i(18, 7)), 10.0)
				check(m.state == 8, "monstro ouviu o barulho e foi investigar")
				# garrafa: longe, também atrai
				m._enter_wander()
				w.throw_bottle(p.global_position + Vector3(0, 1.5, 0), m.position + Vector3(4, 0, 0))
				step = 3
				t = 0.0
		3:
			if w.monster.state == 8:
				check(true, "garrafa quebrando atraiu o monstro")
				step = 4
				t = 0.0
			elif t > 3.0:
				check(false, "garrafa atrair o monstro")
				step = 4
		4:
			# armário: o monstro persegue, vê a pessoa entrar no armário e puxa ela para fora
			var m = w.monster
			var cl: Dictionary = w.closets[0]
			var dirv: Vector3 = (cl.exit - cl.pos).normalized()
			m.position = cl.exit + Vector3(dirv.x, 0, dirv.z) * 2.5
			m.marked_peer = 1
			m.state = 4
			m._lookers.clear()
			m._was_seeing = true
			m._closet_hunt = false
			p.global_position = cl.exit
			p._aim_closet = 0
			p._aim_fuse = -1
			p._aim_gap = -1
			p._aim_door = -1
			p._interact()
			check(p.is_hidden, "entrou no armário com o monstro olhando")
			step = 5
			t = 0.0
		5:
			if w.monster.state == 7:
				check(true, "o monstro abriu o armário e pegou")
				step = 6
				t = 0.0
			elif t > 8.0:
				check(false, "monstro abrir o armário (estado=%d)" % w.monster.state)
				step = 6
		6:
			if t > 5.0:
				check(not p.is_hidden, "jogador saiu do armário ao ser pego")
				print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
				step = 99
				quit(0 if ok else 1)
	return false
