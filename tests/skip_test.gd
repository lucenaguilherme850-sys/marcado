extends SceneTree
## Teste do atalho F9: godot --headless --path . -s res://tests/skip_test.gd
## Aperta F9 três vezes: 1º -> 2º andar -> último andar -> vitória.

var t := 0.0
var step := 0
var main: Node
var w: Node
var ok := true


func _initialize() -> void:
	preload("res://scripts/cutscene.gd").disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(cond: bool, label: String) -> void:
	print(("[OK]   " if cond else "[FALHOU] ") + label)
	if not cond:
		ok = false


func _f9() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_F9
	ev.pressed = true
	w.get_player(1)._input(ev)


func _process(delta: float) -> bool:
	t += delta
	if t > 100.0:
		check(false, "tempo esgotado no passo %d" % step)
		quit(1)
		return false
	match step:
		0:
			if t > 0.5:
				main._solo_check.button_pressed = true
				main._on_host_pressed()
				main._request_start()
				w = main.world
				_f9()
				step = 1
		1:
			if w.floor_idx == 1 and not w.ride_active:
				check(w.round_running and w.fuses_taken.count(true) == 0, "F9 subiu para o 2º andar")
				_f9()
				step = 2
		2:
			if w.floor_idx == 2 and not w.ride_active:
				check(true, "F9 subiu para o 3º andar")
				_f9()
				step = 4
		4:
			if w.floor_idx == 3 and not w.ride_active:
				_f9()
				step = 5
		5:
			if w.floor_idx == 4 and not w.ride_active:
				_f9()
				step = 6
		6:
			if w.floor_idx == 5 and not w.ride_active:
				check(true, "F9 subiu até o último andar")
				_f9()
				step = 3
		3:
			if w.ended != "":
				check(w.ended == "win", "F9 no último andar = vitória")
				print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
				quit(0 if ok else 1)
	return false
