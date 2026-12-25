class_name Bird
extends Node3D
## A sparrow or a pigeon. It hops around, pecks, and flies off when you come close.

const FLY_SPEED := 6.5

var is_pigeon := false
var home := Vector3.ZERO
var is_flying := false

var _skeleton: Skeleton3D
var _bones := {}
var _goal := Vector3.ZERO
var _from := Vector3.ZERO
var _way := 0.0                ## 0 is the start of a flight and 1 is the landing.
var _hop := 0.0
var _peck := 0.0
var _next := randf_range(0.2, 2.0)

static var _pigeon_paint: StandardMaterial3D


func _ready() -> void:
	var body: Node3D = (load("res://assets/people/bird_sparrow.glb") as PackedScene).instantiate()
	body.rotation.y = PI
	body.scale = Vector3.ONE * (1.9 if is_pigeon else 1.0)
	add_child(body)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	for bone in _skeleton.get_bone_count():
		_bones[_skeleton.get_bone_name(bone).trim_prefix("sparrow ").replace(" ", "")] = bone
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 45.0
		if is_pigeon:
			mesh.material_override = _get_pigeon_paint(mesh.get_active_material(0))


## The same bird, but gray. New York would not be complete without them.
static func _get_pigeon_paint(sparrow: BaseMaterial3D) -> StandardMaterial3D:
	if _pigeon_paint == null:
		var image := sparrow.albedo_texture.get_image()
		image.decompress()
		image.clear_mipmaps()
		image.adjust_bcs(1.05, 0.9, 0.08)
		image.generate_mipmaps()
		_pigeon_paint = StandardMaterial3D.new()
		_pigeon_paint.albedo_texture = ImageTexture.create_from_image(image)
		_pigeon_paint.albedo_color = Color(0.86, 0.92, 1.05)
		_pigeon_paint.roughness = 0.8
	return _pigeon_paint


func fly_to(where: Vector3) -> void:
	_from = global_position
	_goal = where
	_way = 0.0
	is_flying = true


func _process(delta: float) -> void:
	if is_flying:
		_fly(delta)
	else:
		_stroll(delta)


func _fly(delta: float) -> void:
	var distance := maxf(_from.distance_to(_goal), 1.0)
	_way += delta * FLY_SPEED / distance
	if _way >= 1.0:
		is_flying = false
		home = _goal
		global_position = _goal
		rotation.x = 0.0
		_spread(0.0, 0.0)
		return
	var before := global_position
	global_position = _from.lerp(_goal, _way) + Vector3.UP * sin(_way * PI) * minf(distance * 0.30, 6.0)
	var move := global_position - before
	if move.length() > 0.0001:
		rotation = Vector3(atan2(move.y, Vector2(move.x, move.z).length()) * 0.7, atan2(-move.x, -move.z), 0.0)
	_spread(1.0, sin(Time.get_ticks_msec() / 1000.0 * (34.0 if is_pigeon else 55.0)))


## Little hops, never far from home, and a peck at every crumb.
func _stroll(delta: float) -> void:
	_next -= delta
	_hop = move_toward(_hop, 0.0, delta * 5.0)
	_peck = move_toward(_peck, 0.0, delta * 3.0)
	if _next <= 0.0:
		_next = randf_range(0.25, 1.6)
		if randf() < 0.5:
			_peck = 1.0
		else:
			var way := home - global_position
			var angle := atan2(-way.x, -way.z) if way.length() > 0.8 else rotation.y + randf_range(-1.2, 1.2)
			rotation.y = angle
			_hop = 1.0
	if _hop > 0.0:
		global_position += -global_basis.z * delta * 0.55
	global_position.y = home.y + sin(_hop * PI) * 0.035
	rotation.x = -sin(_peck * PI) * 0.75


func _spread(open: float, flap: float) -> void:
	for side: String in ["L", "R"]:
		var way := 1.0 if side == "L" else -1.0
		_turn(side + "UpperArm", Vector3.UP, way * open * flap * 0.9)
		_turn(side + "Forearm", Vector3.BACK, open * 2.1)
		_turn(side + "Hand", Vector3.BACK, open * -1.6)


func _turn(bone: String, axis: Vector3, angle: float) -> void:
	var id: int = _bones.get(bone, -1)
	if id >= 0:
		_skeleton.set_bone_pose_rotation(id, _skeleton.get_bone_rest(id).basis.get_rotation_quaternion() * Quaternion(axis, angle))
