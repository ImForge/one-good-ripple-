extends Act
## A blanket on the lawn: somebody lies in the sun, and the others talk over them.

const LINES: Array[String] = ["Are you asleep?", "He's asleep.", "Who forgot the plates?", "This is the life.", "There's an ant in my lemonade.", "Five more minutes."]


func set_up() -> void:
	var kit := MeshKit.new()
	var red := Color(0.76, 0.16, 0.16)
	for x in 8:
		for z in 6:
			if (x + z) % 2 == 0:
				kit.box("cloth", Vector3(-1.05 + x * 0.30, 0.05, -0.75 + z * 0.30), Vector3(0.30, 0.012, 0.30), red)
			else:
				kit.box("cloth", Vector3(-1.05 + x * 0.30, 0.05, -0.75 + z * 0.30), Vector3(0.30, 0.012, 0.30), Color(0.94, 0.92, 0.88))
	kit.box("slats", Vector3(0.95, 0.20, 0.55), Vector3(0.46, 0.28, 0.32), Color(0.66, 0.47, 0.26)) # The basket.
	kit.box("slats", Vector3(0.95, 0.36, 0.44), Vector3(0.48, 0.03, 0.18), Color(0.58, 0.40, 0.22))
	for i in 3:
		kit.bar("plain", Vector3(0.55, 0.056, 0.1 + i * 0.24), Vector3(0.55, 0.07, 0.1 + i * 0.24), 0.10, 0.11, 14, Color(0.95, 0.95, 0.93))
	add_mesh(kit)
	for i in 3:
		var snack := ShopFittings.make_item(["apple", "sandwich", "juice"][i])
		snack.position = Vector3(0.55, 0.075, 0.1 + i * 0.24)
		snack.visibility_range_end = 30.0
		add_child(snack)
	var sleeper := cast(["male_adult_04", "female_adult_08"].pick_random(), Vector3(-0.35, 0.06, 0.35), Vector3(-0.35, 0, -2), ["lie"])
	sleeper.get_model().no_things = true
	cast("female_adult_14", Vector3(1.5, 0, -0.5), Vector3(0, 0, -1.6), ["talk", "laugh", "drink"])
	cast("male_adult_06", Vector3(0.1, 0, -1.75), Vector3(1.5, 0, -0.5), ["listen", "talk_relaxed", "laugh", "stretch"])


func beat(number: int) -> float:
	var talker := actors[1 + number % 2]
	if get_player_distance() < 14.0 and is_ready(talker):
		talker.say_silently(LINES.pick_random())
	return randf_range(7.0, 13.0)
