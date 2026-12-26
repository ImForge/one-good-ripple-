extends SceneTree
## Puts movements recorded from real people onto our characters.
##
## The recordings come from the Carnegie Mellon Motion Capture Database, free for any
## use (http://mocap.cs.cmu.edu), as .bvh files from github.com/una-dinosauria/cmu-mocap.
##
##   python3 tools/people/download_motions.py .motions
##   godot --headless -s tools/people/build_motions.gd -- .motions
##
## Their skeleton and ours have other proportions, so we never copy positions. For
## every bone we look at how far it turned since the T-pose, and turn ours as much.

## name: [recording, from, to, options], in seconds.
##   loop    makes the end flow into the start. The best end is found near "to".
##   steps   one cycle takes exactly one second, with a foot landing at LAND. So all
##           walks and runs are in step, and the game can blend between them.
##   face    this moment decides which way is forward: where the "aim" bone points,
##           or else the hips.
##   stay    the hips stay over one spot, for falling and getting up.
##   ground  something always touches the ground.
##   air     nothing does: the game itself moves the body up and down.
##   swing   arms and legs swing this much farther, which turns a run into a sprint.
##   speed   plays it faster.
const CLIPS := {
	pace_walk = ["104_02", 2.6, 3.7, {steps = true}],
	pace_jog = ["16_35", 0.25, 0.98, {steps = true}],
	pace_run = ["09_05", 0.22, 0.87, {steps = true}],
	pace_sprint = ["09_05", 0.22, 0.87, {steps = true, swing = 1.3}],
	pace_sneak = ["136_09", 4.6, 6.1, {steps = true}],
	pace_drunk = ["91_09", 9.0, 10.4, {steps = true}],
	pace_dribble = ["06_03", 2.0, 3.2, {steps = true}],
	stop = ["127_17", 0.25, 1.3, {face = 1.2, stay = true, ground = true}],
	jump = ["16_01", 1.0, 1.42, {face = 1.0, stay = true, air = true}],
	land = ["16_01", 1.52, 2.1, {face = 1.9, stay = true, ground = true}],
	leap = ["127_25", 0.46, 1.16, {face = 0.8, stay = true, air = true}],
	guard = ["13_17", 6.3, 7.5, {loop = true, face = 5.22, aim = "RightHand", stay = true, fists = true}],
	punch_left = ["14_01", 4.80, 5.32, {face = 5.1, aim = "LeftHand", stay = true, fists = true, hit = 5.08}],
	punch_right = ["13_17", 1.72, 2.55, {face = 2.02, aim = "RightHand", stay = true, fists = true, hit = 2.0}],
	punch_heavy = ["13_17", 4.80, 5.85, {face = 5.22, aim = "RightHand", stay = true, fists = true, hit = 5.2}],
	kick = ["141_14", 1.80, 2.40, {face = 2.17, aim = "RightFoot", stay = true, fists = true, hit = 2.15}],
	fall_back = ["90_18", 0.62, 2.1, {face = 0.62, stay = true, ground = true}],
	lie = ["90_18", 2.1, 3.0, {loop = true, face = 0.62, stay = true, ground = true}],
	get_up = ["140_08", 0.9, 5.6, {face = 5.5, stay = true, ground = true, speed = 1.55}],
	cower = ["79_73", 1.6, 5.2, {loop = true, face = 0.5, stay = true}],
	lift = ["26_10", 1.0, 3.6, {face = 0.4, stay = true, ground = true, speed = 1.7}],
	dribble = ["06_15", 0.0, 1.2, {loop = true, face = 0.3, stay = true}],
	shoot = ["124_05", 2.3, 4.6, {face = 3.4, stay = true, hit = 3.5}],
	defend = ["102_27", 0.35, 1.3, {loop = true, face = 0.7, stay = true}],
	throw_ball = ["143_20", 3.2, 4.4, {face = 3.0, stay = true, hit = 3.95}],
}
const MAP := {
	"Bip01": "Hips", "Bip01 Pelvis": "Hips", "Bip01 Spine": "LowerBack", "Bip01 Spine1": "Spine", "Bip01 Spine2": "Spine1",
	"Bip01 Neck": "Neck", "Bip01 Head": "Head",
	"Bip01 L Clavicle": "LeftShoulder", "Bip01 L UpperArm": "LeftArm", "Bip01 L Forearm": "LeftForeArm", "Bip01 L Hand": "LeftHand",
	"Bip01 R Clavicle": "RightShoulder", "Bip01 R UpperArm": "RightArm", "Bip01 R Forearm": "RightForeArm", "Bip01 R Hand": "RightHand",
	"Bip01 L Thigh": "LeftUpLeg", "Bip01 L Calf": "LeftLeg", "Bip01 L Foot": "LeftFoot", "Bip01 L Toe0": "LeftToeBase",
	"Bip01 R Thigh": "RightUpLeg", "Bip01 R Calf": "RightLeg", "Bip01 R Foot": "RightFoot", "Bip01 R Toe0": "RightToeBase",
}
## In the T-pose these point from the first bone to the second in both skeletons.
const LIMBS := {
	"Bip01 L UpperArm": "Bip01 L Forearm", "Bip01 L Forearm": "Bip01 L Hand",
	"Bip01 R UpperArm": "Bip01 R Forearm", "Bip01 R Forearm": "Bip01 R Hand",
	"Bip01 L Thigh": "Bip01 L Calf", "Bip01 L Calf": "Bip01 L Foot",
	"Bip01 R Thigh": "Bip01 R Calf", "Bip01 R Calf": "Bip01 R Foot",
}
const FPS := 30.0
const LAND := 0.28 ## Where in a cycle the left foot lands. The older walks do the same.

class Recording:
	var names: PackedStringArray
	var parents: PackedInt32Array
	var offsets: Array[Vector3] = []
	var channels: Array[PackedStringArray] = []
	var frames: Array[PackedFloat64Array] = []
	var frame_time := 0.0

	## Where every bone is at a moment, and which way it is turned.
	func get_pose(frame: int) -> Array[Transform3D]:
		var pose: Array[Transform3D] = []
		var numbers := frames[clampi(frame, 0, frames.size() - 1)]
		var at := 0
		for i in names.size():
			var turn := Basis.IDENTITY
			var spot := offsets[i]
			for channel in channels[i]:
				var value := numbers[at]
				at += 1
				match channel:
					"Xposition": spot.x = value
					"Yposition": spot.y = value
					"Zposition": spot.z = value
					"Xrotation": turn *= Basis(Vector3.RIGHT, deg_to_rad(value))
					"Yrotation": turn *= Basis(Vector3.UP, deg_to_rad(value))
					"Zrotation": turn *= Basis(Vector3.BACK, deg_to_rad(value))
			var here := Transform3D(turn, spot)
			pose.append(pose[parents[i]] * here if parents[i] >= 0 else here)
		return pose

	func at(seconds: float) -> Array[Transform3D]:
		return get_pose(1 + roundi(seconds / frame_time))

	func find(bone: String) -> int:
		return names.find(bone)


func _initialize() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	var facts := {}
	for kind: String in ["m", "f"]:
		var scene: Node = (load("res://assets/people/moves_%s.glb" % kind) as PackedScene).instantiate()
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var track := str(player.get_animation(player.get_animation_list()[0]).track_get_path(0)).get_slice(":", 0)
		var library := AnimationLibrary.new()
		facts[kind] = {}
		for clip: String in CLIPS:
			var recording := _read(folder.path_join(CLIPS[clip][0] + ".bvh"))
			var fact := {}
			library.add_animation(clip, _convert(recording, CLIPS[clip], skeleton, track, fact))
			facts[kind][clip] = fact
		library.add_animation("carried", _make_carried(skeleton, track))
		ResourceSaver.save(library, "res://assets/people/motions_%s.res" % kind, ResourceSaver.FLAG_COMPRESS)
		scene.free()
	var file := FileAccess.open("res://assets/people/motions.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(facts, "\t") + "\n")
	print(JSON.stringify(facts))
	quit()


func _read(path: String) -> Recording:
	var recording := Recording.new()
	var parts := FileAccess.get_file_as_string(path).split("MOTION")
	var stack: Array[int] = []
	var current := -1
	var in_end := false
	for line in parts[0].split("\n"):
		var words := line.strip_edges().replace("\t", " ").split(" ", false)
		if words.is_empty():
			continue
		match words[0]:
			"ROOT", "JOINT":
				current = recording.names.size()
				recording.names.append(words[1])
				recording.parents.append(stack[-1] if not stack.is_empty() else -1)
				recording.offsets.append(Vector3.ZERO)
				recording.channels.append(PackedStringArray())
			"End":
				in_end = true
			"OFFSET":
				if not in_end:
					recording.offsets[current] = Vector3(words[1].to_float(), words[2].to_float(), words[3].to_float())
			"CHANNELS":
				recording.channels[current] = words.slice(2)
			"{":
				stack.append(current)
			"}":
				stack.pop_back()
				in_end = false
	for line in parts[1].split("\n"):
		if line.begins_with("Frame Time:"):
			recording.frame_time = line.get_slice(":", 1).to_float()
		elif not line.begins_with("Frames") and line.strip_edges():
			recording.frames.append(line.strip_edges().replace("\t", " ").split_floats(" ", false))
	return recording


func _convert(recording: Recording, clip: Array, skeleton: Skeleton3D, track: String, fact: Dictionary) -> Animation:
	var from: float = clip[1]
	var to: float = minf(clip[2], (recording.frames.size() - 3) * recording.frame_time)
	var options: Dictionary = clip[3]
	var cycles: bool = options.has("steps") or options.has("loop")
	var tail := 0.07 if options.has("steps") else 0.25
	if cycles:
		to = _find_loop_end(recording, from, to, tail)
	var t_pose := recording.get_pose(0)
	var hips := recording.find("Hips")

	# How our skeleton looks when it stands in the same T-pose.
	var rest := {}
	for bone: String in MAP:
		rest[bone] = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).basis.orthonormalized()
	for bone: String in LIMBS:
		var ours := skeleton.get_bone_global_rest(skeleton.find_bone(LIMBS[bone])).origin - skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
		var theirs := t_pose[recording.find(MAP[LIMBS[bone]])].origin - t_pose[recording.find(MAP[bone])].origin
		var turn := Basis(Quaternion(ours.normalized(), theirs.normalized()))
		rest[bone] = turn * rest[bone]
		if LIMBS[bone].ends_with("Hand"):
			rest[LIMBS[bone]] = turn * rest[LIMBS[bone]]
	var ankle := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 L Foot")).origin.y
	var hip_height := skeleton.get_bone_global_rest(0).origin.y
	var their_hip := t_pose[hips].origin.y - t_pose[recording.find("LeftFoot")].origin.y
	var scale := (hip_height - ankle) / their_hip

	# Which way is forward, and how fast they go.
	var forward := _get_forward(recording, options, from, to, hips)
	var straighten := Basis(Vector3.UP, -atan2(forward.x, forward.z))
	var length := to - from
	var start_spot := recording.at(from)[hips].origin
	var travel := straighten * (recording.at(to)[hips].origin - start_spot) * scale
	var count := maxi(roundi(length * FPS), 2)
	if options.has("steps"):
		count = 32
	var shift := 0.0
	if options.has("steps"):
		shift = _find_landing(recording, from, length, straighten, hips) - LAND
		fact.stride = snappedf(travel.z, 0.001)
		fact.seconds = snappedf(length, 0.001)

	var turns := {}
	for bone: String in MAP:
		turns[bone] = []
	var spots: Array[Vector3] = []
	var lowest := INF
	for i in count + 1:
		var part := float(i) / count
		var moment := part
		if options.has("steps"):
			moment = fposmod(part + shift, 1.0)
		var time := from + moment * length
		var poses := [recording.at(time)]
		var mix := 0.0
		if cycles and moment > 1.0 - tail / length:
			# Near the end, slide over into what came before the start.
			mix = smoothstep(1.0 - tail / length, 1.0, moment)
			poses.append(recording.at(time - length))
		var globals := {}
		for bone: String in MAP:
			var id := recording.find(MAP[bone])
			var turned: Array[Quaternion] = []
			for pose: Array in poses:
				turned.append(((straighten * (pose[id] as Transform3D).basis * t_pose[id].basis.inverse()).orthonormalized()).get_rotation_quaternion())
			var turn := turned[0].slerp(turned[1], mix) if turned.size() > 1 else turned[0]
			globals[bone] = Basis(turn) * (rest[bone] as Basis)
		var where: Array[Vector3] = []
		for k in poses.size():
			var spot: Vector3 = straighten * ((poses[k][hips] as Transform3D).origin - start_spot) * scale
			spot -= travel * (moment - k) * Vector3(1, 0, 1) if options.has("steps") else Vector3.ZERO
			spot.y = ((poses[k][hips] as Transform3D).origin.y) * scale
			where.append(spot)
		var hip := where[0].lerp(where[1], mix) if where.size() > 1 else where[0]
		if options.get("stay", false):
			hip = Vector3(0, hip.y, 0)
		spots.append(hip)
		for bone: String in MAP:
			var id := skeleton.find_bone(bone)
			var parent := skeleton.get_bone_parent(id)
			var above: Basis = globals[skeleton.get_bone_name(parent)] if parent >= 0 else Basis.IDENTITY
			turns[bone].append((above.inverse() * (globals[bone] as Basis)).orthonormalized().get_rotation_quaternion())
		var low := _find_lowest(skeleton, globals, hip)
		if options.has("ground"):
			spots[-1].y -= low
			low = 0.0
		elif options.has("air"):
			spots[-1].y = hip_height - 0.02
			low = 0.0
		lowest = minf(lowest, low)

	if options.has("swing"):
		fact.stride = snappedf(travel.z * options.swing, 0.001)
		_swing_farther(turns, options.swing)
		lowest = INF
		for i in count + 1:
			var globals := {}
			for bone: String in MAP:
				var parent := skeleton.get_bone_parent(skeleton.find_bone(bone))
				var above: Basis = globals[skeleton.get_bone_name(parent)] if parent >= 0 else Basis.IDENTITY
				globals[bone] = above * Basis(turns[bone][i] as Quaternion)
			lowest = minf(lowest, _find_lowest(skeleton, globals, spots[i]))
	var animation := Animation.new()
	var speed: float = options.get("speed", 1.0)
	animation.length = 1.0 if options.has("steps") else length / speed
	animation.loop_mode = Animation.LOOP_LINEAR if cycles else Animation.LOOP_NONE
	if options.has("hit"):
		fact.hit = snappedf((options.hit - from) / speed, 0.01)
	var middle := Vector3.ZERO
	for spot in spots:
		middle += spot * Vector3(1, 0, 1) / spots.size()
	var id := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(id, track + ":Bip01")
	for i in count + 1:
		var spot := spots[i] - Vector3.UP * lowest
		if options.has("steps") or not options.get("stay", false):
			spot -= middle
		animation.position_track_insert_key(id, animation.length * i / count, spot)
	for bone: String in MAP:
		id = animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(id, track + ":" + bone)
		var last := Quaternion.IDENTITY
		for i in count + 1:
			var turn: Quaternion = turns[bone][i]
			if i > 0 and turn.dot(last) < 0.0:
				turn = -turn
			last = turn
			animation.rotation_track_insert_key(id, animation.length * i / count, turn)
	_add_fingers(animation, skeleton, track, options.get("fists", false))
	return animation


## Nobody recorded hanging over someone's shoulder. So this one is made by hand: legs
## down in front, the upper body down behind, and a little kicking.
func _make_carried(skeleton: Skeleton3D, track: String) -> Animation:
	var animation := Animation.new()
	animation.length = 1.2
	animation.loop_mode = Animation.LOOP_LINEAR
	var spot := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(spot, track + ":Bip01")
	animation.position_track_insert_key(spot, 0.0, skeleton.get_bone_global_rest(0).origin)
	for bone: String in MAP:
		var id := skeleton.find_bone(bone)
		var key := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(key, track + ":" + bone)
		for i in 13:
			var wave := sin(TAU * i / 12.0) * (1.0 if bone.contains(" L ") else -1.0)
			var above := skeleton.get_bone_global_rest(skeleton.get_bone_parent(id)).basis if i >= 0 and skeleton.get_bone_parent(id) >= 0 else Basis.IDENTITY
			var turn := Basis.IDENTITY # Around the world's axes, on top of the resting position.
			if bone == "Bip01 Spine1":
				turn = Basis(Vector3.RIGHT, deg_to_rad(72.0))
			elif bone == "Bip01 Spine2":
				turn = Basis(Vector3.RIGHT, deg_to_rad(42.0))
			elif bone.ends_with("Neck") or bone.ends_with("Head"):
				turn = Basis(Vector3.RIGHT, deg_to_rad(-14.0))
			elif bone.ends_with("UpperArm"):
				turn = Basis(Vector3.RIGHT, deg_to_rad(-100.0 + wave * 8.0))
			elif bone.ends_with("Thigh"):
				turn = Basis(Vector3.RIGHT, deg_to_rad(-18.0 + wave * 7.0))
			elif bone.ends_with("Calf"):
				turn = Basis(Vector3.RIGHT, deg_to_rad(26.0 + wave * 12.0))
			var local := above.orthonormalized().inverse() * turn * skeleton.get_bone_global_rest(id).basis.orthonormalized()
			animation.rotation_track_insert_key(key, 0.1 * i, local.get_rotation_quaternion())
	_add_fingers(animation, skeleton, track, false)
	return animation


## Every moment of these bones moves away from the bone's average position.
func _swing_farther(turns: Dictionary, amount: float) -> void:
	for bone: String in ["Bip01 L Thigh", "Bip01 R Thigh", "Bip01 L UpperArm", "Bip01 R UpperArm"]:
		var middle: Quaternion = turns[bone][0]
		for i in range(1, turns[bone].size()):
			middle = middle.slerp(turns[bone][i], 1.0 / (i + 1))
		for i in turns[bone].size():
			var away: Quaternion = (turns[bone][i] as Quaternion) * middle.inverse()
			if away.w < 0.0:
				away = -away
			turns[bone][i] = Quaternion(away.get_axis(), away.get_angle() * amount) * middle if away.get_angle() > 0.001 else middle


## Fists for fighting, and otherwise a relaxed hand.
func _add_fingers(animation: Animation, skeleton: Skeleton3D, track: String, fists: bool) -> void:
	for side: String in ["L", "R"]:
		for finger in 5:
			for part: String in ["", "1", "2"]:
				var bone := "Bip01 %s Finger%d%s" % [side, finger, part]
				var id := skeleton.find_bone(bone)
				if id < 0:
					continue
				var angle := deg_to_rad((35.0 if finger == 0 else 78.0) if fists else (8.0 if finger == 0 else 20.0))
				var key := animation.add_track(Animation.TYPE_ROTATION_3D)
				animation.track_set_path(key, track + ":" + bone)
				animation.rotation_track_insert_key(key, 0.0, skeleton.get_bone_rest(id).basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, angle))


## How low the body reaches, so feet stand on the ground and backs lie on it.
func _find_lowest(skeleton: Skeleton3D, globals: Dictionary, hip: Vector3) -> float:
	var places := {}
	var low := INF
	for bone: String in MAP:
		var id := skeleton.find_bone(bone)
		var parent := skeleton.get_bone_parent(id)
		var spot := hip
		if parent >= 0:
			spot = places[skeleton.get_bone_name(parent)] + (globals[skeleton.get_bone_name(parent)] as Basis) * skeleton.get_bone_rest(id).origin
		places[bone] = spot
		var thick := 0.0
		if bone.contains("Toe0"):
			thick = skeleton.get_bone_global_rest(id).origin.y
		elif bone.contains("Foot"):
			thick = skeleton.get_bone_global_rest(id).origin.y - 0.02
		elif bone.contains("Spine") or bone.contains("Pelvis"):
			thick = 0.11
		elif bone.contains("Head"):
			thick = 0.07
		low = minf(low, spot.y - thick)
	return low


func _get_forward(recording: Recording, options: Dictionary, from: float, to: float, hips: int) -> Vector3:
	if options.has("steps"):
		return recording.at(to)[hips].origin - recording.at(from)[hips].origin
	var pose := recording.at(options.face)
	if options.has("aim"):
		return pose[recording.find(options.aim)].origin - pose[hips].origin
	return pose[hips].basis.z


func _find_loop_end(recording: Recording, from: float, to: float, tail: float) -> float:
	var first := recording.at(from)
	var best := to
	var best_score := INF
	var time := to - 0.3
	while time < minf(to + 0.3, (recording.frames.size() - 3) * recording.frame_time):
		var score := 0.0
		for bones: Array in [[first, recording.at(time)], [recording.at(from - 0.05), recording.at(time - 0.05)]]:
			for i in recording.names.size():
				var a: Vector3 = bones[0][0].affine_inverse() * (bones[0][i] as Transform3D).origin
				var b: Vector3 = bones[1][0].affine_inverse() * (bones[1][i] as Transform3D).origin
				score += a.distance_squared_to(b)
		if score < best_score:
			best_score = score
			best = time
		time += recording.frame_time
	return best


## The left foot lands when it is farthest in front of the body.
func _find_landing(recording: Recording, from: float, length: float, straighten: Basis, hips: int) -> float:
	var best := 0.0
	var farthest := -INF
	for i in 60:
		var pose := recording.at(from + length * i / 60.0)
		var ahead := (straighten * (pose[recording.find("LeftFoot")].origin - pose[hips].origin)).z
		if ahead > farthest:
			farthest = ahead
			best = i / 60.0
	return best
