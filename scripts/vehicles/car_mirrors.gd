class_name CarMirrors
extends Node3D
## The rear-view mirror and both side mirrors of the car you drive.
##
## One small camera at the back window films the road behind, and each mirror shows its
## own part of that film. It only runs while you look through the driver's eyes, and
## only every second frame, because it draws the street a second time.

const PIXELS: Array[Vector2i] = [Vector2i(256, 80), Vector2i(512, 160), Vector2i(768, 240)]
const FARTHEST := 90.0

var is_on := false

var _view: SubViewport
var _camera: Camera3D
var _glasses: Array[MeshInstance3D] = []
var _frame := 0


## "shape" tells where the mirrors are. Its front is +X and ours is +Z.
func setup(shape: CarShape) -> void:
	_view = SubViewport.new()
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.positional_shadow_atlas_size = 0
	add_child(_view)
	_camera = Camera3D.new()
	_camera.fov = 76.0
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.far = FARTHEST
	_camera.cull_mask &= ~Mirror.ONLY_MIRRORS
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.add_child(_camera)
	_camera.current = true
	_camera.set_meta("z", shape.back - 0.05)
	_camera.set_meta("y", shape.type.roof[2][1] - 0.15)
	_add_glass(Vector3(0.0, 1.20 + shape.type.seat_lift, 0.3815), Vector2(0.255, 0.060), 0.18, 0.82)
	for side: float in [-1.0, 1.0]:
		var spot := shape.get_mirror(side)
		var from := 0.0 if side < 0.0 else 0.62
		_add_glass(Vector3(-spot.z, spot.y, spot.x - 0.049), Vector2(0.165, 0.095), from, from + 0.38)


## A piece of the film, from "left" to "right", as the driver sees it.
func _add_glass(spot: Vector3, size: Vector2, left: float, right: float) -> void:
	var sheet := QuadMesh.new()
	sheet.size = size
	var glass := MeshInstance3D.new()
	glass.mesh = sheet
	glass.position = spot
	glass.rotation.y = PI
	glass.visible = false
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _view.get_texture()
	material.albedo_color = Color(0.9, 0.94, 0.96)
	# The camera looks back, so its left is the driver's right.
	material.uv1_scale = Vector3(left - right, 1.0, 1.0)
	material.uv1_offset = Vector3(1.0 - left, 0.0, 0.0)
	glass.material_override = material
	add_child(glass)
	_glasses.append(glass)


func _process(_delta: float) -> void:
	var rig := get_viewport().get_camera_3d().get_parent() as CameraRig
	var wanted := is_on and rig != null and rig.first_person
	if wanted != _glasses[0].visible:
		for glass in _glasses:
			glass.visible = wanted
	if not wanted:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_frame += 1
	if _frame % 2:
		return
	var graphics := get_tree().get_first_node_in_group("graphics") as Graphics
	var pixels := PIXELS[graphics.level if graphics else 1]
	if _view.size != pixels:
		_view.size = pixels
	_camera.global_transform = (get_parent() as Node3D).get_global_transform_interpolated() \
		* Transform3D(Basis.IDENTITY, Vector3(0.0, _camera.get_meta("y"), _camera.get_meta("z")))
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
