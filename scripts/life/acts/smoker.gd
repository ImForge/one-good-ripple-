extends Act
## Someone on a smoke break who keeps promising it is the last one.

var _person: Person
var _smoke: GPUParticles3D


func set_up() -> void:
	_person = cast(["male_adult_04", "male_adult_18", "male_adult_20"].pick_random(), Vector3.ZERO, Vector3.FORWARD, ["idle"])
	# The hand moves like someone drinking, so hide the cup and add the cigarette.
	var model := _person.get_model()
	model.no_things = true
	model.give(HandThings.make("cigarette"))
	_smoke = Puffs.make(Color(0.80, 0.80, 0.82, 0.30), 0.05, 0.35)
	_smoke.position = Vector3(0.150, -0.035, 0.012)
	model.give(_smoke)


func beat(number: int) -> float:
	if number % 2 == 0:
		_person.set_moves(["drink"]) # Up to the mouth.
		return 4.2
	_person.set_moves(["drink_idle", "idle"])
	Puffs.breathe(self, _person.global_position + Vector3.UP * 1.60 - _person.get_model().global_basis.z * 0.22, -_person.get_model().global_basis.z)
	if number % 6 == 1 and get_player_distance() < 9.0:
		_person.say("last_one")
	return randf_range(5.0, 9.0)
