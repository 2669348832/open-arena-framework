extends Node3D

## Grey-box 1v1 combat spike.
##
## The host owns movement, attacks, damage, health, and rounds. The client
## sends movement input, attack requests, and rematch requests. There is still
## no prediction, no physics collision, no art, and no authentication.

const ARENA_HALF_EXTENT := 9.0
const SNAPSHOT_INTERVAL := 0.05
const INTERPOLATION_SPEED := 12.0
const ROUND_END_DELAY := 2.0
const WINS_NEEDED := 2
const AUTO_DUEL_ATTACK_INTERVAL := 0.6
const DEFAULT_MOVE_SPEED := 5.5
const DEFAULT_HEIGHT := 1.8
const JUMP_HEIGHT_RATIO := 0.5
const GRAVITY := 20.0
const GROUND_Y := 0.0

const CAMERA_DISTANCE := 5.8
const CAMERA_PITCH_MIN := -0.15
const CAMERA_PITCH_MAX := 0.9
const CAMERA_PITCH_DEFAULT := 0.35
const MOUSE_SENSITIVITY := 0.0025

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
var player_visuals: Dictionary = {}
var target_positions: Dictionary = {}
var target_rotations: Dictionary = {}
var remote_move: Vector2 = Vector2.ZERO
var remote_yaw: float = 0.0
var remote_jump_pressed: bool = false
var remote_stance_toggle_pressed: bool = false
var jump_pressed: bool = false
var stance_toggle_pressed: bool = false
var snapshot_accumulator: float = 0.0
var player_root: Node3D
var camera: Camera3D
var camera_yaw: float = 0.0
var camera_pitch: float = CAMERA_PITCH_DEFAULT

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
var test_jump: bool = false
var test_crouch: bool = false
var test_tuck: bool = false
var test_tuck_cancel: bool = false
var net_log: bool = false
var elapsed: float = 0.0
var log_accumulator: float = 0.0


func _ready() -> void:
	_parse_command_line()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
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
		elif arg == "--test-jump":
			test_jump = true
		elif arg == "--test-crouch":
			test_crouch = true
		elif arg == "--test-tuck":
			test_tuck = true
		elif arg == "--test-tuck-cancel":
			test_tuck_cancel = true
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
	camera = Camera3D.new()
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
	help_label.text = "WASD moves. Mouse looks. LMB attacks. SPACE jumps (half height). SHIFT toggles crouch on ground and leg tuck in air. R rematches. ESC releases the mouse."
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
	network.remote_jump_received.connect(_on_remote_jump_received)
	network.remote_stance_toggle_received.connect(_on_remote_stance_toggle_received)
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
	camera_yaw = 0.0
	camera_pitch = CAMERA_PITCH_DEFAULT
	if test_jump:
		jump_pressed = true
	if test_crouch:
		stance_toggle_pressed = true
	_set_mouse_captured(true)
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
	camera_yaw = 0.0
	camera_pitch = CAMERA_PITCH_DEFAULT
	if test_tuck_cancel:
		network.submit_jump()
		get_tree().create_timer(0.15).timeout.connect(_on_test_stance_toggle)
		get_tree().create_timer(0.30).timeout.connect(_on_test_stance_toggle)
	elif test_tuck:
		network.submit_jump()
		get_tree().create_timer(0.15).timeout.connect(_on_test_stance_toggle)
	elif test_jump:
		network.submit_jump()
	elif test_crouch:
		network.submit_stance_toggle()
	_set_mouse_captured(true)
	_set_status("Connected as client. WASD move, LMB attack, SPACE jump, SHIFT crouch/tuck.")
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
	remote_move = Vector2.ZERO
	remote_yaw = 0.0
	remote_jump_pressed = false
	remote_stance_toggle_pressed = false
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
	_set_mouse_captured(false)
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
	_set_mouse_captured(false)
	_set_status("Disconnected.")
	_update_controls()


func _on_remote_input_received(input: Dictionary) -> void:
	var move_value: Variant = input.get("move", Vector2.ZERO)
	if move_value is Vector2:
		remote_move = (move_value as Vector2).limit_length(1.0)
	remote_yaw = wrapf(float(input.get("yaw", 0.0)), -PI, PI)


func _on_remote_jump_received() -> void:
	remote_jump_pressed = true


func _on_remote_stance_toggle_received() -> void:
	remote_stance_toggle_pressed = true


func _on_test_stance_toggle() -> void:
	if role == "client":
		network.submit_stance_toggle()
	elif role == "host":
		stance_toggle_pressed = true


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
			var crouching := bool(info.get("crouching", false))
			var tucking := bool(info.get("tucking", false))
			var airborne := bool(info.get("airborne", false))
			if (
				bool(state.crouching) != crouching
				or bool(state.tucking) != tucking
				or bool(state.on_ground) != (not airborne)
			):
				state.crouching = crouching
				state.tucking = tucking
				state.on_ground = not airborne
				_update_player_visual(peer_id)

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
	remote_move = Vector2.ZERO
	remote_yaw = 0.0
	remote_jump_pressed = false
	remote_stance_toggle_pressed = false
	jump_pressed = false
	stance_toggle_pressed = false
	snapshot_accumulator = 0.0
	auto_duel_attack_accum = 0.0


func _spawn_position(peer_id: int) -> Vector3:
	if peer_id == 1:
		return Vector3(-2.0, GROUND_Y, 0.0)
	return Vector3(2.0, GROUND_Y, 0.0)


func _spawn_rotation(_peer_id: int) -> float:
	return 0.0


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
	remote_move = Vector2.ZERO
	remote_yaw = 0.0
	remote_jump_pressed = false
	remote_stance_toggle_pressed = false
	jump_pressed = false
	stance_toggle_pressed = false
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
		state.crouching = false
		state.tucking = false
		state.current_height = state.standing_height
		state.vertical_velocity = 0.0
		state.on_ground = true
		if players.has(peer_id):
			var node: Node3D = players[peer_id]
			node.position = _spawn_position(peer_id)
			node.rotation.y = _spawn_rotation(peer_id)
			target_positions[peer_id] = node.position
			target_rotations[peer_id] = node.rotation.y
			_update_player_visual(peer_id)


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

	var stats: Dictionary = character.get("stats", {})
	var max_health := CharacterData.get_max_health(character)
	var standing_height := CharacterData.get_height(character)
	var display_name := str(character.get("display_name", character_id))

	var player := Node3D.new()
	player.name = "Player_%d" % peer_id
	player.position = _spawn_position(peer_id)
	player.rotation.y = _spawn_rotation(peer_id)

	var material := StandardMaterial3D.new()
	material.albedo_color = HOST_COLOR if peer_id == 1 else CLIENT_COLOR
	material.roughness = 0.8

	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = standing_height
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = capsule
	mesh_instance.material_override = material
	mesh_instance.position = Vector3(0.0, standing_height * 0.5, 0.0)
	player.add_child(mesh_instance)

	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = Color(0.95, 0.96, 1.0)
	var marker_mesh := BoxMesh.new()
	marker_mesh.size = Vector3(0.12, 0.12, 0.45)
	var marker := MeshInstance3D.new()
	marker.name = "FacingMarker"
	marker.mesh = marker_mesh
	marker.material_override = marker_material
	marker.position = Vector3(0.0, standing_height * 0.5, -0.55)
	player.add_child(marker)

	var label := Label3D.new()
	label.text = "Host" if peer_id == 1 else "Client"
	label.font_size = 44
	label.outline_size = 8
	label.pixel_size = 0.006
	label.position = Vector3(0.0, standing_height + 0.35, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	player.add_child(label)

	player_root.add_child(player)
	players[peer_id] = player
	player_visuals[peer_id] = {
		"capsule_mesh": capsule,
		"capsule_instance": mesh_instance,
		"marker": marker,
		"label": label
	}
	target_positions[peer_id] = player.position
	target_rotations[peer_id] = player.rotation.y

	player_states[peer_id] = {
		"character": character,
		"character_id": character_id,
		"display_name": display_name,
		"max_health": max_health,
		"health": max_health,
		"move_speed": float(stats.get("move_speed", DEFAULT_MOVE_SPEED)),
		"standing_height": standing_height,
		"current_height": standing_height,
		"body_bottom": 0.0,
		"body_top": standing_height,
		"crouching": false,
		"tucking": false,
		"vertical_velocity": 0.0,
		"on_ground": true,
		"score": 0,
		"attack": _make_attack_state(character)
	}
	_update_player_visual(peer_id)
	if net_log:
		print("MAIN spawned player %d (%s) local=%s" % [peer_id, display_name, str(is_local)])


func _update_player_visual(peer_id: int) -> void:
	if not player_visuals.has(peer_id) or not player_states.has(peer_id):
		return
	var state: Dictionary = player_states[peer_id]
	var standing_height := float(state.standing_height)
	var airborne := not bool(state.on_ground)
	if airborne:
		state.crouching = false
		if bool(state.tucking):
			# Air tuck is a Shift toggle while airborne: lower bound up by 1/3.
			state.body_bottom = standing_height / 3.0
			state.body_top = standing_height
		else:
			state.body_bottom = 0.0
			state.body_top = standing_height
	else:
		state.tucking = false
		if bool(state.crouching):
			# Grounded crouch: upper bound down by 1/2.
			state.body_bottom = 0.0
			state.body_top = standing_height * 0.5
		else:
			state.body_bottom = 0.0
			state.body_top = standing_height

	var height := float(state.body_top) - float(state.body_bottom)
	state.current_height = height
	var center := (float(state.body_top) + float(state.body_bottom)) * 0.5

	var visuals: Dictionary = player_visuals[peer_id]
	var capsule_mesh: CapsuleMesh = visuals.capsule_mesh
	capsule_mesh.height = height
	var capsule_instance: MeshInstance3D = visuals.capsule_instance
	capsule_instance.position.y = center
	var marker: MeshInstance3D = visuals.marker
	marker.position.y = center
	var label: Label3D = visuals.label
	label.position.y = float(state.body_top) + 0.35


func _remove_player(peer_id: int) -> void:
	if not players.has(peer_id):
		return
	var player: Node3D = players[peer_id]
	players.erase(peer_id)
	player_states.erase(peer_id)
	player_visuals.erase(peer_id)
	target_positions.erase(peer_id)
	target_rotations.erase(peer_id)
	player.queue_free()


func _clear_players() -> void:
	for peer_id in players.keys():
		var player: Node3D = players[peer_id]
		player.queue_free()
	players.clear()
	player_states.clear()
	player_visuals.clear()
	target_positions.clear()
	target_rotations.clear()


func _get_local_world_move() -> Vector2:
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
	if x == 0.0 and z == 0.0:
		return Vector2.ZERO

	var local_move := Vector2(x, z).normalized()
	# Rotate WASD relative to the camera yaw so W always moves toward the view.
	return Vector2(
		local_move.x * cos(camera_yaw) + local_move.y * sin(camera_yaw),
		-local_move.x * sin(camera_yaw) + local_move.y * cos(camera_yaw)
	)


func _get_local_yaw() -> float:
	if auto_duel and (role == "host" or role == "client"):
		var opponent_id := _get_opponent_id()
		if opponent_id != 0 and players.has(local_id) and players.has(opponent_id):
			var local_pos: Vector3 = players[local_id].position
			var opponent_pos: Vector3 = players[opponent_id].position
			var dx := opponent_pos.x - local_pos.x
			var dz := opponent_pos.z - local_pos.z
			if Vector2(dx, dz).length_squared() > 0.0001:
				return atan2(-dx, -dz)
	return camera_yaw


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


func _host_apply_input(
	peer_id: int,
	movement: Vector2,
	yaw: float,
	jump_requested: bool,
	stance_toggle_requested: bool,
	delta: float
) -> void:
	if not players.has(peer_id) or not player_states.has(peer_id):
		return
	var state: Dictionary = player_states[peer_id]
	if state.health <= 0.0:
		return
	var player: Node3D = players[peer_id]

	var was_airborne := not bool(state.on_ground)
	var was_crouching := bool(state.crouching)
	var was_tucking := bool(state.tucking)

	player.rotation.y = yaw

	if jump_requested and bool(state.on_ground):
		var jump_height := float(state.standing_height) * JUMP_HEIGHT_RATIO
		state.vertical_velocity = sqrt(2.0 * GRAVITY * jump_height)
		state.on_ground = false
		state.crouching = false
		state.tucking = false
		if net_log:
			print("MATCH jump peer=%d height=%.2f" % [peer_id, jump_height])

	# Shift is a toggle. On the ground it toggles crouch; in the air it toggles
	# the leg tuck. It is never a crouch while airborne.
	if stance_toggle_requested:
		if bool(state.on_ground):
			state.crouching = not bool(state.crouching)
			state.tucking = false
		else:
			state.tucking = not bool(state.tucking)
			state.crouching = false
		if net_log:
			print("MATCH stance peer=%d grounded=%s crouch=%s tuck=%s" % [
				peer_id, str(state.on_ground), str(state.crouching), str(state.tucking)
			])

	if not bool(state.on_ground):
		state.vertical_velocity = float(state.vertical_velocity) - GRAVITY * delta
		player.position.y = float(player.position.y) + float(state.vertical_velocity) * delta
		if player.position.y <= GROUND_Y:
			player.position.y = GROUND_Y
			state.vertical_velocity = 0.0
			state.on_ground = true
			# Tucking through landing becomes crouch; otherwise stand.
			if bool(state.tucking):
				state.crouching = true
			else:
				state.crouching = false
			state.tucking = false
	else:
		player.position.y = GROUND_Y
		state.tucking = false

	if (
		was_airborne != (not bool(state.on_ground))
		or was_crouching != bool(state.crouching)
		or was_tucking != bool(state.tucking)
	):
		_update_player_visual(peer_id)

	var move := movement.limit_length(1.0)
	var speed := float(state.get("move_speed", DEFAULT_MOVE_SPEED))
	if bool(state.crouching) and bool(state.on_ground):
		speed *= 2.0 / 3.0
	player.position.x = clampf(
		player.position.x + move.x * speed * delta,
		-ARENA_HALF_EXTENT,
		ARENA_HALF_EXTENT
	)
	player.position.z = clampf(
		player.position.z + move.y * speed * delta,
		-ARENA_HALF_EXTENT,
		ARENA_HALF_EXTENT
	)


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
		result_label.text = "LMB attack. First to %d rounds." % WINS_NEEDED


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
			"crouching": state.crouching,
			"tucking": state.tucking,
			"airborne": not bool(state.on_ground),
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
	if event is InputEventMouseMotion:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			var motion := event as InputEventMouseMotion
			camera_yaw = wrapf(camera_yaw - motion.relative.x * MOUSE_SENSITIVITY, -PI, PI)
			camera_pitch = clampf(
				camera_pitch + motion.relative.y * MOUSE_SENSITIVITY,
				CAMERA_PITCH_MIN,
				CAMERA_PITCH_MAX
			)
		return

	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				_request_attack()
		return

	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key := key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
	if key == KEY_SPACE:
		if role == "host":
			jump_pressed = true
		elif role == "client":
			network.submit_jump()
	elif key == KEY_SHIFT:
		if role == "host":
			stance_toggle_pressed = true
		elif role == "client":
			network.submit_stance_toggle()
	elif key == KEY_R:
		_request_rematch()
	elif key == KEY_ESCAPE:
		_toggle_mouse_capture()


func _physics_process(delta: float) -> void:
	if role == "host":
		if not round_over and not match_over:
			var local_jump := jump_pressed
			jump_pressed = false
			var local_stance_toggle := stance_toggle_pressed
			stance_toggle_pressed = false
			_host_apply_input(
				local_id, _get_local_world_move(), _get_local_yaw(),
				local_jump, local_stance_toggle, delta
			)
			if remote_peer_id != 0:
				var remote_jump := remote_jump_pressed
				remote_jump_pressed = false
				var remote_stance_toggle := remote_stance_toggle_pressed
				remote_stance_toggle_pressed = false
				_host_apply_input(
					remote_peer_id, remote_move, remote_yaw,
					remote_jump, remote_stance_toggle, delta
				)
		else:
			jump_pressed = false
			stance_toggle_pressed = false
			remote_jump_pressed = false
			remote_stance_toggle_pressed = false
		_host_update_attacks(delta)
		_host_advance_rounds(delta)
		snapshot_accumulator += delta
		if snapshot_accumulator >= SNAPSHOT_INTERVAL:
			snapshot_accumulator = 0.0
			_broadcast_snapshot()
	elif role == "client":
		network.submit_input({
			"move": _get_local_world_move(),
			"yaw": _get_local_yaw()
		})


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

	_update_camera()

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


func _set_mouse_captured(captured: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)


func _toggle_mouse_capture() -> void:
	if role != "host" and role != "client":
		return
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_set_mouse_captured(false)
	else:
		_set_mouse_captured(true)


func _update_camera() -> void:
	if camera == null:
		return
	if (role == "host" or role == "client") and players.has(local_id) and player_states.has(local_id):
		var player: Node3D = players[local_id]
		var state: Dictionary = player_states[local_id]
		var target := player.position + Vector3(0.0, float(state.body_top) * 0.7, 0.0)
		var horizontal := cos(camera_pitch) * CAMERA_DISTANCE
		var vertical := sin(camera_pitch) * CAMERA_DISTANCE
		var offset := Vector3(
			sin(camera_yaw) * horizontal,
			vertical,
			cos(camera_yaw) * horizontal
		)
		camera.global_position = target + offset
		camera.look_at(target, Vector3.UP)
	else:
		camera.global_position = Vector3(0.0, 6.0, 11.0)
		camera.look_at(Vector3(0.0, 0.8, 0.0), Vector3.UP)


func _log_state() -> void:
	var parts := PackedStringArray()
	for peer_id in players:
		var player: Node3D = players[peer_id]
		var health_text := "?"
		var height_text := "?"
		var bounds_text := "?"
		var stance_text := "?"
		if player_states.has(peer_id):
			var state: Dictionary = player_states[peer_id]
			health_text = "%.0f" % float(state.health)
			height_text = "%.2f" % float(state.current_height)
			bounds_text = "%.2f..%.2f" % [float(state.body_bottom), float(state.body_top)]
			stance_text = "crouch=%s tuck=%s ground=%s" % [
				str(state.crouching), str(state.tucking), str(state.on_ground)
			]
		parts.append("%d(%.2f,%.2f,%.2f)hp=%s h=%s bounds=%s %s" % [
			peer_id, player.position.x, player.position.y, player.position.z,
			health_text, height_text, bounds_text, stance_text
		])
	print("STATE role=%s local=%d round=%d over=%s match=%s score=[%s] players=%s" % [
		role, local_id, round_number, str(round_over), str(match_over), _score_text(), ", ".join(parts)
	])
