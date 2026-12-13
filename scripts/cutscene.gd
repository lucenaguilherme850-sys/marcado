extends CanvasLayer
## Cenas simples sobre tela preta: linhas de texto que aparecem letra por letra.
## Qualquer jogador pode pular (Espaço, Enter, E ou clique). Dá para desligar tudo nas configurações.

signal finished

const CHARS_PER_SEC := 38.0
const HOLD_AFTER_LINE := 1.5

## Enquanto uma cena toca, o jogador fica parado.
static var active := false
## Testes e capturas de tela desligam as cenas.
static var disabled := false
static var current: CanvasLayer

var lines: Array = []
var final_text := "" # cartão que fica na tela depois das linhas (usado nos finais)
var keep_until_done := false # fica preto até alguém chamar finish() (usado na viagem de elevador)
var sound: AudioStream
var _idx := 0
var _shown := 0.0
var _hold := 0.0
var _bg: ColorRect
var _label: Label
var _hint: Label
var _alpha := 0.0
var _closing := false
var _at_final := false
var _player: AudioStreamPlayer


static func _off() -> bool:
	if disabled:
		return true
	var tree := Engine.get_main_loop() as SceneTree
	var settings: Node = tree.root.get_node_or_null("Settings") if tree else null
	return settings != null and bool(settings.get_value("skip_cutscenes"))


## Toca uma cena. Devolve null se as cenas estão desligadas (e então o jogo segue direto).
static func play(parent: Node, scene_lines: Array, opts := {}) -> CanvasLayer:
	if _off():
		return null
	if is_instance_valid(current):
		current.queue_free()
		active = false
	var c: CanvasLayer = load("res://scripts/cutscene.gd").new()
	c.lines = scene_lines
	c.final_text = opts.get("final", "")
	c.keep_until_done = opts.get("keep_until_done", false)
	c.sound = opts.get("sound", null)
	c.layer = 30
	parent.add_child(c)
	return c


## Quanto tempo as linhas levam para passar sozinhas (o anfitrião espera isso antes de soltar o monstro).
static func estimate(scene_lines: Array) -> float:
	if _off():
		return 0.0
	var total := 1.0
	for l in scene_lines:
		total += float(String(l).length()) / CHARS_PER_SEC + HOLD_AFTER_LINE
	return total


func _ready() -> void:
	current = self
	active = true
	_bg = ColorRect.new()
	_bg.color = Color.BLACK
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.modulate.a = 0.0
	add_child(_bg)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_label.offset_left = 120
	_label.offset_right = -120
	_label.add_theme_font_size_override("font_size", 28)
	_label.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.position = Vector2(-300, -40)
	_hint.text = "Espaço: pular"
	_hint.modulate = Color(1, 1, 1, 0.4)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	if sound:
		_player = AudioStreamPlayer.new()
		_player.stream = sound
		_player.bus = "Mundo"
		add_child(_player)
		_player.play()
	if lines.is_empty():
		_enter_final()


func _process(delta: float) -> void:
	_alpha = move_toward(_alpha, 0.0 if _closing else 1.0, delta / 0.8)
	_bg.modulate.a = _alpha
	_label.modulate.a = _alpha
	_hint.modulate.a = 0.4 * _alpha
	if _closing:
		if _alpha <= 0.0:
			_done()
		return
	if _at_final:
		return
	var text := String(lines[_idx])
	if _shown < text.length():
		_shown = minf(_shown + CHARS_PER_SEC * delta, float(text.length()))
		_label.text = text.substr(0, int(_shown))
		_hold = HOLD_AFTER_LINE
	else:
		_hold -= delta
		if _hold <= 0.0:
			_next_line()


func _input(event: InputEvent) -> void:
	if _closing:
		return
	var pressed := false
	if event is InputEventKey and event.pressed and not event.echo:
		pressed = event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] or event.is_action_pressed("interact")
	elif event is InputEventMouseButton and event.pressed:
		pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		skip()


## Pula para o fim da cena (ou para o cartão final, se houver).
func skip() -> void:
	if _at_final or lines.is_empty():
		return
	if final_text != "":
		_enter_final()
	elif keep_until_done:
		_enter_final()
	else:
		_closing = true


## Quem chamou a cena avisa que acabou (a viagem de elevador chegou, o jogo recomeçou...).
func finish() -> void:
	_closing = true


func _next_line() -> void:
	_idx += 1
	_shown = 0.0
	if _idx >= lines.size():
		if final_text != "" or keep_until_done:
			_enter_final()
		else:
			_closing = true
		return
	_label.text = ""


func _enter_final() -> void:
	_at_final = true
	_label.text = final_text
	_label.add_theme_font_size_override("font_size", 34 if final_text != "" else 28)
	_hint.visible = false


func _done() -> void:
	if current == self:
		current = null
	active = false
	finished.emit()
	queue_free()


func _exit_tree() -> void:
	if current == self:
		current = null
		active = false
