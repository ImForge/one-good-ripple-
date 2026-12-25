class_name Voices
## Knows what everyone can say. Each line is a sound file and its words, so the
## text above someone's head always matches what you hear.
##
## To change a line, see tools/sounds/voices.json.

const FOLDER := "res://assets/sounds/voices/"

static var _lines: Dictionary
static var _bags := {} # Lines not used yet, so nothing repeats until all were heard.


## kind is "greetings" or "complaints". Returns {file, text}.
static func pick(voice: String, kind: String) -> Dictionary:
	var key := voice + kind
	if not _bags.has(key) or (_bags[key] as Array).is_empty():
		_bags[key] = (get_lines()[voice][kind] as Array).duplicate()
		(_bags[key] as Array).shuffle()
	return (_bags[key] as Array).pop_back()


## A line for one special moment, like "parking_ticket".
static func get_act(id: String) -> Dictionary:
	return get_lines().acts[id]


static func get_sound(line: Dictionary) -> AudioStream:
	return load(FOLDER + line.file + ".ogg")


static func get_lines() -> Dictionary:
	if _lines.is_empty():
		_lines = (load(FOLDER + "lines.json") as JSON).data
	return _lines
