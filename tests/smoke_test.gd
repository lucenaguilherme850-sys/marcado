extends SceneTree
## Teste automático: godot --headless --path . -s res://tests/smoke_test.gd
## Hospeda sozinho, força o monstro a grudar, olha para ele, deixa ser pego e pega um fusível.

var t := 0.0
var step := 0
var main: Node
var w: Node
var p: Node3D
var ok := true


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(cond: bool, label: String) -> void:
	print(("[OK]   " if cond else "[FALHOU] ") + label)
	if not cond:
		ok = false


func face(target: Vector3) -> void:
	var flat := Vector3(target.x, p.global_position.y, target.z)
	p.look_at(flat, Vector3.UP)
	var eye: Vector3 = p.camera.global_position
	var d := target - eye
	p.head_pitch = atan2(d.y, Vector2(d.x, d.z).length())


var total := 0.0


func _process(delta: float) -> bool:
	t += delta
	total += delta
	if total > 120.0:
		check(false, "tempo esgotado no passo %d (estado do monstro=%d, marcado=%d)" % [step, w.monster.state if w else -1, w.monster.marked_peer if w else -1])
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
				check(w.round_running, "rodada começou")
				check(w.monster.state == 1, "monstro vagando")
				w.monster._wander_left = 0.0
				w.monster._path.clear()
				step = 1
		1:
			if w.monster.state == 2: # CLING
				check(true, "monstro grudou na parede em %.1f s" % t)
				var m: Node3D = w.monster
				var spot: Dictionary = w.monster._cling_spot
				if absf(spot.pos.z) < 2.0: # parede do corredor: olha de lado, de dentro do corredor
					p.global_position = spot.stand + spot.normal * 0.8 + Vector3(-3.0 if spot.pos.x > 3.0 else 3.0, 0, 0)
				else: # parede do fundo do apartamento
					p.global_position = spot.stand + spot.normal * 3.0
				p.flashlight_on = true
				face(m.visual.global_position)
				step = 2
			elif t > 60.0:
				check(false, "monstro grudou na parede")
				quit(1)
		2:
			if w.monster.marked_peer == 1:
				check(true, "olhar para o monstro grudado marcou o jogador")
				step = 3
			elif t > 65.0:
				check(false, "marcar ao olhar (estado=%d)" % w.monster.state)
				quit(1)
		3:
			# Fica parado: deve ser pego.
			face(p.global_position + Vector3(1, 0, 0))
			if w.captures == 1:
				check(true, "monstro pegou o jogador marcado")
				check(w.monster.marked_peer == 0, "marca removida depois da captura")
				check(p.global_position.x < 0.0, "jogador voltou ao saguão")
				step = 4
			elif t > 80.0:
				check(false, "captura (estado=%d, dist=%.1f)" % [w.monster.state, w.monster.position.distance_to(p.global_position)])
				quit(1)
		4:
			var f: Node3D = w.fuse_nodes[0]
			var n := Vector3(0, 0, -signf(f.global_position.z))
			p.global_position = Vector3(f.global_position.x, 0.1, f.global_position.z) + n * 1.3
			face(f.global_position)
			step = 5
		5:
			if p._aim_fuse == 0:
				w.request_fuse.rpc_id(1, 0)
				step = 6
			elif t > 90.0:
				check(false, "mira no fusível")
				quit(1)
		6:
			if w.fuses_taken.count(true) == 1:
				check(true, "fusível pego (1/5)")
				# Bonecos extras (ids 2 e 3) para testar a regra de passar a marca e atordoar.
				w.spawn_player(2)
				w.spawn_player(3)
				step = 7
		7:
			var m = w.monster
			var p2: Node3D = w.get_player(2)
			var p3: Node3D = w.get_player(3)
			if p2 and p3:
				m.state = 4 # CHASE
				m.marked_peer = 1
				m.position = Vector3(10, 0, 0)
				p.global_position = Vector3(16, 0.1, 0)
				p2.global_position = Vector3(12, 0.1, 0.5)
				p3.global_position = Vector3(5, 0.1, -0.5)
				m.report_look(2, 1) # o amigo olha de perto
				step = 8
		8:
			var m = w.monster
			if m.marked_peer == 2:
				check(true, "marca passou para quem olhou de perto")
				check(m._pass_block.get(1, 0.0) > m._now, "quem passou não pode receber de volta por 30 s")
				m.report_look(1, 1) # tentar devolver logo em seguida
				step = 9
				t = 0.0
			elif t > 120.0:
				check(false, "passar a marca")
				quit(1)
		9:
			var m = w.monster
			# Boneco 2 (o novo marcado) "foge": fica sempre a 5 m do monstro.
			w.get_player(2).global_position = Vector3(m.position.x + 5.0, 0.1, 0.0)
			if t > 1.0:
				check(m.marked_peer == 2, "marca não volta para quem acabou de passar")
				m._lookers.clear()
				m.state = 4
				m.report_look(1, 2) # dois jogadores não marcados com lanterna
				m.report_look(3, 2)
				step = 10
		10:
			var m = w.monster
			w.get_player(2).global_position = Vector3(m.position.x + 5.0, 0.1, 0.0)
			if m.state == 5: # STUNNED
				check(true, "duas lanternas atordoaram o monstro")
				m._lookers.clear()
				step = 11
				t = 0.0
		11:
			var m = w.monster
			w.get_player(2).global_position = Vector3(m.position.x + 5.0, 0.1, 0.0)
			if m.state == 4 and t > 0.1:
				w.get_player(2).global_position = Vector3(-6, 0.1, 3.5) # longe e fora da vista
				m.position = Vector3(28, 0, 0)
				step = 12
				t = 0.0
		12:
			var m = w.monster
			if m.marked_peer == 0:
				check(true, "marcado despistou o monstro")
				print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
				quit(0 if ok else 1)
			elif t > 8.0:
				check(false, "despistar (estado=%d)" % m.state)
				quit(1)
	return false
