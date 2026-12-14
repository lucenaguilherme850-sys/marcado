extends Node
## Configurações do jogador (autoload "Settings"), salvas no computador de cada um.
## Padrões baseados nos jogos de terror de PC mais jogados (Lethal Company, Phasmophobia):
## WASD andar, Shift correr, Ctrl agachar, E interagir, F lanterna.

signal changed

const PATH := "user://configuracoes.cfg"

## Ações que o jogador pode trocar: [nome interno, nome na tela, teclas padrão]
const ACTIONS := [
	["move_forward", "Andar para frente", [KEY_W]],
	["move_back", "Andar para trás", [KEY_S]],
	["move_left", "Andar para a esquerda", [KEY_A]],
	["move_right", "Andar para a direita", [KEY_D]],
	["sprint", "Correr", [KEY_SHIFT]],
	["crouch", "Agachar", [KEY_CTRL]],
	["interact", "Interagir / esconder", [KEY_E]],
	["flashlight", "Lanterna", [KEY_F]],
	["uv_light", "Luz roxa (atordoa o monstro)", [KEY_Q]],
	["throw", "Jogar garrafa (distrai o monstro)", [KEY_G]],
]

const DEFAULTS := {
	"sensitivity": 1.0, # multiplicador (1,0 = padrão)
	"invert_y": false,
	"sprint_toggle": false, # false = segurar para correr
	"crouch_toggle": false, # false = segurar para agachar
	"skip_cutscenes": false, # true = pula abertura, elevador e finais
	"fov": 75.0,
	"volume": 0.8,
}

var values: Dictionary = DEFAULTS.duplicate()
## Tecla escolhida para cada ação: { "sprint": {"type": "key", "code": KEY_SHIFT}, ... }
var binds: Dictionary = {}


func _ready() -> void:
	_set_default_binds()
	_load()
	apply_binds()
	_setup_audio_buses()
	changed.connect(_apply_volume)
	_apply_volume()
	# Teclas fixas, que não aparecem na tela de configurações.
	_fixed("release_mouse", KEY_ESCAPE)


func _set_default_binds() -> void:
	binds.clear()
	for a in ACTIONS:
		binds[a[0]] = {"type": "key", "code": a[2][0]}


func reset_defaults() -> void:
	values = DEFAULTS.duplicate()
	_set_default_binds()
	apply_binds()
	save()


func set_value(key: String, value: Variant) -> void:
	values[key] = value
	save()


func get_value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_bind(action: String, event: InputEvent) -> void:
	if event is InputEventKey:
		binds[action] = {"type": "key", "code": event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode}
	elif event is InputEventMouseButton:
		binds[action] = {"type": "mouse", "code": event.button_index}
	else:
		return
	apply_binds()
	save()


func bind_text(action: String) -> String:
	var b: Dictionary = binds.get(action, {})
	if b.is_empty():
		return "-"
	if b.type == "mouse":
		match int(b.code):
			MOUSE_BUTTON_LEFT: return "Mouse esquerdo"
			MOUSE_BUTTON_RIGHT: return "Mouse direito"
			MOUSE_BUTTON_MIDDLE: return "Botão do meio"
			MOUSE_BUTTON_XBUTTON1: return "Mouse lateral 1"
			MOUSE_BUTTON_XBUTTON2: return "Mouse lateral 2"
			_: return "Mouse %d" % int(b.code)
	return OS.get_keycode_string(int(b.code))


func apply_binds() -> void:
	for a in ACTIONS:
		var action: String = a[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var b: Dictionary = binds[action]
		if b.type == "mouse":
			var mb := InputEventMouseButton.new()
			mb.button_index = int(b.code)
			InputMap.action_add_event(action, mb)
		else:
			# Posição física (funciona em qualquer layout) e a letra (acesso remoto, teclados diferentes).
			var ev := InputEventKey.new()
			ev.physical_keycode = int(b.code)
			InputMap.action_add_event(action, ev)
			var ev2 := InputEventKey.new()
			ev2.keycode = int(b.code)
			InputMap.action_add_event(action, ev2)
	# Setas sempre funcionam para andar.
	for pair in [["move_forward", KEY_UP], ["move_back", KEY_DOWN], ["move_left", KEY_LEFT], ["move_right", KEY_RIGHT]]:
		var ev := InputEventKey.new()
		ev.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], ev)
	changed.emit()


func save() -> void:
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("opcoes", k, values[k])
	for k in binds:
		cfg.set_value("teclas", k, binds[k])
	cfg.save(PATH)
	changed.emit()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for k in DEFAULTS:
		values[k] = cfg.get_value("opcoes", k, DEFAULTS[k])
	for a in ACTIONS:
		if not cfg.has_section_key("teclas", a[0]):
			continue # tecla nova (de uma versão mais nova do jogo): fica a padrão
		var b = cfg.get_value("teclas", a[0])
		if b is Dictionary and b.has("type") and b.has("code"):
			binds[a[0]] = b


func _fixed(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


## Barramentos de áudio: "Mundo" tem eco de prédio vazio e um filtro que abafa o som dentro do armário.
func _setup_audio_buses() -> void:
	if AudioServer.get_bus_index("Mundo") != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, "Mundo")
	AudioServer.set_bus_send(idx, "Master")
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.7
	reverb.damping = 0.6
	reverb.wet = 0.22
	reverb.dry = 0.9
	AudioServer.add_bus_effect(idx, reverb)
	var lowpass := AudioEffectLowPassFilter.new()
	lowpass.cutoff_hz = 700.0
	AudioServer.add_bus_effect(idx, lowpass)
	AudioServer.set_bus_effect_enabled(idx, 1, false)


func set_muffled(on: bool) -> void:
	var idx := AudioServer.get_bus_index("Mundo")
	if idx != -1:
		AudioServer.set_bus_effect_enabled(idx, 1, on)


func _apply_volume() -> void:
	var v: float = get_value("volume")
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))
