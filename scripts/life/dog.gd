class_name Dog
extends Node3D
## A dog that trots next to someone, sniffs, wags its tail and barks.
##
## The model has a skeleton but no movements, so this script swings the legs.
## In a trot, a front leg and the opposite back leg always move together.

const STEP_LENGTH := {"dog_beagle": 0.52, "dog_germanshepard": 0.95}
const VOICE := {"dog_beagle": 1.25, "dog_germanshepard": 0.85}
const FASTEST := 5.0

var breed := "dog_beagle"

var _skeleton: Skeleton3D
var _bones := {}
var _friend: Node3D
var _offset := Vector3.ZERO
var _speed := 0.0
var _step := 0.0
var _joy := 0.0                ## Seconds of extra wagging left.
var _barks := 0
var _bark_wait := 0.0
var _mouth := 0.0
var _sniff := 0.0
var _next_sniff := randf_range(2.0, 6.0)
var _leash: MeshInstance3D
var _holder: Person


func _ready() -> void:
	var body: Node3D = (load("res://assets/people/%s.glb" % breed) as PackedScene).instantiate()
	body.rotation.y = PI # Models face +Z, and forward is -Z in Godot.
	add_child(body)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	var prefix := "beagle " if breed == "dog_beagle" else "dog "
	for bone in _skeleton.get_bone_count():
		_bones[_skeleton.get_bone_name(bone).trim_prefix(prefix).replace(" ", "")] = bone
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 70.0
		mesh.layers = 1 | EnterableBuilding.INDOOR_LAYER


## Stays at a place next to someone, measured from where they look.
func follow(friend: Node3D, offset: Vector3) -> void:
	_friend = friend
	_offset = offset


func stop_following() -> void:
	_friend = null


func add_leash(holder: Person) -> void:
	_holder = holder
	var kit := MeshKit.new()
	kit.bar("cloth", Vector3.ZERO, Vector3(0, 0, -1), 0.006, 0.006, 5, Color(0.75, 0.12, 0.12))
	_leash = kit.make_node("Leash")
	_leash.top_level = true
	_leash.visibility_range_end = 30.0
	add_child(_leash)


func bark(times: int) -> void:
	_barks = times


func be_happy(seconds: float) -> void:
	_joy = seconds
	bark(1)


func _process(delta: float) -> void:
	_move(delta)
	_think(delta)
	_pose()
	if _leash and is_instance_valid(_holder):
		_draw_leash()


func _move(delta: float) -> void:
	var goal_speed := 0.0
	if is_instance_valid(_friend):
		var facing := _friend.global_basis
		if _friend is Person:
			facing = (_friend as Person).get_model().global_basis
		elif _friend is Player:
			facing = (_friend as Player).get_model().global_basis
		var goal := _friend.global_position + facing.orthonormalized() * _offset
		var way := goal - global_position
		var height := way.y
		way.y = 0.0
		if way.length() > (0.25 if _speed > 0.1 else 0.55):
			goal_speed = minf(way.length() * 2.6, FASTEST)
			var turn := atan2(-way.x, -way.z)
			global_rotation.y = lerp_angle(global_rotation.y, turn, 1.0 - exp(-7.0 * delta))
		global_position.y = move_toward(global_position.y, global_position.y + height, 1.5 * delta)
	_speed = move_toward(_speed, goal_speed, 9.0 * delta)
	global_position += -global_basis.z * _speed * delta
	_step = fposmod(_step + _speed * delta / STEP_LENGTH[breed], 1.0)


func _think(delta: float) -> void:
	_joy -= delta
	_bark_wait -= delta
	if _barks > 0 and _bark_wait <= 0.0:
		_barks -= 1
		_bark_wait = randf_range(0.34, 0.6)
		_mouth = 1.0
		Sounds.play("bark", self, global_position + Vector3.UP * 0.4, -5.0, 40.0, VOICE[breed])
	_mouth = move_toward(_mouth, 0.12 if _speed > 0.5 or _joy > 0.0 else 0.0, 5.0 * delta)
	_next_sniff -= delta
	if _next_sniff < -2.5 or _speed > 0.4:
		_next_sniff = randf_range(3.0, 9.0)
	_sniff = move_toward(_sniff, 1.0 if _next_sniff < 0.0 and _speed < 0.4 else 0.0, 2.0 * delta)


func _pose() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	var stride := clampf(_speed / 1.4, 0.0, 1.0)
	var reach := (0.34 + 0.12 * clampf(_speed / 3.0, 0.0, 1.0)) * stride
	_swing("LUpperArm", "LForearm", _step, reach, 0.75 * stride)
	_swing("RUpperArm", "RForearm", _step + 0.5, reach, 0.75 * stride)
	_swing("LThigh", "LCalf", _step + 0.5, reach, -0.65 * stride)
	_swing("RThigh", "RCalf", _step, reach, -0.65 * stride)
	_skeleton.set_bone_pose_position(_bones["Pelvis"], _skeleton.get_bone_rest(_bones["Pelvis"]).origin
		+ Vector3(0, 0, absf(sin(_step * TAU)) * 0.012 * stride))
	# Wagging goes from side to side, and joy makes it a blur.
	var wag := sin(time * (19.0 if _joy > 0.0 else 8.5)) * (0.65 if _joy > 0.0 else 0.28)
	_turn("Tail", Vector3.UP, wag)
	_turn("Tail1", Vector3.UP, wag * 0.6)
	_turn("Neck", Vector3.BACK, _sniff * -0.75 + sin(time * 0.7) * 0.05)
	_turn("Neck2", Vector3.BACK, _sniff * -0.35)
	_turn("Head", Vector3.UP, sin(time * 0.53) * 0.25 * (1.0 - _sniff))
	_turn("XtraMouth", Vector3.BACK, 0.45 * _mouth)
	var flap := sin(_step * TAU * 2.0) * 0.16 * stride
	_turn("EarL", Vector3.UP, flap)
	_turn("EarR", Vector3.UP, -flap)


func _swing(upper: String, lower: String, phase: float, reach: float, fold: float) -> void:
	var a := phase * TAU
	_turn(upper, Vector3.BACK, sin(a) * reach)
	# The leg folds while it swings forward, so the paw clears the ground.
	_turn(lower, Vector3.BACK, maxf(cos(a), 0.0) * fold)


func _turn(bone: String, axis: Vector3, angle: float) -> void:
	var id: int = _bones.get(bone, -1)
	if id >= 0:
		_skeleton.set_bone_pose_rotation(id, _skeleton.get_bone_rest(id).basis.get_rotation_quaternion() * Quaternion(axis, angle))


func _draw_leash() -> void:
	var hand := _holder.get_model().get_hand("R")
	var neck := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones["Neck1"]).origin
	var way := neck - hand
	if way.length() > 0.05:
		_leash.global_transform = Transform3D(Basis.looking_at(way.normalized()).scaled_local(Vector3(1, 1, way.length())), hand)
