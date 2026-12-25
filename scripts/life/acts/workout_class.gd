extends Act
## An outdoor class doing exactly the same exercise, led by a very loud coach.

const MOVES: Array[String] = ["stretch", "clap", "cheer", "dance", "jog"]

var _coach: Person


func set_up() -> void:
	duration = 300.0
	var kit := MeshKit.new()
	var files: Array[String] = ["sports_female_02", "sports_male_03", "female_adult_14", "sports_male_02", "male_adult_08"]
	for i in files.size():
		var spot := Vector3((i % 3 - 1) * 1.35 + (0.65 if i > 2 else 0.0), 0, 0.3 + (i / 3) * 1.4)
		kit.box("cloth", spot + Vector3.UP * 0.006, Vector3(0.62, 0.012, 1.15), Color.from_hsv(0.52 + i * 0.09, 0.5, 0.62))
		cast(files[i], spot, spot + Vector3.FORWARD, ["stretch"])
	for i in 2:
		kit.bar("plain", Vector3(1.9, 0.0, -0.8 + i * 0.16), Vector3(1.9, 0.20, -0.8 + i * 0.16), 0.033, 0.033, 12, Color(0.35, 0.65, 0.85))
		kit.bar("plain", Vector3(1.9, 0.20, -0.8 + i * 0.16), Vector3(1.9, 0.23, -0.8 + i * 0.16), 0.018, 0.018, 10, Color(0.9, 0.9, 0.9))
	add_mesh(kit)
	_coach = cast("sports_male_04", Vector3(0, 0, -1.6), Vector3.ZERO, ["stretch"])


func beat(number: int) -> float:
	# All of them at the very same moment. That is the joke, and the point.
	var move := MOVES[number % MOVES.size()]
	for person in actors:
		person.set_moves([move])
	if number % 3 == 1 and get_player_distance() < 16.0:
		_coach.say("two_more")
	return 8.0


func get_prompt(_someone: Person) -> String:
	return "Join in"


func use(_someone: Person, who: Player) -> void:
	who.perform(MOVES[maxi(_beat - 1, 0) % MOVES.size()], 8.0, _coach.global_position)
	_coach.say("two_more")
