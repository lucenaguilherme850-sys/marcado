extends CanvasLayer
## HUD simples: 5 fusíveis no topo (como objetivo), mira e barra de estamina.

const FUSE_COUNT := 5

var _fuse_boxes: Array[ColorRect] = []
var _stamina_bar: ColorRect
var _stamina_bg: ColorRect
var _fuse_label: Label
var _debug: Label


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Objetivo no topo, no meio, meio transparente.
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.position = Vector2(-110, 16)
	top.modulate = Color(1, 1, 1, 0.55)
	root.add_child(top)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	top.add_child(row)
	for i in FUSE_COUNT:
		var box := ColorRect.new()
		box.custom_minimum_size = Vector2(32, 32)
		box.color = Color(0.25, 0.25, 0.25)
		row.add_child(box)
		_fuse_boxes.append(box)

	_fuse_label = Label.new()
	_fuse_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fuse_label.text = "FUSÍVEIS 0/%d" % FUSE_COUNT
	top.add_child(_fuse_label)

	# Mira: um ponto pequeno no centro.
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.5)
	dot.size = Vector2(4, 4)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.position = Vector2(-2, -2)
	root.add_child(dot)

	# Dica de controles, some depois de alguns segundos.
	var hint := Label.new()
	hint.text = "Clique na tela do jogo para controlar\nWASD andar  |  Mouse olhar  |  Shift correr  |  Ctrl ou C agachar  |  F lanterna  |  Esc soltar o mouse"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position = Vector2(-330, -110)
	hint.custom_minimum_size = Vector2(660, 0)
	hint.modulate = Color(1, 1, 1, 0.8)
	root.add_child(hint)
	get_tree().create_timer(12.0).timeout.connect(func(): if is_instance_valid(hint): hint.queue_free())

	# Diagnóstico no canto inferior esquerdo (protótipo). F3 esconde.
	_debug = Label.new()
	_debug.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_debug.position = Vector2(12, -70)
	_debug.modulate = Color(0.6, 1, 0.6, 0.85)
	_debug.add_theme_font_size_override("font_size", 13)
	root.add_child(_debug)
	_ignore_mouse(root)

	# Estamina embaixo, no meio.
	_stamina_bg = ColorRect.new()
	_stamina_bg.color = Color(0, 0, 0, 0.4)
	_stamina_bg.size = Vector2(240, 6)
	_stamina_bg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_stamina_bg.position = Vector2(-120, -40)
	root.add_child(_stamina_bg)

	_stamina_bar = ColorRect.new()
	_stamina_bar.color = Color(0.9, 0.9, 0.9, 0.8)
	_stamina_bar.size = Vector2(240, 6)
	_stamina_bg.add_child(_stamina_bar)


func set_stamina(ratio: float, exhausted: bool) -> void:
	_stamina_bar.size.x = 240.0 * clamp(ratio, 0.0, 1.0)
	_stamina_bar.color = Color(0.85, 0.3, 0.25, 0.9) if exhausted else Color(0.9, 0.9, 0.9, 0.8)
	# Só aparece quando não está cheia, para não poluir a tela.
	_stamina_bg.visible = ratio < 0.999


func set_fuses(found: int) -> void:
	for i in FUSE_COUNT:
		_fuse_boxes[i].color = Color(0.95, 0.8, 0.3) if i < found else Color(0.25, 0.25, 0.25)
	_fuse_label.text = "FUSÍVEIS %d/%d" % [found, FUSE_COUNT]


func _ignore_mouse(node: Node) -> void:
	# Nenhum elemento do HUD pode capturar o mouse (a mira no centro bloqueava o olhar).
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		_ignore_mouse(c)


func set_debug(text: String) -> void:
	_debug.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		_debug.visible = not _debug.visible
