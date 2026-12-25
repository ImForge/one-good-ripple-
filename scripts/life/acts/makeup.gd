extends Act
## A makeup artist who works right on the sidewalk, and a very patient customer.

var _artist: Person
var _customer: Person
var _brush_spot: Node3D


func set_up() -> void:
	duration = 420.0
	var kit := MeshKit.new()
	var wood := Color(0.62, 0.42, 0.26)
	# A tall folding chair.
	kit.box("cloth", Vector3(0, 0.44, 0), Vector3(0.44, 0.03, 0.42), Color(0.08, 0.08, 0.09))
	kit.box("cloth", Vector3(0, 0.80, 0.22), Vector3(0.46, 0.18, 0.02), Color(0.08, 0.08, 0.09))
	kit.box("plain", Vector3(0, 0.80, 0.2315), Vector3(0.24, 0.05, 0.001), Color(0.95, 0.75, 0.30))
	for x: float in [-0.22, 0.22]:
		kit.bar("wood", Vector3(x, 0.0, -0.20), Vector3(x, 0.44, 0.20), 0.014, 0.014, 6, wood)
		kit.bar("wood", Vector3(x, 0.0, 0.20), Vector3(x, 0.44, -0.20), 0.014, 0.014, 6, wood)
		kit.bar("wood", Vector3(x, 0.40, 0.21), Vector3(x, 0.92, 0.22), 0.014, 0.014, 6, wood)
	# A small table with a mirror ringed by bulbs, palettes and jars.
	kit.box("wood", Vector3(-0.85, 0.74, -0.10), Vector3(0.50, 0.03, 0.75), wood)
	for x: float in [-1.06, -0.64]:
		for z: float in [-0.43, 0.23]:
			kit.bar("wood", Vector3(x, 0, z), Vector3(x, 0.74, z), 0.015, 0.015, 6, wood)
	kit.box("painted_metal", Vector3(-1.02, 1.06, -0.10), Vector3(0.03, 0.52, 0.60), Color(0.95, 0.95, 0.95))
	kit.box("mirror", Vector3(-1.003, 1.06, -0.10), Vector3(0.002, 0.44, 0.52))
	for i in 5:
		for side: float in [-1.0, 1.0]:
			kit.bar("lamp_glow", Vector3(-1.0, 0.86 + i * 0.10, -0.10 + side * 0.28), Vector3(-0.975, 0.86 + i * 0.10, -0.10 + side * 0.28), 0.017, 0.010, 8)
	kit.box("car_dark", Vector3(-0.78, 0.765, 0.08), Vector3(0.20, 0.018, 0.28))
	for i in 12:
		var color := Color.from_hsv(fmod(0.88 + i * 0.035, 1.0), 0.55 + 0.1 * (i % 3), 0.95 - 0.1 * (i % 4))
		kit.bar("cloth", Vector3(-0.835 + (i % 3) * 0.055, 0.774, -0.02 + (i / 3) * 0.062), Vector3(-0.835 + (i % 3) * 0.055, 0.778, -0.02 + (i / 3) * 0.062), 0.021, 0.021, 10, color)
	for i in 5:
		var spot := Vector3(-0.92 + (i % 2) * 0.09, 0.755, -0.40 + i * 0.055)
		kit.bar("painted_metal", spot, spot + Vector3.UP * (0.06 + 0.02 * (i % 3)), 0.017, 0.017, 10, Color.from_hsv(0.92 + i * 0.03, 0.5, 0.8))
	kit.box("cloth", Vector3(0.9, 0.35, -0.35), Vector3(0.42, 0.55, 0.015), Color(0.10, 0.10, 0.12), Basis(Vector3.RIGHT, 0.2))
	add_mesh(kit, Vector3.ZERO, Vector3(0.5, 0.9, 0.5))
	_add_sign()
	_customer = cast_sitting(["female_party_02", "female_adult_03"].pick_random(), Vector3(0, 0, 0.02), Vector3.FORWARD, ["sit"])
	_artist = cast("female_adult_12", Vector3(0.42, 0, -0.62), Vector3(0.02, 0, 0.0), ["idle"])
	_artist.get_model().give(HandThings.make("brush"))
	_brush_spot = Node3D.new()
	add_child(_brush_spot)
	_brush_spot.position = Vector3(0.18, 1.22, -0.30)
	_artist.get_model().hands.hold("right_hand", _brush_spot, Vector3.ZERO)


func _add_sign() -> void:
	var text := Label3D.new()
	text.text = "BUTTERFLY FACE\n$10\n(tears extra)"
	text.font_size = 40
	text.pixel_size = 0.0016
	text.modulate = Color(1.0, 0.93, 0.80)
	text.position = Vector3(0.9, 0.36, -0.362)
	text.rotation = Vector3(-0.2, PI, 0.0)
	text.visibility_range_end = 25.0
	add_child(text)


func _process(_delta: float) -> void:
	# Tiny careful strokes, with a pause to look every few seconds.
	var time := Time.get_ticks_msec() / 1000.0
	var away := smoothstep(0.75, 0.95, sin(time * 0.9))
	_brush_spot.position = Vector3(0.17 + sin(time * 5.1) * 0.018 + away * 0.12, 1.20 + cos(time * 4.3) * 0.022 - away * 0.10, -0.32 - away * 0.08)


func beat(number: int) -> float:
	_artist.get_model().face.target = null
	if number % 3 == 0 and get_player_distance() < 13.0:
		return _artist.say("one_more_wing") + 8.0
	if number % 4 == 2:
		invite(1, 2.1, ["listen", "photo", "nod"], 14.0, _customer)
	return randf_range(5.0, 9.0)


func get_prompt(someone: Person) -> String:
	return "Say it looks amazing" if someone == _customer else ""


func use(_someone: Person, who: Player) -> void:
	who.perform("clap", 3.0, global_position)
	_customer.get_model().show_move("sit_talk")
	if not has_meta("helped"):
		set_meta("helped", true)
		life.make_ripple("You made someone feel beautiful.")
