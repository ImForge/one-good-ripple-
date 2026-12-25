extends Act
## A man who found the best listener in Manhattan. It is a traffic cone.

var _man: Person


func set_up() -> void:
	var kit := MeshKit.new()
	kit.block("plain", Vector3.ZERO, Vector3(0.38, 0.035, 0.38), Color(0.92, 0.30, 0.06))
	kit.bar("plain", Vector3(0, 0.035, 0), Vector3(0, 0.70, 0), 0.145, 0.028, 20, Color(0.95, 0.32, 0.06))
	kit.bar("plain", Vector3(0, 0.28, 0), Vector3(0, 0.42, 0), 0.106, 0.082, 20, Color(0.95, 0.95, 0.93))
	kit.bar("plain", Vector3(0, 0.50, 0), Vector3(0, 0.58, 0), 0.067, 0.053, 20, Color(0.95, 0.95, 0.93))
	# He gave it a tie. Of course he did.
	kit.box("cloth", Vector3(0, 0.44, 0.088), Vector3(0.035, 0.05, 0.012), Color(0.12, 0.18, 0.45), Basis(Vector3.RIGHT, -0.17))
	kit.box("cloth", Vector3(0, 0.31, 0.110), Vector3(0.055, 0.22, 0.008), Color(0.12, 0.18, 0.45), Basis(Vector3.RIGHT, -0.17))
	add_mesh(kit, Vector3(0, 0, -0.45), Vector3(0.3, 0.6, 0.3))
	_man = cast("male_adult_05", Vector3(0, 0, 0.5), Vector3(0, 0, -0.45), ["talk_relaxed", "laugh", "listen", "nod", "talk_excited"])


func beat(number: int) -> float:
	if number % 3 == 1:
		invite(1, 2.2, ["think", "photo", "shrug"], 10.0, _man)
	if number % 2 == 0 and get_player_distance() < 11.0:
		return _man.say("best_listener") + 6.0
	return randf_range(4.0, 8.0)


func get_prompt(_someone: Person) -> String:
	return "Listen for a while"


func use(_someone: Person, who: Player) -> void:
	who.perform("listen", 8.0, _man.global_position)
	if not has_meta("helped"):
		set_meta("helped", true)
		life.make_ripple("Now he has two good listeners.")
