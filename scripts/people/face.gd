class_name Face
extends SkeletonModifier3D
## Makes a face feel alive: it blinks, the jaw moves with the voice, and the head
## turns to whoever this person is looking at.
##
## A SkeletonModifier3D runs right after the movement was shown, so we only add a
## little on top of it.

const HEAD_LIMIT := deg_to_rad(65.0)
const TURN_SPEED := 5.0
const JAW_OPEN := deg_to_rad(8.0)
const LID_REST := 0.17            ## Nobody walks around with wide open eyes.
const LID_CLOSED := 0.011        ## How far an eyelid slides down, in meters.

## Look at this. null looks straight ahead.
var target: Node3D
## The voice we move our mouth to, if any.
var voice: AudioStreamPlayer3D

var _head := -1
var _neck := -1
var _jaw := -1
var _lids: Array[int] = []
var _turn := Vector2.ZERO        ## How far the head is turned now: sideways, up.
var _next_blink := randf_range(0.5, 5.0)
var _mouth := 0.0
var _talk_time := randf() * 10.0


func _ready() -> void:
	var skeleton := get_skeleton()
	_head = skeleton.find_bone("Bip01 Head")
	_neck = skeleton.find_bone("Bip01 Neck")
	_jaw = skeleton.find_bone("Bip01 MJaw")
	for side: String in ["L", "R"]:
		_lids.append(skeleton.find_bone("Bip01 %sEyeBlinkTop" % side))


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	_turn_head(skeleton, delta)
	_blink(skeleton, delta)
	_talk(skeleton, delta)


func _turn_head(skeleton: Skeleton3D, delta: float) -> void:
	var goal := Vector2.ZERO
	if is_instance_valid(target):
		var eyes := skeleton.global_transform * skeleton.get_bone_global_pose(_head).origin + Vector3.UP * 0.1
		var there := target.global_position + Vector3.UP * 1.62
		# In the skeleton's own space, the person looks toward +Z.
		var offset := skeleton.global_basis.inverse() * (there - eyes)
		var sideways := atan2(offset.x, offset.z)
		# Someone behind you? Nobody has an owl's neck.
		if absf(sideways) < deg_to_rad(110.0):
			goal.x = clampf(sideways, -HEAD_LIMIT, HEAD_LIMIT)
			goal.y = clampf(atan2(offset.y, Vector2(offset.x, offset.z).length()), -0.5, 0.5)
	_turn = _turn.lerp(goal, 1.0 - exp(-TURN_SPEED * delta))
	if _turn.length() < 0.005:
		return
	# The neck takes a third of the turn and the head the rest.
	for part: Vector2 in [Vector2(_neck, 0.35), Vector2(_head, 0.65)]:
		var bone := int(part.x)
		var pose := skeleton.get_bone_global_pose(bone)
		var turn := Basis(Vector3.UP, _turn.x * part.y) * Basis(Vector3.RIGHT, -_turn.y * part.y)
		pose.basis = turn * pose.basis
		skeleton.set_bone_global_pose(bone, pose)


func _blink(skeleton: Skeleton3D, delta: float) -> void:
	_next_blink -= delta
	if _next_blink < -0.16:
		_next_blink = randf_range(1.8, 6.0)
	# Down and up again within 0.16 seconds.
	var closed := sin(clampf(-_next_blink / 0.16, 0.0, 1.0) * PI)
	closed = lerpf(LID_REST, 1.0, closed)
	for lid in _lids:
		# A head bone points up along its own X, so less X slides the lid down.
		skeleton.set_bone_pose_position(lid, skeleton.get_bone_rest(lid).origin + Vector3(-LID_CLOSED * closed, 0.0, 0.0))


func _talk(skeleton: Skeleton3D, delta: float) -> void:
	var goal := 0.0
	if is_instance_valid(voice) and voice.playing:
		# Speech opens and closes the mouth about four times a second, never evenly.
		_talk_time += delta
		goal = clampf(0.5 + 0.35 * sin(_talk_time * 23.0) + 0.35 * sin(_talk_time * 37.0 + 1.0), 0.05, 1.0)
	_mouth = lerpf(_mouth, goal, 1.0 - exp(-22.0 * delta))
	var rest := skeleton.get_bone_rest(_jaw)
	skeleton.set_bone_pose_rotation(_jaw, rest.basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, _mouth * JAW_OPEN))

