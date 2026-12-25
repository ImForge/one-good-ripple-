class_name GymCrew
extends Act
## The regulars: they fill most of the machines, and a coach walks around.

const REGULARS: Array[String] = [
	"sports_male_03", "sports_female_02", "sports_male_02", "male_adult_20", "female_adult_14", "male_adult_08", "male_adult_06",
]

var home: EnterableBuilding

var _coach: Person


func _ready() -> void:
	life = get_tree().get_first_node_in_group("street_life") as StreetLife
	player = get_tree().get_first_node_in_group("player") as Player
	if life == null:
		return # Some tests run without people.
	duration = INF
	var stations := get_parent().find_children("*", "GymStation", false, false)
	stations.shuffle()
	var files := REGULARS.duplicate()
	files.shuffle()
	# One of each machine stays free for you.
	var used := {}
	for station: GymStation in stations:
		var others := stations.filter(func(other: GymStation) -> bool: return other.exercise == station.exercise)
		if files.is_empty() or used.get(station.exercise, 0) >= others.size() - 1:
			continue
		used[station.exercise] = used.get(station.exercise, 0) + 1
		_add_regular(files.pop_back(), station)
	# And single machines are taken now and then too, but never both of these.
	for exercise: String in ["pull_up", "punch"]:
		if randf() < 0.5 and not files.is_empty():
			for station: GymStation in stations:
				if station.exercise == exercise and station.athlete == null:
					_add_regular(files.pop_back(), station)
			break
	var middle := Vector3((home.strip_right + home.right) / 2.0 + 0.3, home.floor_y(0), home.stair_back - 1.2)
	_coach = cast("sports_male_04", middle, middle + Vector3(-1.0, 0.0, 1.0), ["idle", "clap", "look_around", "talk", "stretch"])
	if home.right - home.strip_right > 7.0:
		for i in 2: # On the mats.
			var mat := Vector3(middle.x + 0.6 - 0.3 + (i * 2 - 1.5) * 1.05, home.floor_y(0), home.stair_front - 2.6)
			if not files.is_empty():
				cast(files.pop_back(), mat, mat + Vector3(-1.0, 0.0, 0.0), ["stretch", "stretch", "clap", "look_around"])
	var speaker := add_music("boombox", middle + Vector3.UP * 2.4, -13.0, 16.0)
	speaker.bus = &"Effects"


func _add_regular(file: String, station: GymStation) -> void:
	var person := life.crowd.make_actor(file, self)
	actors.append(person)
	station.add_athlete(person)


func beat(number: int) -> float:
	if _coach and get_player_distance() < 7.0:
		# When you train, he cheers for you.
		_coach.keep_facing(player if player.station else null)
		if number % 2 == 0 or player.station:
			return _coach.say("two_more") + randf_range(9.0, 16.0)
	return 5.0


func get_middle() -> Vector3:
	return _coach.global_position if is_instance_valid(_coach) else global_position


func _exit_tree() -> void:
	for person in actors:
		if is_instance_valid(person):
			life.crowd.people.erase(person)
			person.queue_free()
