class_name Mirror
extends MeshInstance3D
## A real mirror. A second camera stands where your eye would be on the other side
## of the glass and films the room, and the mirror shows that film.
##
## It only runs while you are close and in front of it, because it draws the room twice.

## Things on this layer are seen by mirrors but not by your own eyes.
const ONLY_MIRRORS := 8
const REACH := 11.0
const PIXELS_PER_METER: Array[float] = [110.0, 200.0, 320.0]

var size := Vector2(4.0, 2.0)

var _view: SubViewport
var _camera: Camera3D
var _is_on := false


func _ready() -> void:
	var sheet := QuadMesh.new()
	sheet.size = size
	mesh = sheet
	layers = EnterableBuilding.INDOOR_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view = SubViewport.new()
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.positional_shadow_atlas_size = 0
	add_child(_view)
	_camera = Camera3D.new()
	_camera.cull_mask = 0xFFFFF
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_camera)
	_camera.current = true

	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture = _view.get_texture()
	glass.albedo_color = Color(0.93, 0.96, 0.95)
	# The film was made from the other side, so left and right are swapped.
	glass.uv1_scale = Vector3(-1.0, 1.0, 1.0)
	glass.uv1_offset = Vector3(1.0, 0.0, 0.0)
	material_override = glass


func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	# Measured from the middle of the mirror. +Z points out of the glass.
	var spot := global_transform.affine_inverse() * eye.get_global_transform_interpolated().origin
	var should_be_on := spot.z > 0.05 and spot.length() < REACH and eye.is_position_in_frustum(global_position) \
		or spot.z > 0.05 and spot.length() < 4.0
	if should_be_on != _is_on:
		_is_on = should_be_on
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _is_on else SubViewport.UPDATE_DISABLED
	if not _is_on:
		return
	var graphics := get_tree().get_first_node_in_group("graphics") as Graphics
	var level := graphics.level if graphics else 1
	var pixels := Vector2i(size * PIXELS_PER_METER[level])
	if _view.size != pixels:
		_view.size = pixels
	# The camera looks out through the mirror as if it were a window. A lopsided view
	# (a "frustum") makes the edges of its picture fit the edges of the glass exactly.
	var behind := Vector3(spot.x, spot.y, -spot.z)
	_camera.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), behind)
	_camera.set_frustum(size.y, Vector2(spot.x, -spot.y), spot.z, spot.z + 16.0)
