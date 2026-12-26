class_name Preloader
extends Node
## Fetches things in the background, before they are needed.
##
## Reading a file the moment somebody walks around the corner makes the picture stop
## for a tenth of a second. So this asks another processor core to read them one by
## one while you play, and keeps them.

## Everybody who can turn up in a street scene. The neighbors come after them.
const PEOPLE: Array[String] = [
	"business_female_01", "business_female_02", "business_male_01", "business_male_02", "business_male_03",
	"business_male_05", "delivery_male_01", "female_party_01", "female_party_02", "gardener_male_01",
	"medical_male_01", "pilot_male_01", "sports_female_02", "sports_male_02", "sports_male_03", "sports_male_04",
]

var _waiting: Array[String] = []
var _kept: Array[Resource] = []
var _current := ""


func _ready() -> void:
	var files := PEOPLE.duplicate()
	for look in Looks.ALL:
		if look.file not in files:
			files.append(look.file)
	for file in files:
		_waiting.append(CharacterModel.FOLDER + file + ".glb")
	for file in Sounds.get_files():
		_waiting.append(file)


func is_done() -> bool:
	return _waiting.is_empty() and _current.is_empty()


func _process(_delta: float) -> void:
	if _current:
		var state := ResourceLoader.load_threaded_get_status(_current)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			_kept.append(ResourceLoader.load_threaded_get(_current))
		_current = ""
	if _waiting.is_empty():
		set_process(false)
		return
	_current = _waiting.pop_front()
	if not ResourceLoader.exists(_current) or ResourceLoader.load_threaded_request(_current) != OK:
		_current = ""
