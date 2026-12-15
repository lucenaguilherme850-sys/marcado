extends SceneTree
## Anda de verdade até a cabine do elevador (com energia) em 3 alturas da porta: godot --headless --path . -s res://tests/elevator_walk_test.gd
var t := 0.0
var step := 0
var main: Node
var w: Node
var me: Node3D
var zs := [14.5, 14.85, 15.2, 14.3, 15.4, 13.7, 16.0] # os 3 primeiros devem passar; os 4 últimos mostram a largura do vão (só informam)
var zi := 0
var t0 := 0.0
var ok := true


func _initialize() -> void:
	preload("res://scripts/cutscene.gd").disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(delta: float) -> bool:
	t += delta
	match step:
		0:
			if t > 0.5:
				main._solo_check.button_pressed = true
				main._on_host_pressed()
				main._request_start()
				w = main.world
				step = 1
		1:
			if w.round_running:
				me = w.local_player()
				w.monster.vanish()
				for k in w.fuse_count:
					w.fuses_taken[k] = true
				w._apply_state(w.floor_idx, w.fuses_taken, w.fuse_cells, 0, "", true)
				step = 2
				t0 = t
		2:
			if t - t0 > 1.5:
				_start_try()
				step = 3
		3:
			me.rotation.y = -PI / 2.0
			Input.action_press("move_forward")
			if t - t0 > 4.0:
				Input.action_release("move_forward")
				var inside: bool = w.world_to_cell(me.global_position) in w._exit_cells
				var cols := []
				for i in me.get_slide_collision_count():
					cols.append(str(me.get_slide_collision(i).get_collider().name))
				print("[%s] z inicial %.2f -> pos (%.2f, %.2f) dentro da cabine=%s colisões=%s" % ["OK" if inside else ("FALHOU" if zi < 3 else "INFO: não passou"), zs[zi], me.global_position.x, me.global_position.z, str(inside), str(cols)])
				if not inside and zi < 3:
					ok = false
				zi += 1
				if zi >= zs.size():
					print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
					quit(0 if ok else 1)
				else:
					_start_try()
	return false


func _start_try() -> void:
	me.global_position = Vector3(47.5, 0.1, zs[zi])
	me.velocity = Vector3.ZERO
	t0 = t
