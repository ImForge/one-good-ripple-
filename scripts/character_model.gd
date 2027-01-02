class_name CharacterModel
extends Node3D
## The visible person. Picks the right movement for how we are moving.
##
## All men in assets/people share one skeleton and all women another. Their movements
## live in moves_m.glb and moves_f.glb, so any movement works on anyone. The player
## and the people on the street both use this script.

## A foot touches the ground, so a footstep sound can play.
signal stepped

@export var person: PackedScene = preload("res://assets/people/player.glb")
@export var is_woman := false

const FOLDER := "res://assets/people/"
const BLEND_TIME := 0.25
## These play once and stop. All the others repeat.
const PLAY_ONCE: Array[String] = ["greet", "nod", "shrug"]
## Faster than this, in meters per second, a walk becomes a run and a run a sprint.
const RUN_FROM := 2.6
const SPRINT_FROM := 4.2
## In these, the hands of the recording are stiff and flat. We let the fingers hang.
const LOOSE_HANDS: Array[String] = ["idle", "walk", "walk_relaxed", "walk_cool", "walk_busy", "walk_slow"]
## The player looks like someone who trains a little, even before the first workout.
const BUILD := 0.22
const FINGERS_HANG := 17.0     ## Degrees, for every joint.
## Every walk is two steps. The feet land this far into it, measured from the files.
const FOOT_DOWN: Array[float] = [0.28, 0.79]

## Which walk this person uses, and what they do when standing still.
var walk_style := "walk_busy"
var rest_style := "idle"
var face: Face
var hands: Hands
## The clothes, and the snow, mud and blood on them.
var garments: Garments
## How far the whole body leans, in radians: x is forward and y is to the right.
var lean := Vector2.ZERO
## Walks low, with bent knees.
var is_sneaking := false

## Some movements look silly with empty hands. This appears along with them.
const THINGS := {
	"phone": "phone", "text": "phone", "photo": "phone",
	"drink": "cup", "drink_idle": "cup", "read": "newspaper", "music": "headphones",
}

## For people who hold something else already.
var no_things := false

## How much the muscles stand out after a workout, from 0 to 1. Only the player's
## model has a second shape for it.
var pump := 0.0:
	set(value):
		pump = clampf(value, 0.0, 1.0)
		for mesh in _meshes:
			if mesh.get_blend_shape_count() > 0:
				mesh.set_blend_shape_value(0, lerpf(BUILD, 1.0, pump))

var _meshes: Array[MeshInstance3D] = []
var _things := {}
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _air_time := 0.0
var _owed := 0.0               ## Animation time not shown yet.
var _turn_to_animate := 0
var _frames_to_skip := 1
var _last_moment := 0.0
var _shown_lean := Vector2.ZERO
var _do_left := 0.0
var _paces: Dictionary
var _fists := {}
var _body: Node3D
var _doing := ""               ## A move that must finish first, like a punch.
var _frozen := 0.0             ## Seconds to hold still, when a hit lands.
var _air_move := ""

static var _libraries := {}
static var _all_paces := {}
static var _facts := {}


func _ready() -> void:
	var body: Node3D = person.instantiate()
	# Models from other programs face +Z, but forward is -Z in Godot.
	body.rotation.y = PI
	add_child(body)
	_body = body
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		# Lit by both the sun and indoor lamps.
		mesh.layers = 1 | EnterableBuilding.INDOOR_LAYER
		_meshes.append(mesh)
		if mesh.get_blend_shape_count() > 0:
			mesh.set_blend_shape_value(0, BUILD)
			_catch_the_light(mesh)
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton = skeleton
	face = Face.new()
	skeleton.add_child(face)
	hands = Hands.new()
	skeleton.add_child(hands)
	garments = Garments.new()
	garments.setup(self, body)
	add_child(garments)

	var kind := "f" if is_woman else "m"
	_player = AnimationPlayer.new()
	body.add_child(_player)
	_player.add_animation_library("", _get_library(kind))
	_paces = _get_paces()[kind]
	# We move the animation along ourselves, so people far away can do with less.
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_turn_to_animate = randi() % 12
	show_move(rest_style)


## Cloth has tiny hairs, and skin lets a little light through. Both glow softly at the
## edge, which lifts you off the street behind you.
func _catch_the_light(mesh: MeshInstance3D) -> void:
	for i in mesh.mesh.get_surface_count():
		var material := mesh.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
		material.rim_enabled = true
		material.rim = 0.35 if material.resource_name == "body" else 0.18
		material.rim_tint = 0.6
		if material.resource_name == "opacity": # Soft edges for the hair.
			material.rim = 0.1
			material.metallic_specular = 0.25
			material.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			material.alpha_antialiasing_edge = 0.3
		mesh.set_surface_override_material(i, material)


## Up close, everyone moves in every frame. Farther away or out of view you can't
## see the difference, and skipping frames saves most of the work.
func _process(delta: float) -> void:
	if _frozen > 0.0:
		_frozen -= delta
		return
	_owed += delta
	if lean != _shown_lean:
		_shown_lean = lean
		_body.rotation = Vector3(lean.x, PI, lean.y)
	_turn_to_animate += 1
	if _turn_to_animate % 12 == 0:
		_frames_to_skip = _choose_detail()
		face.active = _frames_to_skip == 1
		hands.active = hands.is_busy()
	if _doing:
		_do_left -= delta
		if _do_left <= 0.0:
			_doing = ""
	if _turn_to_animate % _frames_to_skip == 0:
		_player.advance(_owed)
		_owed = 0.0


func _choose_detail() -> int:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 1
	var distance := camera.global_position.distance_to(global_position)
	if distance < 12.0:
		return 1
	if not camera.is_position_in_frustum(global_position + Vector3.UP):
		return 6
	return 1 if distance < 22.0 else 2 if distance < 40.0 else 4


## Picks a movement that fits this speed, and plays it exactly that fast.
func animate(speed: float, on_floor: bool, delta: float) -> void:
	var was_in_air := _air_time
	_air_time = 0.0 if on_floor else _air_time + delta
	if is_doing():
		return
	# Walking down stairs and curbs leaves the floor for a moment. Don't flap.
	if _air_time > 0.0 and (_air_move or _air_time > 0.12):
		if _air_move.is_empty():
			jump(speed)
		return
	if _air_move:
		_air_move = ""
		if was_in_air > 0.2 and speed < 1.5:
			do("land", 1.25, 0.06)
			return
	if is_sneaking:
		show_move("pace_sneak", speed / _paces["pace_sneak"])
	elif speed < 0.15:
		show_move(rest_style)
	elif speed < RUN_FROM:
		show_move(walk_style, speed / _paces[walk_style])
	elif speed < SPRINT_FROM:
		show_move("run", speed / _paces["run"])
	else:
		show_move("sprint", speed / _paces["sprint"])
	_listen_for_steps()


## Steps with both fists up. "way" is where you go, seen from where you look: x is right
## and y is back. The legs turn that way, and the chest and the fists stay in front.
func animate_guard(way: Vector2, delta: float) -> void:
	if is_doing():
		return
	var speed := way.length()
	var turn := 0.0
	var direction := 1.0
	if speed < 0.15:
		show_move("guard")
	else:
		turn = atan2(-way.x, -way.y)
		if absf(turn) > deg_to_rad(100.0): # Walk backward instead of turning around.
			turn = wrapf(turn + PI, -PI, PI)
			direction = -1.0
		show_move("walk", direction * speed / _paces["walk"])
		_listen_for_steps()
	hands.twist = lerp_angle(hands.twist, turn, 1.0 - exp(-10.0 * delta))
	hands.raise_fists(_get_fists(), 0.0 if speed < 0.15 else 1.0, delta)


## Back to normal arms.
func drop_guard(delta: float) -> void:
	if hands.twist != 0.0 or hands.fists > 0.0:
		hands.twist = move_toward(hands.twist, 0.0, 6.0 * delta)
		hands.raise_fists(_get_fists(), 0.0, delta)


## How the arms are turned in the guard: {bone: rotation}.
func _get_fists() -> Dictionary:
	if _fists.is_empty():
		var guard := _player.get_animation("guard")
		for track in guard.get_track_count():
			var bone := String(guard.track_get_path(track)).get_slice(":", 1)
			if guard.track_get_type(track) == Animation.TYPE_ROTATION_3D and ("Arm" in bone or "arm" in bone or "Clavicle" in bone or "Hand" in bone or "Finger" in bone):
				_fists[bone] = guard.rotation_track_interpolate(track, 0.0)
	return _fists


## Everything stops for a blink when a hit lands. That is what makes it feel heavy.
func freeze(seconds: float) -> void:
	_frozen = maxf(_frozen, seconds)


func show_move(move: String, speed := 1.0) -> void:
	_doing = ""
	if _player.assigned_animation != move:
		# Every walk and run puts its feet down at the same part of the movement. So
		# we go on where the last one was, and no foot ever jumps.
		var part := -1.0
		if _paces.has(move) and _paces.has(_player.assigned_animation) and _player.is_playing():
			part = _player.current_animation_position / _player.current_animation_length
		_player.play(move, BLEND_TIME)
		if part >= 0.0:
			_player.seek(part * _player.current_animation_length)
		_show_thing(THINGS.get(move, ""))
	_player.speed_scale = speed


## Does one thing from start to finish, like a punch. Walking waits until it is over.
func do(move: String, speed := 1.0, blend := 0.1) -> void:
	_player.play(move, blend)
	_player.seek(0.0)
	_player.speed_scale = speed
	_doing = move
	_do_left = _player.get_animation(move).length / speed
	_show_thing("")


## True while that one thing is not over yet.
func is_doing(move := "") -> bool:
	return _doing != "" and (move.is_empty() or move == _doing)


func stop_doing() -> void:
	_doing = ""


## Off the ground: straight up when standing, and a leap when running.
func jump(speed: float) -> void:
	_air_move = "leap" if speed > RUN_FROM else "jump"
	_doing = ""
	_player.play(_air_move, 0.08)
	_player.speed_scale = 1.15 if _air_move == "leap" else 1.0
	_show_thing("")


## When a punch or kick lands, or a ball leaves the hand, in seconds.
func get_hit_time(move: String) -> float:
	return _facts[move].hit


## Seeing through your own eyes hides your body, but a mirror still shows it.
func show_only_in_mirrors(only: bool) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.layers = Mirror.ONLY_MIRRORS if only else 1 | EnterableBuilding.INDOOR_LAYER


## Puts something in a hand or on the head. It then moves along with that bone.
func give(thing: Node3D, bone := "Bip01 R Hand") -> Node3D:
	var holder := BoneAttachment3D.new()
	holder.bone_name = bone
	_skeleton.add_child(holder)
	holder.add_child(thing)
	return thing


## Where a hand is now, in the world. "side" is L or R.
func get_hand(side: String) -> Vector3:
	var bone := _skeleton.find_bone("Bip01 %s Hand" % side)
	return _skeleton.global_transform * (_skeleton.get_bone_global_pose(bone) * Vector3(0.09, 0.03, 0.0))


func _show_thing(wanted: String) -> void:
	for thing: String in _things:
		(_things[thing] as Node3D).visible = thing == wanted
	if wanted and not no_things and not _things.has(wanted):
		_things[wanted] = give(HandThings.make(wanted), "Bip01 Head" if wanted == "headphones" else "Bip01 R Hand")


## Starts somewhere in the middle, so a crowd doesn't move in step.
func start_anywhere(move: String) -> void:
	show_move(move)
	_player.seek(randf() * _player.current_animation_length, true)


func get_length(move: String) -> float:
	return _player.get_animation(move).length


func _listen_for_steps() -> void:
	var move := _player.current_animation
	if not _paces.has(move):
		return
	var moment := _player.current_animation_position / _player.current_animation_length
	for foot in FOOT_DOWN:
		var passed := _last_moment < foot and moment >= foot
		if moment < _last_moment: # The walk started over.
			passed = _last_moment < foot or moment >= foot
		if passed:
			stepped.emit()
	_last_moment = moment


static func _get_paces() -> Dictionary:
	if _all_paces.is_empty():
		_all_paces = (load(FOLDER + "paces.json") as JSON).data
		_facts = (load(FOLDER + "motions.json") as JSON).data.m
		var motions: Dictionary = (load(FOLDER + "motions.json") as JSON).data
		for kind: String in motions:
			for move: String in motions[kind]:
				if motions[kind][move].has("stride"): # One stride takes one second.
					_all_paces[kind][move] = motions[kind][move].stride
	return _all_paces


static func _get_library(kind: String) -> AnimationLibrary:
	if not _libraries.has(kind):
		var scene: Node = (load("%smoves_%s.glb" % [FOLDER, kind]) as PackedScene).instantiate()
		var source: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var library := source.get_animation_library("")
		for move in library.get_animation_list():
			library.get_animation(move).loop_mode = Animation.LOOP_NONE if move in PLAY_ONCE else Animation.LOOP_LINEAR
		for move in LOOSE_HANDS:
			_loosen_hands(library.get_animation(move), scene.find_children("*", "Skeleton3D", true, false)[0])
		scene.free()
		# Jumping, fighting and basketball come from other recordings.
		var motions := load("%smotions_%s.res" % [FOLDER, kind]) as AnimationLibrary
		for move in motions.get_animation_list():
			library.add_animation(move, motions.get_animation(move))
		_libraries[kind] = library
	return _libraries[kind]


static func _loosen_hands(animation: Animation, skeleton: Skeleton3D) -> void:
	var folder := String(animation.track_get_path(0)).get_slice(":", 0)
	for side: String in ["L", "R"]:
		for finger in range(1, 5):
			for part: String in ["", "1", "2"]:
				var bone := "Bip01 %s Finger%d%s" % [side, finger, part]
				var id := skeleton.find_bone(bone)
				if id < 0:
					continue
				# The little finger hangs more than the first one.
				var bend := Quaternion(Vector3.BACK, deg_to_rad(FINGERS_HANG * (0.7 + finger * 0.16)))
				var path := NodePath(folder + ":" + bone)
				var track := animation.find_track(path, Animation.TYPE_ROTATION_3D)
				if track < 0:
					track = animation.add_track(Animation.TYPE_ROTATION_3D)
					animation.track_set_path(track, path)
				while animation.track_get_key_count(track) > 0:
					animation.track_remove_key(track, 0)
				animation.rotation_track_insert_key(track, 0.0, skeleton.get_bone_rest(id).basis.get_rotation_quaternion() * bend)
