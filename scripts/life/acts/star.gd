extends Act
## The one and only Velvet Montgomery, two bodyguards, and everyone with a phone.
## She is made up, like her coat, which really used to be eleven bath mats.

const COLORS: Array[Color] = [Color(0.98, 0.45, 0.70), Color(0.30, 0.80, 0.85), Color(0.98, 0.80, 0.25), Color(0.62, 0.42, 0.92)]

var _star: Person
var _guards: Array[Person] = []
var _fans: Array[Person] = []
var _asked := false


func set_up() -> void:
	duration = 420.0
	_star = cast("female_party_01", Vector3.ZERO, Vector3.FORWARD, ["greet", "present", "laugh"])
	_dress_up(_star.get_model())
	_star.walk_speed = 0.8
	for side: float in [-1.0, 1.0]:
		var guard := cast("business_male_02" if side < 0.0 else "business_male_03", Vector3(side * 1.0, 0, 0.5), Vector3(side * 2.0, 0, -2.0), ["idle", "look_around"])
		guard.get_model().give(HandThings.make("earpiece"), "Bip01 Head")
		_guards.append(guard)
	var files := ["female_adult_07", "male_adult_01", "female_adult_17", "male_adult_18"]
	for i in files.size():
		var angle := (i - 1.5) * 0.55
		var fan := cast(files[i], Vector3.FORWARD.rotated(Vector3.UP, angle) * 2.3, Vector3.ZERO, ["photo", "photo", "cheer", "greet"])
		fan.keep_facing(_star)
		_fans.append(fan)


## Eleven bath mats, worn as a cape, and a hat that needs its own zip code.
func _dress_up(model: CharacterModel) -> void:
	var kit := MeshKit.new()
	for row in 5:
		for k in 11:
			# On the chest bone, +X points up and +Y to the front.
			var angle := lerpf(-2.15, 2.15, k / 10.0)
			var wide := 0.215 + row * 0.022
			var spot := Vector3(0.20 - row * 0.105, -cos(angle) * wide * 0.80 + 0.01, sin(angle) * wide)
			for tuft in 3:
				var tip := spot * Vector3(1, 1.17, 1.17) + Vector3(-0.055, 0, 0) + Vector3(randf_range(-0.02, 0.02), randf_range(-0.012, 0.012), randf_range(-0.02, 0.02))
				kit.bar("cloth", spot + Vector3(0.03, 0, (tuft - 1) * 0.022), tip + Vector3(0, 0, (tuft - 1) * 0.03), 0.036, 0.012, 6, COLORS[(row + k / 3) % 4])
	model.give(kit.make_node("Coat"), "Bip01 Spine2")
	model.give(HandThings.make("sun_hat"), "Bip01 Head")


func beat(number: int) -> float:
	var near := get_player_distance() < 20.0
	if near:
		for i in randi_range(1, 3):
			var fan: Person = _fans.pick_random()
			get_tree().create_timer(randf_range(0.0, 1.5)).timeout.connect(func() -> void:
				if is_instance_valid(fan):
					take_photo(fan))
	match number % 8:
		1:
			if near:
				return _star.say("no_photos") + 0.5
		3:
			if near:
				_guards.pick_random().say("step_back")
			invite(2, 3.0, ["photo", "cheer", "photo"], 20.0, _star)
		5:
			_walk_on()
			return 9.0
		7:
			if near:
				return _star.say("bath_mats") + 0.5
	return randf_range(2.0, 4.0)


## The whole group moves a few meters down the street, in formation.
func _walk_on() -> void:
	var goal := life.find_spot(_star.global_position, 6.0, 14.0)
	if not goal.is_finite():
		return
	var way := goal - _star.global_position
	var ahead := way.normalized()
	var facing := atan2(-ahead.x, -ahead.z)
	var turn := Basis(Vector3.UP, facing)
	for person in actors:
		var place := Vector3.ZERO
		if person in _guards:
			place = Vector3(-1.0 if person == _guards[0] else 1.0, 0, 0.5)
		elif person in _fans:
			place = Vector3.FORWARD.rotated(Vector3.UP, (_fans.find(person) - 1.5) * 0.55) * 2.3
			person.walk_speed = 1.5
		var spot := goal + turn * place
		person.go_to(spot if life.is_walkable(spot) else goal + ahead * randf_range(1.5, 2.5), _stand.bind(person, facing))


func _stand(person: Person, facing: float) -> void:
	var moves := ["photo", "photo", "cheer", "greet"]
	if person == _star:
		moves = ["greet", "present", "laugh"]
	elif person in _guards:
		moves = ["idle", "look_around"]
	person.start_standing(person.position, facing, moves)
	person.keep_facing(_star if person in _fans else null)


func get_middle() -> Vector3:
	return _star.global_position if is_instance_valid(_star) else global_position


func get_prompt(someone: Person) -> String:
	if someone in _guards:
		return ""
	return "Ask how she is doing" if someone == _star else "Offer to take their photo"


func use(someone: Person, who: Player) -> void:
	if someone == _star:
		who.perform("talk", 3.0, _star.global_position)
		_star.say("bath_mats")
		if not _asked:
			_asked = true
			life.make_ripple("Nobody had asked her that all day.")
	else:
		who.perform("photo", 2.5, someone.global_position)
		take_photo(someone)
		someone.set_moves(["greet", "cheer"])
