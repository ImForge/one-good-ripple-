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
## Every walk is two steps. The feet land this far into it, measured from the files.
const FOOT_DOWN: Array[float] = [0.28, 0.79]
## The part of the sprint where both feet are off the ground. Jumping uses it.
const IN_THE_AIR := 0.21

## Which walk this person uses, and what they do when standing still.
var walk_style := "walk_busy"
var rest_style := "idle"
var face: Face
var hands: Hands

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
				mesh.set_blend_shape_value(0, pump)

var _meshes: Array[MeshInstance3D] = []
var _things := {}
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _air_time := 0.0
var _owed := 0.0               ## Animation time not shown yet.
var _turn_to_animate := 0
var _frames_to_skip := 1
var _last_moment := 0.0
var _paces: Dictionary

static var _libraries := {}
static var _all_paces := {}


func _ready() -> void:
	var body: Node3D = person.instantiate()
	# Models from other programs face +Z, but forward is -Z in Godot.
	body.rotation.y = PI
	add_child(body)
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		# Lit by both the sun and indoor lamps.
		mesh.layers = 1 | EnterableBuilding.INDOOR_LAYER
		_meshes.append(mesh)
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton = skeleton
	face = Face.new()
	skeleton.add_child(face)
	hands = Hands.new()
	skeleton.add_child(hands)

	var kind := "f" if is_woman else "m"
	_player = AnimationPlayer.new()
	body.add_child(_player)
	_player.add_animation_library("", _get_library(kind))
	_paces = _get_paces()[kind]
	# We move the animation along ourselves, so people far away can do with less.
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_turn_to_animate = randi() % 12
	show_move(rest_style)


## Up close, everyone moves in every frame. Farther away or out of view you can't
## see the difference, and skipping frames saves most of the work.
func _process(delta: float) -> void:
	_owed += delta
	_turn_to_animate += 1
	if _turn_to_animate % 12 == 0:
		_frames_to_skip = _choose_detail()
		face.active = _frames_to_skip == 1
		hands.active = hands.is_busy()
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


func animate(speed: float, on_floor: bool, delta: float) -> void:
	# Walking down stairs and curbs leaves the floor for a moment. Don't flap.
	_air_time = 0.0 if on_floor else _air_time + delta
	if _air_time > 0.12:
		_hang_in_the_air()
	elif speed < 0.15:
		show_move(rest_style)
	elif speed < 2.4:
		show_move(walk_style, speed / _paces[walk_style])
	elif speed < 4.4:
		show_move("run", speed / _paces["run"])
	else:
		show_move("sprint", speed / _paces["sprint"])
	_listen_for_steps()


func show_move(move: String, speed := 1.0) -> void:
	if _player.assigned_animation != move:
		_player.play(move, BLEND_TIME)
		_show_thing(THINGS.get(move, ""))
	_player.speed_scale = speed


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


## A long stride, frozen in the middle and moving very slowly.
func _hang_in_the_air() -> void:
	if _player.assigned_animation != "sprint" or _player.speed_scale > 0.2:
		_player.play("sprint", 0.15)
		_show_thing("")
		_player.seek(_player.current_animation_length * IN_THE_AIR)
	_player.speed_scale = 0.1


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
	return _all_paces


static func _get_library(kind: String) -> AnimationLibrary:
	if not _libraries.has(kind):
		var scene: Node = (load("%smoves_%s.glb" % [FOLDER, kind]) as PackedScene).instantiate()
		var source: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var library := source.get_animation_library("")
		for move in library.get_animation_list():
			library.get_animation(move).loop_mode = Animation.LOOP_NONE if move in PLAY_ONCE else Animation.LOOP_LINEAR
		scene.free()
		_libraries[kind] = library
	return _libraries[kind]
