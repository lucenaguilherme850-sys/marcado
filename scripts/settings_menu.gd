extends CanvasLayer
## Tela de configurações (aberta pela engrenagem no menu ou pelo Esc durante a partida).
## Trocar teclas, sensibilidade do mouse, inverter o eixo Y, correr e agachar segurando ou alternando.

signal closed

var _waiting_action := ""
var _bind_buttons: Dictionary = {}
var _sens_label: Label
var _fov_label: Label
var _panel: PanelContainer
var _open_frame := 0


func _ready() -> void:
	layer = 20
	_open_frame = Engine.get_process_frames()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(560, 0)
	_panel.position = Vector2(-280, -340)
	add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title := Label.new()
	title.text = "Configurações"
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	var hint := Label.new()
	hint.text = "Clique numa tecla e aperte a nova (vale botão do mouse). Esc cancela."
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	box.add_child(grid)
	for a in Settings.ACTIONS:
		var l := Label.new()
		l.text = a[1]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(200, 0)
		b.pressed.connect(_start_rebind.bind(a[0]))
		grid.add_child(b)
		_bind_buttons[a[0]] = b

	box.add_child(HSeparator.new())

	var sprint_toggle := CheckBox.new()
	sprint_toggle.text = "Correr: apertar uma vez liga e desliga (em vez de segurar)"
	sprint_toggle.button_pressed = Settings.get_value("sprint_toggle")
	sprint_toggle.toggled.connect(func(v): Settings.set_value("sprint_toggle", v))
	box.add_child(sprint_toggle)

	var crouch_toggle := CheckBox.new()
	crouch_toggle.text = "Agachar: apertar uma vez liga e desliga (em vez de segurar)"
	crouch_toggle.button_pressed = Settings.get_value("crouch_toggle")
	crouch_toggle.toggled.connect(func(v): Settings.set_value("crouch_toggle", v))
	box.add_child(crouch_toggle)

	var skip_scenes := CheckBox.new()
	skip_scenes.text = "Pular cenas (abertura, subida do elevador e finais)"
	skip_scenes.button_pressed = Settings.get_value("skip_cutscenes")
	skip_scenes.toggled.connect(func(v): Settings.set_value("skip_cutscenes", v))
	box.add_child(skip_scenes)

	var invert := CheckBox.new()
	invert.text = "Inverter o mouse para cima e para baixo"
	invert.button_pressed = Settings.get_value("invert_y")
	invert.toggled.connect(func(v): Settings.set_value("invert_y", v))
	box.add_child(invert)

	_sens_label = Label.new()
	box.add_child(_sens_label)
	var sens := HSlider.new()
	sens.min_value = 0.2
	sens.max_value = 3.0
	sens.step = 0.05
	sens.value = Settings.get_value("sensitivity")
	sens.value_changed.connect(func(v): Settings.set_value("sensitivity", v); _refresh())
	box.add_child(sens)

	_fov_label = Label.new()
	box.add_child(_fov_label)
	var fov := HSlider.new()
	fov.min_value = 60
	fov.max_value = 100
	fov.step = 1
	fov.value = Settings.get_value("fov")
	fov.value_changed.connect(func(v): Settings.set_value("fov", v); _refresh())
	box.add_child(fov)

	var vol_label := Label.new()
	vol_label.text = "Volume geral"
	box.add_child(vol_label)
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = Settings.get_value("volume")
	vol.value_changed.connect(func(v): Settings.set_value("volume", v))
	box.add_child(vol)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	var reset := Button.new()
	reset.text = "Restaurar padrão"
	reset.pressed.connect(_on_reset)
	buttons.add_child(reset)
	var close := Button.new()
	close.text = "Fechar"
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(_close)
	buttons.add_child(close)

	_refresh()


func _refresh() -> void:
	for action in _bind_buttons:
		_bind_buttons[action].text = "Aperte uma tecla..." if action == _waiting_action else Settings.bind_text(action)
	_sens_label.text = "Sensibilidade do mouse: %.2f" % Settings.get_value("sensitivity")
	_fov_label.text = "Campo de visão: %d" % int(Settings.get_value("fov"))


func _start_rebind(action: String) -> void:
	_waiting_action = action
	_refresh()


func _input(event: InputEvent) -> void:
	if _waiting_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode != KEY_ESCAPE:
				Settings.set_bind(_waiting_action, event)
			_waiting_action = ""
			_refresh()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			Settings.set_bind(_waiting_action, event)
			_waiting_action = ""
			_refresh()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and Engine.get_process_frames() > _open_frame + 1:
		get_viewport().set_input_as_handled()
		_close()


func _on_reset() -> void:
	Settings.reset_defaults()
	queue_free()
	var again: CanvasLayer = load("res://scripts/settings_menu.gd").new()
	again.closed.connect(func(): closed.emit())
	get_parent().add_child(again)


func _close() -> void:
	closed.emit()
	queue_free()
