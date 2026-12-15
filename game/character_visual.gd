class_name CharacterVisual
extends Node3D

## Runtime wrapper for a data-described character model.
##
## The visual package stays in its authored T-pose; this wrapper applies a
## static base pose, attaches independent weapon/scabbard GLBs to bones, and
## exposes the skeleton for the future animation layer. The 180-degree yaw
## implements the documented asset-to-game facing correction without baking
## it into any GLB.

const MODEL_FORWARD_YAW_DEGREES := 180.0

var model: Node3D
var skeleton: Skeleton3D
var attachments: Dictionary = {}
var body_meshes: Array[MeshInstance3D] = []


func load_visuals(visuals: Dictionary, flash_material: StandardMaterial3D) -> bool:
	var model_path := str(visuals.get("model", ""))
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		return false
	var packed_value: Variant = load(model_path)
	if not (packed_value is PackedScene):
		return false
	var instance := (packed_value as PackedScene).instantiate() as Node3D
	if instance == null:
		return false
	model = instance
	add_child(instance)

	skeleton = _find_skeleton(instance)
	if skeleton == null:
		_free_loaded_model()
		return false

	rotation_degrees.y = MODEL_FORWARD_YAW_DEGREES

	# Collect the body meshes before attachments are added, so a hit flash does
	# not spill onto a scabbard or a projectile-like prop.
	for node in instance.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null:
			continue
		body_meshes.append(mesh_instance)
		if flash_material != null:
			mesh_instance.material_overlay = flash_material

	_apply_base_pose(visuals.get("base_pose", []))
	_build_attachments(visuals.get("attachments", {}))
	return true


func get_attachment(attachment_id: String) -> Node3D:
	return attachments.get(attachment_id) as Node3D


func get_skeleton() -> Skeleton3D:
	return skeleton


## Temporary pre-animation bridge for the old capsule crouch / air-tuck body
## bounds. Ground crouch and air tuck become a vertical scale plus a lift so
## the model still occupies the same gameplay volume until real clips exist.
func set_body_bounds(body_bottom: float, body_top: float, standing_height: float) -> void:
	var safe_height := maxf(standing_height, 0.05)
	var ratio := clampf((body_top - body_bottom) / safe_height, 0.0, 1.0)
	scale = Vector3(1.0, ratio, 1.0)
	position = Vector3(0.0, body_bottom, 0.0)


func _apply_base_pose(entries: Variant) -> void:
	if skeleton == null or not (entries is Array):
		return
	skeleton.reset_bone_poses()
	for entry_value in entries:
		if not (entry_value is Dictionary):
			continue
		var entry: Dictionary = entry_value
		var bone_index := skeleton.find_bone(str(entry.get("bone", "")))
		if bone_index < 0:
			continue
		var axis := _to_vector3(entry.get("axis", [1.0, 0.0, 0.0]))
		if axis.length_squared() < 0.000001:
			continue
		var rest_rotation := skeleton.get_bone_rest(bone_index).basis.get_rotation_quaternion()
		var delta := Quaternion(axis.normalized(), deg_to_rad(float(entry.get("degrees", 0.0))))
		skeleton.set_bone_pose_rotation(bone_index, rest_rotation * delta)


func _build_attachments(entries: Variant) -> void:
	if not (entries is Dictionary):
		return
	var attachment_data: Dictionary = entries
	for attachment_id_value in attachment_data.keys():
		var attachment_id := str(attachment_id_value)
		var entry_value: Variant = attachment_data[attachment_id_value]
		if not (entry_value is Dictionary):
			continue
		var entry: Dictionary = entry_value
		var bone_name := str(entry.get("bone", ""))
		if skeleton.find_bone(bone_name) < 0:
			push_warning("Character visual attachment '%s' references missing bone '%s'" % [attachment_id, bone_name])
			continue
		var attachment_path := str(entry.get("model", ""))
		if attachment_path.is_empty() or not ResourceLoader.exists(attachment_path):
			push_warning("Character visual attachment '%s' is missing model '%s'" % [attachment_id, attachment_path])
			continue
		var packed_value: Variant = load(attachment_path)
		if not (packed_value is PackedScene):
			continue
		var weapon := (packed_value as PackedScene).instantiate() as Node3D
		if weapon == null:
			continue

		var attachment := BoneAttachment3D.new()
		attachment.name = "%sAttachment" % attachment_id
		attachment.bone_name = bone_name
		skeleton.add_child(attachment)
		weapon.name = attachment_id
		attachment.add_child(weapon)
		weapon.transform = Transform3D(
			_rotation_from_degrees(_to_vector3(entry.get("rotation_degrees", [0.0, 0.0, 0.0]))),
			_to_vector3(entry.get("position", [0.0, 0.0, 0.0]))
		)
		attachments[attachment_id] = weapon


func _rotation_from_degrees(degrees: Vector3) -> Basis:
	# Documented convention: R_x * R_y * R_z, in degrees.
	return (
		Basis(Vector3.RIGHT, deg_to_rad(degrees.x))
		* Basis(Vector3.UP, deg_to_rad(degrees.y))
		* Basis(Vector3.BACK, deg_to_rad(degrees.z))
	)


func _to_vector3(value: Variant) -> Vector3:
	if value is Array:
		var channels: Array = value
		if channels.size() >= 3:
			return Vector3(float(channels[0]), float(channels[1]), float(channels[2]))
	return Vector3.ZERO


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _free_loaded_model() -> void:
	if model != null:
		model.queue_free()
	model = null
	skeleton = null
	body_meshes.clear()
	attachments.clear()
