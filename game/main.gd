extends Node3D

## Boot placeholder for the Open Arena Framework project.
## This scene proves the Godot project runs. Combat and networking are not here yet.

const ARENA_SIZE := 20.0


func _ready() -> void:
	_setup_environment()
	_setup_camera_and_light()
	_setup_greybox()
	_setup_overlay()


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
	camera.position = Vector3(0.0, 5.0, 9.0)
	add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	light.shadow_enabled = true
	add_child(light)


func _setup_greybox() -> void:
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.16, 0.18, 0.23)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(ARENA_SIZE, ARENA_SIZE)
	var floor := MeshInstance3D.new()
	floor.name = "GreyboxFloor"
	floor.mesh = floor_mesh
	floor.material_override = floor_material
	add_child(floor)

	var cover_material := StandardMaterial3D.new()
	cover_material.albedo_color = Color(0.30, 0.34, 0.44)
	_add_box(Vector3(-3.0, 0.75, 0.0), Vector3(1.5, 1.5, 1.5), cover_material)
	_add_box(Vector3(3.0, 0.75, 0.0), Vector3(1.5, 1.5, 1.5), cover_material)


func _add_box(position: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	var box := MeshInstance3D.new()
	box.name = "GreyboxCover"
	box.mesh = box_mesh
	box.material_override = material
	box.position = position
	add_child(box)


func _setup_overlay() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var label := Label.new()
	label.text = "OPEN ARENA FRAMEWORK\nGreybox 1v1 prototype coming next"
	label.position = Vector2(32.0, 32.0)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.86, 0.90, 1.0))
	canvas.add_child(label)
