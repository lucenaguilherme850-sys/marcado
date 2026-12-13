extends Node
## Rede do jogo (autoload "Net").
## Um jogador hospeda (anfitrião) e os outros entram pelo IP.
## O anfitrião é a autoridade: ele decide spawn, monstro, fusíveis e a marca.

signal players_changed
signal connection_failed(reason: String)
signal connected
signal server_closed

const VERSION := "0.2.0"
const DEFAULT_PORT := 7777
const MIN_PLAYERS := 4
const MAX_PLAYERS := 6

## Nome de cada jogador, por id de rede. Só o anfitrião é a fonte da verdade.
var players: Dictionary = {}
var local_name := "Jogador"

## Liga só para testar sozinho. Na partida real o mínimo é 4.
var allow_fewer_players := false


func _ready() -> void:
	print("[Marcado] versão ", VERSION, " | Godot ", Engine.get_version_info().string)
	_setup_input()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	# O anfitrião conta como 1 jogador, então aceita MAX_PLAYERS - 1 clientes.
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players = {1: local_name}
	players_changed.emit()
	return OK


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	players.clear()
	players_changed.emit()


func is_host() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server()


func player_count() -> int:
	return players.size()


func can_start_match() -> bool:
	return player_count() >= MIN_PLAYERS or allow_fewer_players


# --- Eventos de rede ---

func _on_peer_connected(_id: int) -> void:
	pass # O cliente se apresenta com _register_name logo depois de conectar.


func _on_peer_disconnected(id: int) -> void:
	if is_host():
		players.erase(id)
		_sync_players.rpc(players)


func _on_connected_to_server() -> void:
	_register_name.rpc_id(1, local_name)
	connected.emit()


func _on_connection_failed() -> void:
	multiplayer.multiplayer_peer = null
	connection_failed.emit("Não foi possível conectar.")


func _on_server_disconnected() -> void:
	multiplayer.multiplayer_peer = null
	players.clear()
	server_closed.emit()


@rpc("any_peer", "reliable")
func _register_name(player_name: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	players[id] = player_name.substr(0, 20)
	_sync_players.rpc(players)


@rpc("authority", "call_local", "reliable")
func _sync_players(list: Dictionary) -> void:
	players = list
	players_changed.emit()


# --- Controles ---
# Criados por código para não depender do editor.

func _setup_input() -> void:
	_add_key("move_forward", [KEY_W, KEY_UP])
	_add_key("move_back", [KEY_S, KEY_DOWN])
	_add_key("move_left", [KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	_add_key("sprint", [KEY_SHIFT])
	_add_key("crouch", [KEY_CTRL, KEY_C])
	_add_key("flashlight", [KEY_F])
	_add_key("interact", [KEY_E])
	_add_key("release_mouse", [KEY_ESCAPE])


func _add_key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		# Posição física da tecla (funciona em qualquer layout de teclado)...
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
		# ...e a letra em si, para teclados ou acesso remoto que não enviam a posição física.
		var ev2 := InputEventKey.new()
		ev2.keycode = k
		InputMap.action_add_event(action, ev2)
