extends Act
## A stranger on a wooden crate who tells everyone they are doing fine.

var _speaker: Person


func set_up() -> void:
	var kit := MeshKit.new()
	var wood := Color(0.66, 0.48, 0.30)
	for i in 4:
		kit.box("wood", Vector3(0, 0.29, -0.21 + i * 0.14), Vector3(0.62, 0.025, 0.12), wood)
	for side: float in [-1.0, 1.0]:
		for y: float in [0.05, 0.16, 0.25]:
			kit.box("wood", Vector3(0, y, side * 0.255), Vector3(0.62, 0.075, 0.02), wood)
			kit.box("wood", Vector3(side * 0.30, y, 0), Vector3(0.02, 0.075, 0.50), wood)
	add_mesh(kit, Vector3.ZERO, Vector3(0.62, 0.30, 0.52))
	_speaker = cast(["male_adult_03", "gardener_male_01"].pick_random(), Vector3(0, 0.30, 0), Vector3(0, 0.30, -1), ["present", "talk_excited", "present", "cheer"])


func beat(number: int) -> float:
	if number < 8 and number % 2 == 0:
		invite(1, 2.5, ["listen", "nod", "clap", "photo"], 24.0, _speaker)
	if number % 4 == 1 and get_player_distance() < 18.0:
		return _speaker.say("doing_better") + 4.0
	if number % 9 == 6 and get_player_distance() < 25.0:
		Sounds.play("cheer", self, global_position + Vector3.UP, -12.0, 30.0)
	return randf_range(3.0, 6.0)


func get_prompt(_someone: Person) -> String:
	return "Cheer"


func use(_someone: Person, who: Player) -> void:
	who.perform("cheer", 4.0, global_position)
	invite(2, 2.5, ["clap", "cheer"], 14.0, _speaker)
