extends Act
## A first date at a tiny table on the sidewalk, with a real candle.

var _him: Person
var _her: Person
var _flame: OmniLight3D


func set_up() -> void:
	duration = 420.0
	_set_table()
	_him = cast_sitting(["male_adult_09", "male_adult_10", "male_adult_20"].pick_random(), Vector3(0, 0, 0.72), Vector3.ZERO, ["sit_think"])
	_her = cast_sitting(["female_adult_01", "female_party_02", "female_adult_17"].pick_random(), Vector3(0, 0, -0.72), Vector3.ZERO, ["sit"])
	_him.get_model().face.target = _her
	_her.get_model().face.target = _him


func _set_table() -> void:
	var kit := MeshKit.new()
	var iron := Color(0.10, 0.13, 0.11)
	kit.bar("painted_metal", Vector3(0, 0, 0), Vector3(0, 0.03, 0), 0.24, 0.22, 20, iron)
	kit.bar("painted_metal", Vector3(0, 0.03, 0), Vector3(0, 0.72, 0), 0.025, 0.025, 10, iron)
	kit.bar("cloth", Vector3(0, 0.72, 0), Vector3(0, 0.745, 0), 0.40, 0.40, 28, Color(0.90, 0.88, 0.84))
	kit.bar("cloth", Vector3(0, 0.60, 0), Vector3(0, 0.735, 0), 0.43, 0.405, 28, Color(0.72, 0.10, 0.12), false)
	# Candle in a bottle, two coffees, one cake with two forks.
	kit.bar("car_glass", Vector3(0, 0.745, 0), Vector3(0, 0.86, 0), 0.035, 0.030, 12)
	kit.bar("car_glass", Vector3(0, 0.86, 0), Vector3(0, 0.92, 0), 0.030, 0.013, 12)
	kit.bar("plain", Vector3(0, 0.92, 0), Vector3(0, 1.02, 0), 0.010, 0.010, 8, Color(0.95, 0.92, 0.82))
	kit.bar("lamp_glow", Vector3(0, 1.025, 0), Vector3(0, 1.055, 0), 0.007, 0.001, 8)
	for side: float in [-1.0, 1.0]:
		kit.bar("plain", Vector3(0.12 * side, 0.745, 0.20 * side), Vector3(0.12 * side, 0.755, 0.20 * side), 0.07, 0.08, 16, Color(0.95, 0.95, 0.94))
		kit.bar("plain", Vector3(0.12 * side, 0.755, 0.20 * side), Vector3(0.12 * side, 0.82, 0.20 * side), 0.028, 0.040, 14, Color(0.95, 0.95, 0.94))
		kit.box("metal", Vector3(-0.17, 0.752, 0.07 * side), Vector3(0.12, 0.003, 0.012), Color(0.8, 0.8, 0.8))
	kit.box("cloth", Vector3(-0.20, 0.785, 0.0), Vector3(0.10, 0.06, 0.07), Color(0.34, 0.18, 0.10))
	kit.box("cloth", Vector3(-0.20, 0.822, 0.0), Vector3(0.10, 0.014, 0.07), Color(0.96, 0.92, 0.88))
	for side: float in [-1.0, 1.0]:
		_draw_chair(kit, side, iron)
	add_mesh(kit, Vector3.ZERO, Vector3(0.7, 0.8, 0.7))
	_flame = OmniLight3D.new()
	_flame.light_color = Color(1.0, 0.72, 0.38)
	_flame.light_energy = 0.6
	_flame.omni_range = 2.2
	_flame.position = Vector3(0, 1.12, 0)
	add_child(_flame)


func _draw_chair(kit: MeshKit, side: float, color: Color) -> void:
	var z := side * 0.74
	kit.bar("cloth", Vector3(0, 0.42, z), Vector3(0, 0.455, z), 0.20, 0.21, 20, Color(0.45, 0.28, 0.16))
	for x: float in [-0.15, 0.15]:
		for depth: float in [-0.14, 0.15]:
			kit.bar("painted_metal", Vector3(x * 1.15, 0.0, z + side * depth * 1.15), Vector3(x, 0.42, z + side * depth), 0.011, 0.011, 6, color)
		kit.bar("painted_metal", Vector3(x, 0.42, z + side * 0.17), Vector3(x * 0.9, 0.86, z + side * 0.24), 0.011, 0.011, 6, color)
	for y: float in [0.62, 0.86]:
		kit.bar("painted_metal", Vector3(-0.145, y, z + side * (0.17 + (y - 0.42) * 0.16)), Vector3(0.145, y, z + side * (0.17 + (y - 0.42) * 0.16)), 0.010, 0.010, 6, color)


func beat(number: int) -> float:
	_him.get_model().face.target = _her
	_her.get_model().face.target = _him
	match number % 6:
		0:
			_him.get_model().show_move("sit_talk")
			return (_him.say("like_food") if get_player_distance() < 14.0 else 3.0) + 1.0
		1:
			_him.get_model().show_move("sit_think")
			_her.get_model().show_move("sit_talk")
			return (_her.say("candle") if get_player_distance() < 14.0 else 3.0) + 1.5
		_:
			_him.get_model().show_move(["sit", "sit_talk", "sit_think"].pick_random())
			_her.get_model().show_move(["sit", "sit_look", "sit_talk"].pick_random())
			return randf_range(5.0, 9.0)


func _process(_delta: float) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	_flame.light_energy = 0.6 + sin(time * 11.0) * 0.06 + sin(time * 17.3) * 0.05


func get_prompt(_someone: Person) -> String:
	return "Give a thumbs up"


func use(_someone: Person, who: Player) -> void:
	who.perform("greet", 2.5, global_position)
	_her.get_model().show_move("sit_talk")
	if not has_meta("helped"):
		set_meta("helped", true)
		life.make_ripple("He looks a lot less nervous now.")
