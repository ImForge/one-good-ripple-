class_name Sounds
## Plays short sounds, like footsteps, doors and splashes, at a place in the world.
##
## Sounds.play("splash", self, position) is all another script needs to know.
## The files are cut by tools/sounds/build_sounds.py.

const FOLDER := "res://assets/sounds/"

## How many versions of each sound there are. A random one plays each time, at a
## slightly different pitch, because the exact same sound twice in a row feels fake.
const VERSIONS := {
	"step_pavement": 5, "step_wood": 7, "step_water": 4, "splash": 1,
	"door_open": 1, "door_close": 1, "lift_ding": 1, "lift_door": 1, "hit_ball": 1, "hit_box": 1, "hit_body": 1,
	"step_pavement": 5, "step_wood": 7, "step_water": 4, "step_snow": 4, "splash": 1,
	"door_open": 1, "door_close": 1, "hit_ball": 1, "hit_box": 1, "hit_body": 1,
	"horn": 1, "bike_bell": 1, "car_door": 1, "crash": 1, "engine_start": 1, "shutter": 3,
	"bark": 4, "wings": 1, "weights": 1, "cheer": 1, "phone": 1,
	"punch": 3, "whoosh": 2, "swish": 2, "rim": 1, "cash": 1, "beep": 1, "click": 1, "coins": 1,
	"bite": 1, "gulp": 1, "shelf": 1, "thunder": 2, "pop": 2,
}

static var _loaded := {}


## "where" is in the world. "reach" is how many meters away you can still hear it.
static func play(what: String, from: Node3D, where: Vector3, volume := 0.0, reach := 25.0, pitch := 1.0) -> void:
	if not from.is_inside_tree():
		return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = get_effect(what)
	speaker.bus = &"Effects"
	speaker.volume_db = volume
	speaker.max_db = volume
	speaker.pitch_scale = pitch
	speaker.unit_size = 4.0
	speaker.max_distance = reach
	speaker.finished.connect(speaker.queue_free)
	# On its own, so the sound finishes even if the thing that made it disappears.
	from.get_tree().root.add_child(speaker)
	speaker.global_position = where
	speaker.play()


static func get_effect(what: String) -> AudioStreamRandomizer:
	if not _loaded.has(what):
		var mix := AudioStreamRandomizer.new()
		mix.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		mix.random_pitch = 1.08
		mix.random_volume_offset_db = 1.5
		for i in VERSIONS[what]:
			mix.add_stream(-1, load("%s%s_%d.ogg" % [FOLDER, what, i + 1]))
		_loaded[what] = mix
	return _loaded[what]


## Every short sound's file, so they can be read before they are needed.
static func get_files() -> Array[String]:
	var files: Array[String] = []
	for what: String in VERSIONS:
		for i in VERSIONS[what]:
			files.append("%s%s_%d.ogg" % [FOLDER, what, i + 1])
	return files


## A long sound that repeats forever without a gap.
static func get_loop(what: String) -> AudioStreamOggVorbis:
	var stream: AudioStreamOggVorbis = load("%s%s.ogg" % [FOLDER, what])
	stream.loop = true
	return stream
