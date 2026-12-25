extends Act
## Someone out with their dog. It sniffs, wags and sometimes has an opinion.

var _person: Person
var _dog: Dog


func set_up() -> void:
	duration = 400.0
	_person = cast(["female_adult_05", "male_adult_08", "female_adult_08", "male_adult_12"].pick_random(), Vector3.ZERO, Vector3.FORWARD, ["idle"])
	_person.walk_speed = 1.15
	_person.start_walking(_person.position)
	_dog = Dog.new()
	_dog.breed = ["dog_beagle", "dog_germanshepard"].pick_random()
	add_child(_dog)
	_dog.global_position = _person.global_position + Vector3(0.8, 0.0, 0.0)
	_dog.follow(_person, Vector3(0.65, 0.0, -0.75))
	_dog.add_leash(_person)


func beat(_number: int) -> float:
	# Dogs bark at other dogs, at helicopters, and at you if you run.
	if get_player_distance() < 8.0 and player.get_ground_speed() > 3.5 or randf() < 0.12:
		_dog.bark(randi_range(1, 3))
	return randf_range(3.0, 7.0)


func get_middle() -> Vector3:
	return _person.global_position if is_instance_valid(_person) else global_position


func get_prompt(_someone: Person) -> String:
	return "Pet the dog"


func use(_someone: Person, who: Player) -> void:
	who.perform("crouch", 3.5, _dog.global_position)
	_dog.be_happy(6.0)
