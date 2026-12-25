extends Act
## Someone in big red headphones, in a world of their own.

var _person: Person


func set_up() -> void:
	_person = cast(["female_adult_07", "male_adult_01", "female_adult_12"].pick_random(), Vector3.ZERO, Vector3.FORWARD, ["idle"])
	_person.get_model().no_things = true
	_person.set_moves(["music", "music", "silly", "dance"])
	_person.get_model().give(HandThings.make("headphones"), "Bip01 Head")
	# Too loud, so you can hear a little of it when you stand close.
	var speaker := add_music("boombox", Vector3.UP * 1.6, -24.0, 5.0)
	speaker.pitch_scale = 1.06


func get_prompt(_someone: Person) -> String:
	return "Dance along"


func use(_someone: Person, who: Player) -> void:
	who.perform("silly", 9.0, _person.global_position)
	_person.set_moves(["dance"])
