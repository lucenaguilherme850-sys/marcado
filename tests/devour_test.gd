extends SceneTree
## Teste das ideias do Devour: godot --headless --path . -s res://tests/devour_test.gd
## Quem é pego vira rato; um amigo leva o rato até a cama elétrica e liga; o choque chama o monstro;
## todos ratos = derrota; cada item deixa o monstro mais bravo.

var t := 0.0
var step := 0
var main: Node
var w: Node
var p: Node3D
var p2: Node3D
var ok := true
var heard_checked := false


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
		check(false, "tempo esgotado no passo %d" % step)
		print("RESULTADO: COM FALHAS")
		quit(1)
		step = 99
		return false
	match step:
		0:
			if t > 0.5:
				main._solo_check.button_pressed = true
				main._on_host_pressed()
				main._request_start()
				w = main.world
				p = w.get_player(1)
				w.spawn_player(2)
				step = 1
		1:
			p2 = w.get_player(2)
			if p2:
				check(not w.bed_info().is_empty(), "o andar tem cama elétrica")
				w.monster.reset_idle(Vector3(-50, 0, -50))
				# o amigo (2) virou rato; eu (1) levo ele até a cama
				p2.is_rat = true
				var bed: Vector3 = w.bed_info().pos
				p.global_position = bed + Vector3(0, 0.1, 1.2)
				p2.global_position = p.global_position + Vector3(0.6, 0, 0)
				w.request_carry(2)
				check(w._carry.get(2, 0) == 1 and p2.carried_by == 1, "peguei o rato no colo")
				w.request_bed()
				check(w.bed_info().rat == 2 and p2.on_bed, "coloquei o rato na cama")
				# monstro vagando por perto para ouvir o choque
				w.monster.position = bed + Vector3(8, 0, 0)
				w.monster._enter_wander()
				w.request_bed()
				check(w.bed_info().charging, "liguei a cama elétrica")
				step = 2
				t = 0.0
		2:
			if t > 2.0 and not heard_checked:
				heard_checked = true
				check(w.monster.state == 8, "o barulho do choque chamou o monstro")
			if not w.bed_info().charging and t > 2.5:
				check(w.bed_info().rat == 0, "a cama terminou e soltou quem estava nela")
				# derrota: todos ratos
				p2.is_rat = true
				w.on_player_caught(1)
				step = 3
				t = 0.0
		3:
			if w.ended != "":
				check(w.ended == "lose", "todos viraram rato = derrota")
				# cada item deixa o monstro mais bravo
				w.monster.start_round(w.cell_to_world(Vector2i(40, 7)))
				w.monster.enrage(0.6)
				check(w.monster.rage > 0.5, "monstro mais bravo depois de itens achados")
				print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
				step = 99
				quit(0 if ok else 1)
			elif t > 3.0:
				check(false, "derrota com todos ratos")
				step = 3
	return false
