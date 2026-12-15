extends Node
class_name NetworkSession
## Minimal LAN 1v1 transport for the network spike.
##
## This layer owns:
## - host/join ENet transport;
## - protocol and game version handshake;
## - client input messages;
## - host snapshot broadcasts.
##
## It does not own movement or player nodes. game/main.gd does that.

signal hosting_started(local_id: int)
signal client_ready(local_id: int)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal session_failed(reason: String)
signal status_changed(text: String)
signal remote_input_received(input: Dictionary)
signal remote_jump_received()
signal remote_stance_toggle_received()
signal remote_attack_received()
signal remote_skill2_received()
signal remote_dodge_received(direction: Vector2)
signal remote_rematch_received()
signal remote_state_received(states: Dictionary)
signal remote_skill_state_received(states: Dictionary)

const PROTOCOL_VERSION := 11
const DEFAULT_GAME_VERSION := "0.1.0"

var protocol_version: int = PROTOCOL_VERSION
var game_version: String = DEFAULT_GAME_VERSION
var logging_enabled: bool = false

var _role: String = "idle"
var _local_id: int = 0
var _client_peer_id: int = 0


func _ready() -> void:
	game_version = str(ProjectSettings.get_setting("application/config/version", DEFAULT_GAME_VERSION))
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host(port: int) -> void:
	if _role != "idle":
		session_failed.emit("Already in a session.")
		return

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 1)
	if err != OK:
		session_failed.emit("Could not host on port %d: %s" % [port, error_string(err)])
		return

	_role = "host"
	_local_id = 1
	_client_peer_id = 0
	multiplayer.multiplayer_peer = peer
	_log("hosting on port %d" % port)
	status_changed.emit("Hosting on port %d. Waiting for client..." % port)
	hosting_started.emit(1)


func join(address: String, port: int) -> void:
	if _role != "idle":
		session_failed.emit("Already in a session.")
		return

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		session_failed.emit("Could not connect to %s:%d: %s" % [address, port, error_string(err)])
		return

	_role = "client"
	_local_id = 0
	_client_peer_id = 0
	multiplayer.multiplayer_peer = peer
	_log("connecting to %s:%d" % [address, port])
	status_changed.emit("Connecting to %s:%d..." % [address, port])


func leave() -> void:
	if _role == "idle":
		return
	_log("leaving as %s" % _role)
	_role = "idle"
	_local_id = 0
	_client_peer_id = 0
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	status_changed.emit("Disconnected.")


func submit_input(input: Dictionary) -> void:
	if _role != "client" or _local_id == 0:
		return
	_submit_input.rpc_id(1, input)


func submit_jump() -> void:
	if _role != "client" or _local_id == 0:
		return
	_submit_jump.rpc_id(1)


func submit_stance_toggle() -> void:
	if _role != "client" or _local_id == 0:
		return
	_submit_stance_toggle.rpc_id(1)


func submit_attack() -> void:
	if _role != "client" or _local_id == 0:
		return
	_submit_attack.rpc_id(1)


func submit_skill2() -> void:
	if _role != "client" or _local_id == 0:
		return
	_submit_skill2.rpc_id(1)


func submit_dodge(direction: Vector2) -> void:
	if _role != "client" or _local_id == 0:
		return
	_submit_dodge.rpc_id(1, direction)


func submit_rematch() -> void:
	if _role != "client" or _local_id == 0:
		return
	_submit_rematch.rpc_id(1)


func broadcast_state(states: Dictionary) -> void:
	if _role != "host" or _client_peer_id == 0:
		return
	_apply_state.rpc(states)


func broadcast_skill_state(states: Dictionary) -> void:
	if _role != "host" or _client_peer_id == 0:
		return
	_apply_skill_state.rpc(states)


func _on_peer_connected(peer_id: int) -> void:
	if _role == "host":
		_log("peer %d connected; waiting for hello" % peer_id)
		status_changed.emit("Client connected. Waiting for handshake...")


func _on_connected_to_server() -> void:
	if _role != "client":
		return
	_log("connected to host; sending hello")
	status_changed.emit("Connected. Waiting for host handshake...")
	_hello.rpc_id(1, protocol_version, game_version)


func _on_peer_disconnected(peer_id: int) -> void:
	if _role == "host" and peer_id == _client_peer_id:
		_client_peer_id = 0
		_log("peer %d disconnected" % peer_id)
		peer_left.emit(peer_id)
		status_changed.emit("Client disconnected.")


func _on_connection_failed() -> void:
	if _role != "client":
		return
	_log("connection failed")
	_fail("Connection failed. Check IP, port, and firewall.")


func _on_server_disconnected() -> void:
	if _role != "client":
		return
	_log("host disconnected")
	_fail("Host disconnected.")


@rpc("any_peer", "call_remote", "reliable")
func _hello(hello_protocol: int, hello_game_version: String) -> void:
	if _role != "host":
		return

	var sender := multiplayer.get_remote_sender_id()
	if hello_protocol != protocol_version or hello_game_version != game_version:
		var reason := (
			"Version mismatch: host has protocol %d / game %s, client sent protocol %d / game %s."
			% [protocol_version, game_version, hello_protocol, hello_game_version]
		)
		_log("rejecting peer %d: %s" % [sender, reason])
		_reject.rpc_id(sender, reason)
		status_changed.emit(reason)
		return

	if _client_peer_id != 0:
		_reject.rpc_id(sender, "Room is full.")
		status_changed.emit("Rejected an extra client.")
		return

	_client_peer_id = sender
	_log("accepted peer %d" % sender)
	peer_joined.emit(sender)
	_welcome.rpc_id(sender, sender, protocol_version, game_version)
	status_changed.emit("Client %d connected." % sender)


@rpc("authority", "call_remote", "reliable")
func _welcome(assigned_id: int, host_protocol: int, host_game_version: String) -> void:
	if _role != "client":
		return

	if host_protocol != protocol_version or host_game_version != game_version:
		_fail("Host version mismatch.")
		return

	_local_id = assigned_id
	_log("welcome received; local id %d" % assigned_id)
	client_ready.emit(assigned_id)
	status_changed.emit("Connected as peer %d." % assigned_id)


@rpc("authority", "call_remote", "reliable")
func _reject(reason: String) -> void:
	if _role != "client":
		return
	_log("rejected: %s" % reason)
	_fail(reason)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _submit_input(input: Dictionary) -> void:
	if _role != "host":
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != _client_peer_id:
		return
	remote_input_received.emit(input)


@rpc("any_peer", "call_remote", "reliable")
func _submit_jump() -> void:
	if _role != "host":
		return
	if multiplayer.get_remote_sender_id() == _client_peer_id:
		remote_jump_received.emit()


@rpc("any_peer", "call_remote", "reliable")
func _submit_stance_toggle() -> void:
	if _role != "host":
		return
	if multiplayer.get_remote_sender_id() == _client_peer_id:
		remote_stance_toggle_received.emit()


@rpc("any_peer", "call_remote", "reliable")
func _submit_attack() -> void:
	if _role != "host":
		return
	if multiplayer.get_remote_sender_id() == _client_peer_id:
		remote_attack_received.emit()


@rpc("any_peer", "call_remote", "reliable")
func _submit_skill2() -> void:
	if _role != "host":
		return
	if multiplayer.get_remote_sender_id() == _client_peer_id:
		remote_skill2_received.emit()


@rpc("any_peer", "call_remote", "reliable")
func _submit_dodge(direction: Vector2) -> void:
	if _role != "host":
		return
	if multiplayer.get_remote_sender_id() == _client_peer_id:
		remote_dodge_received.emit(direction)


@rpc("any_peer", "call_remote", "reliable")
func _submit_rematch() -> void:
	if _role != "host":
		return
	if multiplayer.get_remote_sender_id() == _client_peer_id:
		remote_rematch_received.emit()


@rpc("authority", "call_remote", "unreliable_ordered")
func _apply_state(states: Dictionary) -> void:
	if _role != "client":
		return
	remote_state_received.emit(states)


@rpc("authority", "call_remote", "unreliable_ordered")
func _apply_skill_state(states: Dictionary) -> void:
	if _role != "client":
		return
	remote_skill_state_received.emit(states)


func _fail(reason: String) -> void:
	session_failed.emit(reason)
	_reset_network()


func _reset_network() -> void:
	_role = "idle"
	_local_id = 0
	_client_peer_id = 0
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _log(message: String) -> void:
	if logging_enabled:
		print("NET[%s] %s" % [_role, message])
