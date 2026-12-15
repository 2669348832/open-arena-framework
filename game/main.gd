extends Node3D

## Grey-box 1v1 combat spike.
##
## The host owns movement, attacks, damage, health, and rounds. The client
## sends movement input, attack requests, and rematch requests. There is still
## no prediction, no physics collision, no art, and no authentication.

const ARENA_HALF_EXTENT := 9.0
const PLAYER_HEIGHT := 0.9
const SNAPSHOT_INTERVAL := 0.05
const INTERPOLATION_SPEED := 12.0
const ROUND_END_DELAY := 2.0
const WINS_NEEDED := 2
const AUTO_DUEL_ATTACK_INTERVAL := 0.6
const DEFAULT_MOVE_SPEED := 5.5

const CHARACTER_HOST := "placeholder_striker"
const CHARACTER_CLIENT := "placeholder_warden"

const HOST_COLOR := Color(0.30, 0.55, 1.0)
const CLIENT_COLOR := Color(1.0, 0.35, 0.30)

@onready var network: NetworkSession = $Network

var role: String = "idle"
var local_id: int = 0
var remote_peer_id: int = 0
var players: Dictionary = {}
var player_states: Dictionary = {}
var target_positions: Dictionary = {}
var target_rotations: Dictionary = {}
var remote_input: Vector2 = Vector2.ZERO
var snapshot_accumulator: float = 0.0
var player_root: Node3D

var round_number: int = 1
var round_over: bool = false
var match_over: bool = false
var round_winner: int = 0
var round_end_timer: float = 0.0

var host_ip_edit: LineEdit
var port_edit: LineEdit
var host_button: Button
var join_button: Button
var leave_button: Button
var status_label: Label
var match_panel: PanelContainer
var round_label: Label
var score_label: Label
var host_health_label: Label
var client_health_label: Label
var host_health_bar: ProgressBar
var client_health_bar: ProgressBar
var result_label: Label

var auto_host: bool = false
var auto_join: String = ""
var auto_port: int = 7777
var auto_quit_after: float = -1.0
var test_input: Vector2 = Vector2.ZERO
var has_test_input: bool = false
var test_protocol: int = -1
var test_version: String = ""
var auto_duel: bool = false
var auto_rematch: bool = false
var auto_rematch_sent: bool = false
var auto_duel_attack_accum: float = 0.0
var net_log: bool = false
var elapsed: float = 0.0
var log_accumulator: float = 0.0


func _ready() -> void:
	_parse_command_line()
	_setup_environment()
	_setup_camera_and_light()
	_setup_arena()
	_setup_ui()
	_setup_match_ui()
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
		elif arg == "--auto-duel":
			auto_duel = true
		elif arg == "--auto-rematch":
			auto_rematch = true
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
	title.text = "OPEN ARENA FRAMEWORK — 1v1 COMBAT SPIKE"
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
	host_button.focus_mode = Control.FOCUS_NONE
	host_button.pressed.connect(_on_host_pressed)
	button_row.add_child(host_button)
	join_button = Button.new()
	join_button.text = "Join"
	join_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_button.focus_mode = Control.FOCUS_NONE
	join_button.pressed.connect(_on_join_pressed)
	button_row.add_child(join_button)
	leave_button = Button.new()
	leave_button.text = "Leave"
	leave_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_button.focus_mode = Control.FOCUS_NONE
	leave_button.pressed.connect(_on_leave_pressed)
	button_row.add_child(leave_button)
	content.add_child(button_row)

	status_label = Label.new()
	status_label.text = "Idle. Host a game or join a host."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(0.0, 52.0)
	content.add_child(status_label)

	var help_label := Label.new()
	help_label.text = "WASD moves. SPACE attacks. R rematches after a match. Host opens the port; client joins the host IP and port."
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_label.add_theme_font_size_override("font_size", 11)
	help_label.add_theme_color_override("font_color", Color(0.72, 0.76, 0.86))
	content.add_child(help_label)


func _setup_match_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	match_panel = PanelContainer.new()
	match_panel.position = Vector2(820.0, 24.0)
	match_panel.custom_minimum_size = Vector2(420.0, 0.0)
	match_panel.visible = false
	canvas.add_child(match_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	match_panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)

	round_label = Label.new()
	round_label.text = "ROUND 1"
	round_label.add_theme_font_size_override("font_size", 16)
	content.add_child(round_label)

	score_label = Label.new()
	score_label.text = "Host 0 — 0 Client"
	content.add_child(score_label)

	host_health_label = Label.new()
	host_health_label.text = "Host"
	content.add_child(host_health_label)
	host_health_bar = _make_health_bar(HOST_COLOR)
	content.add_child(host_health_bar)

	client_health_label = Label.new()
	client_health_label.text = "Client"
	content.add_child(client_health_label)
	client_health_bar = _make_health_bar(CLIENT_COLOR)
	content.add_child(client_health_bar)

	result_label = Label.new()
	result_label.text = ""
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.add_theme_font_size_override("font_size", 12)
	result_label.add_theme_color_override("font_color", Color(0.82, 0.86, 0.96))
	content.add_child(result_label)


func _make_health_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, 16.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.max_value = 100.0
	bar.value = 100.0

	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = color
	bar.add_theme_stylebox_override("fill", fill_style)
	var background_style := StyleBoxFlat.new()
	background_style.bg_color = Color(0.12, 0.13, 0.17)
	bar.add_theme_stylebox_override("background", background_style)
	return bar


func _connect_network_signals() -> void:
	network.hosting_started.connect(_on_hosting_started)
	network.client_ready.connect(_on_client_ready)
	network.peer_joined.connect(_on_peer_joined)
	network.peer_left.connect(_on_peer_left)
	network.session_failed.connect(_on_session_failed)
	network.status_changed.connect(_set_status)
	network.remote_input_received.connect(_on_remote_input_received)
	network.remote_attack_received.connect(_on_remote_attack_received)
	network.remote_rematch_received.connect(_on_remote_rematch_received)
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
	_host_start_match()
	match_panel.visible = true
	_set_status("Hosting on port %d. Waiting for client..." % _get_port())
	get_viewport().gui_release_focus()
	_update_controls()


func _on_client_ready(assigned_id: int) -> void:
	role = "client"
	local_id = assigned_id
	remote_peer_id = 1
	_spawn_player(1, false)
	_spawn_player(assigned_id, true)
	match_panel.visible = true
	_set_status("Connected as client. WASD move, SPACE attack.")
	get_viewport().gui_release_focus()
	_update_match_ui()
	_update_controls()


func _on_peer_joined(peer_id: int) -> void:
	if role != "host":
		return
	remote_peer_id = peer_id
	_spawn_player(peer_id, false)
	_host_start_match()
	_set_status("Client %d joined. First to %d rounds." % [peer_id, WINS_NEEDED])
	_update_match_ui()
	_update_controls()


func _on_peer_left(peer_id: int) -> void:
	if role != "host":
		return
	_remove_player(peer_id)
	remote_peer_id = 0
	remote_input = Vector2.ZERO
	_host_start_match()
	_set_status("Client left. Waiting for another client...")
	_update_match_ui()
	_update_controls()


func _on_session_failed(reason: String) -> void:
	role = "idle"
	local_id = 0
	remote_peer_id = 0
	_clear_players()
	_reset_match_fields()
	match_panel.visible = false
	_set_status(reason)
	_update_controls()


func _on_leave_pressed() -> void:
	network.leave()
	role = "idle"
	local_id = 0
	remote_peer_id = 0
	_clear_players()
	_reset_match_fields()
	match_panel.visible = false
	_set_status("Disconnected.")
	_update_controls()


func _on_remote_input_received(input: Vector2) -> void:
	remote_input = input.limit_length(1.0)


func _on_remote_attack_received() -> void:
	if role == "host":
		_host_try_start_attack(remote_peer_id)


func _on_remote_rematch_received() -> void:
	if role == "host" and match_over:
		_host_start_match()


func _on_remote_state_received(snapshot: Dictionary) -> void:
	if role != "client":
		return

	round_number = int(snapshot.get("round", 1))
	round_over = bool(snapshot.get("round_over", false))
	match_over = bool(snapshot.get("match_over", false))
	round_winner = int(snapshot.get("round_winner", 0))

	var player_payload: Dictionary = snapshot.get("players", {})
	for peer_id in player_payload:
		if not players.has(peer_id):
			continue
		var info: Dictionary = player_payload[peer_id]
		target_positions[peer_id] = info.get("position", players[peer_id].position)
		target_rotations[peer_id] = float(info.get("rotation_y", 0.0))
		if player_states.has(peer_id):
			var state: Dictionary = player_states[peer_id]
			state.health = float(info.get("health", 0.0))
			state.max_health = float(info.get("max_health", state.max_health))
			state.score = int(info.get("score", 0))
			state.attack.phase = "active" if bool(info.get("attacking", false)) else "idle"

	_update_match_ui()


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


func _reset_match_fields() -> void:
	round_number = 1
	round_over = false
	match_over = false
	round_winner = 0
	round_end_timer = 0.0
	remote_input = Vector2.ZERO
	snapshot_accumulator = 0.0
	auto_duel_attack_accum = 0.0


func _spawn_position(peer_id: int) -> Vector3:
	if peer_id == 1:
		return Vector3(-2.0, PLAYER_HEIGHT, 0.0)
	return Vector3(2.0, PLAYER_HEIGHT, 0.0)


func _spawn_rotation(peer_id: int) -> float:
	if peer_id == 1:
		return -PI / 2.0
	return PI / 2.0


func _host_start_match() -> void:
	if role != "host":
		return
	_host_reset_match_fields()


func _host_reset_match_fields() -> void:
	round_number = 1
	round_over = false
	match_over = false
	round_winner = 0
	round_end_timer = 0.0
	remote_input = Vector2.ZERO
	snapshot_accumulator = 0.0
	auto_duel_attack_accum = 0.0
	if not player_states.is_empty():
		_host_reset_round_state()
		for peer_id in player_states:
			player_states[peer_id].score = 0
	_update_match_ui()


func _host_reset_round_state() -> void:
	for peer_id in player_states:
		var state: Dictionary = player_states[peer_id]
		state.health = state.max_health
		state.attack = _make_attack_state(state.character)
		if players.has(peer_id):
			var node: Node3D = players[peer_id]
			node.position = _spawn_position(peer_id)
			node.rotation.y = _spawn_rotation(peer_id)
			target_positions[peer_id] = node.position
			target_rotations[peer_id] = node.rotation.y


func _make_attack_state(character: Dictionary) -> Dictionary:
	var basic_attack := CharacterData.get_basic_attack(character)
	var skill: Dictionary = basic_attack.get("skill", {})
	var module: Dictionary = basic_attack.get("module", {})
	var params: Dictionary = module.get("params", {})
	var startup := float(params.get("startup", 0.0))
	var active := float(params.get("active", 0.0))
	var recovery := float(params.get("recovery", 0.0))
	var cooldown := maxf(float(skill.get("cooldown", 0.5)), startup + active + recovery)
	return {
		"phase": "idle",
		"timer": 0.0,
		"cooldown": 0.0,
		"cooldown_duration": cooldown,
		"did_hit": false,
		"params": params,
		"skill": skill,
		"module": module
	}


func _spawn_player(peer_id: int, is_local: bool) -> void:
	if players.has(peer_id):
		return

	var character_id := CHARACTER_HOST if peer_id == 1 else CHARACTER_CLIENT
	var character := CharacterData.load_character(character_id)
	if character.is_empty():
		_set_status("Could not load character package: %s" % character_id)
		return

	var player := Node3D.new()
	player.name = "Player_%d" % peer_id
	player.position = _spawn_position(peer_id)
	player.rotation.y = _spawn_rotation(peer_id)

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

	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = Color(0.95, 0.96, 1.0)
	var marker_mesh := BoxMesh.new()
	marker_mesh.size = Vector3(0.12, 0.12, 0.45)
	var marker := MeshInstance3D.new()
	marker.name = "FacingMarker"
	marker.mesh = marker_mesh
	marker.material_override = marker_material
	marker.position = Vector3(0.0, 0.0, -0.55)
	player.add_child(marker)

	var label := Label3D.new()
	label.text = "Host" if peer_id == 1 else "Client"
	label.font_size = 44
	label.outline_size = 8
	label.pixel_size = 0.006
	label.position = Vector3(0.0, 1.35, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	player.add_child(label)

	player_root.add_child(player)
	players[peer_id] = player
	target_positions[peer_id] = player.position
	target_rotations[peer_id] = player.rotation.y

	var stats: Dictionary = character.get("stats", {})
	var max_health := CharacterData.get_max_health(character)
	var display_name := str(character.get("display_name", character_id))
	player_states[peer_id] = {
		"character": character,
		"character_id": character_id,
		"display_name": display_name,
		"max_health": max_health,
		"health": max_health,
		"move_speed": float(stats.get("move_speed", DEFAULT_MOVE_SPEED)),
		"score": 0,
		"attack": _make_attack_state(character)
	}
	if net_log:
		print("MAIN spawned player %d (%s) local=%s" % [peer_id, display_name, str(is_local)])


func _remove_player(peer_id: int) -> void:
	if not players.has(peer_id):
		return
	var player: Node3D = players[peer_id]
	players.erase(peer_id)
	player_states.erase(peer_id)
	target_positions.erase(peer_id)
	target_rotations.erase(peer_id)
	player.queue_free()


func _clear_players() -> void:
	for peer_id in players.keys():
		var player: Node3D = players[peer_id]
		player.queue_free()
	players.clear()
	player_states.clear()
	target_positions.clear()
	target_rotations.clear()


func _get_local_input() -> Vector2:
	if has_test_input:
		return test_input
	if auto_duel and (role == "host" or role == "client"):
		var opponent_id := _get_opponent_id()
		if opponent_id != 0 and players.has(local_id) and players.has(opponent_id):
			var local_pos: Vector3 = players[local_id].position
			var opponent_pos: Vector3 = players[opponent_id].position
			var toward := Vector2(opponent_pos.x - local_pos.x, opponent_pos.z - local_pos.z)
			if toward.length() > 1.6:
				return toward.normalized()
		return Vector2.ZERO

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


func _get_opponent_id() -> int:
	if role == "host":
		return remote_peer_id
	if role == "client":
		return 1 if local_id != 1 else 0
	return 0


func _opponent_of(peer_id: int) -> int:
	for other_id in player_states:
		if other_id != peer_id:
			return other_id
	return 0


func _host_move_player(peer_id: int, input: Vector2, delta: float) -> void:
	if not players.has(peer_id) or not player_states.has(peer_id):
		return
	var state: Dictionary = player_states[peer_id]
	if state.health <= 0.0:
		return
	var player: Node3D = players[peer_id]
	var movement := input.limit_length(1.0)
	var speed := float(state.get("move_speed", DEFAULT_MOVE_SPEED))
	player.position.x = clampf(
		player.position.x + movement.x * speed * delta,
		-ARENA_HALF_EXTENT,
		ARENA_HALF_EXTENT
	)
	player.position.z = clampf(
		player.position.z + movement.y * speed * delta,
		-ARENA_HALF_EXTENT,
		ARENA_HALF_EXTENT
	)
	if movement.length_squared() > 0.0001:
		player.rotation.y = atan2(-movement.x, -movement.y)


func _request_attack() -> void:
	if role == "host":
		_host_try_start_attack(local_id)
	elif role == "client":
		network.submit_attack()


func _request_rematch() -> void:
	if role == "host":
		if match_over:
			_host_start_match()
	elif role == "client":
		network.submit_rematch()


func _host_try_start_attack(peer_id: int) -> void:
	if role != "host" or round_over or match_over:
		return
	if not player_states.has(peer_id):
		return
	if _opponent_of(peer_id) == 0:
		return
	var state: Dictionary = player_states[peer_id]
	if state.health <= 0.0:
		return
	var attack: Dictionary = state.attack
	if attack.phase != "idle" or attack.cooldown > 0.0:
		return
	var params: Dictionary = attack.params
	if params.is_empty():
		return
	attack.phase = "startup"
	attack.timer = float(params.get("startup", 0.0))
	attack.did_hit = false
	attack.cooldown = float(attack.cooldown_duration)


func _host_update_attacks(delta: float) -> void:
	for peer_id in player_states:
		var state: Dictionary = player_states[peer_id]
		var attack: Dictionary = state.attack
		attack.cooldown = maxf(0.0, float(attack.cooldown) - delta)
		if attack.phase == "idle":
			continue
		if round_over or match_over or state.health <= 0.0:
			attack.phase = "idle"
			attack.timer = 0.0
			attack.did_hit = false
			continue

		if attack.phase == "startup":
			attack.timer = float(attack.timer) - delta
			if attack.timer <= 0.0:
				attack.phase = "active"
				attack.timer = float(attack.params.get("active", 0.1))
		elif attack.phase == "active":
			if not attack.did_hit:
				_host_try_hit(peer_id)
			attack.timer = float(attack.timer) - delta
			if attack.timer <= 0.0:
				attack.phase = "recovery"
				attack.timer = float(attack.params.get("recovery", 0.3))
		elif attack.phase == "recovery":
			attack.timer = float(attack.timer) - delta
			if attack.timer <= 0.0:
				attack.phase = "idle"
				attack.timer = 0.0
				attack.did_hit = false


func _host_try_hit(attacker_id: int) -> void:
	var target_id := _opponent_of(attacker_id)
	if target_id == 0 or not players.has(attacker_id) or not players.has(target_id):
		return
	if not player_states.has(attacker_id) or not player_states.has(target_id):
		return

	var attacker_state: Dictionary = player_states[attacker_id]
	var target_state: Dictionary = player_states[target_id]
	var attack: Dictionary = attacker_state.attack
	var params: Dictionary = attack.params
	var attacker: Node3D = players[attacker_id]
	var target: Node3D = players[target_id]

	var direction := Vector3(target.position.x - attacker.position.x, 0.0, target.position.z - attacker.position.z)
	var distance := direction.length()
	var attack_range := float(params.get("range", 0.0))
	if distance > attack_range:
		return
	if distance > 0.001:
		var facing := Vector3(-sin(attacker.rotation.y), 0.0, -cos(attacker.rotation.y))
		var angle := facing.angle_to(direction.normalized())
		var half_arc := deg_to_rad(float(params.get("arc_degrees", 360.0)) * 0.5)
		if angle > half_arc:
			return

	var damage := float(params.get("damage", 0.0))
	target_state.health = maxf(0.0, float(target_state.health) - damage)
	attack.did_hit = true
	if net_log:
		print("MATCH hit %d -> %d damage=%.1f target_hp=%.1f" % [attacker_id, target_id, damage, target_state.health])

	if target_state.health <= 0.0:
		_host_round_over(attacker_id, target_id)


func _host_round_over(winner_id: int, loser_id: int) -> void:
	if round_over or match_over:
		return
	round_over = true
	round_winner = winner_id
	round_end_timer = ROUND_END_DELAY
	if player_states.has(winner_id):
		player_states[winner_id].score = int(player_states[winner_id].score) + 1
	for peer_id in player_states:
		var attack: Dictionary = player_states[peer_id].attack
		attack.phase = "idle"
		attack.timer = 0.0
		attack.did_hit = false

	if player_states.has(winner_id) and int(player_states[winner_id].score) >= WINS_NEEDED:
		match_over = true
		round_end_timer = 0.0
		_set_status("Match over. %s wins. Press R to rematch." % _player_side_name(winner_id))
	else:
		_set_status("Round %d: %s wins. Next round..." % [round_number, _player_side_name(winner_id)])
	if net_log:
		print("MATCH round over winner=%d loser=%d scores=%s match_over=%s" % [winner_id, loser_id, _score_text(), str(match_over)])
	_update_match_ui()


func _host_advance_rounds(delta: float) -> void:
	if not round_over or match_over:
		return
	round_end_timer -= delta
	if round_end_timer <= 0.0:
		_host_next_round()


func _host_next_round() -> void:
	round_number += 1
	round_over = false
	round_winner = 0
	round_end_timer = 0.0
	_host_reset_round_state()
	_set_status("Round %d. First to %d rounds." % [round_number, WINS_NEEDED])
	_update_match_ui()


func _player_side_name(peer_id: int) -> String:
	return "Host" if peer_id == 1 else "Client"


func _score_text() -> String:
	var host_score := 0
	var client_score := 0
	if player_states.has(1):
		host_score = int(player_states[1].score)
	var client_id := remote_peer_id if role == "host" else local_id
	if client_id != 0 and client_id != 1 and player_states.has(client_id):
		client_score = int(player_states[client_id].score)
	return "Host %d - %d Client" % [host_score, client_score]


func _update_match_ui() -> void:
	if match_panel == null or not match_panel.visible:
		return

	var client_id := remote_peer_id if role == "host" else local_id
	var host_state: Dictionary = player_states.get(1, {})
	var client_state: Dictionary = {}
	if client_id != 0 and client_id != 1 and player_states.has(client_id):
		client_state = player_states[client_id]

	if not host_state.is_empty():
		host_health_label.text = "Host · %s  %d/%d" % [
			str(host_state.display_name), int(host_state.health), int(host_state.max_health)
		]
		host_health_bar.max_value = float(host_state.max_health)
		host_health_bar.value = float(host_state.health)
	else:
		host_health_label.text = "Host"
		host_health_bar.value = 0.0

	if not client_state.is_empty():
		client_health_label.text = "Client · %s  %d/%d" % [
			str(client_state.display_name), int(client_state.health), int(client_state.max_health)
		]
		client_health_bar.max_value = float(client_state.max_health)
		client_health_bar.value = float(client_state.health)
	else:
		client_health_label.text = "Client — waiting"
		client_health_bar.value = 0.0

	score_label.text = _score_text()
	round_label.text = "ROUND %d" % round_number

	if client_state.is_empty():
		result_label.text = "Waiting for client..."
	elif match_over:
		result_label.text = "Match over — %s wins. Press R to rematch." % _player_side_name(round_winner)
	elif round_over:
		result_label.text = "Round %d — %s wins." % [round_number, _player_side_name(round_winner)]
	else:
		result_label.text = "SPACE attack. First to %d rounds." % WINS_NEEDED


func _broadcast_snapshot() -> void:
	if player_states.is_empty():
		return
	var players_payload := {}
	for peer_id in player_states:
		if not players.has(peer_id):
			continue
		var state: Dictionary = player_states[peer_id]
		var node: Node3D = players[peer_id]
		players_payload[peer_id] = {
			"position": node.position,
			"rotation_y": node.rotation.y,
			"health": state.health,
			"max_health": state.max_health,
			"score": state.score,
			"attacking": state.attack.phase != "idle"
		}
	var snapshot := {
		"players": players_payload,
		"round": round_number,
		"round_over": round_over,
		"match_over": match_over,
		"round_winner": round_winner
	}
	network.broadcast_state(snapshot)
	_update_match_ui()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key := key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
	if key == KEY_SPACE:
		_request_attack()
	elif key == KEY_R:
		_request_rematch()


func _physics_process(delta: float) -> void:
	if role == "host":
		if not round_over and not match_over:
			_host_move_player(local_id, _get_local_input(), delta)
			if remote_peer_id != 0:
				_host_move_player(remote_peer_id, remote_input, delta)
		_host_update_attacks(delta)
		_host_advance_rounds(delta)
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
				if target_rotations.has(peer_id):
					player.rotation.y = lerp_angle(
						player.rotation.y,
						float(target_rotations[peer_id]),
						minf(1.0, delta * INTERPOLATION_SPEED)
					)

	if auto_duel and (role == "host" or role == "client"):
		auto_duel_attack_accum += delta
		if auto_duel_attack_accum >= AUTO_DUEL_ATTACK_INTERVAL:
			auto_duel_attack_accum = 0.0
			_request_attack()

	if auto_rematch and role == "client":
		if match_over and not auto_rematch_sent:
			auto_rematch_sent = true
			_request_rematch()
		elif not match_over:
			auto_rematch_sent = false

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
		var health_text := "?"
		if player_states.has(peer_id):
			health_text = "%.0f" % float(player_states[peer_id].health)
		parts.append("%d(%.2f,%.2f)hp=%s" % [
			peer_id, player.position.x, player.position.z, health_text
		])
	print("STATE role=%s local=%d round=%d over=%s match=%s score=[%s] players=%s" % [
		role, local_id, round_number, str(round_over), str(match_over), _score_text(), ", ".join(parts)
	])
