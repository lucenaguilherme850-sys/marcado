extends SceneTree
## Teste das configurações: godot --headless --path . -s res://tests/settings_test.gd
var t := 0.0
var main: Node
var done := false
func _initialize() -> void:
	preload("res://scripts/cutscene.gd").disabled = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(delta: float) -> bool:
	t += delta
	if t > 0.5 and not done:
		done = true
		var s = root.get_node("Settings")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_Q
		s.set_bind("sprint", ev)
		var has_q := false
		for e in InputMap.action_get_events("sprint"):
			if e is InputEventKey and e.physical_keycode == KEY_Q:
				has_q = true
		print("[OK]   " if has_q else "[FALHOU] ", "trocar Correr para Q")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_XBUTTON1
		s.set_bind("crouch", mb)
		print("[OK]   " if s.bind_text("crouch") == "Mouse lateral 1" else "[FALHOU] ", "agachar no botão lateral do mouse")
		s.set_value("sensitivity", 1.7)
		var cfg := ConfigFile.new()
		var saved: bool = cfg.load("user://configuracoes.cfg") == OK and is_equal_approx(cfg.get_value("opcoes", "sensitivity"), 1.7)
		print("[OK]   " if saved else "[FALHOU] ", "configurações salvas no computador")
		main._open_settings()
		print("[OK]   " if main.has_node("SettingsMenu") else "[FALHOU] ", "engrenagem abre a tela de configurações")
		s.reset_defaults()
		print("[OK]   " if s.bind_text("sprint") == "Shift" else "[FALHOU] ", "restaurar padrão (Correr = %s)" % s.bind_text("sprint"))
		quit()
	return false
