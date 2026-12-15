extends SceneTree
## Bot que joga a partida inteira. Cada processo é UM jogador de verdade (anfitrião ou cliente pela rede).
## Uso (veja tests/run_bots.sh):
##   godot --headless --path . -s res://tests/bot_run.gd -- --role=host --n=3 [--mode=normal|passive|bad] [--skip-to=5] [--max=1500]
##   godot --headless --path . -s res://tests/bot_run.gd -- --role=client --n=3
## O bot anda com as teclas simuladas (frente/correr), abre portas, pega fusíveis, faz as tarefas do 4º ao 6º,
## foge/se esconde/passa a marca, leva ratos até a cama elétrica e entra no elevador.
## Cada evento importante vira uma linha [BOT]; no fim o anfitrião imprime [RESULTADO].

var role := "host"
var n_players := 1
var mode := "normal" # normal | passive (não faz nada, só olha o monstro) | bad (o último a entrar vai marcado)
var skip_to := -1
var max_secs := 1500.0
var name_arg := "Bot"
var main: Node
var net: Node
var w: Node
var me: Node3D
var my_id := 0
var t := 0.0
var step := 0
var done := false

# bot
var path: Array[Vector3] = []
var path_goal := Vector3.INF
var repath_t := 0.0
var stuck_t := 0.0
var stuck_ref := Vector3.INF
var stuck_events := 0
var my_astar: AStarGrid2D
var my_astar_floor := -1
var blocked: Array = [] # {cell, until}
var detour_until := 0.0
var escape_until := 0.0
var detour_pt := Vector3.ZERO
var door_cd := 0.0
var act_cd := 0.0
var look_until := 0.0
var look_roll_cd := 0.0
var was_monster_close := false
var hide_idx := -1
var carrying_phase := 0
var last_floor := -1
var floor_t0 := 0.0
var marks := 0
var last_marked := 0
var deaths_seen := 0
var last_caps := 0
var last_ended := ""
var task_clock := 0.0
var taps_cd := 0.0
var held_n := 0
var refresh_ok := 0.0
var last_stage := 0
var hold_since := 0.0
var latch_cd := 0.0
var forced_mark_done := false
var status_t := 0.0
var hall_done := false
var frame_times: Array = []
var worst_frame := 0.0
var floor_times := {}
var floor_hist := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="): role = a.get_slice("=", 1)
		elif a.begins_with("--n="): n_players = int(a.get_slice("=", 1))
		elif a.begins_with("--mode="): mode = a.get_slice("=", 1)
		elif a.begins_with("--skip-to="): skip_to = int(a.get_slice("=", 1))
		elif a.begins_with("--max="): max_secs = float(a.get_slice("=", 1))
		elif a.begins_with("--name="): name_arg = a.get_slice("=", 1)
		elif a.begins_with("--scale="): Engine.time_scale = float(a.get_slice("=", 1))
		elif a.begins_with("--seed="): seed(int(a.get_slice("=", 1)))
	net = root.get_node("Net")
	preload("res://scripts/cutscene.gd").disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func blog(s: String) -> void:
	print("[BOT %s %s t=%.0f] %s" % [role, my_id if my_id != 0 else "?", t, s])


func _process(delta: float) -> bool:
	if delta > worst_frame and t > 5.0:
		worst_frame = delta
	frame_times.append(delta)
	return false


func _physics_process(delta: float) -> bool:
	t += delta
	if step >= 2 and (w == null or not is_instance_valid(w)):
		blog("o mundo foi fechado (anfitrião saiu ou voltou ao menu): encerrando")
		_report("fechou")
		quit(0)
		return true
	if t > max_secs:
		blog("TEMPO ESGOTADO (possível trava) andar=%d fusiveis=%s ended='%s'" % [w.floor_idx if w else -1, str(w.fuses_taken) if w else "", w.ended if w else ""])
		_report("timeout")
		return true
	match step:
		0:
			if t > 0.5:
				if role == "host":
					main._solo_check.button_pressed = n_players < 4
					main._name_edit.text = "%s1" % name_arg
					main._on_host_pressed()
				else:
					main._name_edit.text = "%s%d" % [name_arg, randi() % 900 + 100]
					main._ip_edit.text = "127.0.0.1"
					main._on_join_pressed()
				w = main.world
				step = 1
		1:
			my_id = get_multiplayer().get_unique_id() if get_multiplayer().has_multiplayer_peer() else 0
			if role == "host" and net.player_count() >= n_players and t > 3.0:
				main._request_start()
				step = 2
			elif role != "host" and main.match_started:
				step = 2
			elif t > 60.0:
				blog("FALHA: não conseguiu iniciar a partida (jogadores=%d)" % net.player_count())
				_report("sem-inicio")
				return true
		2:
			me = w.local_player() if w else null
			if me and w.round_running:
				my_id = get_multiplayer().get_unique_id()
				me.set_physics_process(true)
				blog("partida começou, jogadores=%d, andar=%d" % [net.player_count(), w.floor_idx])
				floor_t0 = t
				step = 3
				if role == "host" and skip_to > 0:
					step = 4
		3:
			_play(delta)
		4:
			# atalho de teste: pula andares com o F9 até chegar no pedido
			if not w.ride_active and w.round_running and w.ended == "":
				if w.floor_idx >= skip_to:
					blog("pulou até o andar %d" % (w.floor_idx + 1))
					floor_t0 = t
					step = 3
				elif t - task_clock > 1.0:
					task_clock = t
					w.debug_skip_floor()
	if done:
		return true
	return false


# ---------- helpers ----------

func _peers() -> Array:
	var ids: Array = net.players.keys()
	ids.sort()
	return ids


func _alive_peers() -> Array:
	var out := []
	for id in _peers():
		var p: Node3D = w.get_player(id)
		if p and not p.is_rat and not p.dying:
			out.append(id)
	return out


func _rank() -> int:
	var alive := _alive_peers()
	return alive.find(my_id)


func _press(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _stop_moving() -> void:
	_press("move_forward", false)
	_press("sprint", false)


func _face(target: Vector3) -> void:
	var d := target - me.global_position
	d.y = 0.0
	if d.length() > 0.05:
		me.rotation.y = atan2(-d.x, -d.z)


func _face_with_pitch(target: Vector3) -> void:
	_face(target)
	var from: Vector3 = me.camera.global_position
	var d := target - from
	var flat := Vector2(d.x, d.z).length()
	me.head_pitch = clampf(atan2(d.y, maxf(flat, 0.1)), deg_to_rad(-60.0), deg_to_rad(60.0))


func _dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Caminho do bot: cópia privada da grade (não mexe na do monstro) com células bloqueadas pelo que travou.
func _my_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	if my_astar == null or my_astar_floor != w.floor_idx or my_astar.region != w.astar.region:
		my_astar = AStarGrid2D.new()
		my_astar.region = w.astar.region
		my_astar.cell_size = w.astar.cell_size
		my_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		my_astar.update()
		for y in w.height:
			for x in w.width:
				my_astar.set_point_solid(Vector2i(x, y), w.astar.is_point_solid(Vector2i(x, y)))
		my_astar_floor = w.floor_idx
		blocked.clear()
	for b in blocked.duplicate():
		if t > b.until:
			my_astar.set_point_solid(b.cell, w.astar.is_point_solid(b.cell))
			blocked.erase(b)
	var out: Array[Vector3] = []
	var a: Vector2i = w._nearest_open(w.world_to_cell(from))
	var bb: Vector2i = w._nearest_open(w.world_to_cell(to))
	if my_astar.is_point_solid(a):
		my_astar.set_point_solid(a, false)
	if my_astar.is_point_solid(bb):
		my_astar.set_point_solid(bb, false)
	for c in my_astar.get_id_path(a, bb):
		out.append(w.cell_to_world(c))
	if not out.is_empty():
		out.pop_front()
	out.append(Vector3(to.x, 0, to.z))
	return out


## Anda até o ponto (teclas simuladas). Devolve true quando chegou perto.
func _go(goal: Vector3, sprint := false, arrive := 1.0, delta := 0.016) -> bool:
	var pos: Vector3 = me.global_position
	if _dist(pos, goal) <= arrive:
		_stop_moving()
		stuck_t = 0.0
		return true
	# encaixado num canto de parede (célula sólida)? sai para o centro da célula livre mais perto
	var cur: Vector2i = w.world_to_cell(pos)
	if t < escape_until and w.astar.is_in_boundsv(cur) and w.astar.is_point_solid(cur) and w.tile(cur) not in ["E", "X"]:
		var oc: Vector2i = w._nearest_open(cur)
		_face(w.cell_to_world(oc))
		_press("move_forward", true)
		_press("sprint", false)
		return false
	if t < detour_until:
		_face(detour_pt)
		_press("move_forward", true)
		_press("sprint", false)
		return false
	repath_t -= delta
	if path.is_empty() or _dist(goal, path_goal) > 1.0 or repath_t <= 0.0:
		path = _my_path(pos, goal)
		path_goal = goal
		repath_t = 0.7
	while path.size() > 1 and _dist(pos, path[0]) < 0.7:
		path.pop_front()
	var wp: Vector3 = path[0] if not path.is_empty() else goal
	_face(wp)
	me.head_pitch = lerpf(me.head_pitch, 0.0, 0.2)
	_press("move_forward", true)
	_press("sprint", sprint)
	_open_doors_ahead(delta)
	# detector de trava: anda de verdade?
	stuck_t += delta
	if stuck_ref == Vector3.INF:
		stuck_ref = pos
	if stuck_t > 4.0:
		if _dist(pos, stuck_ref) < 0.5 and not me.is_hidden:
			stuck_events += 1
			blog("TRAVADO andar=%d pos=(%.1f,%.1f) rumo=(%.1f,%.1f) célula=%s" % [w.floor_idx + 1, pos.x, pos.z, goal.x, goal.z, str(w.tile(w.world_to_cell(pos)))])
			var near_doors := []
			for dd in w._doors:
				if _dist(pos, dd.pos) < 3.5:
					near_doors.append("porta(%.1f,%.1f aberta=%s rot=%.2f fechada=%.2f aberta_rot=%.2f)" % [dd.pos.x, dd.pos.z, str(dd.open), dd.hinge.rotation.y, dd.closed, dd.opened])
			var c0: Vector2i = w.world_to_cell(pos)
			var rows := ""
			for yy in range(-2, 3):
				for xx in range(-2, 3):
					rows += w.tile(c0 + Vector2i(xx, yy))
				rows += "/"
			blog("  vizinhança(célula %s) %s %s próximo_wp=%s" % [str(c0), rows, str(near_doors), str(path[0] if not path.is_empty() else "-")])
			var cols := []
			for ci in me.get_slide_collision_count():
				var cc = me.get_slide_collision(ci)
				cols.append("%s@%s" % [str(cc.get_collider().name), str(cc.get_normal())])
			blog("  vel=%s chão=%s agachado=%.1f yaw=%.2f colisões=%s fresta=%s" % [str(me.velocity), str(me.is_on_floor()), me.crouch_amount, me.rotation.y, str(cols), str(me._traversing)])
			if path.size() > 1:
				var bc: Vector2i = w.world_to_cell(path[0])
				if bc != w.world_to_cell(pos) and my_astar and my_astar.is_in_boundsv(bc):
					my_astar.set_point_solid(bc, true)
					blocked.append({"cell": bc, "until": t + 40.0})
			# empurrãozinho: pula o ponto travado (um jogador de verdade desviaria da folha da porta)
			if path.size() > 1 and not me.is_rat:
				var nxt: Vector3 = path[1]
				me.global_position = Vector3(nxt.x, pos.y, nxt.z)
				blog("  (bot foi empurrado para %.1f,%.1f para seguir)" % [nxt.x, nxt.z])
			path.clear()
			repath_t = 0.0
			# desvio: dá um passo de lado (folha de porta aberta encosta no corredor)
			var side: Vector3 = me.global_basis.x * (1.3 if randf() < 0.5 else -1.3)
			detour_pt = pos + side
			detour_until = t + 1.2
			escape_until = t + 3.0
		stuck_t = 0.0
		stuck_ref = pos
	return false


func _open_doors_ahead(delta: float) -> void:
	door_cd -= delta
	if door_cd > 0.0:
		return
	var pos: Vector3 = me.global_position
	var ahead: Vector3 = pos + (-me.global_basis.z) * 1.4
	for i in w._doors.size():
		var d: Dictionary = w._doors[i]
		if not d.open and _dist(ahead, d.pos) < 1.6:
			w.request_door.rpc_id(1, i)
			door_cd = 0.8
			return


# ---------- jogo ----------

func _play(delta: float) -> void:
	_watch(delta)
	if w.ended != "":
		_stop_moving()
		if not done:
			done = true
			blog("FIM da partida: '%s' andar=%d capturas=%d" % [w.ended, w.floor_idx + 1, w.captures])
			get_root_wait()
		return
	if w.ride_active or not w.round_running or me == null or not is_instance_valid(me):
		_stop_moving()
		return
	if me.dying:
		_stop_moving()
		return
	if mode == "passive":
		_passive(delta)
		return
	if me.is_rat:
		_stop_moving()
		return
	# armário: espera o monstro desistir
	if me.is_hidden:
		_stop_moving()
		var mk: int = w.monster.marked_peer
		if mk != my_id and t - act_cd > 2.0:
			_leave_closet()
		return
	var mon: CharacterBody3D = w.monster
	var marked: bool = mon.marked_peer == my_id and not (mode == "bad" and w.floor_idx == w.FLOORS_DATA.FLOORS.size() - 1)
	if marked:
		_flee(delta)
		return
	if _curiosity(delta):
		return
	if _rescue(delta):
		return
	_do_floor_task(delta)


func get_root_wait() -> void:
	# deixa o anfitrião esperar um pouco os clientes verem o final
	var tm := create_timer(4.0 if role == "host" else 1.0)
	tm.timeout.connect(func():
		_report(w.ended)
		quit(0))


## Olhar para o monstro (curiosidade) e ajudar a pegar a marca de um amigo.
func _curiosity(delta: float) -> bool:
	var mon: CharacterBody3D = w.monster
	if mon.vanished or mon.state == mon.State.IDLE or mon.state == mon.State.KILL:
		return false
	var d: float = _dist(mon.global_position, me.global_position)
	if mode in ["careful", "nomonster", "bad"]:
		return false # modo cuidadoso: nunca olha de propósito (só se o monstro entrar na vista)
	look_roll_cd -= delta
	if t < look_until:
		_face_with_pitch(mon.look_point())
		_stop_moving()
		return true
	if d < 11.0 and look_roll_cd <= 0.0:
		look_roll_cd = 6.0
		var friend_marked: bool = mon.marked_peer != 0 and mon.marked_peer != my_id
		if friend_marked or randf() < 0.45:
			look_until = t + 1.6
	return false


func _leave_closet() -> void:
	me.is_hidden = false
	if hide_idx >= 0:
		me.global_position = w.closets[hide_idx].exit
	me.velocity = Vector3.ZERO
	hide_idx = -1


func _flee(delta: float) -> void:
	var mon: CharacterBody3D = w.monster
	var pos: Vector3 = me.global_position
	# 1) armário perto e monstro ainda longe
	var best := -1
	var bd := 1e9
	for i in w.closets.size():
		var dd := _dist(pos, w.closets[i].pos)
		if dd < bd:
			bd = dd
			best = i
	var md := _dist(mon.global_position, pos)
	if best >= 0 and bd < 9.0 and md > bd * 1.2 + 2.0 and mon.state == mon.State.CHASE:
		if _go(w.closets[best].exit, true, 0.9, delta):
			hide_idx = best
			me._closet = best
			me.is_hidden = true
			me.global_position = w.closets[best].pos
			me.velocity = Vector3.ZERO
			w.report_noise.rpc_id(1, w.closets[best].pos, 8.0)
			act_cd = t
			blog("escondeu no armário %d (monstro a %.1f m)" % [best, md])
		return
	# 2) corre até um amigo para passar a marca (ele olha para o monstro)
	var friend := -1
	var fd := 1e9
	for id in _alive_peers():
		if id == my_id:
			continue
		var fp: Node3D = w.get_player(id)
		var dd2 := _dist(pos, fp.global_position)
		if dd2 < fd:
			fd = dd2
			friend = id
	if friend != -1 and fd > 3.0:
		_go(w.get_player(friend).global_position, true, 3.0, delta)
	else:
		# 3) sem amigo: corre para longe do monstro, dando voltas (ponto aleatório do mapa longe dele)
		if path.is_empty() or _dist(pos, path_goal) < 2.0 or _dist(mon.global_position, path_goal) < 8.0:
			var cand: Vector3 = w.random_nav_point()
			for k in 6:
				if _dist(cand, mon.global_position) > 15.0:
					break
				cand = w.random_nav_point()
			path_goal = cand
			path = _my_path(pos, cand)
			repath_t = 2.0
		_go(path_goal, true, 1.0, delta)


## Alguém virou rato: o vivo mais perto pega no colo, leva até a cama elétrica e liga.
func _rescue(delta: float) -> bool:
	if w.bed_info().is_empty():
		return false
	var rats := []
	for id in _peers():
		var p: Node3D = w.get_player(id)
		if p and p.is_rat and not p.dying:
			rats.append(id)
	var carried: int = w.carrier_of(my_id)
	if rats.is_empty() and carried == 0 and w.bed_info().rat == 0:
		return false
	var bed_pos: Vector3 = w.bed_info().pos
	if carried != 0:
		if _go(bed_pos + Vector3(0, 0, 1.0), false, 1.6, delta):
			if t - act_cd > 1.0:
				act_cd = t
				w.request_bed.rpc_id(1)
		return true
	if w.bed_info().rat != 0:
		# cama com rato: alguém vivo liga (o mais perto da cama)
		if _alive_peers().find(my_id) == 0 or _closest_alive_to(bed_pos) == my_id:
			if _go(bed_pos + Vector3(0, 0, 1.0), false, 1.6, delta) and t - act_cd > 2.0:
				act_cd = t
				w.request_bed.rpc_id(1)
			return true
		return false
	# rato solto: o vivo mais perto dele vai buscar
	var target := -1
	var best := 1e9
	for r in rats:
		if w.carrier_of(r) != 0 or w.get_player(r).carried_by != 0:
			continue
		var dd := _dist(w.get_player(r).global_position, me.global_position)
		if dd < best:
			best = dd
			target = r
	if target == -1:
		return false
	if _closest_alive_to(w.get_player(target).global_position) != my_id:
		return false
	if _go(w.get_player(target).global_position, false, 1.6, delta) and t - act_cd > 0.8:
		act_cd = t
		w.request_carry.rpc_id(1, target)
	return true


func _closest_alive_to(pos: Vector3) -> int:
	var best := -1
	var bd := 1e9
	for id in _alive_peers():
		var dd: float = _dist(w.get_player(id).global_position, pos)
		if dd < bd:
			bd = dd
			best = id
	return best


func _do_floor_task(delta: float) -> void:
	var tk: Node3D = w.tasks
	var total: int = w.fuse_count
	var done_items: int = w.fuses_taken.count(true)
	if done_items >= total:
		_go_elevator(delta)
		return
	if tk.kind == "":
		_task_fuses(delta)
	else:
		_task_station(delta, tk)


func _task_fuses(delta: float) -> void:
	var k := -1
	for i in w.fuse_count:
		if not w.fuses_taken[i]:
			k = i
			break
	if k == -1:
		return
	var fp: Vector3 = w.fuse_nodes[k].global_position
	var alive := _alive_peers()
	# todos vão juntos; o de menor id pega, os outros servem de ajudante
	var taker: bool = alive.size() > 0 and alive[0] == my_id
	if _go(fp, false, 2.5 if taker else 4.5, delta):
		if taker and t - act_cd > 1.2:
			act_cd = t
			w.request_fuse.rpc_id(1, k)


func _go_elevator(delta: float) -> void:
	var slots := [Vector2i(47, 12), Vector2i(47, 14), Vector2i(47, 13), Vector2i(46, 12), Vector2i(46, 14), Vector2i(46, 13)]
	var rk: int = maxi(_peers().find(my_id), 0)
	var cab: Vector3 = w.cell_to_world(slots[rk % 6])
	var inside: bool = w.world_to_cell(me.global_position) in w._exit_cells
	if not inside:
		var hall: Vector3 = w.cell_to_world(Vector2i(43, 13))
		var sprint_it: bool = w.monster.state != w.monster.State.IDLE
		if not hall_done:
			if _go(hall, sprint_it, 0.6, delta):
				hall_done = true
		else:
			if _dist(me.global_position, hall) > 4.0:
				hall_done = false
				return
			# a cabine fica fora da grade de navegação: entra em linha reta, alinhado com a porta
			_face(Vector3(cab.x, 0.0, hall.z if me.global_position.x < 50.4 else cab.z)); me.global_position.z = move_toward(me.global_position.z, hall.z, 0.0)
			_press("move_forward", true)
			_press("sprint", false)
		return
	_go(cab, false, 0.7, delta)
	if mode == "bad" and w.floor_idx == w.FLOORS_DATA.FLOORS.size() - 1 and role == "host" and not forced_mark_done:
		if w._all_in_elevator() or true:
			pass
	# o de menor id aperta o botão quando todos estão dentro
	var alive := _alive_peers()
	if alive.size() > 0 and alive[0] == my_id and w._all_in_elevator() and t - act_cd > 3.0 and w.floor_idx < w.FLOORS_DATA.FLOORS.size() - 1:
		act_cd = t
		w.request_ride.rpc_id(1)


# ---------- tarefas em equipe ----------

func _station(n: int) -> Vector3:
	return w.tasks.stations.get(n, Vector3.INF)


func _near_station(n: int, delta: float) -> bool:
	var sp: Vector3 = _station(n)
	if sp == Vector3.INF:
		return false
	return _go(sp + Vector3(0.7, 0, 0), false, 1.4, delta)


func _hold(n: int) -> void:
	if held_n == n and t - hold_since > 6.0 and t > refresh_ok:
		held_n = 0 # reaperta de tempos em tempos (o anfitrião pode ter ignorado o 1º aperto)
	if held_n != n:
		w.tasks.press.rpc_id(1, n)
		held_n = n
		hold_since = t


func _release() -> void:
	if held_n != 0:
		w.tasks.release.rpc_id(1)
		held_n = 0


func _task_station(delta: float, tk: Node3D) -> void:
	if tk.stage != last_stage:
		# o anfitrião soltou todo mundo ao fechar a etapa: aperta de novo
		last_stage = tk.stage
		held_n = 0
		hold_since = t
	var alive := _alive_peers()
	var N := alive.size()
	var r := alive.find(my_id)
	if r < 0:
		return
	match tk.kind:
		"bombas": _task_bombas(delta, tk, N, r)
		"escada": _task_escada(delta, tk, N, r)
		"reles": _task_reles(delta, tk, N, r)


func _task_bombas(delta: float, tk: Node3D, N: int, r: int) -> void:
	var p: float = tk.pressure
	if N >= 2 and r == 0:
		if _near_station(1, delta):
			_hold(1)
		return
	if N == 1:
		# sozinho: renova o manômetro (vale 15 s depois de soltar) e mantém a pressão com bomba/purga
		if latch_cd <= 0.0 and held_n != 1:
			if _near_station(1, delta):
				_hold(1)
				latch_cd = 9.0
		latch_cd -= delta
		if held_n == 1:
			if t - hold_since > 0.6:
				_release()
			return
		if p < 56.0 and _near_station(2, delta):
			_hold(2)
		elif p > 66.0 and _near_station(3, delta):
			_hold(3)
		else:
			_release()
		return
	# 2 ou mais: o 1 segura o manômetro; os outros cuidam da bomba e da purga
	var role_pump := r == 1
	var role_purge := (r == 2) or (N == 2 and r == 1)
	if N == 2:
		if p < 57.0 and _near_station(2, delta):
			_hold(2)
		elif p > 64.0 and _near_station(3, delta):
			_hold(3)
		else:
			_release()
	elif role_pump:
		if p < 62.0 and _near_station(2, delta):
			_hold(2)
		else:
			_release()
	elif role_purge:
		if p > 64.0 and _near_station(3, delta):
			_hold(3)
		else:
			_release()


func _task_escada(delta: float, tk: Node3D, N: int, r: int) -> void:
	var slot := int(floor(Time.get_unix_time_from_system() / 0.7)) # relógio comum entre processos
	if N == 1:
		# sozinho: pé de cabra vale 15 s depois de soltar: renova e marreta A/B em seguida
		if tk.hits == 0 and latch_cd <= 0.0 and held_n != 3:
			if _near_station(3, delta):
				_hold(3)
				latch_cd = 12.0
				return
		latch_cd -= delta
		if held_n == 3:
			if t - hold_since > 0.5:
				_release()
			return
		var n := 1 + (slot % 2)
		if _near_station(n, delta) and taps_cd <= 0.0:
			taps_cd = 0.0
		taps_cd -= delta
		if _dist(me.global_position, _station(n)) < 2.2 and slot != task_clock:
			task_clock = slot
			w.tasks.press.rpc_id(1, n)
			get_root_release_soon()
		return
	if r == 0:
		if _near_station(3, delta):
			_hold(3)
		return
	if N == 2:
		var n2 := 1 + (slot % 2)
		_near_station(n2, delta)
		if _dist(me.global_position, _station(n2)) < 2.2 and slot != task_clock:
			task_clock = slot
			w.tasks.press.rpc_id(1, n2)
			get_root_release_soon()
		return
	if r == 1 or r == 2:
		var mine := r # estação 1 e 2
		if _near_station(mine, delta):
			var parity := (slot % 2) == (mine - 1)
			if parity and slot != task_clock:
				task_clock = slot
				w.tasks.press.rpc_id(1, mine)
				get_root_release_soon()


func get_root_release_soon() -> void:
	var tm := create_timer(0.15)
	tm.timeout.connect(func():
		if is_instance_valid(me) and w:
			w.tasks.release.rpc_id(1))


func _task_reles(delta: float, tk: Node3D, N: int, r: int) -> void:
	var mine := []
	for n in [1, 2, 3, 4]:
		if (n - 1) % N == r:
			mine.append(n)
	if mine.is_empty():
		return
	# etapa A: acertar os valores (toques curtos). Só o painel que ainda não está certo.
	var all_ok := true
	for n in [1, 2, 3, 4]:
		if tk.values[n - 1] != tk.code[n - 1]:
			all_ok = false
	if not all_ok:
		for n in mine:
			if tk.values[n - 1] != tk.code[n - 1]:
				if _near_station(n, delta) and taps_cd <= 0.0:
					w.tasks.press.rpc_id(1, n)
					get_root_release_soon()
					taps_cd = 0.5
				taps_cd -= delta
				return
		_stop_moving()
		return
	# etapa B: todos seguram ao mesmo tempo (com menos de 4 jogadores, cada um passa pelos seus painéis)
	if N >= 4:
		if _near_station(mine[0], delta):
			_hold(mine[0])
	else:
		var idx := int(floor((t - hold_since) / 1.5)) % mine.size()
		var n3: int = mine[idx if held_n != 0 else 0]
		if _near_station(n3, delta):
			_hold(n3)
			if t - hold_since > 0.7:
				_release()
				# passa para o próximo painel
				mine.append(mine.pop_front())


# ---------- modo passivo (para forçar a derrota) ----------

func _passive(delta: float) -> void:
	if me.is_rat or me.is_hidden:
		_stop_moving()
		return
	var mon: CharacterBody3D = w.monster
	if mon.vanished or mon.state == mon.State.IDLE:
		_stop_moving()
		return
	var d: float = _dist(mon.global_position, me.global_position)
	if mon.marked_peer == my_id:
		_stop_moving()
		return
	if d < 11.0:
		_face_with_pitch(mon.look_point())
		_stop_moving()
	else:
		_go(mon.global_position, false, 5.0, delta)


# ---------- observação ----------

func _watch(_delta: float) -> void:
	if (mode == "nomonster" or mode == "bad") and role == "host" and w.monster.state != 0 and not forced_mark_done:
		w.monster.vanish() # só testa as tarefas, sem monstro
	if mode == "bad" and role == "host" and not forced_mark_done and w.floor_idx == w.FLOORS_DATA.FLOORS.size() - 1 and w.fuses_taken.count(true) == w.fuse_count:
		# final ruim: o último jogador da lista entra no elevador JÁ marcado
		forced_mark_done = true
		w.monster.vanish()
		var victim: int = _peers().back()
		w.monster.marked_peer = victim
		blog("forçou a marca no jogador %d antes de entrar no elevador (final ruim esperado)" % victim)
	if w.floor_idx != last_floor:
		if last_floor >= 0:
			floor_times[last_floor] = t - floor_t0
			blog("andar %d concluído em %.0f s" % [last_floor + 1, t - floor_t0])
		last_floor = w.floor_idx
		hall_done = false
		held_n = 0
		task_clock = 0.0
		floor_t0 = t
		blog("entrou no andar %d (%s) | monstro possuído=%s | tarefa='%s'" % [w.floor_idx + 1, w.FLOORS_DATA.FLOORS[w.floor_idx].name, str(w.monster.is_possessed()), w.tasks.kind])
	var mk: int = w.monster.marked_peer
	if mk != last_marked:
		if mk != 0:
			marks += 1
			var mp: Node3D = w.get_player(mk)
			blog("monstro marcou o jogador %d (estado=%d, possuído=%s, distância=%.1f m, escondido=%s)" % [mk, w.monster.state, str(w.monster.is_possessed()), _dist(w.monster.global_position, mp.global_position) if mp else -1.0, str(mp.is_hidden) if mp else "?"])
		else:
			var lp: Node3D = w.get_player(last_marked)
			blog("marca saiu (era do jogador %d; distância ao monstro %.1f m; estado do monstro=%d)" % [last_marked, _dist(w.monster.global_position, lp.global_position) if lp else -1.0, w.monster.state])
		last_marked = mk
	if w.captures != last_caps:
		blog("capturas=%d (alguém virou rato)" % w.captures)
		last_caps = w.captures
	if t - status_t > 25.0:
		status_t = t
		if w.tasks.kind != "":
			status_t -= 15.0
			blog("tarefa=%s etapa=%d pressão=%.0f progresso=%.2f marretadas=%d valores=%s código=%s seguro=%d estações=%s" % [w.tasks.kind, w.tasks.stage, w.tasks.pressure, w.tasks.progress, w.tasks.hits, str(w.tasks.values), str(w.tasks.code), held_n, str(w.tasks.stations)])
		blog("status andar=%d pos=(%.1f,%.1f) fusiveis=%d/%d rato=%s escondido=%s morrendo=%s ride=%s rodando=%s monstro(estado=%d marcado=%d dist=%.1f) hall=%s portas_elev=%s vel=%s col=%s" % [w.floor_idx + 1, me.global_position.x, me.global_position.z, w.fuses_taken.count(true), w.fuse_count, str(me.is_rat), str(me.is_hidden), str(me.dying), str(w.ride_active), str(w.round_running), w.monster.state, w.monster.marked_peer, _dist(w.monster.global_position, me.global_position), str(w.world_to_cell(me.global_position) in w._exit_cells), str(w._elev_open), str(me.velocity), str(_cols())])


func _cols() -> Array:
	var cols := []
	for ci in me.get_slide_collision_count():
		var cc = me.get_slide_collision(ci)
		cols.append("%s@%s" % [str(cc.get_collider().name), str(cc.get_normal())])
	return cols


func _report(result: String) -> void:
	frame_times.sort()
	var cnt := frame_times.size()
	var avg := 0.0
	for f in frame_times:
		avg += f
	avg = avg / maxf(cnt, 1)
	var p99: float = frame_times[int(cnt * 0.99)] if cnt > 10 else 0.0
	print("[RESULTADO] role=%s id=%d jogadores=%d modo=%s final=%s andar=%d capturas=%d marcas=%d travas=%d tempo=%.0fs quadro_medio=%.1fms quadro_p99=%.1fms pior_quadro=%.0fms" % [
		role, my_id, n_players, mode, result, (w.floor_idx + 1) if w else 0, w.captures if w else 0, marks, stuck_events, t, avg * 1000.0, p99 * 1000.0, worst_frame * 1000.0])
	for k in floor_times.keys():
		print("[ANDAR] %d: %.0f s" % [k + 1, floor_times[k]])
