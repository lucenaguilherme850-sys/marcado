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
	preload("res://scripts/cutscene.gd").disabled = true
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
var aim_until := 0.0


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
				# Fica um ou dois quadrados à frente da parede, se houver chão livre.
				var pos: Vector3 = spot.stand
				for k in [2, 1]:
					# todos os quadrados entre o jogador e a parede precisam estar livres (sem móvel no caminho)
					var clear := true
					for j in range(1, k + 1):
						if w.astar.is_point_solid(w.world_to_cell(spot.stand + spot.normal * w.CELL * j)):
							clear = false
					if clear:
						pos = w.cell_to_world(w.world_to_cell(spot.stand + spot.normal * w.CELL * k))
						break
				p.global_position = pos + Vector3(0, 0.1, 0)
				p.flashlight_on = true
				face(m.look_point())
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
			if w.captures == 1 and not p.is_rat:
				check(true, "monstro pegou o jogador marcado")
				check(w.monster.marked_peer == 0, "marca removida depois da captura")
				check(w.tile(w.world_to_cell(p.global_position)) == "S", "jogador voltou ao saguão")
				step = 4
			elif t > 80.0:
				check(false, "captura (estado=%d, dist=%.1f)" % [w.monster.state, w.monster.position.distance_to(p.global_position)])
				quit(1)
		4:
			var f: Node3D = w.fuse_nodes[0]
			var fc: Vector2i = w.world_to_cell(f.global_position)
			for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if not w.astar.is_point_solid(fc + d):
					p.global_position = w.cell_to_world(fc + d) + Vector3(0, 0.1, 0)
					break
			face(f.global_position)
			aim_until = total + 3.0 # prazo próprio: os passos anteriores levam um tempo variável
			step = 5
		5:
			face(w.fuse_nodes[0].global_position) # reaponta até a câmera assentar
			if p._aim_fuse == 0:
				w.request_fuse.rpc_id(1, 0)
				step = 6
			elif total > aim_until:
				var q := PhysicsRayQueryParameters3D.create(p.camera.global_position, p.camera.global_position - p.camera.global_basis.z * 2.5); q.collide_with_areas = true; q.collision_mask = 5; q.exclude = [p.get_rid()]
				var h: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
				check(false, "mira no fusível cam=%s f=%s hit=%s %s at=%s vis=%s ended=%s aim=%d note=%d insp=%s" % [p.camera.global_position, w.fuse_nodes[0].global_position, h.get("collider"), h.collider.get_meta_list() if h else [], h.get("position"), w.fuse_nodes[0].visible, w.ended, p._aim_fuse, p._aim_note, p._aim_inspect])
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
				m.position = w.cell_to_world(Vector2i(20, 6))
				p.global_position = w.cell_to_world(Vector2i(30, 6)) + Vector3(0, 0.1, 0)
				p2.global_position = w.cell_to_world(Vector2i(23, 7)) + Vector3(0, 0.1, 0)
				p3.global_position = w.cell_to_world(Vector2i(12, 7)) + Vector3(0, 0.1, 0)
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
			w.get_player(2).global_position = Vector3(m.position.x + 5.0, 0.1, m.position.z)
			if t > 1.0:
				check(m.marked_peer == 2, "marca não volta para quem acabou de passar")
				m._lookers.clear()
				m.state = 4
				m.report_uv(1, true) # alguém aponta a luz roxa para ele
				step = 10
		10:
			var m = w.monster
			w.get_player(2).global_position = Vector3(m.position.x + 5.0, 0.1, m.position.z)
			if m.state == 5: # STUNNED
				check(true, "a luz roxa atordoou o monstro")
				m._uv.clear()
				m._lookers.clear()
				step = 11
				t = 0.0
		11:
			var m = w.monster
			w.get_player(2).global_position = Vector3(m.position.x + 5.0, 0.1, m.position.z)
			if m.state == 4 and t > 0.1:
				w.get_player(2).global_position = w.cell_to_world(Vector2i(13, 2)) + Vector3(0, 0.1, 0) # longe, dentro de um apartamento
				m.position = w.cell_to_world(Vector2i(40, 7))
				step = 12
				t = 0.0
		12:
			var m = w.monster
			if m.marked_peer == 0:
				check(true, "marcado despistou o monstro")
				step = 13
				t = 0.0
			elif t > 8.0:
				check(false, "despistar (estado=%d)" % m.state)
				quit(1)
		13:
			# Armário: o jogador marcado se esconde perto do monstro e não deve ser pego.
			var m = w.monster
			var cl: Dictionary = w.closets[0]
			p.global_position = cl.exit
			p._aim_closet = 0
			p._aim_fuse = -1
			p._aim_door = -1 # sobra do quadro anterior (paredes finas deixam portas à vista)
			p._interact()
			check(p.is_hidden, "jogador entrou no armário")
			m.position = cl.exit + Vector3(0.6, 0, 0)
			m.marked_peer = 1
			m.state = 4
			m._lookers.clear()
			step = 14
			t = 0.0
		14:
			var m = w.monster
			if m.marked_peer == 0:
				check(w.captures == 1, "escondido no armário, o monstro não pegou")
				p._interact()
				check(not p.is_hidden, "jogador saiu do armário")
				step = 15
				t = 0.0
			elif t > 6.0:
				check(false, "monstro desistir do escondido (estado=%d)" % m.state)
				quit(1)
		15:
			# História: bilhetes do 1º andar, capítulos em ordem de leitura, releitura mantém o capítulo.
			check(w.note_nodes.size() == 5, "5 bilhetes espalhados pelo 1º andar")
			p.global_position = w.note_nodes[3].global_position
			p._aim_closet = -1
			p._aim_fuse = -1
			p._aim_door = -1 # sobra do quadro anterior (paredes finas deixam portas à vista)
			p._aim_note = 3
			p._interact()
			check(p.hud.note_open() and p.notes_seen[3] == 0, "ler o 1º bilhete abre o capítulo 1")
			p._aim_note = 2
			p._interact()
			check(p.notes_seen[2] == 1, "2º bilhete lido vira o capítulo 2")
			p._aim_note = 3
			p._interact()
			check(p.notes_seen[3] == 0 and p.notes_seen.size() == 2, "reler não muda o capítulo")
			p._aim_note = -1
			p._interact()
			check(not p.hud.note_open(), "E fecha o bilhete")
			for i in w.note_nodes.size():
				p._aim_note = i
				p._interact()
			check(p.notes_seen.size() == 5, "todos os bilhetes do andar lidos")
			check(w._phone_in > 0.0, "telefone vai tocar depois do 4º bilhete")
			# Escada lacrada: examinar mostra texto.
			p._aim_note = -1
			p._aim_inspect = "teste"
			p._interact()
			check(p.hud._message.text == "teste", "examinar a escada mostra o texto")
			p._aim_inspect = ""
			# Elevador com alguém marcado não sobe.
			w.fuses_taken = [true, true, true, true, true]
			w.ended = ""
			w.round_running = true
			w.monster.marked_peer = 1
			w.monster.state = 0
			step = 16
			t = 0.0
		16:
			_all_to_elevator()
			if t > 2.5:
				check(w.floor_idx == 0 and not w.ride_active, "elevador não sobe com alguém marcado")
				w.request_ride()
				check(w.floor_idx == 0 and not w.ride_active, "botão não sobe com alguém marcado")
				w.monster.marked_peer = 0
				step = 17
				t = 0.0
		17:
			_all_to_elevator()
			if t > 1.5 and not _pressed:
				_pressed = true
				check(w.floor_idx == 0, "sem apertar o botão o elevador não sobe sozinho")
				w.request_ride()
			if w.floor_idx == 1 and not w.ride_active:
				check(true, "elevador subiu para o 2º andar")
				check(w.fuse_count == 4 and w.fuses_taken.count(true) == 0, "2º andar tem 4 disjuntores novos")
				check(w.world_to_cell(p.global_position) in w._exit_cells and w._elev_open, "jogador continua na cabine e as portas abriram no 2º andar")
				check(w.round_running and w.monster.state == 1, "monstro solto no 2º andar")
				w._load_floor(5) # último andar
				w.fuses_taken = [true, true]
				w.ended = ""
				w.round_running = true
				w.monster.marked_peer = 0
				w.monster.state = 0
				step = 18
				t = 0.0
			elif t > 20.0:
				check(false, "elevador subir (andar=%d, viagem=%s)" % [w.floor_idx, w.ride_active])
				quit(1)
		18:
			_all_to_elevator()
			if w.ended != "":
				check(w.ended == "win", "final bom no último andar (veio %s)" % w.ended)
				w.ended = ""
				w.round_running = true
				w.monster.marked_peer = 1
				w.monster.state = 0
				step = 19
				t = 0.0
			elif t > 4.0:
				check(false, "final bom não aconteceu")
				quit(1)
		19:
			_all_to_elevator()
			if w.ended != "":
				check(w.ended == "bad", "final ruim: entrar marcado = bad (veio %s)" % w.ended)
				print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
				quit(0 if ok else 1)
			elif t > 4.0:
				check(false, "final ruim não aconteceu")
				quit(1)
	return false


var _pressed := false


func _all_to_elevator() -> void:
	for q in w.players_root.get_children():
		q.global_position = w.cell_to_world(w._exit_cells[0]) + Vector3(0, 0.1, 0)
