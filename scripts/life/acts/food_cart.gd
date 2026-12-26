extends Act
## A hot dog cart with a striped umbrella. The cheapest lunch in the city.

const SELLS: Array[String] = ["hotdog", "pretzel", "falafel", "water", "soda", "coffee"]
const CALLS: Array[String] = ["Hot dogs! Get your hot dogs!", "Pretzels, still warm!", "Best falafel on the block!", "Mustard? Ketchup? Both? Both!"]
const THANKS: Array[String] = ["Enjoy, my friend!", "Careful, it's hot!", "Extra napkins, on the house."]

var _seller: Person


func set_up() -> void:
	duration = 1500.0
	var kit := MeshKit.new()
	var steel := Color(0.80, 0.82, 0.84)
	kit.box("metal", Vector3(0, 0.72, 0), Vector3(1.7, 0.66, 0.78), steel)
	kit.box("metal", Vector3(0, 1.07, 0), Vector3(1.8, 0.04, 0.86), Color(0.92, 0.93, 0.94))
	kit.box("plain", Vector3(0, 0.72, -0.395), Vector3(1.6, 0.42, 0.012), Color(0.90, 0.74, 0.10))
	for x: float in [-0.55, 0.0, 0.55]: # The pots.
		kit.box("car_dark", Vector3(x, 1.10, 0.05), Vector3(0.42, 0.03, 0.5))
	for i in 5:
		kit.bar("plain", Vector3(-0.70 + i * 0.075, 1.135, -0.12), Vector3(-0.70 + i * 0.075, 1.135, 0.10), 0.022, 0.022, 7, Color(0.62, 0.24, 0.12))
	for i in 3:
		kit.bar("plain", Vector3(0.40 + i * 0.13, 1.14, 0.04), Vector3(0.40 + i * 0.13, 1.165, 0.04), 0.062, 0.055, 9, Color(0.50, 0.28, 0.10))
	for i in 2:
		kit.bar("plain", Vector3(0.74, 1.09, -0.28 + i * 0.09), Vector3(0.74, 1.27, -0.28 + i * 0.09), 0.026, 0.012, 9, [Color(0.75, 0.08, 0.05), Color(0.92, 0.72, 0.08)][i])
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.34, 0.34]:
			kit.bar("car_dark", Vector3(x - 0.03, 0.20, z), Vector3(x + 0.03, 0.20, z), 0.20, 0.20, 16)
	# The umbrella, one red and one yellow slice at a time.
	kit.bar("painted_metal", Vector3(0.62, 1.05, 0.20), Vector3(0.62, 2.55, 0.20), 0.02, 0.02, 8, steel)
	var top := Vector3(0.0, 2.66, 0.10)
	kit.bar("painted_metal", Vector3(0.62, 2.50, 0.20), top, 0.015, 0.015, 6, steel)
	for i in 10:
		var a := top + Vector3(cos(TAU * i / 10.0) * 1.25, -0.42, sin(TAU * i / 10.0) * 1.25)
		var b := top + Vector3(cos(TAU * (i + 1) / 10.0) * 1.25, -0.42, sin(TAU * (i + 1) / 10.0) * 1.25)
		var tint := Color(0.80, 0.10, 0.08) if i % 2 else Color(0.95, 0.80, 0.18)
		kit.corners("cloth", a, top, top, b, tint)
		kit.corners("cloth", b, top, top, a, tint.darkened(0.25))
		kit.corners("cloth", a + Vector3.DOWN * 0.14, a, b, b + Vector3.DOWN * 0.14, tint)
	add_mesh(kit, Vector3.ZERO, Vector3(1.8, 1.1, 0.86))
	var sign_text := Label3D.new()
	sign_text.text = "HOT DOGS  $4"
	sign_text.font_size = 60
	sign_text.outline_size = 0
	sign_text.pixel_size = 0.0034
	sign_text.modulate = Color(0.65, 0.06, 0.05)
	sign_text.position = Vector3(0, 0.72, -0.405)
	sign_text.rotation.y = PI
	sign_text.visibility_range_end = 40.0
	add_child(sign_text)
	_seller = cast(["male_adult_14", "male_adult_08", "female_adult_08"].pick_random(), Vector3(0.0, 0.0, 0.85), Vector3(0.0, 0.0, -2.0), ["idle", "look_around", "talk_relaxed", "greet"])


func beat(_number: int) -> float:
	if get_player_distance() < 16.0:
		_seller.say_silently(CALLS.pick_random())
	return randf_range(9.0, 20.0)


func get_prompt(_someone: Person) -> String:
	return "Buy something to eat"


func use(_person: Person, who: Player) -> void:
	_seller.keep_facing(who)
	var hud := Hud.find(self)
	if hud:
		_show_menu(who, hud)


func _show_menu(who: Player, hud: Hud) -> void:
	var lines: Array[Array] = []
	for item in SELLS:
		lines.append([item, Goods.ALL[item].name, Goods.write_price(Goods.get_price(item))])
	hud.panel.open("HOT DOG CART", lines, "Number: buy    Tab: more    E: close", _seller, _sell.bind(who, hud))


func _sell(item: String, who: Player, hud: Hud) -> void:
	if who.wallet.pay(Goods.get_price(item)):
		who.wallet.add(item)
		Sounds.play("coins", self, _seller.global_position + Vector3.UP, -5.0, 14.0)
		_seller.say_silently(THANKS.pick_random())
	else:
		_seller.say_silently("No money? Come back later, I'm here all day.")
	_show_menu(who, hud)
