extends SceneTree
## Cenas: tocam, travam o jogador, podem ser puladas, e as configurações podem desligar tudo.
const Cutscene := preload("res://scripts/cutscene.gd")
var ok := true
var step := -1
var t := 0.0
var scene: CanvasLayer
var finished_flag := false

func check(cond: bool, label: String) -> void:
	print(("[OK]   " if cond else "[FALHOU] ") + label)
	if not cond:
		ok = false

func _initialize() -> void:
	Cutscene.disabled = false


func _begin() -> void:
	root.get_node("/root/Settings").set_value("skip_cutscenes", false)
	check(Cutscene.estimate(["abc"]) > 0.0, "cena tem duração estimada")
	scene = Cutscene.play(root, ["Linha um.", "Linha dois."])
	check(scene != null and Cutscene.active, "cena começa e trava o jogador")
	scene.finished.connect(func(): finished_flag = true)
	step = 0
	t = 0.0


func _process(delta: float) -> bool:
	t += delta
	if step == -1:
		_begin()
	elif step == 0 and t > 1.5:
		var ev := InputEventKey.new()
		ev.keycode = KEY_SPACE
		ev.pressed = true
		scene._input(ev)
		step = 1
		t = 0.0
	elif step == 1 and finished_flag:
		check(not Cutscene.active, "pular termina a cena e solta o jogador")
		# final com cartão: pular mostra o cartão, finish() fecha
		scene = Cutscene.play(root, ["Uma linha."], {"final": "FIM"})
		finished_flag = false
		scene.finished.connect(func(): finished_flag = true)
		step = 2
		t = 0.0
	elif step == 2 and t > 1.2:
		scene.skip()
		check(scene._at_final and scene._label.text == "FIM", "pular mostra o cartão final")
		scene.finish()
		step = 3
		t = 0.0
	elif step == 3 and finished_flag:
		check(not Cutscene.active, "finish() fecha o cartão final")
		root.get_node("/root/Settings").set_value("skip_cutscenes", true)
		check(Cutscene.play(root, ["x"]) == null and Cutscene.estimate(["abc"]) == 0.0, "opção 'pular cenas' desliga tudo")
		root.get_node("/root/Settings").set_value("skip_cutscenes", false)
		print("RESULTADO: ", "TUDO OK" if ok else "COM FALHAS")
		quit(0 if ok else 1)
	elif t > 20.0:
		check(false, "tempo esgotado no passo %d" % step)
		quit(1)
	return false
