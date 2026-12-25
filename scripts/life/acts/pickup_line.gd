extends Act
## Someone trying his luck with the worst line in New York. She is kind about it.

var _him: Person
var _her: Person
var _went_well := false


func set_up() -> void:
	duration = 150.0
	_him = cast(["male_adult_10", "male_adult_18", "male_adult_09"].pick_random(), Vector3(0, 0, 2.6), Vector3.ZERO, ["nervous", "think", "nervous"])
	_her = cast(["female_adult_08", "female_adult_03", "female_party_02"].pick_random(), Vector3.ZERO, Vector3(0.4, 0, -1), ["text", "text", "look_around"])


func beat(number: int) -> float:
	match number:
		0:
			return randf_range(5.0, 8.0) # He gathers his courage first.
		1:
			if get_player_distance() > 24.0:
				_next_beat = 3.0 # Wait for someone to see it.
				_beat = 0
				return 3.0
			_him.go_to(to_global(Vector3(0, 0, 0.95)), func() -> void:
				_him.start_standing(_him.position, _angle(Vector3(0, 0, 1), Vector3.ZERO), ["talk"])
				_him.keep_facing(_her))
			return 3.2
		2:
			_her.keep_facing(_him)
			_her.set_moves(["listen"])
			_him.set_moves(["talk_excited"])
			return _him.say("parking_ticket") + 0.6
		3:
			_her.set_moves(["laugh_loud"])
			_him.set_moves(["shrug", "nervous"])
			invite(1, 3.0, ["laugh", "listen"], 8.0, _him)
			return 1.6
		4:
			_her.set_moves(["laugh", "talk"])
			return _her.say("one_coffee") + 0.5
		5:
			_went_well = true
			_him.set_moves(["cheer"])
			return 3.0
		6:
			# Off for that coffee, next to each other.
			var goal := life.find_spot(global_position, 35.0, 80.0)
			for person: Person in [_him, _her]:
				person.keep_facing(null)
				person.walk_speed = 1.15
				if goal.is_finite():
					person.go_to(goal + Vector3(0.35 if person == _him else -0.35, 0, 0), person.move_on)
			duration = age + 45.0
	return 20.0


func get_prompt(someone: Person) -> String:
	return "Wish him luck" if someone == _him and _beat <= 1 else ""


func use(_someone: Person, who: Player) -> void:
	who.perform("greet", 2.0, _him.global_position)
	life.make_ripple("He needed that.")
	_next_beat = 1.0
