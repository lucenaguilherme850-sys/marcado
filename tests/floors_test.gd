extends SceneTree
## Confere os 6 andares: tudo que o jogador precisa alcançar (fusíveis, armários, bilhetes, elevador) tem caminho,
## o monstro tem onde nascer, e cada andar tem escada lacrada, portas, bilhetes e lâmpadas.
var ok := true

func check(cond: bool, label: String) -> void:
	print(("[OK]   " if cond else "[FALHOU] ") + label)
	if not cond:
		ok = false

var _ran := false

func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	_run()
	return false

func _run() -> void:
	var w: Node3D = load("res://scripts/world.gd").new()
	root.add_child(w)
	var floors: Array = w.FLOORS_DATA.FLOORS
	for i in floors.size():
		w._load_floor(i)
		var data: Dictionary = floors[i]
		var tag := "andar %d: " % (i + 1)
		w.open_gate() # no térreo o portão do saguão só abre quando a partida começa
		check(w.width == 46 and w.height == 27, tag + "tamanho 46x27")
		check(w.fuse_nodes.size() == data.fuses and w.fuse_candidates.size() >= data.fuses + 3, tag + "caixas de sobra para %d itens (%d caixas)" % [data.fuses, w.fuse_candidates.size()])
		check(w.closets.size() >= 8, tag + "pelo menos 8 armários (%d)" % w.closets.size())
		check(w.note_nodes.size() == data.notes, tag + "%d bilhetes" % data.notes)
		check(w.spawn_points.size() >= 6, tag + "6 lugares para chegar")
		check(w._exit_cells.size() == 6 and not w._elev_panels.is_empty(), tag + "área e portas do elevador")
		check(w._doors.size() >= [12, 8, 0, 0, 12, 8][i], tag + "portas que balançam (%d)" % w._doors.size())
		check(w._lights.size() >= 6, tag + "lâmpadas (%d)" % w._lights.size())
		check(w.cling_spots.size() >= 20, tag + "paredes para o monstro grudar (%d)" % w.cling_spots.size())
		var graffiti: int = w.level.find_children("Grafite*", "Label3D", true, false).size()
		check(graffiti >= 5, tag + "pichações nas paredes (%d)" % graffiti)
		var stairs := 0
		for a in w.level.find_children("*", "Area3D", true, false):
			if a.has_meta("inspect"):
				stairs += 1
		check(stairs == 1, tag + "uma escada lacrada")
		# alcançáveis a partir do elevador
		var start: Vector2i = w.world_to_cell(w.spawn_points[0])
		var reach_ok := true
		var bad := ""
		for c in w.fuse_candidates:
			if not _reaches(w, start, c):
				reach_ok = false; bad = "fusível " + str(c)
		for cl in w.closets:
			if not _reaches(w, start, cl.exit):
				reach_ok = false; bad = "armário " + str(cl.exit)
		for n in w.note_nodes:
			if not _reaches(w, start, n.global_position):
				reach_ok = false; bad = "bilhete " + str(n.global_position)
		check(reach_ok, tag + "tudo alcançável a pé" + ("" if reach_ok else " (" + bad + ")"))
		var m: Vector2i = data.monster_start
		check(not w.astar.is_point_solid(m) and _reaches(w, start, w.cell_to_world(m)), tag + "monstro nasce num lugar alcançável")
		var far: Array = w.path_between(w.cell_to_world(m), w.spawn_points[0])
		check(far.size() > 10, tag + "monstro nasce longe do elevador (caminho de %d passos)" % far.size())
	print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
	quit(0 if ok else 1)

func _reaches(w: Node3D, from: Vector2i, to_world: Vector3) -> bool:
	var to: Vector2i = w.world_to_cell(to_world)
	var tgt: Vector2i = w._nearest_open(to)
	var path: Array = w.astar.get_id_path(w._nearest_open(from), tgt)
	return not path.is_empty()
