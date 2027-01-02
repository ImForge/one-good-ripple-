class_name Hands
extends SkeletonModifier3D
## Makes hands and feet reach for things: a steering wheel, a pedal, a cup.
##
## It runs after the movement, and only bends the arm or leg that holds something.
## Shoulder, elbow and hand make a triangle whose three sides we know, and school
## geometry (the law of cosines) gives the angle in the elbow.

const LIMBS := {
	left_hand = ["Bip01 L UpperArm", "Bip01 L Forearm", "Bip01 L Hand"],
	right_hand = ["Bip01 R UpperArm", "Bip01 R Forearm", "Bip01 R Hand"],
	left_foot = ["Bip01 L Thigh", "Bip01 L Calf", "Bip01 L Foot"],
	right_foot = ["Bip01 R Thigh", "Bip01 R Calf", "Bip01 R Foot"],
}

const FINGER_BEND := deg_to_rad(52.0)
const THUMB_BEND := deg_to_rad(22.0)

## Leans the upper body forward, in radians. The head stays up.
var bend := 0.0

## Turns the upper body back to the front while the legs walk somewhere else, in radians.
var twist := 0.0:
	set(value):
		twist = value
		active = active or value != 0.0
## How much the arms hold up the fists instead of swinging, from 0 to 1.
var fists := 0.0

## Makes the head tiny, for looking through these eyes.
var hide_head := false:
	set(value):
		hide_head = value
		active = true

## A hit throws the upper body around for a moment. x bends it back, y twists it.
var _flinch := Vector2.ZERO
var _fist_pose := {}
var _holds := {}
var _reaches := {}             ## limb: [where, seconds so far, seconds in all].


## "where" is measured from "thing", so the hand follows when the thing moves.
## "knee" is the way the knee or elbow should point, or zero to leave that alone.
func hold(limb: String, thing: Node3D, where: Vector3, strength := 1.0, knee := Vector3.ZERO) -> void:
	active = true
	_holds[limb] = [thing, where, strength, limb.ends_with("hand"), knee]


## Reaches out for something and comes back, like taking a can from a shelf.
func reach_once(limb: String, where: Vector3, seconds := 0.7) -> void:
	_reaches[limb] = [where, 0.0, seconds]
	active = true


func is_busy() -> bool:
	return not _reaches.is_empty() or hide_head or bend != 0.0 or twist != 0.0 or fists > 0.0 or _flinch != Vector2.ZERO or not _holds.is_empty()


func flinch(back: float, twist: float) -> void:
	_flinch = Vector2(back, twist)
	active = true


## "pose" says how each bone of the arms is turned.
func raise_fists(pose: Dictionary, wanted: float, delta: float) -> void:
	_fist_pose = pose
	fists = move_toward(fists, wanted, 6.0 * delta)
	active = active or fists > 0.0


func let_go(limb := "") -> void:
	if limb.is_empty():
		_holds.clear()
	else:
		_holds.erase(limb)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if bend != 0.0:
		_turn(skeleton, "Bip01 Spine", bend * 0.6)
		_turn(skeleton, "Bip01 Spine2", bend * 0.4)
		_turn(skeleton, "Bip01 Neck", -bend * 0.8)
	if twist != 0.0:
		_turn(skeleton, "Bip01 Spine", 0.0, -twist * 0.5)
		_turn(skeleton, "Bip01 Spine1", 0.0, -twist * 0.3)
		_turn(skeleton, "Bip01 Spine2", 0.0, -twist * 0.2)
	if fists > 0.0:
		for bone: String in _fist_pose:
			var id := skeleton.find_bone(bone)
			skeleton.set_bone_pose_rotation(id, skeleton.get_bone_pose_rotation(id).slerp(_fist_pose[bone], smoothstep(0.0, 1.0, fists)))
	if _flinch != Vector2.ZERO:
		_turn(skeleton, "Bip01 Spine1", -_flinch.x * 0.5, _flinch.y * 0.5)
		_turn(skeleton, "Bip01 Spine2", -_flinch.x * 0.3, _flinch.y * 0.3)
		_turn(skeleton, "Bip01 Head", -_flinch.x * 0.7, _flinch.y * 0.7)
		_flinch = _flinch.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
		if _flinch.length() < 0.01:
			_flinch = Vector2.ZERO
	if hide_head:
		skeleton.set_bone_pose_scale(skeleton.find_bone("Bip01 Head"), Vector3.ONE * 0.001)
	for limb: String in _reaches.keys():
		var reach: Array = _reaches[limb]
		reach[1] += delta
		if reach[1] >= reach[2]:
			_reaches.erase(limb)
			continue
		_reach(skeleton, LIMBS[limb], skeleton.global_transform.affine_inverse() * (reach[0] as Vector3), sin(reach[1] / reach[2] * PI), Vector3.ZERO)
	for limb: String in _holds:
		if not is_instance_valid(_holds[limb][0]) or not (_holds[limb][0] as Node3D).is_inside_tree():
			continue
		var thing: Node3D = _holds[limb][0]
		var goal := skeleton.global_transform.affine_inverse() * (thing.global_transform * (_holds[limb][1] as Vector3))
		_reach(skeleton, LIMBS[limb], goal, _holds[limb][2], _holds[limb][4])
		if _holds[limb][3]:
			_make_fist(skeleton, "L" if limb == "left_hand" else "R", _holds[limb][2])


func _reach(skeleton: Skeleton3D, names: Array, goal: Vector3, strength: float, knee: Vector3) -> void:
	var upper := skeleton.find_bone(names[0])
	var lower := skeleton.find_bone(names[1])
	var end := skeleton.find_bone(names[2])
	var root := skeleton.get_bone_global_pose(upper).origin
	var joint := skeleton.get_bone_global_pose(lower).origin
	var tip := skeleton.get_bone_global_pose(end).origin
	goal = tip.lerp(goal, strength)
	var a := root.distance_to(joint)
	var b := joint.distance_to(tip)
	var reach := goal - root
	var c := clampf(reach.length(), absf(a - b) + 0.01, a + b - 0.005)
	reach = reach.normalized()
	# The elbow or knee keeps pointing the way it already did.
	var side := (joint - root) - reach * (joint - root).dot(reach)
	if knee != Vector3.ZERO:
		side = knee - reach * knee.dot(reach)
	if side.length() < 0.01:
		side = Vector3.DOWN - reach * Vector3.DOWN.dot(reach)
	var along := (a * a + c * c - b * b) / (2.0 * c)
	var new_joint := root + reach * along + side.normalized() * sqrt(maxf(a * a - along * along, 0.0))
	_aim(skeleton, upper, joint - root, new_joint - root)
	var bent := skeleton.get_bone_global_pose(end).origin - new_joint
	_aim(skeleton, lower, bent, root + reach * c - new_joint)


func _aim(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from.normalized(), to.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


## People face +Z in their own skeleton, so turning around X bends them forward.
func _turn(skeleton: Skeleton3D, bone_name: String, angle: float, twist := 0.0) -> void:
	var bone := skeleton.find_bone(bone_name)
	var pose := skeleton.get_bone_global_pose(bone)
	var spot := pose.origin
	pose.basis = Basis(Vector3.UP, twist) * Basis(Vector3.RIGHT, angle) * pose.basis
	pose.origin = spot
	skeleton.set_bone_global_pose(bone, pose)


## Closes the fingers around whatever the hand holds. Finger0 is the thumb.
func _make_fist(skeleton: Skeleton3D, side: String, strength: float) -> void:
	for finger in 5:
		for part: String in ["", "1", "2"]:
			var bone := skeleton.find_bone("Bip01 %s Finger%d%s" % [side, finger, part])
			if bone >= 0:
				var angle := THUMB_BEND if finger == 0 else FINGER_BEND
				var bent := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, angle)
				skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(bent, strength))
