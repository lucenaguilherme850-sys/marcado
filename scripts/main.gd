extends Node
## Menu inicial e controle da partida.
## Hospedar ou entrar pelo IP. A partida só começa com 4 jogadores (mínimo do jogo).
##
## Linha de comando para testes (depois de "--"):
##   --host            hospeda direto
##   --join=IP         entra direto no IP
##   --name=Nome       nome do jogador
##   --solo            permite começar com menos de 4 (só para testar)
##   --autostart       o anfitrião começa sozinho quando puder
##   --quit-after=N    fecha depois de N segundos (testes automáticos)
##   --sem-cena        desliga as cenas (testes)
##   --ride-after=N    (anfitrião) faz o elevador subir depois de N segundos (teste)

const WORLD_SCRIPT := preload("res://scripts/world.gd")

var world: Node3D
var match_started := false

var _menu: Control
var _name_edit: LineEdit
var _ip_edit: LineEdit
var _solo_check: CheckBox
var _status: Label
var _lobby_label: Label
var _autostart := false


func _ready() -> void:
	_build_menu()
	_build_lobby_overlay()
	Net.connection_failed.connect(func(r): _back_to_menu(r))
	Net.server_closed.connect(func(): _back_to_menu("O anfitrião saiu."))
	Net.players_changed.connect(_on_players_changed)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_handle_cmdline()


func _handle_cmdline() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--name="):
			_name_edit.text = arg.get_slice("=", 1)
		elif arg == "--solo":
			_solo_check.button_pressed = true
		elif arg == "--autostart":
			_autostart = true
		elif arg == "--sem-cena":
			preload("res://scripts/cutscene.gd").disabled = true
		elif arg.begins_with("--ride-after="):
			get_tree().create_timer(float(arg.get_slice("=", 1))).timeout.connect(func():
				if world and Net.is_host():
					world._begin_ride())
		elif arg.begins_with("--quit-after="):
			get_tree().create_timer(float(arg.get_slice("=", 1))).timeout.connect(_quit_with_report)
	for arg in OS.get_cmdline_user_args():
		if arg == "--host":
			_on_host_pressed()
		elif arg.begins_with("--join="):
			_ip_edit.text = arg.get_slice("=", 1)
			_on_join_pressed()


func _quit_with_report() -> void:
	var count: int = world.players_root.get_child_count() if world else 0
	print("[TESTE] id=%d jogadores_na_lista=%d bonecos_no_mapa=%d partida_iniciada=%s andar=%d" % [
		multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 0,
		Net.player_count(), count, match_started, world.floor_idx if world else -1])
	get_tree().quit()


# --- Botões ---

func _on_host_pressed() -> void:
	Net.local_name = _player_name()
	Net.allow_fewer_players = _solo_check.button_pressed
	var err := Net.host()
	if err != OK:
		_status.text = "Erro ao hospedar (porta %d em uso?)" % Net.DEFAULT_PORT
		return
	_enter_world()
	world.spawn_player(1)


func _on_join_pressed() -> void:
	Net.local_name = _player_name()
	var ip := _ip_edit.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"
	# O mapa é criado antes de conectar, para receber os bonecos dos outros.
	_enter_world()
	var err := Net.join(ip)
	if err != OK:
		_back_to_menu("Erro ao conectar em %s" % ip)
		return
	_status.text = "Conectando em %s..." % ip


func _player_name() -> String:
	var n := _name_edit.text.strip_edges()
	return n if not n.is_empty() else "Jogador"


# --- Partida ---

func _enter_world() -> void:
	if world:
		world.queue_free()
	world = WORLD_SCRIPT.new()
	add_child(world)
	_menu.visible = false
	_lobby_label.visible = true
	match_started = false
	_on_players_changed()


func _back_to_menu(reason: String) -> void:
	Net.leave()
	if world:
		world.queue_free()
		world = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.visible = true
	_lobby_label.visible = false
	_status.text = reason


func _on_peer_connected(id: int) -> void:
	if not Net.is_host() or world == null:
		return
	world.spawn_player(id)
	if match_started:
		_start_match.rpc_id(id)
		world.sync_state_to(id)


func _on_peer_disconnected(id: int) -> void:
	if Net.is_host() and world:
		world.monster.forget_peer(id)
		world.despawn_player(id)


func _on_players_changed() -> void:
	if _lobby_label == null:
		return
	var names := ", ".join(Net.players.values().map(func(v): return str(v)))
	var text := "Jogadores %d/%d (mínimo %d): %s" % [Net.player_count(), Net.MAX_PLAYERS, Net.MIN_PLAYERS, names]
	if match_started:
		text += "\nPartida em andamento. Cumpram a tarefa de cada andar."
	elif Net.is_host():
		if Net.can_start_match():
			text += "\nAperte ENTER para começar."
			if _autostart:
				_request_start()
		else:
			text += "\nEsperando mais %d jogador(es)..." % (Net.MIN_PLAYERS - Net.player_count())
	else:
		text += "\nEsperando o anfitrião começar."
	_lobby_label.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
		_request_start()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		if world and Net.is_host() and match_started and world.ended != "":
			world.restart_round()


func _request_start() -> void:
	if world and Net.is_host() and not match_started and Net.can_start_match():
		_start_match.rpc()


@rpc("authority", "call_local", "reliable")
func _start_match() -> void:
	match_started = true
	var scene: CanvasLayer = null
	if world:
		world.open_gate()
	if world and not world.round_running:
		scene = preload("res://scripts/cutscene.gd").play(world, preload("res://scripts/lore.gd").INTRO_LINES)
	_on_players_changed()
	if world and Net.is_host():
		# O monstro só acorda depois da abertura do anfitrião (ou na hora, se as cenas estão desligadas).
		if scene != null:
			await scene.finished
		world.start_round()


# --- Interface (feita por código) ---

func _build_menu() -> void:
	# Tela inicial com cara de jogo: foto da rua do prédio à noite (escurecida e mexendo devagar),
	# título grande que pisca como lâmpada velha, menu à esquerda e campos num painel escuro.
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.theme = _menu_theme()
	add_child(_menu)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.025)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(bg)
	var photo_path := "res://assets/texturas/bib/fundo_rua_chuva.jpg"
	if ResourceLoader.exists(photo_path):
		var photo := TextureRect.new()
		photo.texture = load(photo_path)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.set_anchors_preset(Control.PRESET_FULL_RECT)
		photo.modulate = Color(0.32, 0.34, 0.42) # noite azulada
		photo.pivot_offset = Vector2(640, 360)
		_menu.add_child(photo)
		# zoom bem lento, de um lado para o outro (respirando)
		var tw := photo.create_tween().set_loops()
		tw.tween_property(photo, "scale", Vector2(1.08, 1.08), 18.0).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(photo, "position", Vector2(-40, -10), 18.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(photo, "scale", Vector2(1.0, 1.0), 18.0).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(photo, "position", Vector2.ZERO, 18.0).set_trans(Tween.TRANS_SINE)
	# escurece o lado esquerdo (onde fica o menu) e as bordas
	var shade := TextureRect.new()
	shade.texture = _menu_gradient()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(shade)

	var left := VBoxContainer.new()
	left.position = Vector2(80, 70)
	left.custom_minimum_size = Vector2(420, 0)
	left.add_theme_constant_override("separation", 6)
	_menu.add_child(left)

	var title := Label.new()
	title.text = "MARCADO"
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", Color(0.88, 0.84, 0.76))
	title.add_theme_color_override("font_shadow_color", Color(0.5, 0.02, 0.02, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 3)
	left.add_child(title)
	# pisca de vez em quando, como lâmpada de corredor
	var flick := title.create_tween().set_loops()
	flick.tween_interval(3.2)
	flick.tween_property(title, "modulate:a", 0.25, 0.05)
	flick.tween_property(title, "modulate:a", 1.0, 0.05)
	flick.tween_interval(0.12)
	flick.tween_property(title, "modulate:a", 0.4, 0.04)
	flick.tween_property(title, "modulate:a", 1.0, 0.08)

	var sub := Label.new()
	sub.text = "EDIFÍCIO SANTA LUZIA  ·  TERROR CO-OP PARA 4 A 6"
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.75, 0.2, 0.15))
	left.add_child(sub)

	var lore := preload("res://scripts/lore.gd")
	var ad := Label.new()
	ad.text = "%s\n%s" % [lore.AD_TITLE, lore.AD_TEXT]
	ad.autowrap_mode = TextServer.AUTOWRAP_WORD
	ad.custom_minimum_size = Vector2(420, 0)
	ad.add_theme_font_size_override("font_size", 13)
	ad.modulate = Color(0.85, 0.8, 0.65, 0.65)
	left.add_child(ad)
	left.add_child(_spacer(18))

	var host_btn := _menu_button("HOSPEDAR PARTIDA")
	host_btn.pressed.connect(_on_host_pressed)
	left.add_child(host_btn)
	var join_btn := _menu_button("ENTRAR NUMA PARTIDA")
	join_btn.pressed.connect(_on_join_pressed)
	left.add_child(join_btn)
	var howto := _menu_button("COMO JOGAR")
	howto.pressed.connect(_open_howto)
	left.add_child(howto)
	var gear := _menu_button("CONFIGURAÇÕES")
	gear.pressed.connect(_open_settings)
	left.add_child(gear)
	var quit_btn := _menu_button("SAIR")
	quit_btn.pressed.connect(func(): get_tree().quit())
	left.add_child(quit_btn)

	# painel dos dados do jogador (à direita, embaixo)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.position = Vector2(-440, -250)
	panel.custom_minimum_size = Vector2(380, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.03, 0.78)
	sb.border_color = Color(0.45, 0.08, 0.06, 0.8)
	sb.border_width_left = 3
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	_menu.add_child(panel)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 8)
	panel.add_child(form)
	var l1 := Label.new()
	l1.text = "SEU NOME"
	l1.add_theme_font_size_override("font_size", 12)
	l1.modulate = Color(1, 1, 1, 0.6)
	form.add_child(l1)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Eletricista"
	form.add_child(_name_edit)
	var l2 := Label.new()
	l2.text = "IP DO ANFITRIÃO (para entrar)"
	l2.add_theme_font_size_override("font_size", 12)
	l2.modulate = Color(1, 1, 1, 0.6)
	form.add_child(l2)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "vazio = 127.0.0.1"
	form.add_child(_ip_edit)
	_solo_check = CheckBox.new()
	_solo_check.text = "Modo teste (começar com menos de 4)"
	form.add_child(_solo_check)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.modulate = Color(1, 0.6, 0.5)
	form.add_child(_status)

	var ver := Label.new()
	ver.text = "versão %s  ·  protótipo" % Net.VERSION
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(80, -40)
	ver.add_theme_font_size_override("font_size", 12)
	ver.modulate = Color(1, 1, 1, 0.35)
	_menu.add_child(ver)

	# entra devagar, saindo do preto
	_menu.modulate = Color(1, 1, 1, 0)
	_menu.create_tween().tween_property(_menu, "modulate:a", 1.0, 1.2)


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## Botão do menu: texto grande sem caixa; ao passar o mouse acende e ganha um traço vermelho.
func _menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380, 46)
	b.add_theme_font_size_override("font_size", 22)
	b.mouse_entered.connect(func():
		var a := AudioStreamPlayer.new()
		a.stream = preload("res://scripts/sfx.gd").get_sound("step")
		a.volume_db = -18.0
		a.pitch_scale = 1.6
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free))
	return b


func _menu_theme() -> Theme:
	var t := Theme.new()
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.content_margin_left = 14
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.35, 0.03, 0.02, 0.35)
	hover.border_color = Color(0.85, 0.12, 0.08)
	hover.border_width_left = 4
	hover.content_margin_left = 22
	var pressed := hover.duplicate()
	pressed.bg_color = Color(0.5, 0.05, 0.03, 0.5)
	for s in ["normal", "focus"]:
		t.set_stylebox(s, "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_color("font_color", "Button", Color(0.82, 0.8, 0.75))
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.9))
	t.set_color("font_pressed_color", "Button", Color(1, 0.6, 0.5))
	var edit := StyleBoxFlat.new()
	edit.bg_color = Color(0.08, 0.08, 0.09, 0.9)
	edit.border_color = Color(0.3, 0.3, 0.32)
	edit.border_width_bottom = 2
	edit.content_margin_left = 10
	edit.content_margin_top = 6
	edit.content_margin_bottom = 6
	t.set_stylebox("normal", "LineEdit", edit)
	var edit_focus := edit.duplicate()
	edit_focus.border_color = Color(0.85, 0.12, 0.08)
	t.set_stylebox("focus", "LineEdit", edit_focus)
	return t


## Degradê preto da esquerda para a direita (o menu fica legível em cima da foto).
func _menu_gradient() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.92))
	g.set_color(1, Color(0, 0, 0, 0.15))
	g.add_point(0.45, Color(0, 0, 0, 0.6))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	return gt


func _build_lobby_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_lobby_label = Label.new()
	_lobby_label.position = Vector2(16, 12)
	_lobby_label.modulate = Color(1, 1, 1, 0.75)
	_lobby_label.visible = false
	layer.add_child(_lobby_label)


func _open_howto() -> void:
	if has_node("ComoJogar"):
		return
	var layer := CanvasLayer.new()
	layer.name = "ComoJogar"
	layer.layer = 40
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(760, 0)
	box.position = Vector2(-380, -300)
	box.add_theme_constant_override("separation", 12)
	layer.add_child(box)
	var title := Label.new()
	title.text = "COMO JOGAR"
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.add_theme_font_size_override("font_size", 18)
	text.text = "\n".join([
		"OBJETIVO: vocês são eletricistas. São 6 andares. Nos três primeiros, achem os itens amarelos nas caixas; nos três últimos, cumpram a tarefa em equipe (segurando E nas estações). Entrem TODOS no elevador e subam até o último andar para escapar.",
		"",
		"O MONSTRO: ele fica grudado nas paredes. Se você OLHAR para ele, ele marca você e corre atrás só de você.",
		"",
		"COMO ESCAPAR DA MARCA:",
		"  - Corra (%s) e esconda-se num armário (%s).",
		"  - Passe a marca: leve o monstro até um amigo. Se o amigo olhar para ele de perto, a marca passa para o amigo.",
		"  - Luz roxa (%s ou botão direito): aponte para ele e ele fica atordoado alguns segundos. A barra roxa mostra a carga.",
		"  - Ele só persegue enquanto te vê: suma da vista dele e ele desiste. Mas se ele te VIR entrar no armário, ele abre.",
		"  - Frestas e buracos nas paredes (%s): você passa de lado ou agachado, e ele tem de dar a volta.",
		"  - Barulho atrai o monstro: correr, abrir porta. Jogue uma garrafa (%s) para mandar ele para outro lugar.",
		"",
		"Quando vocês acham todos os itens do andar, as luzes acendem e o monstro some. Cada item achado deixa ele mais bravo.",
		"",
		"PEGO PELO MONSTRO? Você vira um RATO. Um amigo te pega no colo (%s), leva até a CAMA ELÉTRICA do andar e liga: depois de uns segundos você volta. O choque faz barulho e chama o monstro. Se todos virarem rato, vocês perdem.",
		"",
		"ELEVADOR: só sobe com todos dentro e ninguém marcado.",
		"BILHETES e pichações nas paredes (%s para ler) contam a história do prédio.",
		"",
		"Andar: %s | Agachar: %s | Correr: %s | Lanterna: %s | Interagir: %s",
	]) % [Settings.bind_text("sprint"), Settings.bind_text("interact"), Settings.bind_text("uv_light"), Settings.bind_text("interact"), Settings.bind_text("throw"), Settings.bind_text("interact"), Settings.bind_text("interact"),
		Settings.bind_text("move_forward") + Settings.bind_text("move_left") + Settings.bind_text("move_back") + Settings.bind_text("move_right"),
		Settings.bind_text("crouch"), Settings.bind_text("sprint"), Settings.bind_text("flashlight"), Settings.bind_text("interact")]
	box.add_child(text)
	var close := Button.new()
	close.text = "Fechar"
	close.pressed.connect(layer.queue_free)
	box.add_child(close)


func _open_settings() -> void:
	if has_node("SettingsMenu"):
		return
	var menu: CanvasLayer = preload("res://scripts/settings_menu.gd").new()
	menu.name = "SettingsMenu"
	add_child(menu)


## Desenha um ícone de engrenagem (sem precisar de arquivo de imagem).
func _gear_icon() -> ImageTexture:
	var size := 28
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var r := d.length()
			var ang := atan2(d.y, d.x)
			var outer := 11.0 if fmod(ang + TAU, TAU / 8.0) < TAU / 16.0 else 8.5
			if r <= outer and r >= 3.5:
				img.set_pixel(x, y, Color(0.9, 0.9, 0.9))
	return ImageTexture.create_from_image(img)
