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
##   speed   plays it faster.
##   plant   a fight. The recorded boxers hop all over a mat, which looks like skating
##           when the hips stay in place. So both feet stand where FEET says, the legs
##           bend to reach them, and every move begins and ends in the same GUARD.
##   free    in a fight, this leg leaves the ground around the hit, to kick.
##   hurt    "high" or "low": where someone gets hit.
##   tuck    how far the feet come up in the middle of a jump, in meters.
##   drive   how far the hips push into the hit, in meters.
const CLIPS := {
	jump = ["16_01", 1.0, 1.42, {face = 1.0, stay = true, air = true, tuck = 0.26}],
	guard = ["14_01", 9.0, 10.6, {loop = true, face = 8.65, aim = "RightHand", stay = true, fists = true, plant = true}],
	punch_left = ["14_01", 15.04, 15.64, {face = 15.29, aim = "LeftHand", stay = true, fists = true, plant = true, hit = 15.29, drive = 0.08}],
	punch_right = ["13_17", 1.70, 2.38, {face = 1.98, aim = "RightHand", stay = true, fists = true, plant = true, hit = 1.98, drive = 0.1}],
	hook_left = ["14_01", 24.00, 24.60, {face = 24.25, aim = "LeftHand", stay = true, fists = true, plant = true, hit = 24.25, drive = 0.06}],
	punch_heavy = ["13_17", 10.67, 11.42, {face = 10.97, aim = "RightHand", stay = true, fists = true, plant = true, hit = 10.97, drive = 0.12}],
	throw = ["13_17", 21.48, 22.28, {face = 21.83, aim = "RightHand", stay = true, fists = true, plant = true, hit = 21.83, drive = 0.12}],
	kick = ["141_14", 1.75, 2.60, {face = 2.15, aim = "RightFoot", stay = true, fists = true, plant = true, hit = 2.15, free = "R"}],
	kick_high = ["135_07", 6.00, 6.97, {face = 6.42, aim = "RightFoot", stay = true, fists = true, plant = true, hit = 6.42, free = "R"}],
	hurt_high = ["14_01", 9.0, 9.6, {face = 8.65, aim = "RightHand", stay = true, fists = true, plant = true, hurt = "high"}],
	hurt_low = ["14_01", 9.0, 9.7, {face = 8.65, aim = "RightHand", stay = true, fists = true, plant = true, hurt = "low"}],
	pace_sneak = ["136_09", 4.6, 6.1, {steps = true}],
	pace_drunk = ["91_09", 9.0, 10.4, {steps = true}],
	pace_dribble = ["06_03", 2.0, 3.2, {steps = true}],
	land = ["16_01", 1.52, 2.1, {face = 1.9, stay = true, ground = true}],
	leap = ["127_25", 0.46, 1.16, {face = 0.8, stay = true, air = true}],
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
## The pose every fight move starts from and comes back to.
const GUARD := ["14_01", 9.0, {face = 8.65, aim = "RightHand"}]
## Where the ankles stand in a fight: to the left, and forward. Then how far that foot is
## turned to the left, and how high its heel is, in degrees.
const FEET := {L = [0.13, 0.22, -8.0, 0.0], R = [-0.17, -0.27, -42.0, 16.0]}
const KNEES_BENT := 0.085 ## Meters the hips are lower than when standing.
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


var _recordings := {}
var _guard := {}               ## How every bone is turned in the GUARD.


func _initialize() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	# To try out other recordings: a JSON file with clips like the ones above, and where
	# to save them. motion_sheet.gd can show that file.
	if OS.get_cmdline_user_args().size() > 2:
		_try_out(folder, OS.get_cmdline_user_args()[1], OS.get_cmdline_user_args()[2])
		quit()
		return
	var facts := {}
	for kind: String in ["m", "f"]:
		var scene: Node = (load("res://assets/people/moves_%s.glb" % kind) as PackedScene).instantiate()
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var track := str(player.get_animation(player.get_animation_list()[0]).track_get_path(0)).get_slice(":", 0)
		var library := AnimationLibrary.new()
		facts[kind] = {}
		_guard = _find_guard(folder, skeleton)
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


func _try_out(folder: String, wanted: String, output: String) -> void:
	var clips: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(wanted))
	var scene: Node = (load("res://assets/people/moves_m.glb") as PackedScene).instantiate()
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var track := str(player.get_animation(player.get_animation_list()[0]).track_get_path(0)).get_slice(":", 0)
	var library := AnimationLibrary.new()
	_guard = _find_guard(folder, skeleton)
	for clip: String in clips:
		library.add_animation(clip, _convert(_read(folder.path_join(clips[clip][0] + ".bvh")), clips[clip], skeleton, track, {}))
	ResourceSaver.save(library, output)
	scene.free()


func _read(path: String) -> Recording:
	if _recordings.has(path):
		return _recordings[path]
	var recording := Recording.new()
	_recordings[path] = recording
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

	var rest := _get_rest(recording, skeleton)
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
		if options.get("stay", false) and not options.has("plant"):
			hip = Vector3(0, hip.y, 0)
		if options.has("plant"):
			var hit: float = (options.hit - from) / length if options.has("hit") else -1.0
			hip = _plant(skeleton, globals, options, moment, hit, length, where[0] - Vector3.UP * (recording.at(from)[hips].origin.y * scale))
		if options.has("tuck"):
			hip.y = hip_height
			_tuck(skeleton, globals, hip, options.tuck * sin(PI * smoothstep(0.0, 1.0, moment)))
		spots.append(hip)
		for bone: String in MAP:
			var id := skeleton.find_bone(bone)
			var parent := skeleton.get_bone_parent(id)
			var above: Basis = globals[skeleton.get_bone_name(parent)] if parent >= 0 else Basis.IDENTITY
			turns[bone].append((above.inverse() * (globals[bone] as Basis)).orthonormalized().get_rotation_quaternion())
		var low := 0.0 if options.has("plant") else _find_lowest(skeleton, globals, hip)
		if options.has("ground"):
			spots[-1].y -= low
			low = 0.0
		elif options.has("air"):
			# A pointed toe reaches below the feet of someone who stands.
			spots[-1].y = hip_height - 0.02 - minf(low + hip_height - 0.02 - hip.y, 0.0)
			low = 0.0
		lowest = minf(lowest, low)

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
		if options.has("steps") or not options.has("stay") and not options.has("plant"):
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


## How our skeleton looks when it stands in the same T-pose as the recorded person.
func _get_rest(recording: Recording, skeleton: Skeleton3D) -> Dictionary:
	var t_pose := recording.get_pose(0)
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
	return rest


func _find_guard(folder: String, skeleton: Skeleton3D) -> Dictionary:
	var recording := _read(folder.path_join(GUARD[0] + ".bvh"))
	var t_pose := recording.get_pose(0)
	var rest := _get_rest(recording, skeleton)
	var forward := _get_forward(recording, GUARD[2], 0.0, 0.0, recording.find("Hips"))
	var straighten := Basis(Vector3.UP, -atan2(forward.x, forward.z))
	var pose := recording.at(GUARD[1])
	var globals := {}
	for bone: String in MAP:
		var id := recording.find(MAP[bone])
		globals[bone] = (straighten * pose[id].basis * t_pose[id].basis.inverse()).orthonormalized() * (rest[bone] as Basis)
		if bone.contains("Arm") or bone.contains("arm") or bone.contains("Hand"): # Fists up to the chin.
			globals[bone] = Basis(Vector3.RIGHT, deg_to_rad(-13.0)) * (globals[bone] as Basis)
	return globals


## Stands a fighter on both feet. "moment" is 0 to 1, "hit" is when the hit lands, and
## "where" is how far the recorded hips have moved since the start. Returns the hips.
func _plant(skeleton: Skeleton3D, globals: Dictionary, options: Dictionary, moment: float, hit: float, length: float, where: Vector3) -> Vector3:
	# In and out of the guard at both ends. It takes longer to come back than to start.
	var ours := smoothstep(0.0, 0.07 / length, moment) * (1.0 - smoothstep(1.0 - 0.24 / length, 1.0, moment))
	if hit < 0.0:
		ours = 0.0
	for bone: String in MAP:
		globals[bone] = Basis((_guard[bone] as Basis).get_rotation_quaternion().slerp((globals[bone] as Basis).get_rotation_quaternion(), ours))
	if options.has("hurt"):
		return _hurt(skeleton, globals, options.hurt, moment)
	# 1 at the moment of the hit, and quickly less before and after it.
	var push := 0.0
	if hit >= 0.0:
		push = smoothstep(hit - 0.16 / length, hit, moment) * (1.0 - smoothstep(hit + 0.06 / length, hit + 0.28 / length, moment))
	var wave := sin(TAU * moment)
	var breath := sin(TAU * moment * 2.0) if hit < 0.0 else 0.0
	var hip := skeleton.get_bone_global_rest(0).origin * Vector3(0, 1, 0) + Vector3.DOWN * KNEES_BENT
	hip += (where * Vector3(0.5, 0.5, 0.5)).limit_length(0.14) * ours
	hip.z += options.get("drive", 0.0) * push
	if hit < 0.0: # Waiting: a little weight from one foot to the other.
		hip += Vector3(0.012 * wave, 0.011 * breath, 0.014 * wave)
		for bone: String in ["Bip01 Spine2", "Bip01 L Clavicle", "Bip01 R Clavicle", "Bip01 L UpperArm", "Bip01 R UpperArm", "Bip01 L Forearm", "Bip01 R Forearm", "Bip01 L Hand", "Bip01 R Hand"]:
			var far := 2.2 if bone.contains("Forearm") or bone.contains("Hand") else 1.0
			globals[bone] = Basis(Vector3.RIGHT, deg_to_rad(0.9 * breath * far)) * Basis(Vector3.UP, deg_to_rad(1.6 * wave)) * (globals[bone] as Basis)

	_stand(skeleton, globals, hip, options.get("free", ""), moment, hit, push)
	return hip


## Nobody let themselves be hit for a recording. So this starts from the guard and
## throws the body around: hard and quick at first, then slowly back.
func _hurt(skeleton: Skeleton3D, globals: Dictionary, kind: String, moment: float) -> Vector3:
	var shock := smoothstep(0.0, 0.16, moment) * (1.0 - smoothstep(0.24, 1.0, moment))
	var late := smoothstep(0.06, 0.30, moment) * (1.0 - smoothstep(0.38, 1.0, moment))
	var hip := skeleton.get_bone_global_rest(0).origin * Vector3(0, 1, 0) + Vector3.DOWN * KNEES_BENT
	var back := 1.0 if kind == "high" else -1.0
	# How far each part bends back, and turns to the left, in degrees.
	var parts := {"Spine": [5, 4], "Spine1": [10, 8], "Spine2": [18, 14], "Neck": [26, 20], "Head": [38, 30]}
	if kind == "low":
		parts = {"Pelvis": [6, 0], "Spine": [14, 0], "Spine1": [24, 3], "Spine2": [34, 5], "Neck": [30, 4], "Head": [20, 4]}
	hip += Vector3(0.0, -0.05 if kind == "high" else -0.10, -0.10 if kind == "high" else -0.13) * late
	for bone: String in MAP:
		var part := bone.trim_prefix("Bip01 ")
		if part.contains("Clavicle") or part.contains("arm") or part.contains("Arm") or part.contains("Hand"):
			part = "Spine2"
		if parts.has(part):
			var strength := shock if part in ["Head", "Neck"] else late * 0.6 + shock * 0.4
			globals[bone] = Basis(Vector3.UP, deg_to_rad(parts[part][1] * strength)) * Basis(Vector3.RIGHT, deg_to_rad(-back * parts[part][0] * strength)) * (globals[bone] as Basis)
		# The arms fly open, or close around the belly.
		if bone.contains("UpperArm") or bone.contains("Forearm") or bone.contains("Hand"):
			var outward := 1.0 if bone.contains(" L ") else -1.0
			var open := Basis(Vector3.BACK, deg_to_rad(outward * 24.0 * late)) * Basis(Vector3.RIGHT, deg_to_rad(30.0 * late)) if kind == "high" \
				else Basis(Vector3.RIGHT, deg_to_rad(38.0 * late))
			globals[bone] = open * (globals[bone] as Basis)
	_stand(skeleton, globals, hip, "", moment, -1.0, 0.0)
	return hip


## Puts both feet on their spots, and bends the legs to fit.
func _stand(skeleton: Skeleton3D, globals: Dictionary, hip: Vector3, free: String, moment: float, hit: float, push: float) -> void:
	var ankle := skeleton.get_bone_global_rest(skeleton.find_bone("Bip01 L Foot")).origin.y
	for side: String in ["L", "R"]:
		var thigh := "Bip01 %s Thigh" % side
		var calf := "Bip01 %s Calf" % side
		var foot := "Bip01 %s Foot" % side
		var toe := "Bip01 %s Toe0" % side
		var at: Array = FEET[side]
		var is_free := free == side
		# A right hand pulls the heel behind it up and around.
		var turn := Basis(Vector3.UP, deg_to_rad(at[2] + (26.0 * push if side == "R" and not is_free else 0.0)))
		var heel := Basis(Vector3.RIGHT, deg_to_rad(at[3] + (20.0 * push if side == "R" and not is_free else 0.0)))
		var ball := skeleton.get_bone_global_rest(skeleton.find_bone(toe)).origin - skeleton.get_bone_global_rest(skeleton.find_bone(foot)).origin
		var start := Vector3(at[0], ankle, at[1]) + Basis(Vector3.UP, deg_to_rad(at[2])) * ball
		var goal := start - turn * heel * ball
		if side == "L" and hit >= 0.0 and not is_free:
			goal.y += 0.045 * sin(PI * clampf(moment / (hit * 0.9), 0.0, 1.0)) # A short step into the hit.
		var rest_foot := skeleton.get_bone_global_rest(skeleton.find_bone(foot)).basis.orthonormalized()
		var rest_toe := skeleton.get_bone_global_rest(skeleton.find_bone(toe)).basis.orthonormalized()
		var foot_turn := turn * heel * rest_foot
		var toe_turn := turn * rest_toe

		var root := _find_leg_root(skeleton, globals, side, hip)
		var knee_way := turn * Vector3(0, 0, 1)
		if is_free:
			# The kicking leg follows the recording, and comes back to its spot.
			var air := smoothstep(0.0, hit * 0.55, moment) * (1.0 - smoothstep(hit + (1.0 - hit) * 0.35, 1.0, moment))
			var knee: Vector3 = root + (globals[thigh] as Basis) * skeleton.get_bone_rest(skeleton.find_bone(calf)).origin
			var kicked: Vector3 = knee + (globals[calf] as Basis) * skeleton.get_bone_rest(skeleton.find_bone(foot)).origin
			var straight := (kicked - root).normalized()
			var bent := (knee - root) - straight * (knee - root).dot(straight)
			goal = goal.lerp(kicked, air)
			goal.y += sin(air * PI) * 0.10
			if bent.length() > 0.03:
				knee_way = knee_way.slerp(bent.normalized(), air)
			foot_turn = Basis(foot_turn.get_rotation_quaternion().slerp((globals[foot] as Basis).get_rotation_quaternion(), air))
			toe_turn = Basis(toe_turn.get_rotation_quaternion().slerp((globals[toe] as Basis).get_rotation_quaternion(), air))
		_bend_leg(skeleton, globals, side, root, goal, knee_way)
		globals[foot] = foot_turn
		globals[toe] = toe_turn


## Where the top of a leg is.
func _find_leg_root(skeleton: Skeleton3D, globals: Dictionary, side: String, hip: Vector3) -> Vector3:
	var thigh := "Bip01 %s Thigh" % side
	var root := hip
	for bone: String in ["Bip01 Pelvis", "Bip01 Spine", thigh]:
		var id := skeleton.find_bone(bone)
		if bone == thigh or _is_above(skeleton, id, skeleton.find_bone(thigh)):
			root += (globals[skeleton.get_bone_name(skeleton.get_bone_parent(id))] as Basis) * skeleton.get_bone_rest(id).origin
	return root


## Bends a leg that starts at "root", so its ankle arrives at "goal" and its knee points
## along "knee_way". Hips, knee and ankle make a triangle whose three sides we know.
func _bend_leg(skeleton: Skeleton3D, globals: Dictionary, side: String, root: Vector3, goal: Vector3, knee_way: Vector3) -> void:
	var thigh := "Bip01 %s Thigh" % side
	var calf := "Bip01 %s Calf" % side
	var foot := "Bip01 %s Foot" % side
	var a := skeleton.get_bone_rest(skeleton.find_bone(calf)).origin.length()
	var b := skeleton.get_bone_rest(skeleton.find_bone(foot)).origin.length()
	var reach := goal - root
	var c := clampf(reach.length(), absf(a - b) + 0.01, a + b - 0.004)
	var down := reach.normalized()
	var front := (knee_way - down * knee_way.dot(down)).normalized()
	var along := (a * a + c * c - b * b) / (2.0 * c)
	var knee := root + down * along + front * sqrt(maxf(a * a - along * along, 0.0))
	globals[thigh] = _turn_bone(skeleton, thigh, calf, knee - root, front)
	globals[calf] = _turn_bone(skeleton, calf, foot, root + down * c - knee, front)


## Pulls both feet up under the body in the middle of a jump.
func _tuck(skeleton: Skeleton3D, globals: Dictionary, hip: Vector3, height: float) -> void:
	for side: String in ["L", "R"]:
		var calf := skeleton.find_bone("Bip01 %s Calf" % side)
		var foot := skeleton.find_bone("Bip01 %s Foot" % side)
		var root := _find_leg_root(skeleton, globals, side, hip)
		var knee: Vector3 = root + (globals["Bip01 %s Thigh" % side] as Basis) * skeleton.get_bone_rest(calf).origin
		var ankle: Vector3 = knee + (globals["Bip01 %s Calf" % side] as Basis) * skeleton.get_bone_rest(foot).origin
		# One knee a little higher than the other looks less like a doll.
		var goal := ankle + Vector3(0.0, height * (1.25 if side == "L" else 0.85), -height * 0.35)
		_bend_leg(skeleton, globals, side, root, goal, Vector3(0.12 if side == "L" else -0.12, 0, 1).normalized())
		# The arms come up with them, for balance.
		for part: String in ["UpperArm", "Forearm", "Hand"]:
			var bone := "Bip01 %s %s" % [side, part]
			var lift := height * (170.0 if part == "UpperArm" else 300.0)
			globals[bone] = Basis(Vector3.BACK, deg_to_rad(height * (90.0 if side == "L" else -90.0))) * Basis(Vector3.RIGHT, deg_to_rad(-lift)) * (globals[bone] as Basis)


func _is_above(skeleton: Skeleton3D, bone: int, below: int) -> bool:
	while below >= 0:
		if below == bone:
			return true
		below = skeleton.get_bone_parent(below)
	return false


## A leg bone that points along "way", with its front toward "front".
func _turn_bone(skeleton: Skeleton3D, bone: String, next: String, way: Vector3, front: Vector3) -> Basis:
	var here := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	var old_way := (skeleton.get_bone_global_rest(skeleton.find_bone(next)).origin - here.origin).normalized()
	return _make_frame(way.normalized(), front) * _make_frame(old_way, Vector3.BACK).inverse() * here.basis.orthonormalized()


func _make_frame(way: Vector3, front: Vector3) -> Basis:
	var across := way.cross(front).normalized()
	return Basis(way, across, way.cross(across))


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
