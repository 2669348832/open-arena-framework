extends Node3D

## Grey-box 1v1 network spike.
##
## The host owns movement and sends snapshots at 20 Hz. The client sends input
## only. There is no prediction, no physics collision, no art, and no matchmaking.

const ARENA_HALF_EXTENT := 9.0
const PLAYER_HEIGHT := 0.9
const MOVE_SPEED := 5.5
const SNAPSHOT_INTERVAL := 0.05
const INTERPOLATION_SPEED := 12.0

const HOST_COLOR := Color(0.30, 0.55, 1.0)
const CLIENT_COLOR := Color(1.0, 0.35, 0.30)

@onready var network: NetworkSession = $Network

var role: String = "idle"
var local_id: int = 0
var remote_peer_id: int = 0
var players: Dictionary = {}
var target_positions: Dictionary = {}
var remote_input: Vector2 = Vector2.ZERO
var snapshot_accumulator: float = 0.0
var player_root: Node3D

var host_ip_edit: LineEdit
var port_edit: LineEdit
var host_button: Button
var join_button: Button
var leave_button: Button
var status_label: Label

var auto_host: bool = false
var auto_join: String = ""
var auto_port: int = 7777
var auto_quit_after: float = -1.0
var test_input: Vector2 = Vector2.ZERO
var has_test_input: bool = false
var test_protocol: int = -1
var test_version: String = ""
var net_log: bool = false
var elapsed: float = 0.0
var log_accumulator: float = 0.0


func _ready() -> void:
	_parse_command_line()
	_setup_environment()
	_setup_camera_and_light()
	_setup_arena()
	_setup_ui()
	if not auto_join.is_empty():
		host_ip_edit.text = auto_join
	port_edit.text = str(auto_port)
	_connect_network_signals()

	network.logging_enabled = net_log
	if test_protocol >= 0:
		network.protocol_version = test_protocol
	if not test_version.is_empty():
		network.game_version = test_version

	_update_controls()
	if auto_host or not auto_join.is_empty():
		call_deferred("_start_automatic_mode")


func _parse_command_line() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--host":
			auto_host = true
		elif arg.begins_with("--join="):
			auto_join = arg.substr("--join=".length())
		elif arg.begins_with("--port="):
			var parsed_port := int(arg.substr("--port=".length()))
			if parsed_port > 0 and parsed_port < 65536:
				auto_port = parsed_port
		elif arg.begins_with("--auto-quit="):
			auto_quit_after = float(arg.substr("--auto-quit=".length()))
		elif arg.begins_with("--test-input="):
			var parts := arg.substr("--test-input=".length()).split(",")
			if parts.size() == 2 and parts[0].is_valid_float() and parts[1].is_valid_float():
				test_input = Vector2(float(parts[0]), float(parts[1])).limit_length(1.0)
				has_test_input = true
		elif arg.begins_with("--test-protocol="):
			test_protocol = int(arg.substr("--test-protocol=".length()))
		elif arg.begins_with("--test-version="):
			test_version = arg.substr("--test-version=".length())
		elif arg == "--net-log":
			net_log = true


func _start_automatic_mode() -> void:
	if auto_host:
		_start_host()
	elif not auto_join.is_empty():
		_start_join()


func _setup_environment() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.06, 0.07, 0.10)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.42, 0.50, 0.68)
	environment.ambient_light_energy = 0.6
	world_environment.environment = environment
	add_child(world_environment)


func _setup_camera_and_light() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 6.0, 11.0)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.8, 0.0), Vector3.UP)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	light.shadow_enabled = true
	add_child(light)


func _setup_arena() -> void:
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.16, 0.18, 0.23)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(ARENA_HALF_EXTENT * 2.0 + 2.0, ARENA_HALF_EXTENT * 2.0 + 2.0)
	var floor := MeshInstance3D.new()
	floor.name = "GreyboxFloor"
	floor.mesh = floor_mesh
	floor.material_override = floor_material
	add_child(floor)

	var host_pad := _make_spawn_pad("HostSpawn", Vector3(-2.0, 0.03, 0.0), HOST_COLOR)
	add_child(host_pad)
	var client_pad := _make_spawn_pad("ClientSpawn", Vector3(2.0, 0.03, 0.0), CLIENT_COLOR)
	add_child(client_pad)

	player_root = Node3D.new()
	player_root.name = "Players"
	add_child(player_root)


func _make_spawn_pad(pad_name: String, pad_position: Vector3, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0

	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.75
	cylinder.bottom_radius = 0.75
	cylinder.height = 0.04
	cylinder.radial_segments = 32

	var pad := MeshInstance3D.new()
	pad.name = pad_name
	pad.mesh = cylinder
	pad.material_override = material
	pad.position = pad_position
	return pad


func _setup_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(24.0, 24.0)
	panel.custom_minimum_size = Vector2(440.0, 0.0)
	canvas.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)

	var title := Label.new()
	title.text = "OPEN ARENA FRAMEWORK — 1v1 NETWORK SPIKE"
	title.add_theme_font_size_override("font_size", 16)
	content.add_child(title)

	var ip_row := HBoxContainer.new()
	var ip_label := Label.new()
	ip_label.text = "Host IP"
	ip_label.custom_minimum_size = Vector2(70.0, 0.0)
	ip_row.add_child(ip_label)
	host_ip_edit = LineEdit.new()
	host_ip_edit.text = "127.0.0.1"
	host_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_row.add_child(host_ip_edit)
	content.add_child(ip_row)

	var port_row := HBoxContainer.new()
	var port_label := Label.new()
	port_label.text = "Port"
	port_label.custom_minimum_size = Vector2(70.0, 0.0)
	port_row.add_child(port_label)
	port_edit = LineEdit.new()
	port_edit.text = str(auto_port)
	port_edit.custom_minimum_size = Vector2(100.0, 0.0)
	port_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_row.add_child(port_edit)
	content.add_child(port_row)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 6)
	host_button = Button.new()
	host_button.text = "Host"
	host_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_button.pressed.connect(_on_host_pressed)
	button_row.add_child(host_button)
	join_button = Button.new()
	join_button.text = "Join"
	join_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_button.pressed.connect(_on_join_pressed)
	button_row.add_child(join_button)
	leave_button = Button.new()
	leave_button.text = "Leave"
	leave_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_button.pressed.connect(_on_leave_pressed)
	button_row.add_child(leave_button)
	content.add_child(button_row)

	status_label = Label.new()
	status_label.text = "Idle. Host a game or join a host."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0.0, 52.0)
	content.add_child(status_label)

	var help_label := Label.new()
	help_label.text = "WASD moves. Host opens the port; client joins the host IP and port. Version and protocol are checked on join."
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_label.add_theme_font_size_override("font_size", 11)
	help_label.add_theme_color_override("font_color", Color(0.72, 0.76, 0.86))
	content.add_child(help_label)


func _connect_network_signals() -> void:
	network.hosting_started.connect(_on_hosting_started)
	network.client_ready.connect(_on_client_ready)
	network.peer_joined.connect(_on_peer_joined)
	network.peer_left.connect(_on_peer_left)
	network.session_failed.connect(_on_session_failed)
	network.status_changed.connect(_set_status)
	network.remote_input_received.connect(_on_remote_input_received)
	network.remote_state_received.connect(_on_remote_state_received)


func _on_host_pressed() -> void:
	_start_host()


func _start_host() -> void:
	if role != "idle":
		return
	role = "preparing"
	_set_status("Starting host...")
	_update_controls()
	network.host(_get_port())


func _on_join_pressed() -> void:
	_start_join()


func _start_join() -> void:
	if role != "idle":
		return
	var address := auto_join if not auto_join.is_empty() else (host_ip_edit.text.strip_edges() if host_ip_edit != null else "")
	if address.is_empty():
		_set_status("Enter the host IP address.")
		return
	role = "connecting"
	_set_status("Connecting to %s:%d..." % [address, _get_port()])
	_update_controls()
	network.join(address, _get_port())


func _get_port() -> int:
	if port_edit != null:
		var parsed := int(port_edit.text.strip_edges())
		if parsed > 0 and parsed < 65536:
			return parsed
	return auto_port


func _on_hosting_started(host_id: int) -> void:
	role = "host"
	local_id = host_id
	remote_peer_id = 0
	_spawn_player(host_id, true)
	_set_status("Hosting on port %d. Waiting for client..." % _get_port())
	_update_controls()


func _on_client_ready(assigned_id: int) -> void:
	role = "client"
	local_id = assigned_id
	remote_peer_id = 1
	_spawn_player(1, false)
	_spawn_player(assigned_id, true)
	_set_status("Connected as client. WASD to move.")
	_update_controls()


func _on_peer_joined(peer_id: int) -> void:
	if role != "host":
		return
	remote_peer_id = peer_id
	_spawn_player(peer_id, false)
	_set_status("Client %d joined. WASD to move." % peer_id)
	_update_controls()


func _on_peer_left(peer_id: int) -> void:
	if role != "host":
		return
	_remove_player(peer_id)
	remote_peer_id = 0
	_set_status("Client left. Waiting for another client...")
	_update_controls()


func _on_session_failed(reason: String) -> void:
	role = "idle"
	local_id = 0
	remote_peer_id = 0
	_clear_players()
	_set_status(reason)
	_update_controls()


func _on_leave_pressed() -> void:
	network.leave()
	role = "idle"
	local_id = 0
	remote_peer_id = 0
	_clear_players()
	_set_status("Disconnected.")
	_update_controls()


func _on_remote_input_received(input: Vector2) -> void:
	remote_input = input.limit_length(1.0)


func _on_remote_state_received(states: Dictionary) -> void:
	for id in states:
		if players.has(id):
			target_positions[id] = states[id]


func _set_status(text: String) -> void:
	if status_label != null:
		status_label.text = text


func _update_controls() -> void:
	if host_button == null:
		return
	var idle := role == "idle"
	host_button.disabled = not idle
	join_button.disabled = not idle
	leave_button.disabled = idle
	host_ip_edit.editable = idle
	port_edit.editable = idle


func _spawn_player(peer_id: int, is_local: bool) -> void:
	if players.has(peer_id):
		return

	var spawn_position := Vector3(-2.0, PLAYER_HEIGHT, 0.0) if peer_id == 1 else Vector3(2.0, PLAYER_HEIGHT, 0.0)
	var player := Node3D.new()
	player.name = "Player_%d" % peer_id
	player.position = spawn_position

	var material := StandardMaterial3D.new()
	material.albedo_color = HOST_COLOR if peer_id == 1 else CLIENT_COLOR
	material.roughness = 0.8

	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = capsule
	mesh_instance.material_override = material
	player.add_child(mesh_instance)

	var label := Label3D.new()
	label.text = "Host" if peer_id == 1 else "Client"
	label.font_size = 44
	label.outline_size = 8
	label.pixel_size = 0.006
	label.position = Vector3(0.0, 1.35, 0.0)
	player.add_child(label)

	player_root.add_child(player)
	players[peer_id] = player
	target_positions[peer_id] = spawn_position
	if net_log:
		print("MAIN spawned player %d local=%s" % [peer_id, str(is_local)])


func _remove_player(peer_id: int) -> void:
	if not players.has(peer_id):
		return
	var player: Node3D = players[peer_id]
	players.erase(peer_id)
	target_positions.erase(peer_id)
	player.queue_free()


func _clear_players() -> void:
	for peer_id in players.keys():
		var player: Node3D = players[peer_id]
		player.queue_free()
	players.clear()
	target_positions.clear()


func _get_local_input() -> Vector2:
	if has_test_input:
		return test_input

	var x := 0.0
	var z := 0.0
	if Input.is_physical_key_pressed(KEY_A):
		x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		z -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		z += 1.0
	if x != 0.0 or z != 0.0:
		return Vector2(x, z).normalized()
	return Vector2.ZERO


func _move_player(peer_id: int, input: Vector2, delta: float) -> void:
	if not players.has(peer_id):
		return
	var player: Node3D = players[peer_id]
	var movement := input.limit_length(1.0)
	player.position.x = clampf(
		player.position.x + movement.x * MOVE_SPEED * delta,
		-ARENA_HALF_EXTENT,
		ARENA_HALF_EXTENT
	)
	player.position.z = clampf(
		player.position.z + movement.y * MOVE_SPEED * delta,
		-ARENA_HALF_EXTENT,
		ARENA_HALF_EXTENT
	)


func _broadcast_snapshot() -> void:
	if players.is_empty():
		return
	var states := {}
	for peer_id in players:
		states[peer_id] = players[peer_id].position
	network.broadcast_state(states)


func _physics_process(delta: float) -> void:
	if role == "host":
		_move_player(local_id, _get_local_input(), delta)
		if remote_peer_id != 0:
			_move_player(remote_peer_id, remote_input, delta)
		snapshot_accumulator += delta
		if snapshot_accumulator >= SNAPSHOT_INTERVAL:
			snapshot_accumulator = 0.0
			_broadcast_snapshot()
	elif role == "client":
		network.submit_input(_get_local_input())


func _process(delta: float) -> void:
	if role == "client":
		for peer_id in target_positions:
			if players.has(peer_id):
				var player: Node3D = players[peer_id]
				player.position = player.position.lerp(
					target_positions[peer_id],
					minf(1.0, delta * INTERPOLATION_SPEED)
				)

	if auto_quit_after > 0.0:
		elapsed += delta
		if elapsed >= auto_quit_after:
			auto_quit_after = -1.0
			print("AUTO_QUIT role=%s local_id=%d players=%d" % [role, local_id, players.size()])
			network.leave()
			get_tree().quit()
			return

	if net_log:
		log_accumulator += delta
		if log_accumulator >= 0.5:
			log_accumulator = 0.0
			_log_state()


func _log_state() -> void:
	var parts := PackedStringArray()
	for peer_id in players:
		var player: Node3D = players[peer_id]
		parts.append("%d(%.2f,%.2f)" % [peer_id, player.position.x, player.position.z])
	print("STATE role=%s local=%d players=%s" % [role, local_id, ", ".join(parts)])
