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
const DEFAULT_MAX_STAMINA := 6.0
const DEFAULT_STAMINA_REGEN := 1.0
const DEFAULT_DODGE_DISTANCE := 0.5
const DODGE_DURATION := 0.2
const DODGE_STAMINA_COST := 3.0
const KNOCKBACK_DURATION_DEFAULT := 0.2
const GUARD_BREAK_STUN := 0.8
const GUARD_HIT_FEEDBACK_TIME := 0.15
const GUARD_PARRY_FEEDBACK_TIME := 0.20
const BOOMERANG_CATCH_DISTANCE := 0.55
const BOOMERANG_FALLBACK_LIFETIME := 6.0
const GRAVITY := 20.0
const GROUND_Y := 0.0
const BODY_RADIUS := 0.4

const CAMERA_DISTANCE := 5.8
const CAMERA_PITCH_MIN := -0.15
const CAMERA_PITCH_MAX := 0.9
const CAMERA_PITCH_DEFAULT := 0.35
const MOUSE_SENSITIVITY := 0.0025

const HIT_FLASH_DURATION := 0.14
const HIT_RECOIL_DURATION := 0.20
const HIT_RECOIL_DISTANCE := 0.16
const HIT_RECOIL_TILT_DEGREES := 6.0
const HITSTOP_DURATION := 0.06
const CAMERA_SHAKE_DURATION := 0.20
const CAMERA_SHAKE_LOCAL_STRENGTH := 0.16
const CAMERA_SHAKE_ATTACK_STRENGTH := 0.08
const HIT_SFX_VOLUME_DB := -7.0
const HIT_SFX_VOICES := 3
const PROCEDURAL_AUDIO_MIX_RATE := 44100

const CHARACTER_HOST := "blue_warrior"
const CHARACTER_CLIENT := "red_mage"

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
var local_attack_queued: bool = false
var remote_attack_queued: bool = false
var local_skill2_queued: bool = false
var remote_skill2_queued: bool = false
var local_dodge_queued: bool = false
var local_dodge_direction: Vector2 = Vector2.ZERO
var remote_dodge_queued: bool = false
var remote_dodge_direction: Vector2 = Vector2.ZERO
var remote_guard_held: bool = false
var snapshot_accumulator: float = 0.0
var player_root: Node3D
var projectiles_root: Node3D
var host_projectiles: Dictionary = {}
var remote_projectiles: Dictionary = {}
var projectile_visuals: Dictionary = {}
var next_projectile_id: int = 1
var camera: Camera3D
var camera_yaw: float = 0.0
var camera_pitch: float = CAMERA_PITCH_DEFAULT
var effects_root: Node3D
var hit_sound_players: Array = []
var hit_sound_voice_index: int = 0
var host_hitstop_timer: float = 0.0
var client_hitstop_timer: float = 0.0
var camera_shake_timer: float = 0.0
var camera_shake_strength: float = 0.0
var camera_shake_elapsed: float = 0.0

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
var host_stamina_label: Label
var client_stamina_label: Label
var host_stamina_bar: ProgressBar
var client_stamina_bar: ProgressBar
var host_skill_label: Label
var client_skill_label: Label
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
var auto_showcase: bool = false
var force_capsule_visuals: bool = false
var showcase_attack_accum: float = 0.0
var showcase_q_retry_cooldown: float = 0.0
var showcase_guard_timer: float = 0.0
var showcase_guard_cooldown: float = 0.0
var showcase_guard_held: bool = false
var showcase_guard_pending: bool = false
var showcase_hold_seen: bool = false
var showcase_cast_sequence: int = 0
var test_jump: bool = false
var test_crouch: bool = false
var test_tuck: bool = false
var test_tuck_cancel: bool = false
var test_guard_override: bool = false
var test_guard_held: bool = false
var blue_test_scenario: String = ""
var red_test_scenario: String = ""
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
	_setup_combat_feedback()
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
		elif arg == "--auto-showcase":
			auto_showcase = true
		elif arg == "--capsule-visuals":
			force_capsule_visuals = true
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
		elif arg.begins_with("--test-blue="):
			blue_test_scenario = arg.substr("--test-blue=".length())
		elif arg.begins_with("--test-red="):
			red_test_scenario = arg.substr("--test-red=".length())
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

	projectiles_root = Node3D.new()
	projectiles_root.name = "Projectiles"
	add_child(projectiles_root)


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


func _setup_combat_feedback() -> void:
	effects_root = Node3D.new()
	effects_root.name = "CombatFeedback"
	add_child(effects_root)

	var hit_sound := _build_hit_sound()
	for voice in HIT_SFX_VOICES:
		var player := AudioStreamPlayer.new()
		player.name = "HitSound%d" % voice
		player.stream = hit_sound
		player.volume_db = HIT_SFX_VOLUME_DB
		add_child(player)
		hit_sound_players.append(player)


## The grey-box build has no external audio assets. Generate a short, original
## impact sample into memory so hit feedback has an audible cue.
func _build_hit_sound() -> AudioStreamWAV:
	var duration := 0.18
	var sample_count := int(PROCEDURAL_AUDIO_MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x0A11CE
	for index in sample_count:
		var t := float(index) / float(PROCEDURAL_AUDIO_MIX_RATE)
		var attack := clampf(t / 0.002, 0.0, 1.0)
		var thump := sin(TAU * 150.0 * t) * exp(-t * 24.0) * 0.62
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 85.0) * 0.42
		var sample := clampf((thump + crack) * attack * 0.72, -1.0, 1.0)
		data.encode_s16(index * 2, int(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = PROCEDURAL_AUDIO_MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream


func _play_hit_sound(damage: float) -> void:
	if hit_sound_players.is_empty():
		return
	var player: AudioStreamPlayer = hit_sound_players[hit_sound_voice_index]
	hit_sound_voice_index = (hit_sound_voice_index + 1) % hit_sound_players.size()
	var heavy := damage >= 15.0
	player.volume_db = HIT_SFX_VOLUME_DB + (-2.0 if heavy else 0.0)
	player.pitch_scale = randf_range(0.90, 1.04) if heavy else randf_range(0.96, 1.08)
	player.play()


func _stop_hit_sounds() -> void:
	for player_value in hit_sound_players:
		if not is_instance_valid(player_value):
			continue
		var player: AudioStreamPlayer = player_value
		player.stop()


func _exit_tree() -> void:
	_stop_hit_sounds()


func _finish_auto_quit() -> void:
	# Let the audio server release stopped playbacks before tearing down the
	# tree; quitting in the same frame can report an active AudioStreamPlayback
	# as an ObjectDB leak at process exit.
	await get_tree().process_frame
	await get_tree().process_frame
	_stop_hit_sounds()
	get_tree().quit()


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
	help_label.text = "WASD move. Mouse look. LMB attack. Q slot 2. Hold E to guard. RMB dodge in the held WASD direction (Blue 1.0m / Red 2.0m, 0.2s invincible, costs 3 stamina; max 6, +1/s; interrupts the current attack). SPACE jump. SHIFT toggles crouch on ground / leg tuck in air. R rematch. ESC releases the mouse.\nBlue: LMB chains three ground slashes (first slash lunges 1m); LMB while tucked in the air spins and reflects projectiles. Q throws the left short sword; it returns to Blue after hitting or reaching 8.5m. While the sword is away, slots 1 and 3 are locked. Hold E to cross-guard: front damage x0.25, melee perfect parry stuns and pushes the attacker. Wind passive: each different move that lands (combo stages, air spin, boomerang out/return, perfect parry) grants a 3s stack; each stack gives +5% move speed and cooldown recovery (max 3).\nRed: LMB fires an orb (also while airborne); the orb uses the launch/hit posture table. SPACE during the 0.5s post-cast window dashes back 3m. Q performs a 150-degree crescent sweep (18 damage, 0.4s stun, 1.5m knockback, 4s cooldown). Hold E to raise the moon-mirror shield: front damage x0.2 and it reflects staff orbs during the 0.2s perfect-parry window (normal guard destroys them). Both guards cost 1 stamina at start, drain while held, and break at 0 stamina. Moon passive: completing the backdash charges the next orb (x1.3 damage, +0.2s stun, 4s window)."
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

	host_stamina_label = Label.new()
	host_stamina_label.text = "Host stamina"
	content.add_child(host_stamina_label)
	host_stamina_bar = _make_health_bar(Color(0.95, 0.78, 0.30))
	content.add_child(host_stamina_bar)
	host_skill_label = _make_skill_status_label()
	content.add_child(host_skill_label)

	client_health_label = Label.new()
	client_health_label.text = "Client"
	content.add_child(client_health_label)
	client_health_bar = _make_health_bar(CLIENT_COLOR)
	content.add_child(client_health_bar)

	client_stamina_label = Label.new()
	client_stamina_label.text = "Client stamina"
	content.add_child(client_stamina_label)
	client_stamina_bar = _make_health_bar(Color(0.95, 0.78, 0.30))
	content.add_child(client_stamina_bar)
	client_skill_label = _make_skill_status_label()
	content.add_child(client_skill_label)

	result_label = Label.new()
	result_label.text = ""
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.add_theme_font_size_override("font_size", 12)
	result_label.add_theme_color_override("font_color", Color(0.82, 0.86, 0.96))
	content.add_child(result_label)


func _make_skill_status_label() -> Label:
	var label := Label.new()
	label.text = "Q ready"
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.72, 0.78, 0.92))
	return label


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
	network.remote_skill2_received.connect(_on_remote_skill2_received)
	network.remote_dodge_received.connect(_on_remote_dodge_received)
	network.remote_rematch_received.connect(_on_remote_rematch_received)
	network.remote_state_received.connect(_on_remote_state_received)
	network.remote_skill_state_received.connect(_on_remote_skill_state_received)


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
	if not auto_showcase:
		_set_mouse_captured(true)
	if auto_showcase:
		_set_status("Auto showcase: waiting for the red AI client...")
	else:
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
	if not auto_showcase:
		_set_mouse_captured(true)
	if auto_showcase:
		_set_status("Auto showcase client running.")
	else:
		_set_status("Connected as client. WASD move, LMB attack, SPACE jump, SHIFT crouch/tuck.")
	get_viewport().gui_release_focus()
	_update_match_ui()
	_update_controls()
	if not red_test_scenario.is_empty():
		_run_red_test(red_test_scenario)


func _on_peer_joined(peer_id: int) -> void:
	if role != "host":
		return
	remote_peer_id = peer_id
	_spawn_player(peer_id, false)
	_host_start_match()
	if auto_showcase:
		_set_status("Auto showcase: blue (host) vs red AI. Input ignored. First to %d." % WINS_NEEDED)
	else:
		_set_status("Client %d joined. First to %d rounds." % [peer_id, WINS_NEEDED])
	_update_match_ui()
	_update_controls()
	if not blue_test_scenario.is_empty():
		_run_blue_test(blue_test_scenario)


func _on_peer_left(peer_id: int) -> void:
	if role != "host":
		return
	_remove_player(peer_id)
	remote_peer_id = 0
	remote_move = Vector2.ZERO
	remote_yaw = 0.0
	remote_jump_pressed = false
	remote_stance_toggle_pressed = false
	remote_guard_held = false
	remote_skill2_queued = false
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
	remote_guard_held = bool(input.get("guard_held", false))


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
		remote_attack_queued = true


func _on_remote_skill2_received() -> void:
	if role == "host":
		remote_skill2_queued = true


func _on_remote_dodge_received(direction: Vector2) -> void:
	if role == "host":
		remote_dodge_queued = true
		remote_dodge_direction = direction


func _on_remote_rematch_received() -> void:
	if role == "host" and match_over:
		_host_start_match()


func _on_remote_skill_state_received(skill_snapshot: Dictionary) -> void:
	if role != "client":
		return
	if int(skill_snapshot.get("round", round_number)) != round_number:
		return
	var player_payload_value: Variant = skill_snapshot.get("players", {})
	if not (player_payload_value is Dictionary):
		return
	var player_payload: Dictionary = player_payload_value
	for peer_id in player_payload:
		if not player_states.has(peer_id):
			continue
		var info_value: Variant = player_payload[peer_id]
		if not (info_value is Dictionary):
			continue
		var info: Dictionary = info_value
		var state: Dictionary = player_states[peer_id]
		_apply_remote_skill_animation(peer_id, info.get("skill_anim", {}))
		_apply_remote_guard(peer_id, info.get("guard", {}))
		state.weapon_away = bool(info.get("weapon_away", false))
		var slot2: Dictionary = state.get("slot2", {})
		if not slot2.is_empty():
			slot2.cooldown = float(info.get("cooldown2", slot2.get("cooldown", 0.0)))
		var passive := _passive_state(state)
		if not passive.is_empty():
			passive.stacks = int(info.get("passive_stacks", passive.get("stacks", 0)))
			passive.timer = float(info.get("passive_timer", passive.get("timer", 0.0)))


func _on_remote_state_received(snapshot: Dictionary) -> void:
	if role != "client":
		return

	var new_round_number := int(snapshot.get("round", 1))
	if new_round_number != round_number:
		# A new round or rematch clears transient presentation state that was
		# triggered by snapshot health deltas or status timers.
		_reset_combat_feedback()
	round_number = new_round_number
	round_over = bool(snapshot.get("round_over", false))
	match_over = bool(snapshot.get("match_over", false))
	round_winner = int(snapshot.get("round_winner", 0))

	var player_payload: Dictionary = snapshot.get("players", {})
	var damage_events: Array = []
	for peer_id in player_payload:
		if not players.has(peer_id):
			continue
		var info: Dictionary = player_payload[peer_id]
		target_positions[peer_id] = info.get("position", players[peer_id].position)
		target_rotations[peer_id] = float(info.get("rotation_y", 0.0))
		if player_states.has(peer_id):
			var state: Dictionary = player_states[peer_id]
			var previous_health := float(state.health)
			state.health = float(info.get("health", previous_health))
			if float(state.health) < previous_health - 0.001:
				damage_events.append({
					"target_id": int(peer_id),
					"damage": previous_health - float(state.health)
				})
			state.stamina = clampf(
				float(info.get("stamina", state.get("stamina", state.max_stamina))),
				0.0,
				float(state.max_stamina)
			)
			state.max_health = float(info.get("max_health", state.max_health))
			state.score = int(info.get("score", 0))
			_apply_remote_attack_animation(peer_id, info.get("attack_anim", {}))
			var was_stunned := float(state.get("stun_timer", 0.0)) > 0.0
			var was_knocked := float(state.get("knockup_timer", 0.0)) > 0.0
			state.stun_timer = float(info.get("stun_timer", 0.0))
			state.knockup_timer = float(info.get("knockup_timer", 0.0))
			if (
				net_log
				and (state.stun_timer > 0.0 and not was_stunned
					or state.knockup_timer > 0.0 and not was_knocked)
			):
				print("MATCH remote status peer=%d stun=%.2f knockup=%.2f" % [
					peer_id, float(state.stun_timer), float(state.knockup_timer)
				])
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

	# Snapshots carry health but no separate hit event. A health decrease is the
	# host-authoritative confirmation that a hit landed, so both machines can
	# present the same flash, recoil, VFX, sound, and camera shake at 20 Hz.
	for damage_event in damage_events:
		var target_id := int(damage_event.get("target_id", 0))
		var attacker_id := _opponent_of(target_id)
		if target_id == 0 or attacker_id == 0 or not players.has(target_id) or not players.has(attacker_id):
			continue
		var target_position: Vector3 = target_positions.get(
			target_id, players[target_id].position
		)
		var attacker_position: Vector3 = target_positions.get(
			attacker_id, players[attacker_id].position
		)
		var direction := Vector3(
			target_position.x - attacker_position.x,
			0.0,
			target_position.z - attacker_position.z
		)
		_trigger_hit_feedback(
			target_id,
			attacker_id,
			float(damage_event.get("damage", 0.0)),
			direction,
			"snapshot"
		)

	_apply_remote_projectiles(snapshot.get("projectiles", []))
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
	local_attack_queued = false
	remote_attack_queued = false
	local_skill2_queued = false
	remote_skill2_queued = false
	local_dodge_queued = false
	local_dodge_direction = Vector2.ZERO
	remote_dodge_queued = false
	remote_dodge_direction = Vector2.ZERO
	remote_guard_held = false
	snapshot_accumulator = 0.0
	auto_duel_attack_accum = 0.0
	_reset_combat_feedback()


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
	local_attack_queued = false
	remote_attack_queued = false
	local_skill2_queued = false
	remote_skill2_queued = false
	local_dodge_queued = false
	local_dodge_direction = Vector2.ZERO
	remote_dodge_queued = false
	remote_dodge_direction = Vector2.ZERO
	snapshot_accumulator = 0.0
	auto_duel_attack_accum = 0.0
	if not player_states.is_empty():
		_host_reset_round_state()
		for peer_id in player_states:
			player_states[peer_id].score = 0
	_update_match_ui()


func _host_reset_round_state() -> void:
	_clear_projectiles()
	_reset_combat_feedback()
	for peer_id in player_states:
		var state: Dictionary = player_states[peer_id]
		state.health = state.max_health
		state.attack = _make_attack_state(state.character)
		state.slot2 = _make_slot2_state(state.character)
		state.guard = _make_guard_state(state.character)
		state.passive = _make_passive_state(state.character)
		state.crouching = false
		state.tucking = false
		state.current_height = state.standing_height
		state.vertical_velocity = 0.0
		state.on_ground = true
		state.stamina = state.max_stamina
		state.dodge_timer = 0.0
		state.dodge_elapsed = 0.0
		state.dodge_duration = 0.0
		state.dodge_start = Vector3.ZERO
		state.dodge_end = Vector3.ZERO
		state.stun_timer = 0.0
		state.knockup_timer = 0.0
		state.knockup_elapsed = 0.0
		state.knockup_duration = 0.0
		state.knockup_start_y = 0.0
		state.knockup_launch_velocity = 0.0
		state.knockback_timer = 0.0
		state.knockback_elapsed = 0.0
		state.knockback_duration = 0.0
		state.knockback_start = Vector3.ZERO
		state.knockback_end = Vector3.ZERO
		state.guard_suppressed = false
		state.weapon_away = false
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
	var kind := str(module.get("kind", "melee_sweep"))
	if kind == "blade_combo":
		return {
			"mode": "blade_combo",
			"action": "idle",
			"stage": 0,
			"phase": "idle",
			"timer": 0.0,
			"phase_elapsed": 0.0,
			"phase_duration": 0.0,
			"cooldown": 0.0,
			"cooldown_duration": maxf(float(skill.get("cooldown", 0.0)), 0.0),
			"did_hit": false,
			"input_buffered": false,
			"params": params,
			"skill": skill,
			"module": module
		}
	if kind == "staff_cast":
		return {
			"mode": "staff_cast",
			"action": "idle",
			"stage": 0,
			"phase": "idle",
			"timer": 0.0,
			"phase_elapsed": 0.0,
			"phase_duration": 0.0,
			"cooldown": 0.0,
			"cooldown_duration": maxf(float(skill.get("cooldown", 0.0)), 0.0),
			"did_hit": false,
			"followup_buffered": false,
			"fired": false,
			"params": params,
			"skill": skill,
			"module": module
		}
	var startup := float(params.get("startup", 0.0))
	var active := float(params.get("active", 0.0))
	var recovery := float(params.get("recovery", 0.0))
	var cooldown := maxf(float(skill.get("cooldown", 0.5)), startup + active + recovery)
	return {
		"mode": kind,
		"action": "idle",
		"stage": 0,
		"phase": "idle",
		"timer": 0.0,
		"phase_elapsed": 0.0,
		"phase_duration": 0.0,
		"cooldown": 0.0,
		"cooldown_duration": cooldown,
		"did_hit": false,
		"params": params,
		"skill": skill,
		"module": module
	}


func _make_slot2_state(character: Dictionary) -> Dictionary:
	var binding := CharacterData.get_skill_binding(character, 2)
	var skill: Dictionary = binding.get("skill", {})
	var module: Dictionary = binding.get("module", {})
	var kind := str(module.get("kind", ""))
	if kind != "boomerang_blade" and kind != "staff_sweep":
		return {}
	var params: Dictionary = {}
	var params_value: Variant = module.get("params", {})
	if params_value is Dictionary:
		params = params_value
	return {
		"mode": kind,
		"action": "idle",
		"phase": "idle",
		"stage": 0,
		"timer": 0.0,
		"phase_elapsed": 0.0,
		"phase_duration": 0.0,
		"cooldown": 0.0,
		"cooldown_duration": maxf(float(skill.get("cooldown", 0.0)), 0.0),
		"did_hit": false,
		"projectile_id": 0,
		"params": params,
		"skill": skill,
		"module": module
	}


func _make_guard_state(character: Dictionary) -> Dictionary:
	var binding := CharacterData.get_skill_binding(character, 3)
	var skill: Dictionary = binding.get("skill", {})
	var module: Dictionary = binding.get("module", {})
	if str(module.get("kind", "")) != "guard":
		return {}
	var params: Dictionary = {}
	var params_value: Variant = module.get("params", {})
	if params_value is Dictionary:
		params = params_value
	return {
		"mode": "guard",
		"active": false,
		"elapsed": 0.0,
		"hit_timer": 0.0,
		"parry_timer": 0.0,
		"params": params,
		"skill": skill,
		"module": module
	}


func _make_passive_state(character: Dictionary) -> Dictionary:
	var module := CharacterData.get_passive(character)
	if module.is_empty():
		return {"id": "", "kind": "", "params": {}, "stacks": 0, "timer": 0.0, "sources": {}}
	var params: Dictionary = {}
	var params_value: Variant = module.get("params", {})
	if params_value is Dictionary:
		params = params_value
	return {
		"id": str(module.get("id", "")),
		"kind": str(module.get("kind", "")),
		"params": params,
		"stacks": 0,
		"timer": 0.0,
		"sources": {},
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

	# Presentation-only recoil/tilt lives under this node so the authoritative
	# player transform can keep being driven by movement, attacks, and the network.
	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	player.add_child(visual_root)

	var material := StandardMaterial3D.new()
	material.albedo_color = HOST_COLOR if peer_id == 1 else CLIENT_COLOR
	material.roughness = 0.8

	var capsule := CapsuleMesh.new()
	capsule.radius = BODY_RADIUS
	capsule.height = standing_height
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = capsule
	mesh_instance.material_override = material
	mesh_instance.position = Vector3(0.0, standing_height * 0.5, 0.0)
	visual_root.add_child(mesh_instance)

	# A white overlay pops on damage and fades out; it does not replace the base
	# team color, so a player still reads as blue or red while flashing.
	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_material.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	mesh_instance.material_overlay = flash_material

	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = Color(0.95, 0.96, 1.0)
	var marker_mesh := BoxMesh.new()
	marker_mesh.size = Vector3(0.12, 0.12, 0.45)
	var marker := MeshInstance3D.new()
	marker.name = "FacingMarker"
	marker.mesh = marker_mesh
	marker.material_override = marker_material
	marker.position = Vector3(0.0, standing_height * 0.5, -0.55)
	visual_root.add_child(marker)

	var label := Label3D.new()
	label.text = "Host" if peer_id == 1 else "Client"
	label.font_size = 44
	label.outline_size = 8
	label.pixel_size = 0.006
	label.position = Vector3(0.0, standing_height + 0.35, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	visual_root.add_child(label)

	var status_label := Label3D.new()
	status_label.name = "StatusLabel"
	status_label.font_size = 36
	status_label.outline_size = 10
	status_label.pixel_size = 0.006
	status_label.position = Vector3(0.0, standing_height + 0.72, 0.0)
	status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status_label.no_depth_test = true
	status_label.visible = false
	visual_root.add_child(status_label)

	var attack_state := _make_attack_state(character)
	var weapon_info := _build_weapon_visual(visual_root, attack_state.get("params", {}))
	if not weapon_info.is_empty():
		# The weapon shows facing; the grey-box white marker would clutter the swing.
		marker.visible = false
	var offhand_info := {}
	if character_id == CHARACTER_HOST:
		offhand_info = _build_offhand_weapon_visual(visual_root, character)
	var guard_visual_info := _build_guard_visual(visual_root, character_id, standing_height)

	player_root.add_child(player)
	players[peer_id] = player

	# The formal v2 model replaces the capsule body and the old box weapons. It
	# carries the 50-bone rig, the independent weapon/scabbard GLBs and a static
	# base pose; display-only recoil still lives on visual_root above it.
	var formal_visual: CharacterVisual = null
	var formal_offhand: Node3D = null
	var visuals_value: Variant = character.get("visuals", {})
	if not force_capsule_visuals and visuals_value is Dictionary:
		var candidate_visual := CharacterVisual.new()
		candidate_visual.name = "FormalCharacter"
		visual_root.add_child(candidate_visual)
		if candidate_visual.load_visuals(visuals_value, flash_material):
			formal_visual = candidate_visual
			formal_offhand = formal_visual.get_attachment("offhand_weapon")
			if net_log:
				print("VISUAL formal %s loaded: bones=%d attachments=%s" % [
					character_id,
					formal_visual.get_skeleton().get_bone_count(),
					str(formal_visual.attachments.keys())
				])
			mesh_instance.visible = false
			marker.visible = false
			var primary_pivot_value: Variant = weapon_info.get("pivot")
			if primary_pivot_value != null:
				(primary_pivot_value as Node3D).visible = false
			var offhand_pivot_value: Variant = offhand_info.get("pivot")
			if offhand_pivot_value != null:
				(offhand_pivot_value as Node3D).visible = false
		else:
			if net_log:
				print("VISUAL formal %s failed; using capsule fallback" % character_id)
			visual_root.remove_child(candidate_visual)
			candidate_visual.queue_free()

	player_visuals[peer_id] = {
		"visual_root": visual_root,
		"capsule_mesh": capsule,
		"capsule_instance": mesh_instance,
		"flash_material": flash_material,
		"flash_timer": 0.0,
		"recoil_timer": 0.0,
		"recoil_direction": Vector3.ZERO,
		"marker": marker,
		"label": label,
		"status_label": status_label,
		"weapon_pivot": weapon_info.get("pivot"),
		"weapon_data": weapon_info.get("data", {}),
		"offhand_pivot": offhand_info.get("pivot"),
		"offhand_data": offhand_info.get("data", {}),
		"offhand_instance": offhand_info.get("mesh"),
		"formal_visual": formal_visual,
		"formal_offhand": formal_offhand,
		"use_formal_weapons": formal_visual != null,
		"guard_visual": guard_visual_info.get("root"),
		"guard_material": guard_visual_info.get("material"),
		"guard_color": guard_visual_info.get("color", Color(0.72, 0.84, 1.0))
	}
	target_positions[peer_id] = player.position
	target_rotations[peer_id] = player.rotation.y

	player_states[peer_id] = {
		"peer_id": peer_id,
		"character": character,
		"character_id": character_id,
		"display_name": display_name,
		"max_health": max_health,
		"health": max_health,
		"move_speed": float(stats.get("move_speed", DEFAULT_MOVE_SPEED)),
		"max_stamina": CharacterData.get_max_stamina(character),
		"stamina": CharacterData.get_max_stamina(character),
		"stamina_regen": CharacterData.get_stamina_regen(character),
		"jump_height": CharacterData.get_jump_height(character),
		"dodge_distance": CharacterData.get_dodge_distance(character),
		"standing_height": standing_height,
		"current_height": standing_height,
		"body_bottom": 0.0,
		"body_top": standing_height,
		"crouching": false,
		"tucking": false,
		"vertical_velocity": 0.0,
		"on_ground": true,
		"stun_timer": 0.0,
		"knockup_timer": 0.0,
		"knockup_elapsed": 0.0,
		"knockup_duration": 0.0,
		"knockup_start_y": 0.0,
		"knockup_launch_velocity": 0.0,
		"dodge_timer": 0.0,
		"dodge_elapsed": 0.0,
		"dodge_duration": 0.0,
		"dodge_start": Vector3.ZERO,
		"dodge_end": Vector3.ZERO,
		"knockback_timer": 0.0,
		"knockback_elapsed": 0.0,
		"knockback_duration": 0.0,
		"knockback_start": Vector3.ZERO,
		"knockback_end": Vector3.ZERO,
		"guard_suppressed": false,
		"weapon_away": false,
		"score": 0,
		"attack": attack_state,
		"slot2": _make_slot2_state(character),
		"guard": _make_guard_state(character),
		"passive": _make_passive_state(character)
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
	var formal_visual_value: Variant = visuals.get("formal_visual")
	if formal_visual_value != null and is_instance_valid(formal_visual_value):
		var formal_visual: CharacterVisual = formal_visual_value
		formal_visual.set_body_bounds(
			float(state.body_bottom), float(state.body_top), standing_height
		)
	var marker: MeshInstance3D = visuals.marker
	marker.position.y = center
	var label: Label3D = visuals.label
	label.position.y = float(state.body_top) + 0.35
	var status_label: Label3D = visuals.status_label
	status_label.position.y = float(state.body_top) + 0.72
	_update_weapon_visual(peer_id)


func _trigger_hit_feedback(
	target_id: int,
	attacker_id: int,
	damage: float,
	world_direction: Vector3,
	source: String
) -> void:
	if not players.has(target_id) or not player_states.has(target_id) or not player_visuals.has(target_id):
		return
	var visuals: Dictionary = player_visuals[target_id]
	var target_player: Node3D = players[target_id]
	var direction := Vector3(world_direction.x, 0.0, world_direction.z)
	if direction.length_squared() < 0.0001:
		direction = -target_player.global_transform.basis.z
	direction = direction.normalized()
	var local_direction := target_player.global_transform.basis.inverse() * direction
	local_direction.y = 0.0
	if local_direction.length_squared() < 0.0001:
		local_direction = Vector3.FORWARD
	local_direction = local_direction.normalized()
	visuals.recoil_direction = local_direction
	visuals.recoil_timer = HIT_RECOIL_DURATION
	visuals.flash_timer = HIT_FLASH_DURATION

	var state: Dictionary = player_states[target_id]
	var body_top := float(state.get("body_top", state.get("standing_height", DEFAULT_HEIGHT)))
	var impact_position := (
		target_player.position
		+ Vector3(0.0, body_top * 0.58, 0.0)
		- direction * BODY_RADIUS * 0.6
	)
	_spawn_hit_effect(impact_position, damage, source)
	_play_hit_sound(damage)

	if role == "host":
		host_hitstop_timer = maxf(host_hitstop_timer, HITSTOP_DURATION)
	elif role == "client":
		client_hitstop_timer = maxf(client_hitstop_timer, HITSTOP_DURATION)

	if target_id == local_id:
		_apply_camera_shake(CAMERA_SHAKE_LOCAL_STRENGTH)
	elif attacker_id == local_id:
		_apply_camera_shake(CAMERA_SHAKE_ATTACK_STRENGTH)

	if net_log:
		print("MATCH feedback target=%d attacker=%d damage=%.1f source=%s hitstop=%.2f" % [
			target_id, attacker_id, damage, source, HITSTOP_DURATION
		])


func _spawn_hit_effect(impact_position: Vector3, damage: float, source: String) -> void:
	if effects_root == null:
		return
	var color := Color(1.0, 0.90, 0.62)
	if source == "projectile":
		color = Color(1.0, 0.58, 0.25)
	elif source == "boomerang":
		color = Color(0.72, 0.86, 1.0)
	elif source == "guard":
		color = Color(0.55, 0.78, 1.0)
	elif source == "parry":
		color = Color(1.0, 0.92, 0.62)
	var power := clampf(0.85 + damage * 0.025, 0.9, 1.35)

	var effect := Node3D.new()
	effect.name = "HitEffect"
	effect.position = impact_position
	effects_root.add_child(effect)

	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	sphere.radial_segments = 16
	sphere.rings = 8
	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_material.albedo_color = Color(color.r, color.g, color.b, 0.85)
	var core := MeshInstance3D.new()
	core.name = "CoreFlash"
	core.mesh = sphere
	core.material_override = flash_material
	core.scale = Vector3.ONE * power
	effect.add_child(core)

	var particles := CPUParticles3D.new()
	particles.name = "Sparks"
	particles.amount = 14
	particles.lifetime = 0.32
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.local_coords = false
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.gravity = Vector3(0.0, -9.0, 0.0)
	particles.initial_velocity_min = 2.0 * power
	particles.initial_velocity_max = 5.0 * power
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.12 * power
	particles.scale_amount_min = 0.025
	particles.scale_amount_max = 0.05
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.035
	particle_mesh.height = 0.07
	particle_mesh.radial_segments = 8
	particle_mesh.rings = 4
	var particle_material := StandardMaterial3D.new()
	particle_material.albedo_color = color
	particle_material.emission_enabled = true
	particle_material.emission = color
	particle_material.emission_energy_multiplier = 2.0
	particle_mesh.material = particle_material
	particles.mesh = particle_mesh
	effect.add_child(particles)
	particles.emitting = true

	var light := OmniLight3D.new()
	light.name = "ImpactLight"
	light.light_color = color
	light.light_energy = 1.8
	light.omni_range = 2.6
	effect.add_child(light)

	var tween := effect.create_tween()
	tween.set_parallel(true)
	tween.tween_property(core, "scale", Vector3.ONE * (power * 2.4), 0.16).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(
		flash_material,
		"albedo_color",
		Color(color.r, color.g, color.b, 0.0),
		0.16
	)
	tween.tween_property(light, "light_energy", 0.0, 0.16)
	tween.tween_interval(0.55)
	tween.finished.connect(effect.queue_free)


func _host_spawn_guard_effect(target_id: int, parried: bool) -> void:
	if effects_root == null or not players.has(target_id) or not player_states.has(target_id):
		return
	var player: Node3D = players[target_id]
	var state: Dictionary = player_states[target_id]
	var facing := Vector3(-sin(player.rotation.y), 0.0, -cos(player.rotation.y))
	var body_top := float(state.get("body_top", state.get("standing_height", DEFAULT_HEIGHT)))
	var impact_position := (
		player.position
		+ Vector3(0.0, body_top * 0.58, 0.0)
		+ facing * 0.32
	)
	_spawn_hit_effect(impact_position, 0.0, "parry" if parried else "guard")
	if parried:
		_play_hit_sound(0.0)


func _apply_camera_shake(strength: float) -> void:
	if camera_shake_timer <= 0.0:
		camera_shake_strength = strength
	else:
		camera_shake_strength = maxf(camera_shake_strength, strength)
	camera_shake_timer = CAMERA_SHAKE_DURATION
	camera_shake_elapsed = 0.0


func _update_combat_feedback(delta: float) -> void:
	for peer_id in player_visuals:
		if not player_states.has(peer_id):
			continue
		var visuals: Dictionary = player_visuals[peer_id]
		var state: Dictionary = player_states[peer_id]

		var flash_timer := maxf(float(visuals.get("flash_timer", 0.0)) - delta, 0.0)
		visuals.flash_timer = flash_timer
		var flash_weight := flash_timer / HIT_FLASH_DURATION
		var flash_material: StandardMaterial3D = visuals.flash_material
		flash_material.albedo_color = Color(
			1.0, 1.0, 1.0, 0.85 * pow(flash_weight, 1.25)
		)

		var recoil_timer := maxf(float(visuals.get("recoil_timer", 0.0)) - delta, 0.0)
		visuals.recoil_timer = recoil_timer
		var visual_root: Node3D = visuals.visual_root
		if recoil_timer > 0.0:
			var weight := recoil_timer / HIT_RECOIL_DURATION
			var direction: Vector3 = visuals.recoil_direction
			visual_root.position = (
				Vector3(direction.x, 0.0, direction.z) * HIT_RECOIL_DISTANCE * weight
			)
			visual_root.rotation_degrees = Vector3(
				direction.z * HIT_RECOIL_TILT_DEGREES * weight,
				0.0,
				-direction.x * HIT_RECOIL_TILT_DEGREES * weight
			)
		else:
			visual_root.position = Vector3.ZERO
			visual_root.rotation_degrees = Vector3.ZERO

		var stun_timer := float(state.get("stun_timer", 0.0))
		var knockup_timer := float(state.get("knockup_timer", 0.0))
		var guard := _guard_state(state)
		var guarding := bool(guard.get("active", false))
		var guard_parry_timer := float(guard.get("parry_timer", 0.0))
		var guard_hit_timer := float(guard.get("hit_timer", 0.0))
		var status_label: Label3D = visuals.status_label
		var was_status_visible := status_label.visible
		if (
			stun_timer > 0.0
			or knockup_timer > 0.0
			or guarding
			or guard_parry_timer > 0.0
			or guard_hit_timer > 0.0
		):
			var lines := PackedStringArray()
			if knockup_timer > 0.0:
				lines.append("KNOCKED UP %.1fs" % knockup_timer)
			if stun_timer > 0.0:
				lines.append("STUNNED %.1fs" % stun_timer)
			if guarding:
				lines.append("GUARDING")
			if guard_parry_timer > 0.0:
				lines.append("PARRY!")
			elif guard_hit_timer > 0.0:
				lines.append("GUARD HIT")
			status_label.text = "\n".join(lines)
			if knockup_timer > 0.0:
				status_label.modulate = Color(1.0, 0.55, 0.2)
			elif stun_timer > 0.0:
				status_label.modulate = Color(1.0, 0.86, 0.35)
			elif guard_parry_timer > 0.0:
				status_label.modulate = Color(1.0, 0.95, 0.65)
			else:
				status_label.modulate = Color(0.62, 0.82, 1.0)
			status_label.visible = true
		else:
			status_label.visible = false
		if status_label.visible != was_status_visible and net_log:
			print("MATCH status_prompt peer=%d visible=%s text=%s" % [
				int(peer_id),
				str(status_label.visible),
				status_label.text.replace("\n", " / ") if status_label.visible else ""
			])


func _reset_combat_feedback() -> void:
	host_hitstop_timer = 0.0
	client_hitstop_timer = 0.0
	camera_shake_timer = 0.0
	camera_shake_strength = 0.0
	camera_shake_elapsed = 0.0
	_clear_feedback_effects()
	for peer_id in player_visuals:
		var visuals: Dictionary = player_visuals[peer_id]
		visuals.flash_timer = 0.0
		visuals.recoil_timer = 0.0
		var flash_material: StandardMaterial3D = visuals.flash_material
		flash_material.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
		var visual_root: Node3D = visuals.visual_root
		if is_instance_valid(visual_root):
			visual_root.position = Vector3.ZERO
			visual_root.rotation = Vector3.ZERO
		var status_label: Label3D = visuals.status_label
		if is_instance_valid(status_label):
			status_label.visible = false


func _clear_feedback_effects() -> void:
	if effects_root == null:
		return
	for effect in effects_root.get_children():
		effect.queue_free()


func _build_weapon_visual(parent: Node3D, attack_params: Dictionary) -> Dictionary:
	var weapon_value: Variant = attack_params.get("weapon", {})
	if not (weapon_value is Dictionary):
		return {}
	var data: Dictionary = weapon_value
	if data.is_empty() or str(data.get("shape", "box")) != "box":
		return {}

	var length := maxf(float(data.get("length", 0.7)), 0.01)
	var width := maxf(float(data.get("width", 0.14)), 0.01)
	var thickness := maxf(float(data.get("thickness", 0.06)), 0.01)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, width, length)

	var material := StandardMaterial3D.new()
	var color := Color(0.80, 0.83, 0.88)
	var color_value: Variant = data.get("color", null)
	if color_value is Array:
		var channels: Array = color_value
		if channels.size() >= 3:
			color = Color(float(channels[0]), float(channels[1]), float(channels[2]))
	material.albedo_color = color
	material.metallic = clampf(float(data.get("metallic", 0.55)), 0.0, 1.0)
	material.roughness = clampf(float(data.get("roughness", 0.35)), 0.0, 1.0)

	var sword := MeshInstance3D.new()
	sword.name = "Sword"
	sword.mesh = mesh
	sword.material_override = material
	if str(data.get("pivot", "base")) == "center":
		sword.position = Vector3.ZERO
	else:
		sword.position = Vector3(0.0, 0.0, -length * 0.5)

	var pivot := Node3D.new()
	pivot.name = "WeaponPivot"
	pivot.add_child(sword)
	parent.add_child(pivot)
	return {"pivot": pivot, "mesh": sword, "data": data}


func _build_offhand_weapon_visual(parent: Node3D, character: Dictionary) -> Dictionary:
	var binding := CharacterData.get_skill_binding(character, 2)
	var module: Dictionary = binding.get("module", {})
	if str(module.get("kind", "")) != "boomerang_blade":
		return {}
	var params: Dictionary = {}
	var params_value: Variant = module.get("params", {})
	if params_value is Dictionary:
		params = params_value
	var length := maxf(float(params.get("weapon_length", 0.655)), 0.1)
	var offhand_attack := {
		"weapon": {
			"shape": "box",
			"length": length,
			"width": 0.12,
			"thickness": 0.055,
			"color": [0.72, 0.78, 0.88],
			"metallic": 0.60,
			"roughness": 0.32,
			"grip": "left",
			"idle": {
				"azimuth_degrees": -70.0,
				"elevation_degrees": -35.0
			}
		}
	}
	var info := _build_weapon_visual(parent, offhand_attack)
	if info.is_empty():
		return info
	var pivot: Node3D = info.get("pivot")
	var mesh: MeshInstance3D = info.get("mesh")
	pivot.name = "OffhandPivot"
	mesh.name = "ShortSword"
	return info


func _build_guard_visual(
	parent: Node3D,
	character_id: String,
	standing_height: float
) -> Dictionary:
	var color := Color(0.78, 0.86, 1.0)
	if character_id == CHARACTER_CLIENT:
		color = Color(0.38, 0.68, 1.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color.r, color.g, color.b, 0.24)

	var root := Node3D.new()
	root.name = "GuardVisual"
	root.position = Vector3(0.0, standing_height * 0.58, -0.40)
	root.visible = false
	parent.add_child(root)

	if character_id == CHARACTER_HOST:
		for index in 2:
			var bar_mesh := BoxMesh.new()
			bar_mesh.size = Vector3(0.065, 0.82, 0.035)
			var bar := MeshInstance3D.new()
			bar.name = "GuardBar%d" % index
			bar.mesh = bar_mesh
			bar.material_override = material
			bar.rotation_degrees = Vector3(0.0, 0.0, 45.0 if index == 0 else -45.0)
			root.add_child(bar)
	else:
		var disc_mesh := CylinderMesh.new()
		disc_mesh.top_radius = 0.48
		disc_mesh.bottom_radius = 0.48
		disc_mesh.height = 0.035
		disc_mesh.radial_segments = 32
		var disc := MeshInstance3D.new()
		disc.name = "MoonMirror"
		disc.mesh = disc_mesh
		disc.material_override = material
		disc.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		root.add_child(disc)
	return {"root": root, "material": material, "color": color}


func _set_weapon_pivot_pose(pivot: Node3D, pose: Dictionary) -> void:
	var position: Vector3 = pose.get("position", Vector3.ZERO)
	var azimuth := deg_to_rad(float(pose.get("azimuth", 0.0)))
	var elevation := deg_to_rad(float(pose.get("elevation", 0.0)))
	pivot.position = position
	pivot.basis = Basis(Vector3.UP, -azimuth) * Basis(Vector3.RIGHT, elevation)


func _update_weapon_visual(peer_id: int) -> void:
	if not player_visuals.has(peer_id) or not player_states.has(peer_id):
		return
	var visuals: Dictionary = player_visuals[peer_id]
	var pivot_value: Variant = visuals.get("weapon_pivot")
	if pivot_value == null:
		return
	var pivot: Node3D = pivot_value
	var weapon_value: Variant = visuals.get("weapon_data", {})
	if not (weapon_value is Dictionary):
		return
	var weapon: Dictionary = weapon_value
	var state: Dictionary = player_states[peer_id]
	var attack: Dictionary = state.attack
	var idle_pose := _weapon_idle_pose(state, weapon)
	var pose := idle_pose
	var grip_radius := maxf(float(weapon.get("attack_grip_radius", 0.0)), 0.0)

	var mode := str(attack.get("mode", ""))
	var phase := str(attack.get("phase", "idle"))
	var action := str(attack.get("action", "idle"))
	var guard := _guard_state(state)
	var guard_active := bool(guard.get("active", false))
	var slot2: Dictionary = state.get("slot2", {})
	var slot2_mode := str(slot2.get("mode", "")) if not slot2.is_empty() else ""
	var slot2_phase := str(slot2.get("phase", "idle")) if not slot2.is_empty() else "idle"
	if guard_active:
		pose = _primary_guard_pose(state)
	elif (mode == "blade_combo" or mode == "staff_cast") and phase != "idle" and action != "idle":
		var duration := float(attack.get("phase_duration", 0.0))
		var progress := 1.0
		if duration > 0.0:
			progress = clampf(float(attack.get("phase_elapsed", 0.0)) / duration, 0.0, 1.0)
		if mode == "blade_combo":
			pose = _weapon_attack_pose(state, attack, progress, idle_pose, grip_radius)
		elif mode == "staff_cast":
			pose = _staff_attack_pose(attack, progress, idle_pose)
	elif slot2_mode == "staff_sweep" and slot2_phase != "idle":
		pose = _staff_sweep_pose(state, slot2, _phase_progress(slot2), idle_pose)
	_set_weapon_pivot_pose(pivot, pose)

	var offhand_pivot_value: Variant = visuals.get("offhand_pivot")
	if offhand_pivot_value == null:
		return
	var offhand_pivot: Node3D = offhand_pivot_value
	var offhand_data_value: Variant = visuals.get("offhand_data", {})
	if not (offhand_data_value is Dictionary):
		return
	var offhand_data: Dictionary = offhand_data_value
	var offhand_pose := _weapon_idle_pose(state, offhand_data)
	var away := bool(state.get("weapon_away", false))
	var offhand_visible := not away
	if guard_active:
		offhand_pose = _offhand_guard_pose(state)
		offhand_visible = true
	elif slot2_mode == "boomerang_blade" and slot2_phase != "idle":
		offhand_pose = _boomerang_offhand_pose(state, slot2, offhand_pose)
		if slot2_phase == "away" or away:
			offhand_visible = false
	var use_formal_weapons := bool(visuals.get("use_formal_weapons", false))
	offhand_pivot.visible = offhand_visible and not use_formal_weapons
	var formal_offhand_value: Variant = visuals.get("formal_offhand")
	if formal_offhand_value != null and is_instance_valid(formal_offhand_value):
		var formal_offhand: Node3D = formal_offhand_value
		formal_offhand.visible = offhand_visible
	if offhand_visible:
		_set_weapon_pivot_pose(offhand_pivot, offhand_pose)


func _phase_progress(action: Dictionary) -> float:
	var duration := float(action.get("phase_duration", 0.0))
	if duration <= 0.0:
		return 1.0
	return clampf(float(action.get("phase_elapsed", 0.0)) / duration, 0.0, 1.0)


func _primary_guard_pose(state: Dictionary) -> Dictionary:
	var standing_height := maxf(float(state.get("standing_height", DEFAULT_HEIGHT)), 0.1)
	var center_y := standing_height * 0.5
	if str(state.get("character_id", "")) == CHARACTER_CLIENT:
		return {
			"position": Vector3(0.05, center_y + 0.04, -0.38),
			"azimuth": 0.0,
			"elevation": 90.0
		}
	return {
		"position": Vector3(0.18, center_y + 0.12, -0.34),
		"azimuth": 0.0,
		"elevation": 82.0
	}


func _offhand_guard_pose(state: Dictionary) -> Dictionary:
	var standing_height := maxf(float(state.get("standing_height", DEFAULT_HEIGHT)), 0.1)
	return {
		"position": Vector3(-0.22, standing_height * 0.5 + 0.08, -0.37),
		"azimuth": 90.0,
		"elevation": 18.0
	}


func _staff_sweep_pose(
	state: Dictionary,
	slot2: Dictionary,
	progress: float,
	idle_pose: Dictionary
) -> Dictionary:
	var standing_height := maxf(float(state.get("standing_height", DEFAULT_HEIGHT)), 0.1)
	var center_y := standing_height * 0.5
	var windup_pose := {
		"position": Vector3(0.28, center_y + 0.05, 0.08),
		"azimuth": -80.0,
		"elevation": 12.0
	}
	var active_center := Vector3(0.0, center_y, -0.18)
	var end_pose := {
		"position": active_center,
		"azimuth": 120.0,
		"elevation": 0.0
	}
	var eased := smoothstep(0.0, 1.0, clampf(progress, 0.0, 1.0))
	var phase := str(slot2.get("phase", "idle"))
	if phase == "startup":
		return _weapon_blend_pose(idle_pose, windup_pose, eased)
	if phase == "active":
		return {
			"position": active_center,
			"azimuth": lerp(-120.0, 120.0, eased),
			"elevation": 0.0
		}
	if phase == "recovery":
		return _weapon_blend_pose(end_pose, idle_pose, eased)
	return idle_pose


func _boomerang_offhand_pose(
	_state: Dictionary,
	slot2: Dictionary,
	idle_pose: Dictionary
) -> Dictionary:
	var throw_pose := {
		"position": Vector3(-0.30, 1.15, -0.48),
		"azimuth": 10.0,
		"elevation": 0.0
	}
	var phase := str(slot2.get("phase", "idle"))
	var eased := smoothstep(0.0, 1.0, _phase_progress(slot2))
	if phase == "startup":
		return _weapon_blend_pose(idle_pose, throw_pose, eased)
	if phase == "recovery":
		return _weapon_blend_pose(throw_pose, idle_pose, eased)
	return throw_pose


func _update_guard_visual(peer_id: int) -> void:
	if not player_visuals.has(peer_id) or not player_states.has(peer_id):
		return
	var visuals: Dictionary = player_visuals[peer_id]
	var root_value: Variant = visuals.get("guard_visual")
	if root_value == null:
		return
	var root: Node3D = root_value
	var state: Dictionary = player_states[peer_id]
	var guard := _guard_state(state)
	if not bool(guard.get("active", false)):
		root.visible = false
		return
	root.visible = true
	var material_value: Variant = visuals.get("guard_material")
	if not (material_value is StandardMaterial3D):
		return
	var material: StandardMaterial3D = material_value
	var base_color: Color = visuals.get("guard_color", Color(0.72, 0.84, 1.0))
	var parry_flash := clampf(
		float(guard.get("parry_timer", 0.0)) / GUARD_PARRY_FEEDBACK_TIME, 0.0, 1.0
	)
	var hit_flash := clampf(
		float(guard.get("hit_timer", 0.0)) / GUARD_HIT_FEEDBACK_TIME, 0.0, 1.0
	)
	var flash := maxf(parry_flash, hit_flash)
	var color := base_color.lerp(Color(1.0, 0.95, 0.78), parry_flash)
	material.albedo_color = Color(color.r, color.g, color.b, 0.22 + 0.30 * flash)
	root.scale = Vector3.ONE * (1.0 + 0.05 * flash)


func _weapon_idle_pose(state: Dictionary, weapon: Dictionary) -> Dictionary:
	var bottom := float(state.get("body_bottom", 0.0))
	var top := float(state.get("body_top", float(state.get("standing_height", 1.8))))
	var height := maxf(top - bottom, 0.01)
	var side := -1.0 if str(weapon.get("grip", "right")) == "left" else 1.0
	var idle_value: Variant = weapon.get("idle", {})
	var idle: Dictionary = {}
	if idle_value is Dictionary:
		idle = idle_value
	var hand_position := Vector3(0.44 * side, bottom + height * 0.58, 0.0)
	var position_value: Variant = idle.get("position", null)
	if position_value is Array:
		var position_array: Array = position_value
		if position_array.size() >= 3:
			hand_position = Vector3(
				float(position_array[0]),
				float(position_array[1]),
				float(position_array[2])
			)
	return {
		"position": hand_position,
		"azimuth": float(idle.get("azimuth_degrees", 70.0)),
		"elevation": float(idle.get("elevation_degrees", -35.0))
	}


func _weapon_angle_data(angle_value: Variant) -> Dictionary:
	var data: Dictionary = {}
	if angle_value is Dictionary:
		data = angle_value
	return {
		"azimuth": float(data.get("azimuth_degrees", 0.0)),
		"elevation": float(data.get("elevation_degrees", 0.0))
	}


func _sword_direction(azimuth_degrees: float, elevation_degrees: float) -> Vector3:
	var azimuth := deg_to_rad(azimuth_degrees)
	var elevation := deg_to_rad(elevation_degrees)
	return Vector3(
		sin(azimuth) * cos(elevation),
		sin(elevation),
		-cos(azimuth) * cos(elevation)
	)


func _weapon_spherical_pose(
	azimuth_degrees: float,
	elevation_degrees: float,
	center: Vector3,
	grip_radius: float
) -> Dictionary:
	return {
		"position": center + _sword_direction(azimuth_degrees, elevation_degrees) * grip_radius,
		"azimuth": azimuth_degrees,
		"elevation": elevation_degrees
	}


func _weapon_angle_pose(
	angle_value: Variant,
	center: Vector3,
	grip_radius: float
) -> Dictionary:
	var data := _weapon_angle_data(angle_value)
	return _weapon_spherical_pose(
		float(data.get("azimuth", 0.0)),
		float(data.get("elevation", 0.0)),
		center,
		grip_radius
	)


func _weapon_blend_pose(from_pose: Dictionary, to_pose: Dictionary, weight: float) -> Dictionary:
	var from_position: Vector3 = from_pose.get("position", Vector3.ZERO)
	var to_position: Vector3 = to_pose.get("position", Vector3.ZERO)
	return {
		"position": from_position.lerp(to_position, weight),
		"azimuth": lerp(
			float(from_pose.get("azimuth", 0.0)),
			float(to_pose.get("azimuth", 0.0)),
			weight
		),
		"elevation": lerp(
			float(from_pose.get("elevation", 0.0)),
			float(to_pose.get("elevation", 0.0)),
			weight
		)
	}


func _weapon_attack_pose(
	state: Dictionary,
	attack: Dictionary,
	progress: float,
	idle_pose: Dictionary,
	grip_radius: float
) -> Dictionary:
	var config := _blade_action_config(attack)
	if config.is_empty():
		return idle_pose
	var eased := smoothstep(0.0, 1.0, clampf(progress, 0.0, 1.0))
	var center := Vector3(
		0.0,
		float(state.get("standing_height", 1.8)) * 0.5,
		0.0
	)
	var phase := str(attack.get("phase", "idle"))
	var action := str(attack.get("action", "idle"))

	if action == "ground":
		var start_angles := _weapon_angle_data(config.get("start", {}))
		var end_angles := _weapon_angle_data(config.get("end", {}))
		var start_pose := _weapon_angle_pose(config.get("start", {}), center, grip_radius)
		var end_pose := _weapon_angle_pose(config.get("end", {}), center, grip_radius)
		if phase == "startup":
			if int(attack.get("stage", 0)) == 0:
				return _weapon_blend_pose(idle_pose, start_pose, eased)
			return start_pose
		if phase == "active":
			return _weapon_spherical_pose(
				lerp(
					float(start_angles.get("azimuth", 0.0)),
					float(end_angles.get("azimuth", 0.0)),
					eased
				),
				lerp(
					float(start_angles.get("elevation", 0.0)),
					float(end_angles.get("elevation", 0.0)),
					eased
				),
				center,
				grip_radius
			)
		if phase == "hold":
			return end_pose
		if phase == "sheathe":
			return _weapon_blend_pose(end_pose, idle_pose, eased)
	elif action == "aerial":
		var start_angles := _weapon_angle_data(config.get("start", {}))
		var start_azimuth := float(start_angles.get("azimuth", 0.0))
		var start_elevation := float(start_angles.get("elevation", 0.0))
		var start_pose := _weapon_spherical_pose(
			start_azimuth, start_elevation, center, grip_radius
		)
		var end_pose := start_pose
		if phase == "startup":
			return _weapon_blend_pose(idle_pose, start_pose, eased)
		if phase == "active":
			return _weapon_spherical_pose(
				start_azimuth + float(config.get("spin_degrees", 360.0)) * eased,
				start_elevation,
				center,
				grip_radius
			)
		if phase == "recovery":
			return _weapon_blend_pose(end_pose, idle_pose, eased)
	return idle_pose


func _staff_cast_config(attack: Dictionary) -> Dictionary:
	var params_value: Variant = attack.get("params", {})
	if not (params_value is Dictionary):
		return {}
	var params: Dictionary = params_value
	var cast_value: Variant = params.get("cast", {})
	if cast_value is Dictionary:
		return cast_value as Dictionary
	return {}


func _staff_followup_config(attack: Dictionary) -> Dictionary:
	var params_value: Variant = attack.get("params", {})
	if not (params_value is Dictionary):
		return {}
	var params: Dictionary = params_value
	var followup_value: Variant = params.get("followup", {})
	if followup_value is Dictionary:
		return followup_value as Dictionary
	return {}


func _staff_attack_pose(
	attack: Dictionary,
	progress: float,
	idle_pose: Dictionary
) -> Dictionary:
	var cast := _staff_cast_config(attack)
	if cast.is_empty():
		return idle_pose
	var raise_amount := maxf(float(cast.get("raise", 0.0)), 0.0)
	var raised_pose := idle_pose.duplicate()
	var idle_position: Vector3 = idle_pose.get("position", Vector3.ZERO)
	raised_pose["position"] = idle_position + Vector3(0.0, raise_amount, 0.0)
	var eased := smoothstep(0.0, 1.0, clampf(progress, 0.0, 1.0))
	var action := str(attack.get("action", "idle"))
	var phase := str(attack.get("phase", "idle"))

	if action == "cast":
		if phase == "startup":
			return _weapon_blend_pose(idle_pose, raised_pose, eased)
		if phase == "active" or phase == "hold":
			return raised_pose
		if phase == "lower":
			return _weapon_blend_pose(raised_pose, idle_pose, eased)
	elif action == "dash":
		return _weapon_blend_pose(raised_pose, idle_pose, eased)
	return idle_pose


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
	_clear_projectiles()


func _staff_projectile_config(attack: Dictionary) -> Dictionary:
	var cast := _staff_cast_config(attack)
	var projectile_value: Variant = cast.get("projectile", {})
	if projectile_value is Dictionary:
		return projectile_value as Dictionary
	return {}


func _staff_weapon_local_position(attack: Dictionary) -> Vector3:
	var params_value: Variant = attack.get("params", {})
	if params_value is Dictionary:
		var params: Dictionary = params_value
		var weapon_value: Variant = params.get("weapon", {})
		if weapon_value is Dictionary:
			var weapon: Dictionary = weapon_value
			var idle_value: Variant = weapon.get("idle", {})
			if idle_value is Dictionary:
				var idle: Dictionary = idle_value
				var position_value: Variant = idle.get("position", null)
				if position_value is Array:
					var position_array: Array = position_value
					if position_array.size() >= 3:
						return Vector3(
							float(position_array[0]),
							float(position_array[1]),
							float(position_array[2])
						)
	return Vector3(0.0, 0.5, 0.0)


func _projectile_color(color_value: Variant, fallback: Color) -> Color:
	if color_value is Color:
		return color_value as Color
	if color_value is Array:
		var channels: Array = color_value
		if channels.size() >= 3:
			return Color(float(channels[0]), float(channels[1]), float(channels[2]))
	return fallback


func _projectile_log(message: String) -> void:
	if net_log:
		print("PROJECTILE t=%.3f %s" % [Time.get_ticks_msec() / 1000.0, message])


func _host_spawn_staff_projectile(peer_id: int, attack: Dictionary) -> void:
	if not players.has(peer_id) or not player_states.has(peer_id):
		return
	var projectile_config := _staff_projectile_config(attack)
	if projectile_config.is_empty():
		return
	var player: Node3D = players[peer_id]
	var state: Dictionary = player_states[peer_id]
	var caster_stance := _orb_caster_stance(state)
	var cast := _staff_cast_config(attack)
	var local_origin := _staff_weapon_local_position(attack)
	var origin_height := local_origin.y + float(cast.get("raise", 0.0))
	local_origin.y = origin_height
	var facing := Vector3(-sin(player.rotation.y), 0.0, -cos(player.rotation.y))
	var origin := player.position + player.basis * local_origin + facing * 0.2
	var speed := maxf(float(projectile_config.get("speed", 14.0)), 0.01)
	var radius := maxf(float(projectile_config.get("radius", 0.12)), 0.01)
	var lifetime := maxf(float(projectile_config.get("lifetime", 2.0)), 0.05)
	var empowered_result := _host_consume_empowered_cast(state, attack)
	var empowered := bool(empowered_result.get("empowered", false))
	var on_hit_value: Variant = projectile_config.get("on_hit", {})
	var on_hit: Dictionary = {}
	if on_hit_value is Dictionary:
		on_hit = (on_hit_value as Dictionary).duplicate(true)
	if empowered and str(on_hit.get("status", "")) == "stun":
		on_hit.duration = float(on_hit.get("duration", 0.0)) + float(
			empowered_result.get("stun_bonus", 0.0)
		)
	var damage := float(projectile_config.get("damage", 0.0)) * float(
		empowered_result.get("damage_multiplier", 1.0)
	)
	var emission_energy := maxf(float(projectile_config.get("emission_energy", 0.0)), 0.0)
	if empowered:
		emission_energy *= 1.4
	var projectile_id := next_projectile_id
	next_projectile_id += 1
	host_projectiles[projectile_id] = {
		"id": projectile_id,
		"kind": "orb",
		"owner": peer_id,
		"position": origin,
		"velocity": facing * speed,
		"radius": radius,
		"age": 0.0,
		"lifetime": lifetime,
		"damage": damage,
		"on_hit": on_hit,
		"empowered": empowered,
		"caster_stance": caster_stance,
		"color": _projectile_color(
			projectile_config.get("color", null),
			Color(1.0, 0.35, 0.12)
		),
		"emission_energy": emission_energy
	}
	_projectile_log("spawn id=%d owner=%d height=%.2f world_height=%.2f speed=%.1f caster=%s caster_crouch=%s caster_tuck=%s kind=orb empowered=%s damage=%.1f" % [
		projectile_id,
		peer_id,
		origin_height,
		origin.y,
		speed,
		caster_stance,
		str(bool(state.get("crouching", false))),
		str(bool(state.get("tucking", false))),
		str(empowered),
		damage
	])


func _host_update_projectiles(delta: float) -> void:
	if round_over or match_over:
		if not host_projectiles.is_empty():
			_clear_projectiles()
		return
	if host_projectiles.is_empty():
		return

	var remove_ids: Array = []
	for projectile_id in host_projectiles.keys():
		if not host_projectiles.has(projectile_id):
			continue
		var projectile: Dictionary = host_projectiles[projectile_id]
		if str(projectile.get("kind", "orb")) == "boomerang":
			if _host_update_boomerang_projectile(projectile, delta):
				remove_ids.append(projectile_id)
			if round_over or match_over:
				break
			continue
		var position: Vector3 = projectile.get("position", Vector3.ZERO)
		var velocity: Vector3 = projectile.get("velocity", Vector3.ZERO)
		position += velocity * delta
		projectile.position = position
		projectile.age = float(projectile.get("age", 0.0)) + delta

		var radius := float(projectile.get("radius", 0.12))
		var expired := float(projectile.age) >= float(projectile.get("lifetime", 2.0))
		var out_of_bounds := (
			absf(position.x) > ARENA_HALF_EXTENT + radius
			or absf(position.z) > ARENA_HALF_EXTENT + radius
			or position.y < -1.0
			or position.y > 20.0
		)
		if expired or out_of_bounds:
			remove_ids.append(projectile_id)
			continue

		_host_try_reflect_projectile(projectile)
		var owner_id := int(projectile.get("owner", 0))
		var target_id := _opponent_of(owner_id)
		if target_id != 0 and _projectile_hits_player(projectile, target_id):
			var guard_info := _host_guard_info(target_id, projectile.position)
			if not guard_info.is_empty():
				var guard_result := _host_guard_handle_projectile(
					projectile, target_id, guard_info
				)
				if guard_result == "reflected":
					if round_over or match_over:
						break
					continue
				remove_ids.append(projectile_id)
				if round_over or match_over:
					break
			else:
				remove_ids.append(projectile_id)
				_host_apply_projectile_hit(projectile, target_id)
				if round_over or match_over:
					break

	if round_over or match_over:
		return
	for projectile_id in remove_ids:
		host_projectiles.erase(projectile_id)


func _host_launch_boomerang_projectile(
	peer_id: int,
	state: Dictionary,
	slot2: Dictionary
) -> void:
	if not players.has(peer_id):
		_host_cancel_slot2_action(state, "launch_failed")
		return
	var player: Node3D = players[peer_id]
	var params: Dictionary = slot2.get("params", {})
	var projectile_config_value: Variant = params.get("projectile", {})
	var projectile_config: Dictionary = {}
	if projectile_config_value is Dictionary:
		projectile_config = projectile_config_value
	var height := float(projectile_config.get("height", 1.15))
	var facing := Vector3(-sin(player.rotation.y), 0.0, -cos(player.rotation.y))
	var origin := (
		player.position
		+ player.basis * Vector3(-0.36, height, -0.30)
	)
	var speed := maxf(float(projectile_config.get("speed", 16.0)), 0.01)
	var spin := maxf(float(projectile_config.get("spin_degrees_per_second", 720.0)), 0.0)
	var radius := maxf(float(projectile_config.get("radius", 0.28)), 0.01)
	var max_distance := maxf(float(projectile_config.get("max_distance", 8.5)), 0.01)
	var on_hit: Dictionary = {}
	var on_hit_value: Variant = projectile_config.get("on_hit", {})
	if on_hit_value is Dictionary:
		on_hit = (on_hit_value as Dictionary).duplicate(true)
	var return_on_hit: Dictionary = {}
	var return_on_hit_value: Variant = projectile_config.get("return_on_hit", {})
	if return_on_hit_value is Dictionary:
		return_on_hit = (return_on_hit_value as Dictionary).duplicate(true)
	var projectile_id := next_projectile_id
	next_projectile_id += 1
	var projectile := {
		"id": projectile_id,
		"kind": "boomerang",
		"owner": peer_id,
		"position": origin,
		"velocity": facing * speed,
		"radius": radius,
		"age": 0.0,
		"lifetime": BOOMERANG_FALLBACK_LIFETIME,
		"speed": speed,
		"return_speed": maxf(float(projectile_config.get("return_speed", 20.0)), 0.01),
		"max_distance": max_distance,
		"traveled": 0.0,
		"phase": "outgoing",
		"outgoing_hit": false,
		"return_hit": false,
		"spin_degrees_per_second": spin,
		"damage": float(projectile_config.get("damage", 0.0)),
		"on_hit": on_hit,
		"return_damage": float(projectile_config.get("return_damage", 0.0)),
		"return_on_hit": return_on_hit,
		"flight_height": height,
		"color": Color(0.80, 0.83, 0.88),
		"emission_energy": 0.0
	}
	host_projectiles[projectile_id] = projectile
	slot2.projectile_id = projectile_id
	slot2.action = "boomerang"
	slot2.phase = "away"
	slot2.timer = 0.0
	slot2.phase_elapsed = 0.0
	slot2.phase_duration = 0.0
	slot2.did_hit = false
	state.weapon_away = true
	if net_log:
		print("BOOMERANG launch t=%.3f id=%d owner=%d speed=%.1f return_speed=%.1f max_distance=%.2f height=%.2f" % [
			Time.get_ticks_msec() / 1000.0,
			projectile_id,
			peer_id,
			speed,
			float(projectile.return_speed),
			max_distance,
			height
		])


func _host_boomerang_return_point(owner_id: int) -> Vector3:
	if not players.has(owner_id):
		return Vector3.ZERO
	var player: Node3D = players[owner_id]
	return player.position + player.basis * Vector3(-0.36, 1.15, -0.10)


func _host_boomerang_begin_return(projectile: Dictionary, owner_id: int, reason: String) -> void:
	if str(projectile.get("phase", "")) == "returning":
		return
	projectile.phase = "returning"
	var return_speed := float(projectile.get("return_speed", 20.0))
	var projectile_position: Vector3 = projectile.get("position", Vector3.ZERO)
	var to_owner: Vector3 = _host_boomerang_return_point(owner_id) - projectile_position
	if to_owner.length_squared() > 0.0001:
		projectile.velocity = to_owner.normalized() * return_speed
	if net_log:
		print("BOOMERANG return t=%.3f id=%d owner=%d reason=%s" % [
			Time.get_ticks_msec() / 1000.0,
			int(projectile.get("id", 0)),
			owner_id,
			reason
		])


func _host_boomerang_caught(owner_id: int) -> void:
	if not player_states.has(owner_id):
		return
	var state: Dictionary = player_states[owner_id]
	state.weapon_away = false
	var slot2: Dictionary = state.get("slot2", {})
	if (
		slot2.is_empty()
		or str(slot2.get("mode", "")) != "boomerang_blade"
		or str(slot2.get("phase", "idle")) != "away"
	):
		_host_reset_slot2_action(slot2)
		return
	var params: Dictionary = slot2.get("params", {})
	slot2.action = "boomerang"
	slot2.projectile_id = 0
	_host_enter_slot2_phase(slot2, "recovery", float(params.get("recovery", 0.15)))
	if net_log:
		print("BOOMERANG catch t=%.3f owner=%d recovery=%.2f" % [
			Time.get_ticks_msec() / 1000.0,
			owner_id,
			float(params.get("recovery", 0.15))
		])


func _host_update_boomerang_projectile(projectile: Dictionary, delta: float) -> bool:
	var owner_id := int(projectile.get("owner", 0))
	if not players.has(owner_id) or not player_states.has(owner_id):
		return true
	projectile.age = float(projectile.get("age", 0.0)) + delta
	if float(projectile.age) >= float(projectile.get("lifetime", BOOMERANG_FALLBACK_LIFETIME)):
		_host_boomerang_caught(owner_id)
		return true
	var position: Vector3 = projectile.get("position", Vector3.ZERO)
	var phase := str(projectile.get("phase", "outgoing"))
	if phase == "outgoing":
		var stored_velocity: Vector3 = projectile.get("velocity", Vector3.ZERO)
		var direction := Vector3(
			stored_velocity.x,
			0.0,
			stored_velocity.z
		)
		if direction.length_squared() <= 0.0001:
			_host_boomerang_begin_return(projectile, owner_id, "invalid_direction")
		else:
			direction = direction.normalized()
			var speed := float(projectile.get("speed", 16.0))
			projectile.position = position + direction * speed * delta
			projectile.velocity = direction * speed
			projectile.traveled = float(projectile.get("traveled", 0.0)) + speed * delta
			position = projectile.get("position", Vector3.ZERO)
			var target_id := _opponent_of(owner_id)
			if target_id != 0:
				var outgoing_hit := _host_boomerang_try_hit(projectile, target_id, false)
				if (
					round_over
					or match_over
					or not host_projectiles.has(int(projectile.get("id", 0)))
				):
					return true
				if outgoing_hit and str(projectile.get("phase", "")) == "returning":
					# The blade turns around at the target. The return phase gets
					# its own contact check before it travels back to the caster,
					# so an outgoing hit can be followed by a return hit.
					_host_boomerang_try_hit(projectile, target_id, true)
					if round_over or match_over:
						return true
			if (
				str(projectile.get("phase", "outgoing")) == "outgoing"
				and (
					float(projectile.get("traveled", 0.0)) >= float(projectile.get("max_distance", 8.5))
					or absf(position.x) > ARENA_HALF_EXTENT
					or absf(position.z) > ARENA_HALF_EXTENT
				)
			):
				_host_boomerang_begin_return(projectile, owner_id, "max_distance")

	if str(projectile.get("phase", "")) == "returning":
		var return_point: Vector3 = _host_boomerang_return_point(owner_id)
		var projectile_position: Vector3 = projectile.get("position", Vector3.ZERO)
		var to_owner: Vector3 = return_point - projectile_position
		var distance_to_owner: float = to_owner.length()
		var return_speed := float(projectile.get("return_speed", 20.0))
		var catch_distance := maxf(BOOMERANG_CATCH_DISTANCE, return_speed * delta)
		if distance_to_owner <= catch_distance:
			_host_boomerang_caught(owner_id)
			return true
		projectile.velocity = to_owner.normalized() * return_speed
		projectile.position = projectile_position + (to_owner.normalized() * return_speed * delta)
		var target_id := _opponent_of(owner_id)
		if target_id != 0:
			var return_hit := _host_boomerang_try_hit(projectile, target_id, true)
			if (
				not return_hit
				and net_log
				and not bool(projectile.get("return_miss_logged", false))
				and player_states.has(target_id)
				and players.has(target_id)
			):
				projectile.return_miss_logged = true
				var miss_state: Dictionary = player_states[target_id]
				var miss_target: Node3D = players[target_id]
				var miss_position: Vector3 = projectile.get("position", Vector3.ZERO)
				_projectile_log("return_miss id=%d target=%d proj=(%.2f,%.2f,%.2f) target=(%.2f,%.2f,%.2f) dodge=%.2f body=%.2f..%.2f" % [
					int(projectile.get("id", 0)),
					target_id,
					miss_position.x,
					miss_position.y,
					miss_position.z,
					miss_target.position.x,
					miss_target.position.y,
					miss_target.position.z,
					float(miss_state.get("dodge_timer", 0.0)),
					float(miss_state.get("body_bottom", 0.0)),
					float(miss_state.get("body_top", 0.0))
				])
			if (
				round_over
				or match_over
				or not host_projectiles.has(int(projectile.get("id", 0)))
			):
				return true
	return false


func _host_boomerang_try_hit(
	projectile: Dictionary,
	target_id: int,
	is_return: bool
) -> bool:
	if not player_states.has(target_id) or not players.has(target_id):
		return false
	var target_state: Dictionary = player_states[target_id]
	if _is_player_dodging(target_state) or float(target_state.get("health", 0.0)) <= 0.0:
		return false
	var hit_key := "return_hit" if is_return else "outgoing_hit"
	if bool(projectile.get(hit_key, false)):
		return false
	var target: Node3D = players[target_id]
	var projectile_position: Vector3 = projectile.get("position", Vector3.ZERO)
	var horizontal_separation := Vector2(
		projectile_position.x - target.position.x,
		projectile_position.z - target.position.z
	)
	if horizontal_separation.length() > BODY_RADIUS + float(projectile.get("radius", 0.28)):
		return false
	var target_bottom := float(target.position.y) + float(target_state.get("body_bottom", 0.0))
	var target_top := float(target.position.y) + float(target_state.get("body_top", 0.0))
	if projectile_position.y < target_bottom or projectile_position.y > target_top:
		return false

	projectile[hit_key] = true
	var owner_id := int(projectile.get("owner", 0))
	var base_damage := float(
		projectile.get("return_damage", 0.0) if is_return else projectile.get("damage", 0.0)
	)
	var hit_direction := target.position - projectile_position
	hit_direction.y = 0.0
	if hit_direction.length_squared() < 0.0001:
		hit_direction = target.position - players[owner_id].position if players.has(owner_id) else Vector3.FORWARD
	var guard_info := _host_guard_info(target_id, projectile_position)
	if not guard_info.is_empty():
		var parried := bool(guard_info.get("parried", false))
		var damage := 0.0
		if not parried:
			damage = base_damage * float(guard_info.get("damage_multiplier", 1.0))
		_host_note_guard_contact(target_id, parried)
		_host_spawn_guard_effect(target_id, parried)
		if damage > 0.0:
			target_state.health = maxf(0.0, float(target_state.health) - damage)
			_trigger_hit_feedback(target_id, owner_id, damage, hit_direction, "guard")
			if player_states.has(owner_id):
				_host_register_passive_hit(
					player_states[owner_id],
					"boomerang:return" if is_return else "boomerang:out"
				)
		if parried:
			_host_apply_parry_penalty(owner_id, target_id, guard_info)
		else:
			# The short sword is deflected, not reflected: it flies home without
			# further damage. Red's reflect_projectiles flag applies to staff orbs.
			projectile.return_hit = true
			projectile.outgoing_hit = true
			if not is_return:
				_host_boomerang_begin_return(projectile, owner_id, "guard")
		if net_log:
			print("GUARD boomerang peer=%d target=%d parried=%s damage=%.1f" % [
				owner_id, target_id, str(parried), damage
			])
		if float(target_state.health) <= 0.0:
			_host_round_over(owner_id, target_id)
		return true

	target_state.health = maxf(0.0, float(target_state.health) - base_damage)
	if net_log:
		print("BOOMERANG hit t=%.3f id=%d owner=%d target=%d phase=%s damage=%.1f target_hp=%.1f" % [
			Time.get_ticks_msec() / 1000.0,
			int(projectile.get("id", 0)),
			owner_id,
			target_id,
			"return" if is_return else "outgoing",
			base_damage,
			float(target_state.health)
		])
	_trigger_hit_feedback(target_id, owner_id, base_damage, hit_direction, "boomerang")
	if player_states.has(owner_id):
		_host_register_passive_hit(
			player_states[owner_id],
			"boomerang:return" if is_return else "boomerang:out"
		)
	if float(target_state.health) <= 0.0:
		_host_round_over(owner_id, target_id)
		return true
	var hit_config: Dictionary = projectile.get("return_on_hit", {}) if is_return else projectile.get("on_hit", {})
	if not hit_config.is_empty():
		_host_apply_status(
			target_id,
			str(hit_config.get("status", "")),
			float(hit_config.get("duration", 0.0))
		)
	if not is_return:
		_host_boomerang_begin_return(projectile, owner_id, "hit")
	return true


func _host_guard_handle_projectile(
	projectile: Dictionary,
	target_id: int,
	guard_info: Dictionary
) -> String:
	if not player_states.has(target_id):
		return "blocked"
	var target_state: Dictionary = player_states[target_id]
	var parried := bool(guard_info.get("parried", false))
	var owner_id := int(projectile.get("owner", 0))
	_host_note_guard_contact(target_id, parried)
	if (
		parried
		and bool(guard_info.get("reflect_projectiles", false))
		and str(projectile.get("kind", "orb")) == "orb"
	):
		projectile.owner = target_id
		projectile.velocity = -(projectile.get("velocity", Vector3.ZERO) as Vector3)
		projectile.age = 0.0
		projectile.erase("stance_contact_logged")
		_host_spawn_guard_effect(target_id, true)
		if net_log:
			_projectile_log("reflect id=%d by=%d source=guard" % [
				int(projectile.get("id", 0)), target_id
			])
		return "reflected"

	var damage := 0.0
	if not parried:
		damage = float(projectile.get("damage", 0.0)) * float(
			guard_info.get("damage_multiplier", 1.0)
		)
	if damage > 0.0:
		target_state.health = maxf(0.0, float(target_state.health) - damage)
		var hit_direction: Vector3 = projectile.get("velocity", Vector3.ZERO)
		hit_direction.y = 0.0
		_trigger_hit_feedback(target_id, owner_id, damage, hit_direction, "guard")
		if float(target_state.health) <= 0.0:
			_host_round_over(owner_id, target_id)
	elif parried:
		_host_apply_parry_penalty(owner_id, target_id, guard_info)
	_host_spawn_guard_effect(target_id, parried)
	if net_log:
		print("GUARD block source=orb target=%d owner=%d parried=%s damage=%.1f" % [
			target_id, owner_id, str(parried), damage
		])
	return "blocked"


func _host_try_reflect_projectile(projectile: Dictionary) -> bool:
	var owner_id := int(projectile.get("owner", 0))
	for peer_id in player_states:
		if int(peer_id) == owner_id or not players.has(peer_id):
			continue
		var state: Dictionary = player_states[peer_id]
		if float(state.get("health", 0.0)) <= 0.0:
			continue
		if float(state.get("stun_timer", 0.0)) > 0.0 or float(state.get("knockup_timer", 0.0)) > 0.0:
			continue
		var attack: Dictionary = state.attack
		if (
			str(attack.get("mode", "")) != "blade_combo"
			or str(attack.get("action", "")) != "aerial"
			or str(attack.get("phase", "")) != "active"
		):
			continue
		var aerial := _blade_aerial_config(attack)
		var reflect_radius := float(aerial.get("reflect_radius", 0.0))
		if reflect_radius <= 0.0:
			continue
		var player: Node3D = players[peer_id]
		var center := player.position + Vector3(
			0.0, float(state.get("standing_height", DEFAULT_HEIGHT)) * 0.5, 0.0
		)
		var projectile_position: Vector3 = projectile.get("position", Vector3.ZERO)
		var reach := reflect_radius + float(projectile.get("radius", 0.0))
		if projectile_position.distance_to(center) <= reach:
			projectile.owner = peer_id
			var velocity: Vector3 = projectile.get("velocity", Vector3.ZERO)
			projectile.velocity = -velocity
			projectile.age = 0.0
			_projectile_log("reflect id=%d by=%d" % [int(projectile.get("id", 0)), int(peer_id)])
			return true
	return false


func _projectile_hits_player(projectile: Dictionary, target_id: int) -> bool:
	if not player_states.has(target_id) or not players.has(target_id):
		return false
	var state: Dictionary = player_states[target_id]
	if _is_player_dodging(state):
		return false
	if float(state.get("health", 0.0)) <= 0.0:
		return false
	var target: Node3D = players[target_id]
	var projectile_position: Vector3 = projectile.get("position", Vector3.ZERO)
	var horizontal_separation := Vector2(
		projectile_position.x - target.position.x,
		projectile_position.z - target.position.z
	)
	if horizontal_separation.length() > BODY_RADIUS + float(projectile.get("radius", 0.0)):
		return false

	var caster_stance := str(projectile.get("caster_stance", "standing"))
	var target_stance := _orb_target_stance(state)
	var allowed := _orb_stance_allows_hit(caster_stance, target_stance)
	if not bool(projectile.get("stance_contact_logged", false)):
		projectile["stance_contact_logged"] = true
		if net_log:
			_projectile_log("contact id=%d target=%d caster=%s target_stance=%s allowed=%s" % [
				int(projectile.get("id", 0)),
				target_id,
				caster_stance,
				target_stance,
				str(allowed)
			])
	return allowed


func _orb_caster_stance(state: Dictionary) -> String:
	if not bool(state.get("on_ground", false)):
		return "airborne"
	if bool(state.get("crouching", false)):
		return "crouched"
	return "standing"


func _orb_target_stance(state: Dictionary) -> String:
	if not bool(state.get("on_ground", false)):
		return "air_tucked" if bool(state.get("tucking", false)) else "air_untucked"
	if bool(state.get("crouching", false)):
		return "crouched"
	return "standing"


func _orb_stance_allows_hit(caster_stance: String, target_stance: String) -> bool:
	match caster_stance:
		"crouched":
			return target_stance in ["crouched", "standing", "air_untucked"]
		"standing":
			return target_stance in ["standing", "air_untucked"]
		"airborne":
			return target_stance in ["standing", "air_untucked", "air_tucked"]
	return false


func _host_apply_projectile_hit(projectile: Dictionary, target_id: int) -> void:
	var owner_id := int(projectile.get("owner", 0))
	if not player_states.has(owner_id) or not player_states.has(target_id):
		return
	var target_state: Dictionary = player_states[target_id]
	var damage := float(projectile.get("damage", 0.0))
	target_state.health = maxf(0.0, float(target_state.health) - damage)
	_projectile_log(
		"hit id=%d owner=%d target=%d damage=%.1f target_hp=%.1f" % [
			int(projectile.get("id", 0)), owner_id, target_id, damage, float(target_state.health)
		]
	)
	var hit_direction: Vector3 = projectile.get("velocity", Vector3.ZERO)
	hit_direction.y = 0.0
	if (
		hit_direction.length_squared() < 0.0001
		and players.has(owner_id)
		and players.has(target_id)
	):
		hit_direction = players[target_id].position - players[owner_id].position
	_trigger_hit_feedback(target_id, owner_id, damage, hit_direction, "projectile")
	if float(target_state.health) <= 0.0:
		_host_round_over(owner_id, target_id)
		return
	var on_hit_value: Variant = projectile.get("on_hit", {})
	if on_hit_value is Dictionary:
		var on_hit: Dictionary = on_hit_value
		_host_apply_status(
			target_id,
			str(on_hit.get("status", "")),
			float(on_hit.get("duration", 0.0))
		)


func _projectile_snapshot() -> Array:
	var payload: Array = []
	for projectile_id in host_projectiles:
		var projectile: Dictionary = host_projectiles[projectile_id]
		var entry := {
			"id": int(projectile_id),
			"owner": int(projectile.get("owner", 0)),
			"position": projectile.get("position", Vector3.ZERO),
			"velocity": projectile.get("velocity", Vector3.ZERO)
		}
		var kind := str(projectile.get("kind", "orb"))
		if kind != "orb":
			entry.kind = kind
		var radius := float(projectile.get("radius", 0.12))
		if absf(radius - 0.12) > 0.0001:
			entry.radius = radius
		if bool(projectile.get("empowered", false)):
			entry.empowered = true
		payload.append(entry)
	return payload


func _apply_remote_projectiles(entries_value: Variant) -> void:
	var previous_count := remote_projectiles.size()
	remote_projectiles.clear()
	if entries_value is Array:
		var entries: Array = entries_value
		for entry_value in entries:
			if not (entry_value is Dictionary):
				continue
			var entry: Dictionary = entry_value
			var projectile_id := int(entry.get("id", -1))
			if projectile_id < 0:
				continue
			var kind := str(entry.get("kind", "orb"))
			var empowered := bool(entry.get("empowered", false))
			remote_projectiles[projectile_id] = {
				"id": projectile_id,
				"kind": kind,
				"owner": int(entry.get("owner", 0)),
				"position": entry.get("position", Vector3.ZERO),
				"velocity": entry.get("velocity", Vector3.ZERO),
				"radius": float(entry.get("radius", 0.12)),
				"empowered": empowered,
				"color": Color(1.0, 0.35, 0.12) if kind == "orb" else Color(0.80, 0.83, 0.88),
				"emission_energy": (2.8 if empowered else 2.0) if kind == "orb" else 0.0
			}
	if net_log and remote_projectiles.size() != previous_count:
		print("MATCH remote projectiles=%d" % remote_projectiles.size())


func _sync_projectile_visuals() -> void:
	if projectiles_root == null:
		return
	var source: Dictionary = {}
	if role == "host":
		source = host_projectiles
	elif role == "client":
		source = remote_projectiles
	var active_ids := {}
	for projectile_id in source:
		active_ids[int(projectile_id)] = true
		var projectile: Dictionary = source[projectile_id]
		var visual_value: Variant = projectile_visuals.get(int(projectile_id))
		if visual_value == null:
			visual_value = _create_projectile_visual(projectile)
			projectile_visuals[int(projectile_id)] = visual_value
		var visual: Node3D = visual_value
		visual.position = projectile.get("position", Vector3.ZERO)
		if str(projectile.get("kind", "orb")) == "boomerang":
			var spin := float(projectile.get("spin_degrees_per_second", 720.0))
			visual.rotation.y = wrapf(
				Time.get_ticks_msec() / 1000.0 * deg_to_rad(spin) + float(projectile_id) * 0.61,
				0.0,
				TAU
			)
	for projectile_id in projectile_visuals.keys():
		if not active_ids.has(int(projectile_id)):
			var visual: Node3D = projectile_visuals[projectile_id]
			visual.queue_free()
			projectile_visuals.erase(projectile_id)


func _create_projectile_visual(projectile: Dictionary) -> Node3D:
	var radius := maxf(float(projectile.get("radius", 0.12)), 0.01)
	var color: Color = _projectile_color(
		projectile.get("color", null), Color(1.0, 0.35, 0.12)
	)
	if str(projectile.get("kind", "orb")) == "boomerang":
		var blade_mesh := BoxMesh.new()
		blade_mesh.size = Vector3(0.055, 0.14, 0.655)
		var blade_material := StandardMaterial3D.new()
		blade_material.albedo_color = color
		blade_material.metallic = 0.65
		blade_material.roughness = 0.28
		var blade := MeshInstance3D.new()
		blade.name = "FlyingShortSword"
		blade.mesh = blade_mesh
		blade.material_override = blade_material
		var root := Node3D.new()
		root.name = "Projectile_%d" % int(projectile.get("id", 0))
		root.position = projectile.get("position", Vector3.ZERO)
		root.add_child(blade)
		var handle_mesh := BoxMesh.new()
		handle_mesh.size = Vector3(0.075, 0.10, 0.16)
		var handle_material := StandardMaterial3D.new()
		handle_material.albedo_color = Color(0.16, 0.13, 0.11)
		handle_material.roughness = 0.8
		var handle := MeshInstance3D.new()
		handle.name = "Handle"
		handle.mesh = handle_mesh
		handle.material_override = handle_material
		handle.position = Vector3(0.0, 0.0, -0.40)
		root.add_child(handle)
		projectiles_root.add_child(root)
		return root

	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var emission_energy := float(projectile.get("emission_energy", 0.0))
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission_energy
	material.roughness = 0.25

	var instance := MeshInstance3D.new()
	instance.name = "Projectile_%d" % int(projectile.get("id", 0))
	instance.mesh = sphere
	instance.material_override = material
	instance.position = projectile.get("position", Vector3.ZERO)
	if bool(projectile.get("empowered", false)):
		instance.scale = Vector3.ONE * 1.16
	projectiles_root.add_child(instance)
	return instance


func _clear_projectile_visuals() -> void:
	for projectile_id in projectile_visuals.keys():
		var visual: Node3D = projectile_visuals[projectile_id]
		visual.queue_free()
	projectile_visuals.clear()


func _clear_projectiles() -> void:
	host_projectiles.clear()
	remote_projectiles.clear()
	_clear_projectile_visuals()


func _get_local_world_move() -> Vector2:
	if has_test_input:
		return test_input
	if (auto_duel or auto_showcase) and (role == "host" or role == "client"):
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
	if (auto_duel or auto_showcase) and (role == "host" or role == "client"):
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


func _is_player_dashing(attack: Dictionary) -> bool:
	return (
		str(attack.get("mode", "")) == "staff_cast"
		and str(attack.get("phase", "")) == "dash"
	)


func _host_apply_input(
	peer_id: int,
	movement: Vector2,
	yaw: float,
	jump_requested: bool,
	stance_toggle_requested: bool,
	dodge_requested: bool,
	dodge_direction: Vector2,
	guard_held: bool,
	delta: float
) -> void:
	if not players.has(peer_id) or not player_states.has(peer_id):
		return
	var state: Dictionary = player_states[peer_id]
	if float(state.health) <= 0.0:
		return
	var player: Node3D = players[peer_id]

	_host_update_passive_timer(state, delta)
	_host_update_guard_and_stamina(
		peer_id, state, guard_held, jump_requested, dodge_requested, delta
	)
	if dodge_requested:
		_host_try_start_dodge(peer_id, state, dodge_direction, yaw)
	var attack: Dictionary = state.attack

	var was_airborne := not bool(state.on_ground)
	var was_crouching := bool(state.crouching)
	var was_tucking := bool(state.tucking)
	var was_stunned := float(state.get("stun_timer", 0.0)) > 0.0
	var was_knocked := float(state.get("knockup_timer", 0.0)) > 0.0
	var disabled := was_stunned or was_knocked
	var dodging := _is_player_dodging(state)
	var dashing := _is_player_dashing(attack)

	if disabled:
		if dodging:
			_host_cancel_dodge(state, "status")
			dodging = false
		state.crouching = false
		state.tucking = false
		if str(attack.get("phase", "idle")) != "idle":
			_host_cancel_attack(state, "status")
		dashing = false
	elif dashing:
		# The short backstep owns the character's movement and facing.
		pass
	else:
		player.rotation.y = yaw
		var jump_consumed := false
		if jump_requested and not dodging:
			jump_consumed = _host_mage_consume_jump(peer_id, state, attack)
			dashing = _is_player_dashing(attack)
		if (
			jump_requested
			and not jump_consumed
			and not dashing
			and not dodging
			and not bool(_guard_state(state).get("active", false))
			and bool(state.on_ground)
		):
			var jump_height := float(state.get("jump_height", float(state.standing_height) * 0.5))
			state.vertical_velocity = sqrt(2.0 * GRAVITY * jump_height)
			state.on_ground = false
			state.crouching = false
			state.tucking = false
			if net_log:
				print("MATCH jump peer=%d height=%.2f" % [peer_id, jump_height])

		# Shift is a toggle. On the ground it toggles crouch; in the air it toggles
		# the leg tuck. It is never a crouch while airborne.
		if stance_toggle_requested and not dashing and not dodging:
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

	if was_knocked:
		var duration := maxf(float(state.get("knockup_duration", 0.0)), 0.001)
		var elapsed := minf(float(state.get("knockup_elapsed", 0.0)) + delta, duration)
		var height := (
			float(state.get("knockup_start_y", 0.0))
			+ float(state.get("knockup_launch_velocity", 0.0)) * elapsed
			- 0.5 * GRAVITY * elapsed * elapsed
		)
		if height < GROUND_Y:
			height = GROUND_Y
		player.position.y = height
		state.knockup_elapsed = elapsed
		state.knockup_timer = maxf(duration - elapsed, 0.0)
		state.vertical_velocity = 0.0
		state.crouching = false
		state.tucking = false
		if elapsed >= duration:
			player.position.y = GROUND_Y
			state.on_ground = true
			state.knockup_timer = 0.0
			state.knockup_elapsed = 0.0
			state.knockup_duration = 0.0
			if net_log:
				print("MATCH knockup_end t=%.3f target=%d" % [
					Time.get_ticks_msec() / 1000.0, peer_id
				])
		else:
			state.on_ground = false
	elif not bool(state.on_ground):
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

	if float(state.get("stun_timer", 0.0)) > 0.0:
		state.stun_timer = maxf(0.0, float(state.stun_timer) - delta)
		if float(state.stun_timer) <= 0.0 and net_log:
			print("MATCH stun_end t=%.3f target=%d" % [
				Time.get_ticks_msec() / 1000.0, peer_id
			])

	if (
		was_airborne != (not bool(state.on_ground))
		or was_crouching != bool(state.crouching)
		or was_tucking != bool(state.tucking)
	):
		_update_player_visual(peer_id)

	dashing = _is_player_dashing(attack)
	var guard_active := bool(_guard_state(state).get("active", false))
	if dodging:
		_host_update_dodge(peer_id, state, player, delta)
	else:
		var move := movement.limit_length(1.0)
		var speed := float(state.get("move_speed", DEFAULT_MOVE_SPEED))
		if bool(state.crouching) and bool(state.on_ground):
			speed *= 2.0 / 3.0
		if guard_active:
			speed *= maxf(float(_guard_params(_guard_state(state)).get("move_speed_multiplier", 1.0)), 0.0)
		speed *= _passive_move_multiplier(state)
		var knockback_active := _host_update_knockback(peer_id, state, player, delta)
		if disabled or dashing or knockback_active:
			move = Vector2.ZERO
		if not knockback_active:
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


func _host_regen_stamina(state: Dictionary, delta: float) -> void:
	var maximum := maxf(float(state.get("max_stamina", DEFAULT_MAX_STAMINA)), 0.0)
	var rate := maxf(float(state.get("stamina_regen", DEFAULT_STAMINA_REGEN)), 0.0)
	var current := float(state.get("stamina", 0.0))
	state.stamina = minf(maximum, current + rate * delta)


func _passive_state(state: Dictionary) -> Dictionary:
	var passive_value: Variant = state.get("passive", {})
	if passive_value is Dictionary:
		return passive_value
	return {}


func _host_update_passive_timer(state: Dictionary, delta: float) -> void:
	var passive := _passive_state(state)
	if passive.is_empty():
		return
	var timer := float(passive.get("timer", 0.0))
	if timer <= 0.0:
		return
	timer = maxf(timer - delta, 0.0)
	passive.timer = timer
	if timer <= 0.0:
		passive.stacks = 0
		var sources_value: Variant = passive.get("sources", {})
		if sources_value is Dictionary:
			(sources_value as Dictionary).clear()
		if net_log:
			print("PASSIVE end peer=%d id=%s" % [
				int(state.get("peer_id", 0)), str(passive.get("id", ""))
			])


func _host_register_passive_hit(state: Dictionary, source: String) -> void:
	var passive := _passive_state(state)
	if str(passive.get("kind", "")) != "combo_momentum":
		return
	var params: Dictionary = passive.get("params", {})
	var max_stacks := maxi(int(params.get("max_stacks", 3)), 1)
	var duration := maxf(float(params.get("stack_duration", 3.0)), 0.0)
	if duration <= 0.0:
		return
	var stacks := int(passive.get("stacks", 0))
	var sources_value: Variant = passive.get("sources", {})
	if not (sources_value is Dictionary):
		sources_value = {}
		passive.sources = sources_value
	var sources: Dictionary = sources_value
	if not sources.has(source) and stacks < max_stacks:
		sources[source] = true
		stacks += 1
		passive.stacks = stacks
	passive.timer = duration
	if net_log:
		print("PASSIVE stack peer=%d source=%s stacks=%d/%d timer=%.2f" % [
			int(state.get("peer_id", 0)), source, stacks, max_stacks, duration
		])


func _host_trigger_empowered_cast(state: Dictionary, trigger: String) -> void:
	var passive := _passive_state(state)
	if str(passive.get("kind", "")) != "empowered_cast":
		return
	var params: Dictionary = passive.get("params", {})
	if str(params.get("trigger", "backdash_complete")) != trigger:
		return
	var duration := maxf(float(params.get("duration", 4.0)), 0.0)
	if duration <= 0.0:
		return
	passive.timer = duration
	if net_log:
		print("PASSIVE charge peer=%d id=%s timer=%.2f" % [
			int(state.get("peer_id", 0)), str(passive.get("id", "")), duration
		])


func _host_consume_empowered_cast(state: Dictionary, attack: Dictionary) -> Dictionary:
	var result := {
		"empowered": false,
		"damage_multiplier": 1.0,
		"stun_bonus": 0.0
	}
	var passive := _passive_state(state)
	if str(passive.get("kind", "")) != "empowered_cast":
		return result
	if float(passive.get("timer", 0.0)) <= 0.0:
		return result
	var params: Dictionary = passive.get("params", {})
	var module: Dictionary = attack.get("module", {})
	if str(params.get("applies_to", "")) != str(module.get("id", "")):
		return result
	passive.timer = 0.0
	passive.stacks = 0
	result.empowered = true
	result.damage_multiplier = maxf(float(params.get("damage_multiplier", 1.0)), 1.0)
	result.stun_bonus = maxf(float(params.get("stun_bonus", 0.0)), 0.0)
	if net_log:
		print("PASSIVE consume peer=%d id=%s damage_x=%.2f stun_bonus=%.2f" % [
			int(state.get("peer_id", 0)),
			str(passive.get("id", "")),
			float(result.damage_multiplier),
			float(result.stun_bonus)
		])
	return result


func _passive_move_multiplier(state: Dictionary) -> float:
	var passive := _passive_state(state)
	if str(passive.get("kind", "")) != "combo_momentum":
		return 1.0
	var params: Dictionary = passive.get("params", {})
	var stacks := float(passive.get("stacks", 0))
	var bonus := maxf(float(params.get("move_speed_bonus_per_stack", 0.0)), 0.0)
	return 1.0 + stacks * bonus


func _passive_cooldown_rate(state: Dictionary) -> float:
	var passive := _passive_state(state)
	if str(passive.get("kind", "")) != "combo_momentum":
		return 1.0
	var params: Dictionary = passive.get("params", {})
	var stacks := float(passive.get("stacks", 0))
	var bonus := maxf(float(params.get("cooldown_rate_bonus_per_stack", 0.0)), 0.0)
	return 1.0 + stacks * bonus


func _guard_state(state: Dictionary) -> Dictionary:
	var guard_value: Variant = state.get("guard", {})
	if guard_value is Dictionary:
		return guard_value
	return {}


func _guard_params(guard: Dictionary) -> Dictionary:
	var params_value: Variant = guard.get("params", {})
	if params_value is Dictionary:
		return params_value
	return {}


func _host_can_enter_guard(state: Dictionary) -> bool:
	if float(state.get("health", 0.0)) <= 0.0:
		return false
	if not bool(state.get("on_ground", false)):
		return false
	if _is_player_dodging(state):
		return false
	if float(state.get("knockback_timer", 0.0)) > 0.0:
		return false
	if _host_slot_locked_while_away(state, 3):
		return false
	var attack: Dictionary = state.get("attack", {})
	if str(attack.get("phase", "idle")) != "idle":
		return false
	var slot2: Dictionary = state.get("slot2", {})
	if not slot2.is_empty() and str(slot2.get("phase", "idle")) != "idle":
		return false
	if bool(state.get("weapon_away", false)):
		return false
	return true


func _host_slot_locked_while_away(state: Dictionary, slot: int) -> bool:
	if not bool(state.get("weapon_away", false)):
		return false
	var slot2: Dictionary = state.get("slot2", {})
	if slot2.is_empty():
		return false
	var params: Dictionary = slot2.get("params", {})
	var lock_value: Variant = params.get("lock_slots_while_away", [])
	if lock_value is Array:
		for entry in (lock_value as Array):
			if int(entry) == slot:
				return true
	return false


func _host_update_guard_and_stamina(
	peer_id: int,
	state: Dictionary,
	guard_held: bool,
	jump_requested: bool,
	dodge_requested: bool,
	delta: float
) -> void:
	var guard := _guard_state(state)
	if guard.is_empty():
		_host_regen_stamina(state, delta)
		return
	var params := _guard_params(guard)
	var disabled := (
		float(state.get("stun_timer", 0.0)) > 0.0
		or float(state.get("knockup_timer", 0.0)) > 0.0
	)
	guard.hit_timer = maxf(float(guard.get("hit_timer", 0.0)) - delta, 0.0)
	guard.parry_timer = maxf(float(guard.get("parry_timer", 0.0)) - delta, 0.0)

	if not guard_held:
		state.guard_suppressed = false

	if bool(guard.get("active", false)):
		var cancel_reason := ""
		if not guard_held:
			cancel_reason = "release"
		elif disabled:
			cancel_reason = "status"
		elif not bool(state.get("on_ground", false)):
			cancel_reason = "airborne"
		if not cancel_reason.is_empty():
			_host_cancel_guard(state, cancel_reason, cancel_reason != "release")

	if bool(guard.get("active", false)):
		guard.elapsed = float(guard.get("elapsed", 0.0)) + delta
		var drain := maxf(float(params.get("hold_drain_per_second", 0.6)), 0.0) * delta
		state.stamina = maxf(0.0, float(state.get("stamina", 0.0)) - drain)
		if float(state.stamina) <= 0.0:
			_host_guard_break(peer_id, state)
		return

	_host_regen_stamina(state, delta)
	if not guard_held or bool(state.get("guard_suppressed", false)):
		return
	if disabled or jump_requested or dodge_requested:
		return
	if not _host_can_enter_guard(state):
		return
	var cost := maxf(float(params.get("stamina_cost", 1.0)), 0.0)
	if float(state.get("stamina", 0.0)) + 0.0001 < cost:
		if net_log:
			print("GUARD blocked peer=%d reason=stamina stamina=%.2f cost=%.2f" % [
				peer_id, float(state.get("stamina", 0.0)), cost
			])
		return
	state.stamina = maxf(0.0, float(state.get("stamina", 0.0)) - cost)
	guard.active = true
	guard.elapsed = 0.0
	guard.hit_timer = 0.0
	guard.parry_timer = 0.0
	if net_log:
		print("GUARD start peer=%d stamina=%.2f cost=%.2f" % [
			peer_id, float(state.get("stamina", 0.0)), cost
		])
	if float(state.get("stamina", 0.0)) <= 0.0:
		_host_guard_break(peer_id, state)


func _host_cancel_guard(state: Dictionary, reason: String, suppress: bool) -> void:
	var guard := _guard_state(state)
	if guard.is_empty() or not bool(guard.get("active", false)):
		return
	guard.active = false
	guard.elapsed = 0.0
	guard.hit_timer = 0.0
	guard.parry_timer = 0.0
	if suppress:
		state.guard_suppressed = true
	if net_log:
		print("GUARD end peer=%d reason=%s suppress=%s" % [
			int(state.get("peer_id", 0)), reason, str(suppress)
		])


func _host_guard_break(peer_id: int, state: Dictionary) -> void:
	if float(state.get("health", 0.0)) <= 0.0:
		return
	if net_log:
		print("GUARD break peer=%d stun=%.2f" % [peer_id, GUARD_BREAK_STUN])
	_host_apply_stun(peer_id, GUARD_BREAK_STUN)


func _host_guard_info(target_id: int, source_position: Vector3) -> Dictionary:
	if not player_states.has(target_id) or not players.has(target_id):
		return {}
	var state: Dictionary = player_states[target_id]
	var guard := _guard_state(state)
	if guard.is_empty() or not bool(guard.get("active", false)):
		return {}
	var player: Node3D = players[target_id]
	var to_source := Vector2(source_position.x - player.position.x, source_position.z - player.position.z)
	if to_source.length_squared() > 0.0001:
		var facing := Vector2(-sin(player.rotation.y), -cos(player.rotation.y))
		if facing.dot(to_source.normalized()) < -0.001:
			return {}
	var params := _guard_params(guard)
	var parry_window := maxf(float(params.get("parry_window", 0.18)), 0.0)
	return {
		"parried": float(guard.get("elapsed", 0.0)) <= parry_window,
		"damage_multiplier": clampf(float(params.get("damage_multiplier", 1.0)), 0.0, 1.0),
		"reflect_projectiles": bool(params.get("reflect_projectiles", false)),
		"parry_stun": maxf(float(params.get("parry_stun", 0.0)), 0.0),
		"parry_knockback_distance": maxf(
			float(params.get("parry_knockback_distance", 0.0)), 0.0
		),
		"params": params
	}


func _host_note_guard_contact(target_id: int, parried: bool) -> void:
	if not player_states.has(target_id):
		return
	var state: Dictionary = player_states[target_id]
	var guard := _guard_state(state)
	if guard.is_empty():
		return
	guard.hit_timer = maxf(float(guard.get("hit_timer", 0.0)), GUARD_HIT_FEEDBACK_TIME)
	if parried:
		guard.parry_timer = maxf(
			float(guard.get("parry_timer", 0.0)), GUARD_PARRY_FEEDBACK_TIME
		)
		_host_register_passive_hit(state, "parry")


func _host_apply_parry_penalty(attacker_id: int, parrying_id: int, guard_info: Dictionary) -> void:
	if not player_states.has(attacker_id) or not player_states.has(parrying_id):
		return
	var stun_duration := float(guard_info.get("parry_stun", 0.0))
	if stun_duration > 0.0:
		_host_apply_stun(attacker_id, stun_duration)
	var knockback_distance := float(guard_info.get("parry_knockback_distance", 0.0))
	if knockback_distance > 0.0 and players.has(attacker_id) and players.has(parrying_id):
		var attacker: Node3D = players[attacker_id]
		var parrier: Node3D = players[parrying_id]
		var direction := Vector2(
			attacker.position.x - parrier.position.x,
			attacker.position.z - parrier.position.z
		)
		if direction.length_squared() < 0.0001:
			direction = Vector2(-sin(parrier.rotation.y), -cos(parrier.rotation.y))
		_host_apply_knockback(attacker_id, knockback_distance, direction)


func _is_player_dodging(state: Dictionary) -> bool:
	return float(state.get("dodge_timer", 0.0)) > 0.0


func _host_try_start_dodge(
	peer_id: int,
	state: Dictionary,
	direction: Vector2,
	fallback_yaw: float
) -> bool:
	if not players.has(peer_id):
		return false
	if float(state.get("health", 0.0)) <= 0.0:
		return false
	if float(state.get("stun_timer", 0.0)) > 0.0 or float(state.get("knockup_timer", 0.0)) > 0.0:
		return false
	if _is_player_dodging(state):
		return false
	if float(state.get("stamina", 0.0)) < DODGE_STAMINA_COST:
		if net_log:
			print("MATCH dodge_blocked t=%.3f peer=%d reason=stamina stamina=%.2f" % [
				Time.get_ticks_msec() / 1000.0, peer_id, float(state.get("stamina", 0.0))
			])
		return false

	var dodge_direction := direction.limit_length(1.0)
	if dodge_direction.length_squared() < 0.0001:
		dodge_direction = Vector2(sin(fallback_yaw), cos(fallback_yaw))
	dodge_direction = dodge_direction.normalized()

	if bool(_guard_state(state).get("active", false)):
		_host_cancel_guard(state, "dodge", true)
	if str(state.attack.get("phase", "idle")) != "idle":
		_host_cancel_attack(state, "dodge")
	if not bool(state.get("weapon_away", false)):
		_host_cancel_slot2_action(state, "dodge")

	var player: Node3D = players[peer_id]
	var start := player.position
	var dodge_distance := float(state.get("dodge_distance", DEFAULT_DODGE_DISTANCE))
	var end := start + Vector3(dodge_direction.x, 0.0, dodge_direction.y) * dodge_distance
	end.x = clampf(end.x, -ARENA_HALF_EXTENT, ARENA_HALF_EXTENT)
	end.z = clampf(end.z, -ARENA_HALF_EXTENT, ARENA_HALF_EXTENT)
	end.y = start.y

	state.stamina = maxf(0.0, float(state.get("stamina", 0.0)) - DODGE_STAMINA_COST)
	state.dodge_duration = DODGE_DURATION
	state.dodge_elapsed = 0.0
	state.dodge_timer = DODGE_DURATION
	state.dodge_start = start
	state.dodge_end = end
	if net_log:
		print("MATCH dodge t=%.3f peer=%d distance=%.2f duration=%.2f stamina=%.2f dir=(%.2f,%.2f)" % [
			Time.get_ticks_msec() / 1000.0, peer_id, dodge_distance, DODGE_DURATION,
			float(state.stamina), dodge_direction.x, dodge_direction.y
		])
	return true


func _host_update_dodge(
	peer_id: int,
	state: Dictionary,
	player: Node3D,
	delta: float
) -> void:
	var duration := maxf(float(state.get("dodge_duration", DODGE_DURATION)), 0.001)
	var elapsed := minf(float(state.get("dodge_elapsed", 0.0)) + delta, duration)
	var start: Vector3 = state.get("dodge_start", player.position)
	var end: Vector3 = state.get("dodge_end", player.position)
	var weight := clampf(elapsed / duration, 0.0, 1.0)
	player.position.x = lerp(float(start.x), float(end.x), weight)
	player.position.z = lerp(float(start.z), float(end.z), weight)
	state.dodge_elapsed = elapsed
	state.dodge_timer = maxf(duration - elapsed, 0.0)
	if elapsed >= duration:
		state.dodge_timer = 0.0
		if net_log:
			print("MATCH dodge_end t=%.3f peer=%d stamina=%.2f" % [
				Time.get_ticks_msec() / 1000.0, peer_id, float(state.get("stamina", 0.0))
			])


func _host_cancel_dodge(state: Dictionary, reason: String) -> void:
	if not _is_player_dodging(state):
		return
	if net_log:
		print("MATCH cancel dodge t=%.3f peer=%s reason=%s" % [
			Time.get_ticks_msec() / 1000.0, str(state.get("peer_id", "?")), reason
		])
	state.dodge_timer = 0.0
	state.dodge_elapsed = 0.0


func _host_apply_knockback(
	peer_id: int,
	distance: float,
	direction: Vector2,
	duration: float = KNOCKBACK_DURATION_DEFAULT
) -> void:
	if distance <= 0.0 or not players.has(peer_id) or not player_states.has(peer_id):
		return
	var state: Dictionary = player_states[peer_id]
	if float(state.get("health", 0.0)) <= 0.0:
		return
	var player: Node3D = players[peer_id]
	var push_direction := direction.limit_length(1.0)
	if push_direction.length_squared() < 0.0001:
		push_direction = Vector2(-sin(player.rotation.y), -cos(player.rotation.y))
	push_direction = push_direction.normalized()
	var start := player.position
	var end := start + Vector3(push_direction.x, 0.0, push_direction.y) * distance
	end.x = clampf(end.x, -ARENA_HALF_EXTENT, ARENA_HALF_EXTENT)
	end.z = clampf(end.z, -ARENA_HALF_EXTENT, ARENA_HALF_EXTENT)
	end.y = start.y
	var safe_duration := maxf(duration, 0.001)
	state.knockback_duration = safe_duration
	state.knockback_elapsed = 0.0
	state.knockback_timer = safe_duration
	state.knockback_start = start
	state.knockback_end = end
	if net_log:
		print("MATCH knockback t=%.3f target=%d distance=%.2f duration=%.2f" % [
			Time.get_ticks_msec() / 1000.0, peer_id, distance, safe_duration
		])


func _host_update_knockback(
	peer_id: int,
	state: Dictionary,
	player: Node3D,
	delta: float
) -> bool:
	var duration := float(state.get("knockback_duration", 0.0))
	if duration <= 0.0 or float(state.get("knockback_timer", 0.0)) <= 0.0:
		return false
	var elapsed := minf(float(state.get("knockback_elapsed", 0.0)) + delta, duration)
	var start: Vector3 = state.get("knockback_start", player.position)
	var end: Vector3 = state.get("knockback_end", player.position)
	var weight := clampf(elapsed / duration, 0.0, 1.0)
	player.position.x = lerp(float(start.x), float(end.x), weight)
	player.position.z = lerp(float(start.z), float(end.z), weight)
	state.knockback_elapsed = elapsed
	state.knockback_timer = maxf(duration - elapsed, 0.0)
	if elapsed >= duration:
		state.knockback_elapsed = 0.0
		state.knockback_duration = 0.0
		state.knockback_start = Vector3.ZERO
		state.knockback_end = Vector3.ZERO
		if net_log:
			print("MATCH knockback_end t=%.3f target=%d" % [
				Time.get_ticks_msec() / 1000.0, peer_id
			])
	return true


func _request_attack() -> void:
	if role == "host":
		local_attack_queued = true
	elif role == "client":
		network.submit_attack()


func _request_skill2() -> void:
	if role == "host":
		local_skill2_queued = true
	elif role == "client":
		network.submit_skill2()


func _request_jump() -> void:
	if role == "host":
		jump_pressed = true
	elif role == "client":
		network.submit_jump()


func _is_local_guard_held() -> bool:
	if auto_showcase:
		return showcase_guard_held
	if test_guard_override:
		return test_guard_held
	if _is_text_input_focused():
		return false
	return Input.is_physical_key_pressed(KEY_E)


func _is_text_input_focused() -> bool:
	var focus_owner := get_viewport().gui_get_focus_owner()
	return focus_owner is LineEdit


func _request_dodge() -> void:
	var direction := _get_local_world_move()
	if role == "host":
		local_dodge_queued = true
		local_dodge_direction = direction
	elif role == "client":
		network.submit_dodge(direction)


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
	var state: Dictionary = player_states[peer_id]
	if state.health <= 0.0:
		return
	if float(state.get("stun_timer", 0.0)) > 0.0 or float(state.get("knockup_timer", 0.0)) > 0.0:
		return
	if _is_player_dodging(state):
		return
	if _host_slot_locked_while_away(state, 1):
		if net_log:
			print("MATCH action_blocked peer=%d reason=weapon_away" % peer_id)
		return
	if bool(_guard_state(state).get("active", false)):
		if net_log:
			print("MATCH action_blocked peer=%d reason=guard" % peer_id)
		return
	var slot2: Dictionary = state.get("slot2", {})
	if not slot2.is_empty() and str(slot2.get("phase", "idle")) != "idle":
		if net_log:
			print("MATCH action_blocked peer=%d reason=slot2_phase=%s" % [
				peer_id, str(slot2.get("phase", "idle"))
			])
		return
	var attack: Dictionary = state.attack
	if str(attack.get("mode", "")) == "blade_combo":
		_host_blade_handle_attack_request(peer_id, state, attack)
		return
	if str(attack.get("mode", "")) == "staff_cast":
		_host_staff_handle_attack_request(peer_id, state, attack)
		return
	if not bool(state.get("on_ground", false)):
		return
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
		attack.cooldown = maxf(
			0.0, float(attack.cooldown) - delta * _passive_cooldown_rate(state)
		)
		if attack.phase == "idle":
			continue
		if round_over or match_over or state.health <= 0.0:
			_host_cancel_attack(state, "round_over")
			continue

		if str(attack.get("mode", "")) == "blade_combo":
			_host_update_blade_attack(peer_id, state, attack, delta)
		elif str(attack.get("mode", "")) == "staff_cast":
			_host_update_staff_attack(peer_id, state, attack, delta)
		else:
			_host_update_melee_attack(peer_id, state, attack, delta)


func _host_try_start_skill2(peer_id: int) -> void:
	if role != "host" or round_over or match_over:
		return
	if not player_states.has(peer_id):
		return
	var state: Dictionary = player_states[peer_id]
	if float(state.get("health", 0.0)) <= 0.0:
		return
	if float(state.get("stun_timer", 0.0)) > 0.0 or float(state.get("knockup_timer", 0.0)) > 0.0:
		return
	if _is_player_dodging(state):
		return
	if bool(_guard_state(state).get("active", false)):
		return
	var slot2: Dictionary = state.get("slot2", {})
	if slot2.is_empty():
		return
	if str(slot2.get("phase", "idle")) != "idle" or float(slot2.get("cooldown", 0.0)) > 0.0:
		return
	if str(state.get("attack", {}).get("phase", "idle")) != "idle":
		if net_log:
			print("MATCH action_blocked peer=%d reason=slot1_phase" % peer_id)
		return
	if bool(state.get("weapon_away", false)):
		return
	var mode := str(slot2.get("mode", ""))
	if mode == "boomerang_blade":
		var params: Dictionary = slot2.get("params", {})
		slot2.action = "boomerang"
		slot2.stage = 0
		slot2.did_hit = false
		slot2.projectile_id = 0
		slot2.cooldown = float(slot2.get("cooldown_duration", 0.0))
		_host_enter_slot2_phase(slot2, "startup", float(params.get("startup", 0.0)))
		if net_log:
			print("SKILL2 peer=%d mode=boomerang start cooldown=%.2f" % [
				peer_id, float(slot2.cooldown)
			])
	elif mode == "staff_sweep":
		var params: Dictionary = slot2.get("params", {})
		slot2.action = "sweep"
		slot2.stage = 0
		slot2.did_hit = false
		slot2.cooldown = float(slot2.get("cooldown_duration", 0.0))
		_host_enter_slot2_phase(slot2, "startup", float(params.get("startup", 0.0)))
		if net_log:
			print("SKILL2 peer=%d mode=staff_sweep start cooldown=%.2f" % [
				peer_id, float(slot2.cooldown)
			])


func _host_enter_slot2_phase(slot2: Dictionary, phase: String, duration: float) -> void:
	var safe_duration := maxf(duration, 0.0)
	slot2.phase = phase
	slot2.timer = safe_duration
	slot2.phase_elapsed = 0.0
	slot2.phase_duration = safe_duration
	if phase == "active":
		slot2.did_hit = false


func _host_update_slot2_actions(delta: float) -> void:
	for peer_id in player_states:
		var state: Dictionary = player_states[peer_id]
		var slot2: Dictionary = state.get("slot2", {})
		if slot2.is_empty():
			continue
		slot2.cooldown = maxf(
			0.0, float(slot2.get("cooldown", 0.0)) - delta * _passive_cooldown_rate(state)
		)
		var phase := str(slot2.get("phase", "idle"))
		if phase == "idle":
			continue
		if (
			round_over
			or match_over
			or float(state.get("health", 0.0)) <= 0.0
		):
			_host_cancel_slot2_action(state, "round_over")
			continue

		slot2.phase_elapsed = minf(
			float(slot2.get("phase_elapsed", 0.0)) + delta,
			float(slot2.get("phase_duration", 0.0))
		)
		slot2.timer = float(slot2.get("timer", 0.0)) - delta
		var mode := str(slot2.get("mode", ""))
		if mode == "boomerang_blade":
			if phase == "startup" and float(slot2.timer) <= 0.0:
				_host_launch_boomerang_projectile(peer_id, state, slot2)
			elif phase == "away":
				if not _host_find_boomerang_projectile(peer_id):
					_host_cancel_slot2_action(state, "missing_projectile")
			elif phase == "recovery" and float(slot2.timer) <= 0.0:
				_host_cancel_slot2_action(state, "recovery_done")
		elif mode == "staff_sweep":
			if phase == "startup" and float(slot2.timer) <= 0.0:
				var sweep_params: Dictionary = slot2.get("params", {})
				_host_enter_slot2_phase(slot2, "active", float(sweep_params.get("active", 0.0)))
			elif phase == "active":
				if not bool(slot2.get("did_hit", false)):
					var hit_params: Dictionary = slot2.get("params", {})
					_host_try_hit_with_params(peer_id, hit_params, slot2)
					if (
						round_over
						or match_over
						or str(slot2.get("phase", "idle")) != "active"
					):
						continue
				if float(slot2.timer) <= 0.0:
					var sweep_params: Dictionary = slot2.get("params", {})
					_host_enter_slot2_phase(
						slot2, "recovery", float(sweep_params.get("recovery", 0.0))
					)
			elif phase == "recovery" and float(slot2.timer) <= 0.0:
				_host_cancel_slot2_action(state, "recovery_done")


func _host_reset_slot2_action(slot2: Dictionary) -> void:
	slot2.action = "idle"
	slot2.phase = "idle"
	slot2.stage = 0
	slot2.timer = 0.0
	slot2.phase_elapsed = 0.0
	slot2.phase_duration = 0.0
	slot2.did_hit = false
	slot2.projectile_id = 0


func _host_cancel_slot2_action(state: Dictionary, reason: String) -> void:
	var slot2: Dictionary = state.get("slot2", {})
	if slot2.is_empty() or str(slot2.get("phase", "idle")) == "idle":
		return
	var mode := str(slot2.get("mode", ""))
	var was_away := bool(state.get("weapon_away", false))
	if mode == "boomerang_blade" and was_away:
		_host_remove_boomerang_projectiles(int(state.get("peer_id", 0)))
	state.weapon_away = false
	_host_reset_slot2_action(slot2)
	if net_log:
		print("SKILL2 end peer=%d mode=%s reason=%s" % [
			int(state.get("peer_id", 0)), mode, reason
		])


func _host_find_boomerang_projectile(owner_id: int) -> bool:
	for projectile_id in host_projectiles:
		var projectile: Dictionary = host_projectiles[projectile_id]
		if (
			str(projectile.get("kind", "")) == "boomerang"
			and int(projectile.get("owner", 0)) == owner_id
		):
			return true
	return false


func _host_remove_boomerang_projectiles(owner_id: int) -> void:
	var remove_ids: Array = []
	for projectile_id in host_projectiles:
		var projectile: Dictionary = host_projectiles[projectile_id]
		if (
			str(projectile.get("kind", "")) == "boomerang"
			and int(projectile.get("owner", 0)) == owner_id
		):
			remove_ids.append(projectile_id)
	for projectile_id in remove_ids:
		host_projectiles.erase(projectile_id)


func _host_update_melee_attack(
	peer_id: int,
	_state: Dictionary,
	attack: Dictionary,
	delta: float
) -> void:
	if attack.phase == "startup":
		attack.timer = float(attack.timer) - delta
		if attack.timer <= 0.0:
			attack.phase = "active"
			attack.timer = float(attack.params.get("active", 0.1))
	elif attack.phase == "active":
		if not attack.did_hit:
			_host_try_hit_with_params(peer_id, attack.params)
			if round_over or match_over or str(attack.phase) != "active":
				return
		attack.timer = float(attack.timer) - delta
		if attack.timer <= 0.0:
			attack.phase = "recovery"
			attack.timer = float(attack.params.get("recovery", 0.3))
	elif attack.phase == "recovery":
		attack.timer = float(attack.timer) - delta
		if attack.timer <= 0.0:
			_host_reset_attack_state(attack)


func _host_staff_handle_attack_request(
	peer_id: int,
	state: Dictionary,
	attack: Dictionary
) -> void:
	if str(attack.get("phase", "idle")) != "idle":
		return
	if float(attack.get("cooldown", 0.0)) > 0.0:
		return
	attack.cooldown = float(attack.get("cooldown_duration", 0.0))
	_host_staff_begin_cast(peer_id)


func _host_staff_begin_cast(peer_id: int) -> void:
	if not player_states.has(peer_id):
		return
	var attack: Dictionary = player_states[peer_id].attack
	var cast := _staff_cast_config(attack)
	if cast.is_empty():
		return
	attack.action = "cast"
	attack.stage = 0
	attack.followup_buffered = false
	attack.fired = false
	_host_staff_enter_phase(attack, "startup", float(cast.get("startup", 0.0)))
	_staff_log("peer=%d cast startup=%.2f active=%.2f raise=%.2f" % [
		peer_id,
		float(cast.get("startup", 0.0)),
		float(cast.get("active", 0.0)),
		float(cast.get("raise", 0.0))
	])


func _host_staff_enter_phase(attack: Dictionary, phase: String, duration: float) -> void:
	var safe_duration := maxf(duration, 0.0)
	attack.phase = phase
	attack.timer = safe_duration
	attack.phase_elapsed = 0.0
	attack.phase_duration = safe_duration


func _host_update_staff_attack(
	peer_id: int,
	state: Dictionary,
	attack: Dictionary,
	delta: float
) -> void:
	var phase := str(attack.phase)
	attack.phase_elapsed = minf(
		float(attack.phase_elapsed) + delta,
		float(attack.phase_duration)
	)
	attack.timer = float(attack.timer) - delta

	if phase == "dash":
		_host_staff_update_dash_position(state, attack)
	if float(attack.timer) > 0.0:
		return

	if phase == "startup":
		var cast := _staff_cast_config(attack)
		_host_staff_enter_phase(attack, "active", float(cast.get("active", 0.0)))
		if not bool(attack.get("fired", false)):
			attack.fired = true
			_host_spawn_staff_projectile(peer_id, attack)
		_staff_log("peer=%d cast active" % peer_id)
	elif phase == "active":
		if bool(attack.get("followup_buffered", false)):
			_host_staff_begin_dash(peer_id)
		else:
			var followup := _staff_followup_config(attack)
			var window := float(followup.get("window", 0.5))
			_host_staff_enter_phase(attack, "hold", window)
			_staff_log("peer=%d followup window=%.2fs" % [peer_id, window])
	elif phase == "hold":
		var cast := _staff_cast_config(attack)
		var lower := float(cast.get("lower_duration", 0.15))
		_host_staff_enter_phase(attack, "lower", lower)
		_staff_log("peer=%d followup_expired lower=%.2fs" % [peer_id, lower])
	elif phase == "lower":
		_staff_log("peer=%d cast idle" % peer_id)
		_host_reset_attack_state(attack)
	elif phase == "dash":
		_staff_log("peer=%d dash_done" % peer_id)
		_host_trigger_empowered_cast(state, "backdash_complete")
		_host_reset_attack_state(attack)


func _host_staff_begin_dash(peer_id: int) -> void:
	if not player_states.has(peer_id) or not players.has(peer_id):
		return
	var state: Dictionary = player_states[peer_id]
	var attack: Dictionary = state.attack
	var followup := _staff_followup_config(attack)
	var distance := maxf(float(followup.get("dash_distance", 0.0)), 0.0)
	var duration := maxf(float(followup.get("dash_duration", 0.15)), 0.001)
	var player: Node3D = players[peer_id]
	var forward := Vector3(-sin(player.rotation.y), 0.0, -cos(player.rotation.y))
	var start := player.position
	var end := start - forward * distance
	end.x = clampf(end.x, -ARENA_HALF_EXTENT, ARENA_HALF_EXTENT)
	end.z = clampf(end.z, -ARENA_HALF_EXTENT, ARENA_HALF_EXTENT)
	end.y = start.y

	attack.dash_start = start
	attack.dash_end = end
	attack.action = "dash"
	attack.stage = 0
	attack.followup_buffered = false
	_host_staff_enter_phase(attack, "dash", duration)

	var was_crouching := bool(state.crouching)
	var was_tucking := bool(state.tucking)
	state.crouching = false
	state.tucking = false
	if was_crouching or was_tucking:
		_update_player_visual(peer_id)
	_staff_log("peer=%d dash start=(%.2f,%.2f) end=(%.2f,%.2f) duration=%.2fs" % [
		peer_id, start.x, start.z, end.x, end.z, duration
	])


func _host_staff_update_dash_position(state: Dictionary, attack: Dictionary) -> void:
	var player: Node3D = players[int(state.peer_id)]
	var start: Vector3 = attack.get("dash_start", player.position)
	var end: Vector3 = attack.get("dash_end", player.position)
	var duration := maxf(float(attack.get("phase_duration", 0.0)), 0.001)
	var weight := clampf(float(attack.get("phase_elapsed", 0.0)) / duration, 0.0, 1.0)
	player.position = start.lerp(end, weight)


func _host_mage_consume_jump(
	peer_id: int,
	_state: Dictionary,
	attack: Dictionary
) -> bool:
	if str(attack.get("mode", "")) != "staff_cast":
		return false
	var phase := str(attack.get("phase", "idle"))
	if phase == "startup" or phase == "active":
		attack.followup_buffered = true
		_staff_log("peer=%d jump buffered during %s" % [peer_id, phase])
		return true
	if phase == "hold":
		_staff_log("peer=%d jump follow-up" % peer_id)
		_host_staff_begin_dash(peer_id)
		return true
	if phase == "lower":
		_staff_log("peer=%d jump ignored during lower" % peer_id)
		return true
	if phase == "dash":
		return true
	return false


func _staff_log(message: String) -> void:
	if net_log:
		print("STAFF t=%.3f %s" % [Time.get_ticks_msec() / 1000.0, message])


func _host_blade_handle_attack_request(
	peer_id: int,
	state: Dictionary,
	attack: Dictionary
) -> void:
	var phase := str(attack.get("phase", "idle"))
	if phase == "idle":
		if float(attack.get("cooldown", 0.0)) > 0.0:
			return
		if bool(state.get("on_ground", false)):
			attack.cooldown = float(attack.get("cooldown_duration", 0.0))
			_host_blade_begin_ground(peer_id, 0)
		elif bool(state.get("tucking", false)):
			attack.cooldown = float(attack.get("cooldown_duration", 0.0))
			_host_blade_begin_aerial(peer_id)
		else:
			_blade_log("peer=%d ignored: normal attack is blocked while airborne" % peer_id)
		return

	if str(attack.get("action", "idle")) != "ground":
		return
	var stages := _blade_stage_configs(attack)
	var stage_index := int(attack.get("stage", 0))
	if stage_index < 0 or stage_index >= stages.size() - 1:
		return
	if phase == "startup" or phase == "active":
		attack.input_buffered = true
		_blade_log("peer=%d stage=%d buffered next stage" % [peer_id, stage_index + 1])
	elif phase == "hold":
		_host_blade_begin_ground(peer_id, stage_index + 1)


func _host_blade_begin_ground(peer_id: int, stage_index: int) -> void:
	if not player_states.has(peer_id):
		return
	var attack: Dictionary = player_states[peer_id].attack
	var stages := _blade_stage_configs(attack)
	if stages.is_empty():
		return
	stage_index = clampi(stage_index, 0, stages.size() - 1)
	var stage_value: Variant = stages[stage_index]
	if not (stage_value is Dictionary):
		return
	var stage: Dictionary = stage_value
	attack.action = "ground"
	attack.stage = stage_index
	attack.input_buffered = false
	attack.did_hit = false
	_host_blade_enter_phase(attack, "startup", float(stage.get("startup", 0.0)))
	_blade_log("peer=%d ground stage=%d startup=%.2f active=%.2f" % [
		peer_id, stage_index + 1, float(stage.get("startup", 0.0)), float(stage.get("active", 0.0))
	])


func _host_blade_begin_aerial(peer_id: int) -> void:
	if not player_states.has(peer_id):
		return
	var attack: Dictionary = player_states[peer_id].attack
	var aerial := _blade_aerial_config(attack)
	if aerial.is_empty():
		return
	attack.action = "aerial"
	attack.stage = 0
	attack.input_buffered = false
	attack.did_hit = false
	_host_blade_enter_phase(attack, "startup", float(aerial.get("startup", 0.0)))
	_blade_log("peer=%d aerial startup=%.2f active=%.2f recovery=%.2f" % [
		peer_id,
		float(aerial.get("startup", 0.0)),
		float(aerial.get("active", 0.0)),
		float(aerial.get("recovery", 0.0))
	])


func _host_blade_enter_phase(attack: Dictionary, phase: String, duration: float) -> void:
	var safe_duration := maxf(duration, 0.0)
	attack.phase = phase
	attack.timer = safe_duration
	attack.phase_elapsed = 0.0
	attack.phase_duration = safe_duration
	if phase == "active":
		attack.did_hit = false


func _host_update_blade_attack(
	peer_id: int,
	state: Dictionary,
	attack: Dictionary,
	delta: float
) -> void:
	var phase := str(attack.phase)
	attack.phase_elapsed = minf(
		float(attack.phase_elapsed) + delta,
		float(attack.phase_duration)
	)
	attack.timer = float(attack.timer) - delta

	if phase == "active" and str(attack.get("action", "")) == "ground":
		_host_blade_update_lunge(state, attack)

	if phase == "active" and not bool(attack.did_hit):
		var active_config := _blade_action_config(attack)
		if not active_config.is_empty():
			_host_try_hit_with_params(peer_id, active_config)
			if round_over or match_over or str(attack.phase) != "active":
				return

	if float(attack.timer) > 0.0:
		return

	if phase == "startup":
		var active_config := _blade_action_config(attack)
		_host_blade_enter_phase(attack, "active", float(active_config.get("active", 0.1)))
		if str(attack.get("action", "")) == "ground":
			_host_blade_begin_lunge(state, attack, active_config)
		_blade_log("peer=%d action=%s stage=%d active" % [
			peer_id, str(attack.action), int(attack.stage) + 1
		])
	elif phase == "active":
		_host_blade_finish_active(peer_id, attack)
	elif phase == "hold":
		_blade_log("peer=%d stage=%d hold_expired" % [peer_id, int(attack.stage) + 1])
		_host_blade_enter_phase(
			attack, "sheathe", float(attack.params.get("sheathe_duration", 0.15))
		)
	elif phase == "sheathe":
		_blade_log("peer=%d stage=%d sheathe_done" % [peer_id, int(attack.stage) + 1])
		_host_reset_attack_state(attack)
	elif phase == "recovery":
		_blade_log("peer=%d aerial recovery_done" % peer_id)
		# The air spin should not leave the warrior crouched when the recovery
		# ends, even if the jump landed during the spin.
		state.crouching = false
		state.tucking = false
		_host_reset_attack_state(attack)
		_update_player_visual(peer_id)


func _host_blade_finish_active(peer_id: int, attack: Dictionary) -> void:
	if str(attack.get("action", "")) == "aerial":
		var aerial := _blade_aerial_config(attack)
		var recovery := float(aerial.get("recovery", 0.0))
		_host_blade_enter_phase(attack, "recovery", recovery)
		_blade_log("peer=%d aerial recovery=%.2fs" % [peer_id, recovery])
		return

	var stages := _blade_stage_configs(attack)
	var stage_index := int(attack.get("stage", 0))
	if stage_index < stages.size() - 1:
		if bool(attack.get("input_buffered", false)):
			_host_blade_begin_ground(peer_id, stage_index + 1)
		else:
			var window := float(attack.params.get("combo_window", 0.5))
			_host_blade_enter_phase(attack, "hold", window)
			_blade_log("peer=%d stage=%d hold=%.2fs" % [peer_id, stage_index + 1, window])
	else:
		var sheathe := float(attack.params.get("sheathe_duration", 0.15))
		_host_blade_enter_phase(attack, "sheathe", sheathe)
		_blade_log("peer=%d stage=%d sheathe=%.2fs" % [peer_id, stage_index + 1, sheathe])


func _host_blade_begin_lunge(
	state: Dictionary,
	attack: Dictionary,
	stage_config: Dictionary
) -> void:
	attack.erase("lunge_start")
	attack.erase("lunge_end")
	var distance := maxf(float(stage_config.get("forward_lunge", 0.0)), 0.0)
	if distance <= 0.0 or not players.has(int(state.peer_id)):
		return
	var player: Node3D = players[int(state.peer_id)]
	var forward := Vector3(-sin(player.rotation.y), 0.0, -cos(player.rotation.y))
	var start := player.position
	var end := start + forward * distance
	end.x = clampf(end.x, -ARENA_HALF_EXTENT, ARENA_HALF_EXTENT)
	end.z = clampf(end.z, -ARENA_HALF_EXTENT, ARENA_HALF_EXTENT)
	end.y = start.y
	attack.lunge_start = start
	attack.lunge_end = end
	_blade_log("peer=%d stage=%d lunge=%.2fm" % [
		int(state.peer_id), int(attack.get("stage", 0)) + 1, distance
	])


func _host_blade_update_lunge(state: Dictionary, attack: Dictionary) -> void:
	if not attack.has("lunge_start") or not attack.has("lunge_end"):
		return
	if not players.has(int(state.peer_id)):
		return
	var player: Node3D = players[int(state.peer_id)]
	var start: Vector3 = attack.get("lunge_start", player.position)
	var end: Vector3 = attack.get("lunge_end", player.position)
	var duration := maxf(float(attack.get("phase_duration", 0.0)), 0.001)
	var weight := clampf(float(attack.get("phase_elapsed", 0.0)) / duration, 0.0, 1.0)
	player.position = start.lerp(end, weight)


func _host_cancel_attack(state: Dictionary, reason: String) -> void:
	var attack: Dictionary = state.attack
	if str(attack.get("phase", "idle")) == "idle":
		return
	if net_log:
		print("MATCH cancel attack peer=%s reason=%s phase=%s" % [
			str(state.get("peer_id", "?")), reason, str(attack.get("phase", "idle"))
		])
	_host_reset_attack_state(attack)


func _host_reset_attack_state(attack: Dictionary) -> void:
	attack.phase = "idle"
	attack.timer = 0.0
	attack.did_hit = false
	attack.action = "idle"
	attack.stage = 0
	attack.phase_elapsed = 0.0
	attack.phase_duration = 0.0
	if attack.has("input_buffered"):
		attack.input_buffered = false
	if attack.has("followup_buffered"):
		attack.followup_buffered = false
	if attack.has("fired"):
		attack.fired = false


func _blade_stage_configs(attack: Dictionary) -> Array:
	var params_value: Variant = attack.get("params", {})
	if not (params_value is Dictionary):
		return []
	var params: Dictionary = params_value
	var stages_value: Variant = params.get("stages", [])
	if stages_value is Array:
		return stages_value as Array
	return []


func _blade_aerial_config(attack: Dictionary) -> Dictionary:
	var params_value: Variant = attack.get("params", {})
	if not (params_value is Dictionary):
		return {}
	var params: Dictionary = params_value
	var aerial_value: Variant = params.get("aerial", {})
	if aerial_value is Dictionary:
		return aerial_value as Dictionary
	return {}


func _blade_action_config(attack: Dictionary) -> Dictionary:
	if str(attack.get("action", "")) == "aerial":
		return _blade_aerial_config(attack)
	var stages := _blade_stage_configs(attack)
	var stage_index := int(attack.get("stage", 0))
	if stage_index < 0 or stage_index >= stages.size():
		return {}
	var stage_value: Variant = stages[stage_index]
	if stage_value is Dictionary:
		return stage_value as Dictionary
	return {}


func _blade_log(message: String) -> void:
	if net_log:
		print("BLADE t=%.3f %s" % [Time.get_ticks_msec() / 1000.0, message])


func _host_try_hit_with_params(
	attacker_id: int,
	hit_params: Dictionary,
	action_override: Dictionary = {}
) -> void:
	var target_id := _opponent_of(attacker_id)
	if target_id == 0 or not players.has(attacker_id) or not players.has(target_id):
		return
	if not player_states.has(attacker_id) or not player_states.has(target_id):
		return

	var attacker_state: Dictionary = player_states[attacker_id]
	var target_state: Dictionary = player_states[target_id]
	if _is_player_dodging(target_state):
		return
	var attack: Dictionary = attacker_state.attack
	if not action_override.is_empty():
		attack = action_override
	var attacker: Node3D = players[attacker_id]
	var target: Node3D = players[target_id]

	var direction := Vector3(target.position.x - attacker.position.x, 0.0, target.position.z - attacker.position.z)
	var distance := direction.length()
	var attack_range := float(hit_params.get("range", 0.0))
	if distance > attack_range:
		return
	if distance > 0.001:
		var facing := Vector3(-sin(attacker.rotation.y), 0.0, -cos(attacker.rotation.y))
		var angle := facing.angle_to(direction.normalized())
		var arc_degrees := float(hit_params.get("arc_degrees", hit_params.get("hit_arc_degrees", 360.0)))
		var half_arc := deg_to_rad(arc_degrees * 0.5)
		if angle > half_arc:
			return

	var attacker_bottom := (
		float(attacker.position.y)
		+ float(attacker_state.get("body_bottom", 0.0))
	)
	var attacker_top := (
		float(attacker.position.y)
		+ float(attacker_state.get("body_top", attacker_state.get("standing_height", DEFAULT_HEIGHT)))
	)
	var target_bottom := (
		float(target.position.y)
		+ float(target_state.get("body_bottom", 0.0))
	)
	var target_top := (
		float(target.position.y)
		+ float(target_state.get("body_top", target_state.get("standing_height", DEFAULT_HEIGHT)))
	)
	if target_top < attacker_bottom or target_bottom > attacker_top:
		return

	var damage := float(hit_params.get("damage", 0.0))
	attack.did_hit = true
	var hit_direction := target.position - attacker.position
	hit_direction.y = 0.0
	var guard_info := _host_guard_info(target_id, attacker.position)
	if not guard_info.is_empty():
		var parried := bool(guard_info.get("parried", false))
		_host_note_guard_contact(target_id, parried)
		_host_spawn_guard_effect(target_id, parried)
		if parried:
			if net_log:
				print("GUARD parry source=melee target=%d attacker=%d" % [
					target_id, attacker_id
				])
			_host_apply_parry_penalty(attacker_id, target_id, guard_info)
			return
		var guarded_damage := damage * float(guard_info.get("damage_multiplier", 1.0))
		if guarded_damage > 0.0:
			target_state.health = maxf(0.0, float(target_state.health) - guarded_damage)
			if net_log:
				print(
					"GUARD block source=melee target=%d attacker=%d damage=%.1f target_hp=%.1f"
					% [target_id, attacker_id, guarded_damage, float(target_state.health)]
				)
			_trigger_hit_feedback(target_id, attacker_id, guarded_damage, hit_direction, "guard")
			_host_register_passive_hit(
				attacker_state, _melee_passive_source(attacker_state, attack)
			)
			if float(target_state.health) <= 0.0:
				_host_round_over(attacker_id, target_id)
		return

	target_state.health = maxf(0.0, float(target_state.health) - damage)
	if net_log:
		var detail := ""
		var mode := str(attack.get("mode", ""))
		if mode == "blade_combo":
			detail = " action=%s stage=%d" % [
				str(attack.get("action", "?")), int(attack.get("stage", 0)) + 1
			]
		elif mode == "staff_sweep":
			detail = " action=sweep"
		print("MATCH hit %d -> %d damage=%.1f target_hp=%.1f%s" % [
			attacker_id, target_id, damage, target_state.health, detail
		])

	_trigger_hit_feedback(target_id, attacker_id, damage, hit_direction, "melee")
	_host_register_passive_hit(attacker_state, _melee_passive_source(attacker_state, attack))
	if target_state.health <= 0.0:
		_host_round_over(attacker_id, target_id)
	else:
		_host_apply_on_hit_status(target_id, hit_params)
		var knockback_distance := maxf(float(hit_params.get("knockback_distance", 0.0)), 0.0)
		if knockback_distance > 0.0:
			_host_apply_knockback(
				target_id,
				knockback_distance,
				Vector2(hit_direction.x, hit_direction.z),
				float(hit_params.get("knockback_duration", KNOCKBACK_DURATION_DEFAULT))
			)


func _melee_passive_source(attacker_state: Dictionary, action: Dictionary) -> String:
	var mode := str(action.get("mode", ""))
	if mode == "blade_combo":
		if str(action.get("action", "")) == "aerial":
			return "warrior_sword:aerial"
		return "warrior_sword:ground:%d" % int(action.get("stage", 0))
	if mode == "staff_sweep":
		return "staff_sweep"
	var module: Dictionary = action.get("module", {})
	var module_id := str(module.get("id", mode))
	return "%s:%s" % [str(attacker_state.get("character_id", "?")), module_id]


func _host_apply_on_hit_status(target_id: int, hit_config: Dictionary) -> void:
	var on_hit_value: Variant = hit_config.get("on_hit", {})
	if not (on_hit_value is Dictionary):
		return
	var on_hit: Dictionary = on_hit_value
	_host_apply_status(
		target_id,
		str(on_hit.get("status", "")),
		float(on_hit.get("duration", 0.0))
	)


func _host_apply_status(target_id: int, status_name: String, duration: float) -> void:
	if duration <= 0.0 or not player_states.has(target_id) or not players.has(target_id):
		return
	var target_state: Dictionary = player_states[target_id]
	if float(target_state.get("health", 0.0)) <= 0.0:
		return
	if _is_player_dodging(target_state):
		return
	if status_name == "stun":
		_host_apply_stun(target_id, duration)
	elif status_name == "knockup":
		_host_apply_knockup(target_id, duration)


func _host_apply_stun(target_id: int, duration: float) -> void:
	var state: Dictionary = player_states[target_id]
	_host_cancel_guard(state, "stun", true)
	_host_cancel_slot2_action(state, "stun")
	_host_cancel_attack(state, "stun")
	_host_cancel_dodge(state, "stun")
	var was_crouching := bool(state.crouching)
	var was_tucking := bool(state.tucking)
	state.stun_timer = maxf(float(state.get("stun_timer", 0.0)), duration)
	state.crouching = false
	state.tucking = false
	if was_crouching or was_tucking:
		_update_player_visual(target_id)
	if net_log:
		print("MATCH stun t=%.3f target=%d duration=%.2f remaining=%.2f" % [
			Time.get_ticks_msec() / 1000.0, target_id, duration, float(state.stun_timer)
		])


func _host_apply_knockup(target_id: int, duration: float) -> void:
	var state: Dictionary = player_states[target_id]
	var player: Node3D = players[target_id]
	_host_cancel_guard(state, "knockup", true)
	_host_cancel_slot2_action(state, "knockup")
	_host_cancel_attack(state, "knockup")
	_host_cancel_dodge(state, "knockup")
	var safe_duration := maxf(duration, 0.001)
	var start_y := float(player.position.y)
	state.knockup_duration = safe_duration
	state.knockup_elapsed = 0.0
	state.knockup_timer = safe_duration
	state.knockup_start_y = start_y
	state.knockup_launch_velocity = (
		0.5 * GRAVITY * safe_duration * safe_duration - start_y
	) / safe_duration
	state.on_ground = false
	state.vertical_velocity = 0.0
	state.crouching = false
	state.tucking = false
	_update_player_visual(target_id)
	if net_log:
		print("MATCH knockup t=%.3f target=%d duration=%.2f start_y=%.2f" % [
			Time.get_ticks_msec() / 1000.0, target_id, safe_duration, start_y
		])


func _host_round_over(winner_id: int, loser_id: int) -> void:
	if round_over or match_over:
		return
	round_over = true
	round_winner = winner_id
	round_end_timer = ROUND_END_DELAY
	if player_states.has(winner_id):
		player_states[winner_id].score = int(player_states[winner_id].score) + 1
	for peer_id in player_states:
		var round_state: Dictionary = player_states[peer_id]
		_host_cancel_guard(round_state, "round_over", false)
		_host_cancel_slot2_action(round_state, "round_over")
		_host_reset_attack_state(round_state.attack)
	_clear_projectiles()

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
		host_stamina_label.text = "Host stamina  %.1f/%.1f" % [
			float(host_state.get("stamina", 0.0)),
			float(host_state.get("max_stamina", DEFAULT_MAX_STAMINA))
		]
		host_stamina_bar.max_value = float(host_state.get("max_stamina", DEFAULT_MAX_STAMINA))
		host_stamina_bar.value = float(host_state.get("stamina", 0.0))
		host_skill_label.text = _skill_hud_text(host_state)
	else:
		host_health_label.text = "Host"
		host_health_bar.value = 0.0
		host_stamina_label.text = "Host stamina"
		host_stamina_bar.max_value = DEFAULT_MAX_STAMINA
		host_stamina_bar.value = 0.0
		host_skill_label.text = "Q ready"

	if not client_state.is_empty():
		client_health_label.text = "Client · %s  %d/%d" % [
			str(client_state.display_name), int(client_state.health), int(client_state.max_health)
		]
		client_health_bar.max_value = float(client_state.max_health)
		client_health_bar.value = float(client_state.health)
		client_stamina_label.text = "Client stamina  %.1f/%.1f" % [
			float(client_state.get("stamina", 0.0)),
			float(client_state.get("max_stamina", DEFAULT_MAX_STAMINA))
		]
		client_stamina_bar.max_value = float(client_state.get("max_stamina", DEFAULT_MAX_STAMINA))
		client_stamina_bar.value = float(client_state.get("stamina", 0.0))
		client_skill_label.text = _skill_hud_text(client_state)
	else:
		client_health_label.text = "Client — waiting"
		client_health_bar.value = 0.0
		client_stamina_label.text = "Client stamina"
		client_stamina_bar.max_value = DEFAULT_MAX_STAMINA
		client_stamina_bar.value = 0.0
		client_skill_label.text = "Q ready"

	score_label.text = _score_text()
	round_label.text = "ROUND %d" % round_number

	if client_state.is_empty():
		result_label.text = "Waiting for client..."
	elif match_over:
		result_label.text = "Match over — %s wins. Press R to rematch." % _player_side_name(round_winner)
	elif round_over:
		result_label.text = "Round %d — %s wins." % [round_number, _player_side_name(round_winner)]
	else:
		result_label.text = "LMB attack, Q slot 2, hold E guard. First to %d rounds." % WINS_NEEDED


func _skill_hud_text(state: Dictionary) -> String:
	var parts := PackedStringArray()
	var slot2: Dictionary = state.get("slot2", {})
	var cooldown := float(slot2.get("cooldown", 0.0)) if not slot2.is_empty() else 0.0
	if cooldown > 0.001:
		parts.append("Q %.1fs" % cooldown)
	else:
		parts.append("Q ready")
	var passive := _passive_state(state)
	var passive_kind := str(passive.get("kind", ""))
	if passive_kind == "combo_momentum":
		var params: Dictionary = passive.get("params", {})
		var max_stacks := int(params.get("max_stacks", 3))
		var timers := float(passive.get("timer", 0.0))
		if timers > 0.0:
			parts.append("Wind %d/%d %.1fs" % [
				int(passive.get("stacks", 0)), max_stacks, timers
			])
		else:
			parts.append("Wind 0/%d" % max_stacks)
	elif passive_kind == "empowered_cast":
		var moon_timer := float(passive.get("timer", 0.0))
		if moon_timer > 0.0:
			parts.append("Moon %.1fs" % moon_timer)
		else:
			parts.append("Moon -")
	var guard := _guard_state(state)
	if bool(guard.get("active", false)):
		if float(guard.get("parry_timer", 0.0)) > 0.0:
			parts.append("PARRY")
		else:
			parts.append("GUARD")
	return " · ".join(parts)


func _attack_animation_snapshot(attack: Dictionary) -> Dictionary:
	var mode := str(attack.get("mode", "melee_sweep"))
	var phase := str(attack.get("phase", "idle"))
	var action := str(attack.get("action", "idle"))
	if mode != "blade_combo" and mode != "staff_cast":
		action = "melee" if phase != "idle" else "idle"
	return {
		"action": action,
		"stage": int(attack.get("stage", 0)),
		"phase": phase,
		"elapsed": float(attack.get("phase_elapsed", 0.0)),
		"duration": float(attack.get("phase_duration", 0.0))
	}


func _apply_remote_attack_animation(peer_id: int, animation_value: Variant) -> void:
	if not player_states.has(peer_id):
		return
	if not (animation_value is Dictionary):
		return
	var animation: Dictionary = animation_value
	var state: Dictionary = player_states[peer_id]
	var attack: Dictionary = state.attack
	var old_action := str(attack.get("action", "idle"))
	var old_stage := int(attack.get("stage", 0))
	var old_phase := str(attack.get("phase", "idle"))
	var new_action := str(animation.get("action", "idle"))
	var new_stage := int(animation.get("stage", 0))
	var new_phase := str(animation.get("phase", "idle"))
	var changed := (
		new_action != old_action
		or new_stage != old_stage
		or new_phase != old_phase
	)

	attack.action = new_action
	attack.stage = new_stage
	attack.phase = new_phase
	attack.phase_duration = float(animation.get("duration", 0.0))
	if changed:
		attack.phase_elapsed = float(animation.get("elapsed", 0.0))
		attack.did_hit = false
	else:
		attack.phase_elapsed = clampf(
			float(attack.phase_elapsed), 0.0, float(attack.phase_duration)
		)

	if changed and net_log and new_action != "idle":
		var mode := str(attack.get("mode", ""))
		if mode == "blade_combo":
			print("MATCH remote blade peer=%d action=%s stage=%d phase=%s" % [
				peer_id, new_action, new_stage + 1, new_phase
			])
		elif mode == "staff_cast":
			print("MATCH remote staff peer=%d action=%s phase=%s" % [
				peer_id, new_action, new_phase
			])


func _skill_animation_snapshot(slot2: Dictionary) -> Dictionary:
	if slot2.is_empty():
		return {
			"action": "idle",
			"stage": 0,
			"phase": "idle",
			"elapsed": 0.0,
			"duration": 0.0
		}
	var phase := str(slot2.get("phase", "idle"))
	var action := str(slot2.get("action", "idle"))
	if phase == "idle":
		action = "idle"
	return {
		"action": action,
		"stage": int(slot2.get("stage", 0)),
		"phase": phase,
		"elapsed": float(slot2.get("phase_elapsed", 0.0)),
		"duration": float(slot2.get("phase_duration", 0.0))
	}


func _apply_remote_skill_animation(peer_id: int, animation_value: Variant) -> void:
	if not player_states.has(peer_id) or not (animation_value is Dictionary):
		return
	var state: Dictionary = player_states[peer_id]
	var slot2: Dictionary = state.get("slot2", {})
	if slot2.is_empty():
		return
	var animation: Dictionary = animation_value
	var old_action := str(slot2.get("action", "idle"))
	var old_stage := int(slot2.get("stage", 0))
	var old_phase := str(slot2.get("phase", "idle"))
	var new_action := str(animation.get("action", "idle"))
	var new_stage := int(animation.get("stage", 0))
	var new_phase := str(animation.get("phase", "idle"))
	var changed := (
		new_action != old_action
		or new_stage != old_stage
		or new_phase != old_phase
	)
	slot2.action = new_action
	slot2.stage = new_stage
	slot2.phase = new_phase
	slot2.phase_duration = float(animation.get("duration", 0.0))
	if changed:
		slot2.phase_elapsed = float(animation.get("elapsed", 0.0))
	else:
		slot2.phase_elapsed = clampf(
			float(slot2.get("phase_elapsed", 0.0)),
			0.0,
			float(slot2.phase_duration)
		)
	if changed and net_log and new_action != "idle":
		print("MATCH remote skill2 peer=%d mode=%s action=%s phase=%s" % [
			peer_id, str(slot2.get("mode", "")), new_action, new_phase
		])


func _apply_remote_guard(peer_id: int, guard_value: Variant) -> void:
	if not player_states.has(peer_id) or not (guard_value is Dictionary):
		return
	var state: Dictionary = player_states[peer_id]
	var guard := _guard_state(state)
	if guard.is_empty():
		return
	var info: Dictionary = guard_value
	guard.active = bool(info.get("active", false))
	guard.elapsed = maxf(float(info.get("elapsed", 0.0)), 0.0)
	guard.hit_timer = maxf(float(info.get("hit", 0.0)), 0.0)
	guard.parry_timer = maxf(float(info.get("parry", 0.0)), 0.0)


func _broadcast_snapshot() -> void:
	if player_states.is_empty():
		return
	var players_payload := {}
	for peer_id in player_states:
		if not players.has(peer_id):
			continue
		var state: Dictionary = player_states[peer_id]
		var node: Node3D = players[peer_id]
		var player_payload := {
			"position": node.position,
			"rotation_y": node.rotation.y,
			"health": state.health,
			"stamina": float(state.get("stamina", state.get("max_stamina", DEFAULT_MAX_STAMINA))),
			"attack_anim": _attack_animation_snapshot(state.attack)
		}
		if int(state.get("score", 0)) != 0:
			player_payload.score = int(state.score)
		if bool(state.get("crouching", false)):
			player_payload.crouching = true
		if bool(state.get("tucking", false)):
			player_payload.tucking = true
		if not bool(state.get("on_ground", false)):
			player_payload.airborne = true
		if float(state.get("stun_timer", 0.0)) > 0.0:
			player_payload.stun_timer = float(state.stun_timer)
		if float(state.get("knockup_timer", 0.0)) > 0.0:
			player_payload.knockup_timer = float(state.knockup_timer)
		players_payload[peer_id] = player_payload
	var snapshot := {
		"players": players_payload,
		"round": round_number
	}
	var projectile_payload := _projectile_snapshot()
	if not projectile_payload.is_empty():
		snapshot.projectiles = projectile_payload
	if round_over:
		snapshot.round_over = true
	if match_over:
		snapshot.match_over = true
	if round_winner != 0:
		snapshot.round_winner = round_winner
	network.broadcast_state(snapshot)
	network.broadcast_skill_state(_skill_state_snapshot())
	_update_match_ui()


func _skill_state_snapshot() -> Dictionary:
	var player_payload := {}
	for peer_id in player_states:
		var state: Dictionary = player_states[peer_id]
		var slot2: Dictionary = state.get("slot2", {})
		var guard := _guard_state(state)
		var passive := _passive_state(state)
		var guard_active := bool(guard.get("active", false))
		player_payload[peer_id] = {
			"skill_anim": _skill_animation_snapshot(slot2),
			"cooldown2": float(slot2.get("cooldown", 0.0)) if not slot2.is_empty() else 0.0,
			"weapon_away": bool(state.get("weapon_away", false)),
			"guard": {
				"active": guard_active,
				"elapsed": float(guard.get("elapsed", 0.0)),
				"hit": float(guard.get("hit_timer", 0.0)),
				"parry": float(guard.get("parry_timer", 0.0))
			},
			"passive_stacks": int(passive.get("stacks", 0)),
			"passive_timer": float(passive.get("timer", 0.0))
		}
	return {
		"players": player_payload,
		"round": round_number
	}


func _input(event: InputEvent) -> void:
	if auto_showcase:
		return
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
		if (
			mouse_button.pressed
			and mouse_button.button_index == MOUSE_BUTTON_LEFT
		):
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				_request_attack()
		elif (
			mouse_button.pressed
			and mouse_button.button_index == MOUSE_BUTTON_RIGHT
		):
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				_request_dodge()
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
	elif key == KEY_Q:
		if not _is_text_input_focused():
			_request_skill2()
	elif key == KEY_R:
		_request_rematch()
	elif key == KEY_ESCAPE:
		_toggle_mouse_capture()


func _physics_process(delta: float) -> void:
	if role == "host":
		if host_hitstop_timer > 0.0:
			# Freeze the authoritative simulation briefly on a landed hit, but
			# keep sending snapshots so clients see the damage without waiting
			# for the hit-stop to end.
			host_hitstop_timer = maxf(host_hitstop_timer - delta, 0.0)
			if host_hitstop_timer <= 0.0 and net_log:
				print("MATCH hitstop_end role=host t=%.3f" % [
					Time.get_ticks_msec() / 1000.0
				])
			snapshot_accumulator += delta
			if snapshot_accumulator >= SNAPSHOT_INTERVAL:
				snapshot_accumulator = 0.0
				_broadcast_snapshot()
			return
		if not round_over and not match_over:
			var local_jump := jump_pressed
			jump_pressed = false
			var local_stance_toggle := stance_toggle_pressed
			stance_toggle_pressed = false
			var local_dodge := local_dodge_queued
			local_dodge_queued = false
			var local_dodge_dir := local_dodge_direction
			local_dodge_direction = Vector2.ZERO
			_host_apply_input(
				local_id, _get_local_world_move(), _get_local_yaw(),
				local_jump, local_stance_toggle, local_dodge, local_dodge_dir,
				_is_local_guard_held(), delta
			)
			if remote_peer_id != 0:
				var remote_jump := remote_jump_pressed
				remote_jump_pressed = false
				var remote_stance_toggle := remote_stance_toggle_pressed
				remote_stance_toggle_pressed = false
				var remote_dodge := remote_dodge_queued
				remote_dodge_queued = false
				var remote_dodge_dir := remote_dodge_direction
				remote_dodge_direction = Vector2.ZERO
				_host_apply_input(
					remote_peer_id, remote_move, remote_yaw,
					remote_jump, remote_stance_toggle, remote_dodge, remote_dodge_dir,
					remote_guard_held, delta
				)
			if local_attack_queued:
				local_attack_queued = false
				_host_try_start_attack(local_id)
			if remote_attack_queued:
				remote_attack_queued = false
				if remote_peer_id != 0:
					_host_try_start_attack(remote_peer_id)
			if local_skill2_queued:
				local_skill2_queued = false
				_host_try_start_skill2(local_id)
			if remote_skill2_queued:
				remote_skill2_queued = false
				if remote_peer_id != 0:
					_host_try_start_skill2(remote_peer_id)
		else:
			jump_pressed = false
			stance_toggle_pressed = false
			remote_jump_pressed = false
			remote_stance_toggle_pressed = false
			local_attack_queued = false
			remote_attack_queued = false
			local_skill2_queued = false
			remote_skill2_queued = false
			local_dodge_queued = false
			local_dodge_direction = Vector2.ZERO
			remote_dodge_queued = false
			remote_dodge_direction = Vector2.ZERO
		_host_update_attacks(delta)
		_host_update_slot2_actions(delta)
		_host_update_projectiles(delta)
		_host_advance_rounds(delta)
		snapshot_accumulator += delta
		if snapshot_accumulator >= SNAPSHOT_INTERVAL:
			snapshot_accumulator = 0.0
			_broadcast_snapshot()
	elif role == "client":
		network.submit_input({
			"move": _get_local_world_move(),
			"yaw": _get_local_yaw(),
			"guard_held": _is_local_guard_held()
		})


func _process(delta: float) -> void:
	if role == "client":
		var was_in_hitstop := client_hitstop_timer > 0.0
		client_hitstop_timer = maxf(client_hitstop_timer - delta, 0.0)
		if was_in_hitstop and client_hitstop_timer <= 0.0 and net_log:
			print("MATCH hitstop_end role=client t=%.3f" % [
				Time.get_ticks_msec() / 1000.0
			])
		if client_hitstop_timer <= 0.0:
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
			for peer_id in player_states:
				var state: Dictionary = player_states[peer_id]
				var attack: Dictionary = state.attack
				if (
					(
						str(attack.get("mode", "")) == "blade_combo"
						or str(attack.get("mode", "")) == "staff_cast"
					)
					and str(attack.get("phase", "idle")) != "idle"
				):
					attack.phase_elapsed = minf(
						float(attack.phase_elapsed) + delta,
						float(attack.phase_duration)
					)
				var slot2: Dictionary = state.get("slot2", {})
				if (
					not slot2.is_empty()
					and str(slot2.get("phase", "idle")) != "idle"
					and float(slot2.get("phase_duration", 0.0)) > 0.0
				):
					slot2.phase_elapsed = minf(
						float(slot2.get("phase_elapsed", 0.0)) + delta,
						float(slot2.get("phase_duration", 0.0))
					)
			for projectile_id in remote_projectiles:
				var projectile: Dictionary = remote_projectiles[projectile_id]
				var position: Vector3 = projectile.get("position", Vector3.ZERO)
				var velocity: Vector3 = projectile.get("velocity", Vector3.ZERO)
				projectile.position = position + velocity * delta

	for peer_id in player_visuals:
		_update_weapon_visual(peer_id)
		_update_guard_visual(peer_id)

	_update_combat_feedback(delta)
	_sync_projectile_visuals()
	_update_showcase_ai(delta)
	_update_camera(delta)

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
			_stop_hit_sounds()
			network.leave()
			_finish_auto_quit()
			return

	if net_log:
		log_accumulator += delta
		if log_accumulator >= 0.5:
			log_accumulator = 0.0
			_log_state()


func _update_showcase_ai(delta: float) -> void:
	if not auto_showcase or (role != "host" and role != "client"):
		return
	if not players.has(local_id) or not player_states.has(local_id):
		return
	var state: Dictionary = player_states[local_id]
	showcase_attack_accum += delta
	showcase_q_retry_cooldown = maxf(0.0, showcase_q_retry_cooldown - delta)
	showcase_guard_cooldown = maxf(0.0, showcase_guard_cooldown - delta)
	if showcase_guard_timer > 0.0:
		showcase_guard_timer = maxf(showcase_guard_timer - delta, 0.0)
		if showcase_guard_timer <= 0.0:
			showcase_guard_held = false

	var opponent_id := _get_opponent_id()
	var has_opponent := (
		opponent_id != 0
		and players.has(opponent_id)
		and player_states.has(opponent_id)
	)
	if has_opponent:
		camera_yaw = wrapf(
			lerp_angle(
				camera_yaw,
				_get_local_yaw(),
				clampf(delta * 3.0, 0.0, 1.0)
			),
			-PI,
			PI
		)
	if (
		not has_opponent
		or round_over
		or match_over
		or float(state.get("health", 0.0)) <= 0.0
	):
		showcase_guard_held = false
		showcase_guard_timer = 0.0
		showcase_guard_pending = false
		return

	var disabled := (
		float(state.get("stun_timer", 0.0)) > 0.0
		or float(state.get("knockup_timer", 0.0)) > 0.0
		or _is_player_dodging(state)
	)
	if disabled:
		showcase_guard_held = false
		showcase_guard_timer = 0.0
		showcase_guard_pending = false
		return

	var attack: Dictionary = state.get("attack", {})
	var slot2: Dictionary = state.get("slot2", {})
	var attack_phase := str(attack.get("phase", "idle"))
	var slot2_phase := str(slot2.get("phase", "idle")) if not slot2.is_empty() else "idle"
	var attack_idle := attack_phase == "idle"
	var slot2_idle := slot2_phase == "idle"
	var guard := _guard_state(state)
	var guard_active := bool(guard.get("active", false))
	var character_id := str(state.get("character_id", ""))
	var on_ground := bool(state.get("on_ground", false))
	var opponent_distance := _showcase_opponent_distance()
	var stamina := float(state.get("stamina", 0.0))

	# Red takes the second-cast hold window as a backstep, which also charges Moonlight.
	if character_id == CHARACTER_CLIENT:
		if attack_phase == "hold":
			if not showcase_hold_seen:
				showcase_hold_seen = true
				showcase_cast_sequence += 1
				if showcase_cast_sequence % 2 == 0:
					_request_jump()
		else:
			showcase_hold_seen = false

	if (
		not guard_active
		and showcase_guard_timer <= 0.0
		and showcase_guard_cooldown <= 0.0
		and not showcase_guard_pending
		and on_ground
		and stamina > 1.4
	):
		if (
			_showcase_incoming_projectile_threat(character_id)
			or opponent_distance <= 4.0
		):
			showcase_guard_pending = true

	if showcase_guard_pending:
		if attack_idle and slot2_idle and on_ground and stamina > 1.4:
			showcase_guard_held = true
			showcase_guard_timer = 0.38
			showcase_guard_cooldown = 4.5
			showcase_guard_pending = false
		return

	if showcase_guard_held or showcase_guard_timer > 0.0 or guard_active:
		return

	# Prefer slot 2 whenever both active slots are free; Red saves the sweep for close range.
	if (
		not slot2.is_empty()
		and float(slot2.get("cooldown", 0.0)) <= 0.0
		and attack_idle
		and slot2_idle
		and not bool(state.get("weapon_away", false))
	):
		var can_q := true
		if character_id == CHARACTER_CLIENT and opponent_distance > 2.6:
			can_q = false
		if can_q and showcase_q_retry_cooldown <= 0.0:
			_request_skill2()
			showcase_q_retry_cooldown = 0.55
			showcase_attack_accum = 0.0
			return

	if showcase_attack_accum >= 0.68:
		showcase_attack_accum = 0.0
		_request_attack()


func _showcase_opponent_distance() -> float:
	var opponent_id := _get_opponent_id()
	if (
		opponent_id == 0
		or not players.has(local_id)
		or not players.has(opponent_id)
	):
		return 999.0
	var local_player: Node3D = players[local_id]
	var opponent: Node3D = players[opponent_id]
	return Vector2(
		opponent.position.x - local_player.position.x,
		opponent.position.z - local_player.position.z
	).length()


func _showcase_incoming_projectile_threat(character_id: String) -> bool:
	if not players.has(local_id):
		return false
	var source: Dictionary = {}
	if role == "host":
		source = host_projectiles
	elif role == "client":
		source = remote_projectiles
	else:
		return false
	var local_player: Node3D = players[local_id]
	for projectile_id in source:
		var projectile: Dictionary = source[projectile_id]
		if int(projectile.get("owner", 0)) == local_id:
			continue
		if character_id == CHARACTER_HOST and str(projectile.get("kind", "orb")) != "orb":
			continue
		var projectile_position: Vector3 = projectile.get("position", Vector3.ZERO)
		var horizontal := Vector2(
			projectile_position.x - local_player.position.x,
			projectile_position.z - local_player.position.z
		)
		if horizontal.length() > 1.8:
			continue
		var to_local := Vector3(
			local_player.position.x - projectile_position.x,
			0.0,
			local_player.position.z - projectile_position.z
		)
		var velocity: Vector3 = projectile.get("velocity", Vector3.ZERO)
		if velocity.length_squared() > 0.0001 and velocity.dot(to_local) < 0.0:
			continue
		return true
	return false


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


func _update_camera(delta: float) -> void:
	if camera == null:
		return
	camera_shake_timer = maxf(camera_shake_timer - delta, 0.0)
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
		if camera_shake_timer > 0.0:
			camera_shake_elapsed += delta
			var weight := camera_shake_timer / CAMERA_SHAKE_DURATION
			var amount := camera_shake_strength * weight
			var right := camera.global_transform.basis.x
			var up := camera.global_transform.basis.y
			camera.global_position += (
				right * (sin(camera_shake_elapsed * 163.0) * amount)
				+ up * (sin(camera_shake_elapsed * 211.0) * amount * 0.6)
			)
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


func _run_blue_test(scenario: String) -> void:
	if role != "host":
		return
	auto_duel = false
	_blade_log("TEST_BLUE scenario=%s begin" % scenario)
	await get_tree().create_timer(0.35).timeout
	match scenario:
		"combo":
			_request_attack()
			await get_tree().create_timer(0.12).timeout
			_request_attack()
			await get_tree().create_timer(0.22).timeout
			_request_attack()
			await get_tree().create_timer(1.0).timeout
		"timeout":
			_request_attack()
			await get_tree().create_timer(1.0).timeout
		"air-block":
			jump_pressed = true
			await get_tree().create_timer(0.15).timeout
			_request_attack()
			await get_tree().create_timer(0.85).timeout
		"air-spin":
			jump_pressed = true
			await get_tree().create_timer(0.12).timeout
			stance_toggle_pressed = true
			await get_tree().create_timer(0.10).timeout
			_request_attack()
			await get_tree().create_timer(1.0).timeout
		"jump-attack":
			_request_attack()
			await get_tree().create_timer(0.25).timeout
			jump_pressed = true
			await get_tree().create_timer(0.80).timeout
		"lunge":
			_request_attack()
			await get_tree().create_timer(0.30).timeout
			await get_tree().create_timer(0.70).timeout
		"move-attack":
			_request_attack()
			await get_tree().create_timer(0.25).timeout
			var move_before: Vector3 = players[local_id].position
			has_test_input = true
			test_input = Vector2(0.0, -1.0)
			await get_tree().create_timer(0.20).timeout
			var move_after: Vector3 = players[local_id].position
			_blade_log("TEST_BLUE move-attack movement delta=(%.2f,%.2f,%.2f)" % [
				move_after.x - move_before.x,
				move_after.y - move_before.y,
				move_after.z - move_before.z
			])
			has_test_input = false
			test_input = Vector2.ZERO
			await get_tree().create_timer(0.50).timeout
		"knockup":
			camera_yaw = -PI / 2.0
			has_test_input = true
			test_input = Vector2(1.0, 0.0)
			await get_tree().create_timer(0.45).timeout
			test_input = Vector2.ZERO
			has_test_input = false
			await get_tree().create_timer(0.08).timeout
			_request_attack()
			await get_tree().create_timer(0.12).timeout
			_request_attack()
			await get_tree().create_timer(0.22).timeout
			_request_attack()
			var waited := 0.0
			while waited < 1.0:
				await get_tree().create_timer(0.02).timeout
				waited += 0.02
				var target: Dictionary = player_states.get(remote_peer_id, {})
				if not target.is_empty() and float(target.get("knockup_timer", 0.0)) > 0.0:
					break
			_blade_log("TEST_BLUE knockup lock injection begin")
			for index in 12:
				var target: Dictionary = player_states.get(remote_peer_id, {})
				if target.is_empty() or float(target.get("knockup_timer", 0.0)) <= 0.15:
					break
				remote_attack_queued = true
				remote_jump_pressed = true
				remote_stance_toggle_pressed = true
				await get_tree().create_timer(0.03).timeout
			_blade_log("TEST_BLUE knockup lock injection end")
			await get_tree().create_timer(1.0).timeout
		"reflect":
			jump_pressed = true
			await get_tree().create_timer(0.12).timeout
			stance_toggle_pressed = true
			await get_tree().create_timer(0.10).timeout
			_request_attack()
			await get_tree().create_timer(1.2).timeout
		"spin-range":
			camera_yaw = -PI / 2.0
			has_test_input = true
			test_input = Vector2(1.0, 0.0)
			await get_tree().create_timer(0.42).timeout
			has_test_input = false
			test_input = Vector2.ZERO
			await get_tree().create_timer(0.05).timeout
			jump_pressed = true
			await get_tree().create_timer(0.12).timeout
			stance_toggle_pressed = true
			await get_tree().create_timer(0.10).timeout
			_request_attack()
			await get_tree().create_timer(1.20).timeout
			var spin_target: Dictionary = player_states.get(remote_peer_id, {})
			_blade_log("TEST_BLUE spin-range target_hp=%.0f crouch=%s" % [
				float(spin_target.get("health", -1.0)),
				str(spin_target.get("crouching", false))
			])
		"crouch-orb":
			stance_toggle_pressed = true
			await get_tree().create_timer(1.20).timeout
		"jump-orb":
			jump_pressed = true
			await get_tree().create_timer(1.20).timeout
		"tuck-orb":
			jump_pressed = true
			await get_tree().create_timer(0.12).timeout
			stance_toggle_pressed = true
			await get_tree().create_timer(1.08).timeout
		"dodge":
			has_test_input = true
			test_input = Vector2(0.0, 1.0)
			var dodge1_before: Vector3 = players[local_id].position
			_request_dodge()
			has_test_input = false
			test_input = Vector2.ZERO
			await get_tree().create_timer(0.25).timeout
			var dodge1_after: Vector3 = players[local_id].position
			var dodge_state1: Dictionary = player_states.get(local_id, {})
			_blade_log("TEST_BLUE dodge1 delta=(%.2f,%.2f,%.2f) stamina=%.2f" % [
				dodge1_after.x - dodge1_before.x,
				dodge1_after.y - dodge1_before.y,
				dodge1_after.z - dodge1_before.z,
				float(dodge_state1.get("stamina", 0.0))
			])
			await get_tree().create_timer(1.00).timeout
			var dodge_state_regen: Dictionary = player_states.get(local_id, {})
			_blade_log("TEST_BLUE dodge_regen stamina=%.2f" % [
				float(dodge_state_regen.get("stamina", 0.0))
			])
			has_test_input = true
			test_input = Vector2(1.0, 0.0)
			var dodge2_before: Vector3 = players[local_id].position
			_request_dodge()
			has_test_input = false
			test_input = Vector2.ZERO
			await get_tree().create_timer(0.25).timeout
			var dodge2_after: Vector3 = players[local_id].position
			var dodge_state2: Dictionary = player_states.get(local_id, {})
			_blade_log("TEST_BLUE dodge2 delta=(%.2f,%.2f,%.2f) stamina=%.2f" % [
				dodge2_after.x - dodge2_before.x,
				dodge2_after.y - dodge2_before.y,
				dodge2_after.z - dodge2_before.z,
				float(dodge_state2.get("stamina", 0.0))
			])
			has_test_input = true
			test_input = Vector2(0.0, 1.0)
			_request_dodge()
			has_test_input = false
			test_input = Vector2.ZERO
			await get_tree().create_timer(0.10).timeout
			var dodge_state3: Dictionary = player_states.get(local_id, {})
			_blade_log("TEST_BLUE dodge3 stamina=%.2f dodge_timer=%.2f" % [
				float(dodge_state3.get("stamina", 0.0)),
				float(dodge_state3.get("dodge_timer", 0.0))
			])
		"dodge-orb":
			await get_tree().create_timer(0.40).timeout
			has_test_input = true
			test_input = Vector2(1.0, 0.0)
			_request_dodge()
			has_test_input = false
			test_input = Vector2.ZERO
			await get_tree().create_timer(0.90).timeout
			var dodge_state: Dictionary = player_states.get(local_id, {})
			_blade_log("TEST_BLUE dodge-orb hp=%.0f stamina=%.2f" % [
				float(dodge_state.get("health", 0.0)),
				float(dodge_state.get("stamina", 0.0))
			])
		"boomerang":
			camera_yaw = -PI / 2.0
			_request_skill2()
			await get_tree().create_timer(0.20).timeout
			_request_attack()
			await get_tree().create_timer(0.05).timeout
			var lock_state: Dictionary = player_states.get(local_id, {})
			var lock_slot2: Dictionary = lock_state.get("slot2", {})
			_blade_log("TEST_BLUE boomerang lock-check attack_phase=%s slot2_phase=%s away=%s cooldown=%.2f" % [
				str(lock_state.get("attack", {}).get("phase", "?")),
				str(lock_slot2.get("phase", "?")),
				str(lock_state.get("weapon_away", false)),
				float(lock_slot2.get("cooldown", 0.0))
			])
			await get_tree().create_timer(0.85).timeout
		"close":
			camera_yaw = -PI / 2.0
			has_test_input = true
			test_input = Vector2(1.0, 0.0)
			await get_tree().create_timer(0.40).timeout
			has_test_input = false
			test_input = Vector2.ZERO
			await get_tree().create_timer(1.20).timeout
		"guard-orb":
			camera_yaw = -PI / 2.0
			test_guard_override = true
			test_guard_held = true
			await get_tree().create_timer(1.25).timeout
			var guarded_state: Dictionary = player_states.get(local_id, {})
			var guarded_guard := _guard_state(guarded_state)
			_blade_log("TEST_BLUE guard-orb hp=%.1f stun=%.2f guard=%s hit=%.2f stamina=%.2f" % [
				float(guarded_state.get("health", 0.0)),
				float(guarded_state.get("stun_timer", 0.0)),
				str(bool(guarded_guard.get("active", false))),
				float(guarded_guard.get("hit_timer", 0.0)),
				float(guarded_state.get("stamina", 0.0))
			])
			test_guard_held = false
			test_guard_override = false
			await get_tree().create_timer(0.25).timeout
		"guard-parry":
			camera_yaw = -PI / 2.0
			test_guard_override = true
			test_guard_held = false
			var detect_wait := 0.0
			var guard_started := false
			while detect_wait < 1.8:
				await get_tree().create_timer(0.01).timeout
				detect_wait += 0.01
				if _host_has_incoming_orb(local_id, 1.8):
					test_guard_held = true
					guard_started = true
					break
			await get_tree().create_timer(0.45).timeout
			var parry_state: Dictionary = player_states.get(local_id, {})
			var parry_guard := _guard_state(parry_state)
			var parry_target: Dictionary = player_states.get(remote_peer_id, {})
			var parry_passive := _passive_state(parry_state)
			_blade_log("TEST_BLUE guard-parry started=%s hp=%.1f stun=%.2f guard=%s parry_timer=%.2f target_stun=%.2f passive=%d/%.2f stamina=%.2f" % [
				str(guard_started),
				float(parry_state.get("health", 0.0)),
				float(parry_state.get("stun_timer", 0.0)),
				str(bool(parry_guard.get("active", false))),
				float(parry_guard.get("parry_timer", 0.0)),
				float(parry_target.get("stun_timer", 0.0)),
				int(parry_passive.get("stacks", 0)),
				float(parry_passive.get("timer", 0.0)),
				float(parry_state.get("stamina", 0.0))
			])
			test_guard_held = false
			test_guard_override = false
			await get_tree().create_timer(0.25).timeout
		"guard-break":
			camera_yaw = -PI / 2.0
			var break_state: Dictionary = player_states.get(local_id, {})
			break_state.stamina = 1.5
			test_guard_override = true
			test_guard_held = true
			await get_tree().create_timer(0.10).timeout
			var break_guard := _guard_state(break_state)
			_blade_log("TEST_BLUE guard-break start active=%s stamina=%.2f" % [
				str(bool(break_guard.get("active", false))),
				float(break_state.get("stamina", 0.0))
			])
			var break_wait := 0.0
			while break_wait < 1.8:
				await get_tree().create_timer(0.02).timeout
				break_wait += 0.02
				break_guard = _guard_state(break_state)
				if (
					not bool(break_guard.get("active", false))
					and float(break_state.get("stun_timer", 0.0)) > 0.0
				):
					break
			_blade_log("TEST_BLUE guard-break result active=%s stamina=%.2f stun=%.2f suppressed=%s waited=%.2f" % [
				str(bool(break_guard.get("active", false))),
				float(break_state.get("stamina", 0.0)),
				float(break_state.get("stun_timer", 0.0)),
				str(bool(break_state.get("guard_suppressed", false))),
				break_wait
			])
			test_guard_held = false
			test_guard_override = false
			await get_tree().create_timer(0.25).timeout
		"reflect-guard":
			camera_yaw = -PI / 2.0
			var synth_wait := 0.0
			var synth_spawned := false
			while synth_wait < 1.6:
				await get_tree().create_timer(0.02).timeout
				synth_wait += 0.02
				var synth_target: Dictionary = player_states.get(remote_peer_id, {})
				var synth_guard := _guard_state(synth_target)
				if (
					bool(synth_guard.get("active", false))
					and float(synth_guard.get("elapsed", 0.0)) <= 0.16
				):
					_host_spawn_test_orb_toward(remote_peer_id, local_id, 1.2)
					synth_spawned = true
					break
			await get_tree().create_timer(0.55).timeout
			var synth_host: Dictionary = player_states.get(local_id, {})
			var synth_red_guard := _guard_state(
				player_states.get(remote_peer_id, {})
			)
			_blade_log("TEST_BLUE reflect-guard spawned=%s hp=%.1f stun=%.2f red_guard=%s red_hp=%.1f" % [
				str(synth_spawned),
				float(synth_host.get("health", 0.0)),
				float(synth_host.get("stun_timer", 0.0)),
				str(bool(synth_red_guard.get("active", false))),
				float(player_states.get(remote_peer_id, {}).get("health", 0.0))
			])
			await get_tree().create_timer(0.40).timeout
		"guard-back":
			camera_yaw = PI / 2.0
			test_guard_override = true
			test_guard_held = true
			await get_tree().create_timer(0.75).timeout
			var back_state: Dictionary = player_states.get(local_id, {})
			var back_guard := _guard_state(back_state)
			_blade_log("TEST_BLUE guard-back hp=%.1f stun=%.2f guard=%s stamina=%.2f" % [
				float(back_state.get("health", 0.0)),
				float(back_state.get("stun_timer", 0.0)),
				str(bool(back_guard.get("active", false))),
				float(back_state.get("stamina", 0.0))
			])
			test_guard_held = false
			test_guard_override = false
			await get_tree().create_timer(0.25).timeout
		"wind-speed":
			camera_yaw = -PI / 2.0
			_request_skill2()
			await get_tree().create_timer(0.95).timeout
			var speed_state: Dictionary = player_states.get(local_id, {})
			var speed_slot2: Dictionary = speed_state.get("slot2", {})
			var speed_passive := _passive_state(speed_state)
			var cooldown_before := float(speed_slot2.get("cooldown", 0.0))
			var move_before: Vector3 = players[local_id].position
			has_test_input = true
			test_input = Vector2(0.0, 1.0)
			await get_tree().create_timer(0.25).timeout
			has_test_input = false
			test_input = Vector2.ZERO
			var move_after: Vector3 = players[local_id].position
			var cooldown_after := float(speed_slot2.get("cooldown", 0.0))
			_blade_log("TEST_BLUE wind-speed stacks=%d move=(%.2f,%.2f) speed=%.2f cooldown_delta=%.2f" % [
				int(speed_passive.get("stacks", 0)),
				move_after.x - move_before.x,
				move_after.z - move_before.z,
				Vector2(move_after.x - move_before.x, move_after.z - move_before.z).length() / 0.25,
				cooldown_before - cooldown_after
			])
			await get_tree().create_timer(0.20).timeout
		_:
			_blade_log("TEST_BLUE unknown scenario=%s" % scenario)
	await get_tree().create_timer(0.05).timeout
	_print_blue_test_summary(scenario)


func _host_has_incoming_orb(target_id: int, max_distance: float) -> bool:
	if not players.has(target_id):
		return false
	var target: Node3D = players[target_id]
	for projectile_id in host_projectiles:
		var projectile: Dictionary = host_projectiles[projectile_id]
		if str(projectile.get("kind", "")) != "orb":
			continue
		if int(projectile.get("owner", 0)) == target_id:
			continue
		var projectile_position: Vector3 = projectile.get("position", Vector3.ZERO)
		var horizontal := Vector2(
			projectile_position.x - target.position.x,
			projectile_position.z - target.position.z
		)
		if horizontal.length() > max_distance:
			continue
		var to_target := Vector3(
			target.position.x - projectile_position.x,
			0.0,
			target.position.z - projectile_position.z
		)
		var velocity: Vector3 = projectile.get("velocity", Vector3.ZERO)
		if velocity.dot(to_target) > 0.0:
			return true
	return false


## Test-only helper: spawn an orb owned by owner_id that approaches target_id
## from the target's front. Used by the reflect-guard scenario to exercise the
## red moon-mirror guard's projectile reflection without a second caster.
func _host_spawn_test_orb_toward(target_id: int, owner_id: int, distance: float) -> void:
	if (
		not players.has(target_id)
		or not player_states.has(target_id)
		or not players.has(owner_id)
		or not player_states.has(owner_id)
	):
		return
	var target_state: Dictionary = player_states[target_id]
	var target_player: Node3D = players[target_id]
	var target_attack: Dictionary = target_state.get("attack", {})
	var projectile_config := _staff_projectile_config(target_attack)
	if projectile_config.is_empty():
		return
	var facing := Vector3(-sin(target_player.rotation.y), 0.0, -cos(target_player.rotation.y))
	var speed := maxf(float(projectile_config.get("speed", 14.0)), 0.01)
	var radius := maxf(float(projectile_config.get("radius", 0.12)), 0.01)
	var lifetime := maxf(float(projectile_config.get("lifetime", 2.0)), 0.05)
	var on_hit: Dictionary = {}
	var on_hit_value: Variant = projectile_config.get("on_hit", {})
	if on_hit_value is Dictionary:
		on_hit = (on_hit_value as Dictionary).duplicate(true)
	var projectile_id := next_projectile_id
	next_projectile_id += 1
	var origin := target_player.position + facing * distance + Vector3(0.0, 1.2, 0.0)
	host_projectiles[projectile_id] = {
		"id": projectile_id,
		"kind": "orb",
		"owner": owner_id,
		"position": origin,
		"velocity": -facing * speed,
		"radius": radius,
		"age": 0.0,
		"lifetime": lifetime,
		"damage": float(projectile_config.get("damage", 12.0)),
		"on_hit": on_hit,
		"empowered": false,
		"caster_stance": "standing",
		"color": _projectile_color(
			projectile_config.get("color", null), Color(1.0, 0.35, 0.12)
		),
		"emission_energy": maxf(float(projectile_config.get("emission_energy", 0.0)), 0.0)
	}
	_projectile_log("test_spawn id=%d owner=%d target=%d distance=%.2f speed=%.1f" % [
		projectile_id, owner_id, target_id, distance, speed
	])


func _print_blue_test_summary(scenario: String) -> void:
	var state: Dictionary = player_states.get(local_id, {})
	var attack: Dictionary = state.get("attack", {})
	var slot2: Dictionary = state.get("slot2", {})
	var guard := _guard_state(state)
	var passive := _passive_state(state)
	var player_value: Variant = players.get(local_id)
	var pos := Vector3.ZERO
	if player_value is Node3D:
		pos = (player_value as Node3D).position
	var target_state: Dictionary = player_states.get(remote_peer_id, {})
	var target_health := -1.0
	var target_crouching := false
	if not target_state.is_empty():
		target_health = float(target_state.get("health", -1.0))
		target_crouching = bool(target_state.get("crouching", false))
	print("TEST_BLUE scenario=%s action=%s stage=%d phase=%s elapsed=%.3f duration=%.3f cooldown=%.2f buffered=%s pos=(%.2f,%.2f,%.2f) crouch=%s tuck=%s ground=%s stamina=%.2f dodge=%.2f target_hp=%.0f target_crouch=%s hp=%.1f stun=%.2f knockup=%.2f slot2=%s/%s cd2=%.2f away=%s guard=%s passive=%d/%.2f" % [
		scenario,
		str(attack.get("action", "?")),
		int(attack.get("stage", 0)) + 1,
		str(attack.get("phase", "?")),
		float(attack.get("phase_elapsed", 0.0)),
		float(attack.get("phase_duration", 0.0)),
		float(attack.get("cooldown", 0.0)),
		str(attack.get("input_buffered", false)),
		pos.x, pos.y, pos.z,
		str(state.get("crouching", false)),
		str(state.get("tucking", false)),
		str(state.get("on_ground", false)),
		float(state.get("stamina", 0.0)),
		float(state.get("dodge_timer", 0.0)),
		target_health,
		str(target_crouching),
		float(state.get("health", 0.0)),
		float(state.get("stun_timer", 0.0)),
		float(state.get("knockup_timer", 0.0)),
		str(slot2.get("action", "?")),
		str(slot2.get("phase", "?")),
		float(slot2.get("cooldown", 0.0)),
		str(state.get("weapon_away", false)),
		str(bool(guard.get("active", false))),
		int(passive.get("stacks", 0)),
		float(passive.get("timer", 0.0))
	])


func _run_red_test(scenario: String) -> void:
	if role != "client":
		return
	auto_duel = false
	print("TEST_RED scenario=%s begin" % scenario)
	match scenario:
		"orb":
			camera_yaw = PI / 2.0
			await get_tree().create_timer(0.35).timeout
			network.submit_attack()
			await get_tree().create_timer(1.0).timeout
		"orb-air":
			camera_yaw = PI / 2.0
			await get_tree().create_timer(0.15).timeout
			network.submit_attack()
			await get_tree().create_timer(0.90).timeout
		"dash":
			await get_tree().create_timer(0.35).timeout
			network.submit_attack()
			await get_tree().create_timer(0.45).timeout
			network.submit_jump()
			await get_tree().create_timer(0.80).timeout
		"dash-buffer":
			await get_tree().create_timer(0.35).timeout
			network.submit_attack()
			await get_tree().create_timer(0.10).timeout
			network.submit_jump()
			await get_tree().create_timer(0.80).timeout
		"late-jump":
			await get_tree().create_timer(0.35).timeout
			network.submit_attack()
			await get_tree().create_timer(1.0).timeout
			network.submit_jump()
			await get_tree().create_timer(0.80).timeout
		"air-cast":
			camera_yaw = PI / 2.0
			await get_tree().create_timer(0.35).timeout
			network.submit_jump()
			await get_tree().create_timer(0.10).timeout
			network.submit_attack()
			await get_tree().create_timer(0.80).timeout
		"move-cast":
			await get_tree().create_timer(0.35).timeout
			network.submit_attack()
			var cast_wait := 0.0
			while cast_wait < 0.40:
				await get_tree().create_timer(0.02).timeout
				cast_wait += 0.02
				var local_state: Dictionary = player_states.get(local_id, {})
				var local_attack: Dictionary = local_state.get("attack", {})
				if str(local_attack.get("phase", "idle")) != "idle":
					break
			has_test_input = true
			test_input = Vector2(0.0, 1.0)
			var move_before: Vector3 = players[local_id].position
			await get_tree().create_timer(0.20).timeout
			var move_after: Vector3 = players[local_id].position
			print("TEST_RED move-cast movement delta=(%.2f,%.2f,%.2f)" % [
				move_after.x - move_before.x,
				move_after.y - move_before.y,
				move_after.z - move_before.z
			])
			has_test_input = false
			test_input = Vector2.ZERO
			await get_tree().create_timer(0.60).timeout
		"dodge":
			await get_tree().create_timer(0.35).timeout
			var dodge_before: Vector3 = players[local_id].position
			network.submit_dodge(Vector2(1.0, 0.0))
			await get_tree().create_timer(0.25).timeout
			var dodge_after: Vector3 = players[local_id].position
			var dodge_state: Dictionary = player_states.get(local_id, {})
			print("TEST_RED dodge movement delta=(%.2f,%.2f,%.2f) stamina=%.2f" % [
				dodge_after.x - dodge_before.x,
				dodge_after.y - dodge_before.y,
				dodge_after.z - dodge_before.z,
				float(dodge_state.get("stamina", 0.0))
			])
			await get_tree().create_timer(1.00).timeout
			var dodge_state_regen: Dictionary = player_states.get(local_id, {})
			print("TEST_RED dodge_regen stamina=%.2f" % [
				float(dodge_state_regen.get("stamina", 0.0))
			])
		"reflect-shot":
			camera_yaw = PI / 2.0
			await get_tree().create_timer(0.40).timeout
			network.submit_attack()
			await get_tree().create_timer(1.30).timeout
		"guard":
			camera_yaw = PI / 2.0
			test_guard_override = true
			test_guard_held = true
			await get_tree().create_timer(1.25).timeout
			var held_state: Dictionary = player_states.get(local_id, {})
			var held_guard := _guard_state(held_state)
			print("TEST_RED guard active=%s elapsed=%.2f hit=%.2f parry=%.2f stamina=%.2f hp=%.1f" % [
				str(bool(held_guard.get("active", false))),
				float(held_guard.get("elapsed", 0.0)),
				float(held_guard.get("hit_timer", 0.0)),
				float(held_guard.get("parry_timer", 0.0)),
				float(held_state.get("stamina", 0.0)),
				float(held_state.get("health", 0.0))
			])
			test_guard_held = false
			test_guard_override = false
			await get_tree().create_timer(0.25).timeout
		"guard-late":
			camera_yaw = PI / 2.0
			await get_tree().create_timer(0.50).timeout
			test_guard_override = true
			test_guard_held = true
			await get_tree().create_timer(1.50).timeout
			var late_state: Dictionary = player_states.get(local_id, {})
			var late_guard := _guard_state(late_state)
			print("TEST_RED guard-late active=%s elapsed=%.2f stamina=%.2f hp=%.1f" % [
				str(bool(late_guard.get("active", false))),
				float(late_guard.get("elapsed", 0.0)),
				float(late_state.get("stamina", 0.0)),
				float(late_state.get("health", 0.0))
			])
			test_guard_held = false
			test_guard_override = false
			await get_tree().create_timer(0.25).timeout
		"sweep":
			camera_yaw = PI / 2.0
			await get_tree().create_timer(0.95).timeout
			network.submit_skill2()
			await get_tree().create_timer(0.80).timeout
		"empowered":
			camera_yaw = PI / 2.0
			await get_tree().create_timer(0.35).timeout
			network.submit_attack()
			await get_tree().create_timer(0.45).timeout
			network.submit_jump()
			var charge_wait := 0.0
			while charge_wait < 1.0:
				await get_tree().create_timer(0.02).timeout
				charge_wait += 0.02
				var charge_state: Dictionary = player_states.get(local_id, {})
				var charge_passive := _passive_state(charge_state)
				if float(charge_passive.get("timer", 0.0)) > 0.0:
					var charge_attack: Dictionary = charge_state.get("attack", {})
					print("TEST_RED empowered charge timer=%.2f attack=%s/%s cooldown=%.2f" % [
						float(charge_passive.get("timer", 0.0)),
						str(charge_attack.get("action", "?")),
						str(charge_attack.get("phase", "?")),
						float(charge_attack.get("cooldown", 0.0))
					])
					break
			network.submit_attack()
			await get_tree().create_timer(0.85).timeout
		_:
			print("TEST_RED unknown scenario=%s" % scenario)
	await get_tree().create_timer(0.05).timeout
	_print_red_test_summary(scenario)


func _print_red_test_summary(scenario: String) -> void:
	var state: Dictionary = player_states.get(local_id, {})
	var attack: Dictionary = state.get("attack", {})
	var slot2: Dictionary = state.get("slot2", {})
	var guard := _guard_state(state)
	var passive := _passive_state(state)
	var player_value: Variant = players.get(local_id)
	var pos := Vector3.ZERO
	if player_value is Node3D:
		pos = (player_value as Node3D).position
	print("TEST_RED scenario=%s attack=%s/%s pos=(%.2f,%.2f,%.2f) stun=%.2f knockup=%.2f projectiles=%d stamina=%.2f crouch=%s tuck=%s ground=%s hp=%.1f slot2=%s/%s cd2=%.2f guard=%s passive=%d/%.2f" % [
		scenario,
		str(attack.get("action", "?")),
		str(attack.get("phase", "?")),
		pos.x, pos.y, pos.z,
		float(state.get("stun_timer", 0.0)),
		float(state.get("knockup_timer", 0.0)),
		remote_projectiles.size(),
		float(state.get("stamina", 0.0)),
		str(state.get("crouching", false)),
		str(state.get("tucking", false)),
		str(state.get("on_ground", false)),
		float(state.get("health", 0.0)),
		str(slot2.get("action", "?")),
		str(slot2.get("phase", "?")),
		float(slot2.get("cooldown", 0.0)),
		str(bool(guard.get("active", false))),
		int(passive.get("stacks", 0)),
		float(passive.get("timer", 0.0))
	])
