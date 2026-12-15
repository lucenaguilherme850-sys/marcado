extends SceneTree
## Teste da fase 2 do vilão: godot --headless --path . -s res://tests/possessed_test.gd
## Fases 1 e 2 do monstro, olhos vermelhos, ouvir de mais longe e teto de velocidade abaixo do sprint.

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


func _process(delta: float) -> bool:
	t += delta
	if step == 0 and t > 0.5:
		main._solo_check.button_pressed = true
		main._on_host_pressed()
		main._request_start()
		w = main.world
		var m = w.monster
		m.reset_idle(Vector3(-50, 0, -50))
		check(not m.is_possessed(), "1º andar: fase 1, não possuído")
		m._physics_process(0.02)
		check(m.rig.eye_mat.emission.r > 0.9 and m.rig.eye_mat.emission.g > 0.8, "fase 1: olhos claros")
		w.floor_idx = 3
		check(m.is_possessed(), "4º andar: possuído")
		m._physics_process(0.02)
		check(m.rig.eye_mat.emission.g < 0.2, "fase 2: olhos vermelhos")
		m.state = m.State.WANDER
		m.position = Vector3(0, 0, 0)
		m.hear(Vector3(m.WANDER_SPEED * 0 + 15.0, 0, 0), 12.0)
		check(m.state == m.State.INVESTIGATE, "possuído ouve a 15 m um barulho de raio 12")
		w.floor_idx = 2
		m.state = m.State.WANDER
		m.hear(Vector3(15.0, 0, 0), 12.0)
		check(m.state == m.State.WANDER, "fase 1 não ouve o mesmo barulho")
		check(m.POSSESSED_SPEED_CAP < 5.6, "teto possuído abaixo do sprint (5,6)")
		check(m.POSSESSED_ATTACK_PAUSE < m.ATTACK_PAUSE, "espera menos depois do grito")
		check(w.LORE.POSSESSED_TAUNTS.size() > 0 and w.LORE.PACT_LINES.size() > 0, "falas do pacto e provocações existem")
		print("RESULTADO: " + ("TUDO OK" if ok else "COM FALHAS"))
		quit(0 if ok else 1)
		step = 1
	return false
