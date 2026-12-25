extends Act
## An old man having a serious talk with a pigeon about its behavior.

var _man: Person
var _bird: Bird


func set_up() -> void:
	_man = cast(["male_adult_03", "gardener_male_01"].pick_random(), Vector3(0, 0, 0.75), Vector3.ZERO, ["talk", "annoyed", "shrug", "think"])
	_bird = Bird.new()
	_bird.is_pigeon = true
	add_child(_bird)
	_bird.position = Vector3(0, 0, -0.35)
	_bird.rotation.y = PI
	_bird.home = _bird.global_position
	var kit := MeshKit.new()
	# The evidence.
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		if i == 4 or i == 5:
			continue # Someone took a bite.
		kit.bar("cloth", Vector3(cos(a) * 0.042, 0.022, sin(a) * 0.042), Vector3(cos(b) * 0.042, 0.022, sin(b) * 0.042), 0.021, 0.021, 8, Color(0.74, 0.50, 0.27))
	add_mesh(kit, Vector3(0.18, 0, -0.55))


func beat(number: int) -> float:
	if number % 4 == 1:
		invite(1, 2.4, ["laugh", "photo", "text"], 12.0, _man)
	if number % 3 == 0 and get_player_distance() < 12.0:
		return _man.say("gerald") + 4.0
	return randf_range(4.0, 8.0)


func get_prompt(_someone: Person) -> String:
	return "Take Gerald's side"


func use(_someone: Person, who: Player) -> void:
	who.perform("shrug", 3.0, _man.global_position)
	_man.set_moves(["laugh_loud"])
