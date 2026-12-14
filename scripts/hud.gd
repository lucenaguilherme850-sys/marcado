extends CanvasLayer
## HUD simples: 5 fusíveis no topo (como objetivo), mira e barra de estamina.

const FUSE_COUNT := 6 # máximo de caixinhas na tela

var _fuse_boxes: Array[ColorRect] = []
var _stamina_bar: ColorRect
var _stamina_bg: ColorRect
var _fuse_label: Label
var _debug: Label
var _prompt: Label
var _message: Label
var _center: Label
var _captures: Label
var _vignette: ColorRect
var _scare: Control
var _closet_view: Control
var _grain: ColorRect
var _tension := 0.0
var _msg_time := 0.0
var _marked := false
var _pulse := 0.0
var _vig_strength := 0.0
var _note_panel: PanelContainer
var _note_label: Label
var _note_time := 0.0
var _fade: ColorRect
var _uv_bg: ColorRect
var _uv_bar: ColorRect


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
	_fuse_label.text = "1º ANDAR  |  FUSÍVEIS 0/5"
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
	hint.text = "Clique na tela do jogo para controlar\n%s %s %s %s andar  |  %s correr  |  %s agachar  |  %s lanterna  |  %s pegar e esconder  |  Esc configurações" % [
		Settings.bind_text("move_forward"), Settings.bind_text("move_left"), Settings.bind_text("move_back"), Settings.bind_text("move_right"),
		Settings.bind_text("sprint"), Settings.bind_text("crouch"), Settings.bind_text("flashlight"), Settings.bind_text("interact")]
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
	_debug.visible = false
	root.add_child(_debug)
	# Granulado de filme, vinheta escura e leve distorção de cor (aumentam com a tensão).
	_grain = ColorRect.new()
	_grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	var gsh := Shader.new()
	gsh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float tension = 0.0;
float rand(vec2 co) { return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float ab = 0.001 + tension * 0.0022;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(ab, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(ab, 0.0)).b;
	float n = rand(uv * 731.0 + fract(TIME * 13.7)) - 0.5;
	col += n * (0.06 + tension * 0.05);
	float d = distance(UV, vec2(0.5));
	col *= 1.0 - smoothstep(0.35, 0.85, d) * (0.75 + tension * 0.2);
	COLOR = vec4(col, 1.0);
}
"""
	var gm := ShaderMaterial.new()
	gm.shader = gsh
	_grain.material = gm
	_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Camada própria, desenhada antes do HUD, para o efeito não borrar os textos.
	var grain_layer := CanvasLayer.new()
	grain_layer.layer = -1
	grain_layer.add_child(_grain)
	add_child(grain_layer)

	# Borda vermelha quando você está marcado (shader simples de vinheta).
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	float d = distance(UV, vec2(0.5));
	COLOR = vec4(0.6, 0.0, 0.0, smoothstep(0.35, 0.75, d) * strength);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_vignette.material = sm
	root.add_child(_vignette)
	root.move_child(_vignette, 0)

	_prompt = _make_label(root, Control.PRESET_CENTER, Vector2(-150, 30), 300, 18)
	_message = _make_label(root, Control.PRESET_CENTER, Vector2(-400, -140), 800, 22)
	_center = _make_label(root, Control.PRESET_CENTER, Vector2(-400, -60), 800, 34)
	_captures = _make_label(root, Control.PRESET_CENTER_TOP, Vector2(-110, 80), 220, 14)
	_captures.modulate = Color(1, 0.7, 0.7, 0.6)

	# Tela do susto: escuro com dois olhos pálidos enormes, por um instante.
	_scare = Control.new()
	_scare.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scare.visible = false
	var black := ColorRect.new()
	black.color = Color(0.03, 0.02, 0.02)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scare.add_child(black)
	for x in [-1, 1]:
		var eye := ColorRect.new()
		eye.color = Color(0.9, 0.87, 0.75)
		eye.size = Vector2(150, 50)
		eye.set_anchors_preset(Control.PRESET_CENTER)
		eye.position = Vector2(x * 140 - 75, -80)
		_scare.add_child(eye)
	root.add_child(_scare)

	# Visão de dentro do armário: tudo escuro menos uma fresta.
	_closet_view = Control.new()
	_closet_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_closet_view.visible = false
	var slit_top := ColorRect.new()
	slit_top.color = Color(0.02, 0.015, 0.01)
	slit_top.anchor_right = 1.0
	slit_top.anchor_bottom = 0.46
	_closet_view.add_child(slit_top)
	var slit_bottom := ColorRect.new()
	slit_bottom.color = Color(0.02, 0.015, 0.01)
	slit_bottom.anchor_top = 0.54
	slit_bottom.anchor_right = 1.0
	slit_bottom.anchor_bottom = 1.0
	_closet_view.add_child(slit_bottom)
	root.add_child(_closet_view)
	root.move_child(_closet_view, 1)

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

	# Carga da luz roxa, logo acima da estamina.
	_uv_bg = ColorRect.new()
	_uv_bg.color = Color(0, 0, 0, 0.4)
	_uv_bg.size = Vector2(160, 5)
	_uv_bg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_uv_bg.position = Vector2(-80, -52)
	root.add_child(_uv_bg)
	_uv_bar = ColorRect.new()
	_uv_bar.size = Vector2(160, 5)
	_uv_bg.add_child(_uv_bar)


func set_stamina(ratio: float, exhausted: bool) -> void:
	_stamina_bar.size.x = 240.0 * clamp(ratio, 0.0, 1.0)
	_stamina_bar.color = Color(0.85, 0.3, 0.25, 0.9) if exhausted else Color(0.9, 0.9, 0.9, 0.8)
	# Só aparece quando não está cheia, para não poluir a tela.
	_stamina_bg.visible = ratio < 0.999


func set_fuses(found: int, total := 5, label := "FUSÍVEIS", floor_name := "1º ANDAR") -> void:
	for i in FUSE_COUNT:
		_fuse_boxes[i].visible = i < total
		_fuse_boxes[i].color = Color(0.95, 0.8, 0.3) if i < found else Color(0.25, 0.25, 0.25)
	_fuse_label.text = "%s  |  %s %d/%d" % [floor_name, label, found, total]


## Tela preta (viagem de elevador): 1.0 escurece, 0.0 clareia.
func fade_to(alpha: float, secs: float) -> void:
	if _fade == null:
		_fade = ColorRect.new()
		_fade.color = Color.BLACK
		_fade.modulate.a = 0.0
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_fade)
		move_child(_fade, 0) # fica atrás dos textos do HUD, na frente do jogo
	create_tween().tween_property(_fade, "modulate:a", alpha, secs)


func _ignore_mouse(node: Node) -> void:
	# Nenhum elemento do HUD pode capturar o mouse (a mira no centro bloqueava o olhar).
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		_ignore_mouse(c)


func _make_label(parent: Control, preset: int, pos: Vector2, width: float, font: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.position = pos
	l.custom_minimum_size = Vector2(width, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", font)
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	if _note_time > 0.0:
		_note_time -= delta
		if _note_time <= 0.0:
			hide_note()
	if _msg_time > 0.0:
		_msg_time -= delta
		if _msg_time <= 0.0:
			_message.text = ""
	_pulse += delta * (6.0 if _marked else 2.0)
	var target := (0.75 + 0.25 * sin(_pulse)) if _marked else 0.0
	_vig_strength = lerpf(_vig_strength, target, delta * 4.0)
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", _vig_strength)


func show_note(text: String) -> void:
	if _note_panel == null:
		_note_panel = PanelContainer.new()
		_note_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_note_panel.set_anchors_preset(Control.PRESET_CENTER)
		_note_panel.custom_minimum_size = Vector2(460, 0)
		_note_panel.position = Vector2(-230, -150)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.78, 0.72, 0.55, 0.95)
		sb.set_content_margin_all(22)
		sb.set_corner_radius_all(2)
		_note_panel.add_theme_stylebox_override("panel", sb)
		_note_label = Label.new()
		_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		_note_label.add_theme_color_override("font_color", Color(0.12, 0.09, 0.05))
		_note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_note_panel.add_child(_note_label)
		add_child(_note_panel)
	_note_label.text = text
	_note_panel.visible = true
	_note_time = 14.0


func hide_note() -> void:
	if _note_panel:
		_note_panel.visible = false
	_note_time = 0.0


func note_open() -> bool:
	return _note_panel != null and _note_panel.visible


func set_prompt(text: String) -> void:
	_prompt.text = text


func show_message(text: String, secs: float) -> void:
	_message.text = text
	_msg_time = secs


func set_center(text: String) -> void:
	_center.text = text


func set_captures(caps: int, max_caps: int) -> void:
	_captures.text = "capturas %d/%d" % [caps, max_caps] if caps > 0 else ""


func set_tension(v: float) -> void:
	_tension = lerpf(_tension, v, 0.1)
	(_grain.material as ShaderMaterial).set_shader_parameter("tension", _tension)


func set_hidden(hidden: bool) -> void:
	_closet_view.visible = hidden


func set_marked(marked: bool) -> void:
	_marked = marked


func jumpscare(big: bool) -> void:
	# Só um clarão vermelho rápido: o susto de verdade é o rosto 3D na frente da câmera.
	var flash := ColorRect.new()
	flash.color = Color(0.6, 0.05, 0.03, 0.55 if big else 0.3)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.5 if big else 0.3)
	tw.tween_callback(flash.queue_free)


func set_debug(text: String) -> void:
	_debug.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		_debug.visible = not _debug.visible


## Barra roxa da luz especial: aparece quando está ligada ou recarregando.
func set_uv(charge: float, on: bool, ready: bool) -> void:
	if _uv_bar == null:
		return
	_uv_bar.size.x = 160.0 * clampf(charge, 0.0, 1.0)
	_uv_bar.color = Color(0.7, 0.35, 1.0, 0.95) if on else (Color(0.55, 0.3, 0.8, 0.6) if ready else Color(0.35, 0.25, 0.45, 0.6))
	_uv_bg.visible = on or charge < 0.999


## Morte: a tela fica vermelha e escura, treme e no fim apaga (o jogo leva a pessoa de volta).
func death_fx(secs: float) -> void:
	var red := ColorRect.new()
	red.color = Color(0.45, 0.0, 0.0, 0.0)
	red.set_anchors_preset(Control.PRESET_FULL_RECT)
	red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(red)
	var txt := Label.new()
	txt.text = "O MONSTRO TE PEGOU"
	txt.set_anchors_preset(Control.PRESET_CENTER)
	txt.position = Vector2(-220, 120)
	txt.size = Vector2(440, 60)
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt.add_theme_font_size_override("font_size", 40)
	txt.add_theme_color_override("font_color", Color(0.9, 0.1, 0.08))
	txt.modulate.a = 0.0
	add_child(txt)
	var tw := create_tween()
	tw.tween_property(red, "color:a", 0.55, 0.15)
	tw.tween_property(red, "color:a", 0.25, 0.6)
	tw.parallel().tween_property(txt, "modulate:a", 1.0, 0.8).set_delay(0.6)
	tw.tween_interval(maxf(0.1, secs - 2.2))
	tw.tween_property(red, "color", Color(0, 0, 0, 1), 0.8)
	tw.tween_interval(0.4)
	tw.tween_property(red, "color:a", 0.0, 0.8)
	tw.parallel().tween_property(txt, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		red.queue_free()
		txt.queue_free())
