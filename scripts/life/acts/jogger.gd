extends Act
## Someone in sports clothes on their morning, noon or evening run.

var _person: Person


func set_up() -> void:
	duration = 300.0
	for i in randi_range(1, 2):
		var file: String = ["sports_male_04", "sports_female_02"][i]
		_person = cast(file, Vector3(i * 0.8, 0.0, 0.0), Vector3.FORWARD, ["stretch"])
		_person.get_model().walk_style = "pace_jog"
		_person.walk_speed = randf_range(2.2, 2.35)


func beat(number: int) -> float:
	if number == 0:
		return randf_range(5.0, 9.0) # Stretch first.
	if number == 1:
		var goal := life.find_spot(global_position, 60.0, 140.0)
		for person in actors:
			if goal.is_finite():
				person.go_to(goal, person.move_on)
	return 30.0


func get_middle() -> Vector3:
	return _person.global_position if is_instance_valid(_person) else global_position
