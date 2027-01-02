extends Act
## Three wooden stalls under strings of lights. In winter they sell hot things and wool
## around a decorated tree, and in the other seasons fruit and flowers.

const WINTER: Array[Dictionary] = [
	{name = "HOT DRINKS", sells = ["cocoa", "tea", "coffee", "donut"], keeper = "female_adult_07", tint = Color(0.66, 0.13, 0.12), calls = ["Hot cocoa! Warms you from the inside!", "Cold hands? I can fix that!"]},
	{name = "WARM BAKERY", sells = ["pretzel", "muffin", "bagel", "chocolate"], keeper = "male_adult_08", tint = Color(0.14, 0.38, 0.24), calls = ["Pretzels, right out of the oven!", "Smell that? That's butter."]},
	{name = "WOOL & GIFTS", sells = ["scarf", "beanie", "toy_car", "pocket_watch"], keeper = "female_adult_09", tint = Color(0.18, 0.28, 0.52), calls = ["Scarves! I knitted every one myself!", "Gifts for people who have everything!"]},
]
const SUMMER: Array[Dictionary] = [
	{name = "FRESH FRUIT", sells = ["apple", "orange", "juice", "water"], keeper = "gardener_male_01", tint = Color(0.20, 0.48, 0.22), calls = ["Apples! Picked this morning!", "Try one, it's on me. Well, a dollar."]},
	{name = "FLOWERS", sells = ["rose", "tulips", "bouquet", "succulent"], keeper = "female_adult_09", tint = Color(0.78, 0.40, 0.56), calls = ["Flowers! For someone, or for no reason!", "Tulips just came in!"]},
	{name = "BREAD & CAKE", sells = ["bagel", "muffin", "pretzel", "donut"], keeper = "male_adult_08", tint = Color(0.82, 0.60, 0.22), calls = ["Still warm! The bread, not me!", "Muffins! Nobody is sad with a muffin!"]},
]
const GUESTS: Array[String] = ["female_adult_03", "male_adult_09", "female_adult_06", "male_adult_04", "female_adult_12"]
const ROUND := 4.3             ## The stalls stand this far from the middle.

var stalls: Array[Dictionary] = []
var _sellers: Array[Person] = []

var _glow: OmniLight3D


func set_up() -> void:
	var is_winter := Seasons.get_cover(self) > ParkScenes.WINTER_FROM
	stalls = WINTER if is_winter else SUMMER
	var kit := MeshKit.new()
	var tips: Array[Vector3] = []
	for i in 3:
		# A half circle that is open to the front, which is -Z.
		var angle := (i - 1) * 1.25
		var back := Vector3(sin(angle), 0, cos(angle))
		var turn := Basis(Vector3.UP, angle)
		kit.place = Transform3D(turn, back * ROUND)
		_build_stall(kit, stalls[i].tint, is_winter)
		tips.append(back * (ROUND - 1.1) + Vector3.UP * 2.55)
		_block(back * ROUND, angle)
		_stock(stalls[i].sells, back * ROUND, turn)
		var words := add_sign(stalls[i].name, back * (ROUND - 1.13) + Vector3.UP * 2.28, 0.21, Color(1.0, 0.95, 0.82))
		words.rotation.y = angle + PI
		var seller := cast(stalls[i].keeper, back * (ROUND + 0.75), Vector3.ZERO, ["idle", "look_around", "talk_relaxed", "greet"])
		_sellers.append(seller)
		if is_winter:
			seller.get_model().give(HandThings.make_scarf(), "Bip01 Neck")
	kit.place = Transform3D.IDENTITY
	for i in 2 if Handheld.is_on() else 5: # People who can't decide.
		var stall := i % 3
		var angle := (stall - 1) * 1.25 + (0.22 if i > 2 else -0.14)
		var spot := Vector3(sin(angle), 0, cos(angle)) * (ROUND - 1.75)
		var guest := cast(GUESTS[i], spot, spot * 2.0, ["think", "look_around", "talk", "nod", "wait"])
		if is_winter:
			guest.get_model().give(HandThings.make_scarf(), "Bip01 Neck")
	var poles: Array[Vector3] = [Vector3(-3.9, 0, -2.3), Vector3(3.9, 0, -2.3)]
	for foot in poles:
		kit.bar("painted_metal", foot, foot + Vector3.UP * 3.1, 0.045, 0.035, 8, Color(0.13, 0.20, 0.17))
	var peak := Vector3(0, 4.35, -0.4)
	if is_winter:
		_build_tree(kit, Vector3(0, 0, -0.4))
	else:
		peak.y = 3.4
		kit.bar("painted_metal", Vector3(0, 0, -0.4), peak, 0.05, 0.035, 8, Color(0.13, 0.20, 0.17))
	for tip in tips + [poles[0] + Vector3.UP * 3.05, poles[1] + Vector3.UP * 3.05]:
		LightString.hang(kit, peak + Vector3.DOWN * 0.1, tip, 0.25)
	add_mesh(kit)
	_block(Vector3(0, 0, -0.4), 0.0, Vector3(0.9, 2.0, 0.9) if is_winter else Vector3(0.15, 2.0, 0.15))
	if not Handheld.is_on():
		_glow = OmniLight3D.new()
		_glow.position = Vector3(0, 2.6, 1.0)
		_glow.light_color = Color(1.0, 0.76, 0.48)
		_glow.omni_range = 9.0
		add_child(_glow)


func beat(number: int) -> float:
	if _glow: # Brighter at night, when you need it.
		_glow.light_energy = 0.6 + 3.0 * DayTime.get_night(self)
	if get_player_distance() < 18.0 and is_ready(_sellers[number % 3]):
		_sellers[number % 3].say_silently((stalls[number % 3].calls as Array).pick_random())
	return randf_range(5.0, 10.0)


func get_prompt(someone: Person) -> String:
	return "Buy something" if someone in _sellers else ""


func use(someone: Person, who: Player) -> void:
	var number := _sellers.find(someone)
	var hud := Hud.find(self)
	if number >= 0 and hud:
		_show(number, who, hud)


func _show(number: int, who: Player, hud: Hud) -> void:
	var lines: Array[Array] = []
	for item: String in stalls[number].sells:
		lines.append([item, Goods.ALL[item].name, Goods.write_price(Goods.get_price(item))])
	hud.panel.open(stalls[number].name, lines, "Number: buy    E: close", _sellers[number], _sell.bind(number, who, hud))


func _sell(item: String, number: int, who: Player, hud: Hud) -> void:
	if who.wallet.pay(Goods.get_price(item)):
		who.wallet.add(item)
		Sounds.play("coins", self, _sellers[number].global_position + Vector3.UP, -5.0, 14.0)
		_sellers[number].say_silently(["Enjoy!", "Thank you, neighbor!", "Good choice!"].pick_random())
	else:
		_sellers[number].say_silently("Come back when you have a little more. I'm not going anywhere.")
	_show(number, who, hud)


# ---------- Wood and cloth ----------

## The front looks toward -Z.
func _build_stall(kit: MeshKit, tint: Color, is_winter: bool) -> void:
	var wood := Color(0.52, 0.36, 0.23)
	for x: float in [-1.15, 1.15]:
		for z: float in [-0.45, 1.25]:
			kit.block("slats", Vector3(x, 0, z), Vector3(0.10, 2.35 if z > 0 else 2.55, 0.10), wood.darkened(0.2))
	for i in 5: # The counter.
		kit.box("slats", Vector3(0, 0.14 + i * 0.18, -0.42), Vector3(2.3, 0.165, 0.04), wood.lightened(0.04 * (i % 2)))
	kit.box("slats", Vector3(0, 0.95, -0.22), Vector3(2.5, 0.06, 0.62), wood.lightened(0.12))
	for i in 12: # The back wall.
		kit.box("slats", Vector3(0, 0.1 + i * 0.185, 1.27), Vector3(2.3, 0.17, 0.03), wood.darkened(0.10 * (i % 3)))
	var low := Vector3(0, 2.36, 1.5)
	var high := Vector3(0, 2.62, -0.85)
	var lean := atan2(high.y - low.y, low.z - high.z)
	for i in 10: # A striped roof.
		kit.box("cloth", (low + high) / 2.0 + Vector3(-1.26 + i * 0.28, 0, 0), Vector3(0.28, 0.03, low.distance_to(high)), tint if i % 2 else Color(0.93, 0.90, 0.84), Basis(Vector3.RIGHT, lean))
		kit.box("cloth", high + Vector3(-1.26 + i * 0.28, -0.09, 0), Vector3(0.28, 0.18, 0.02), tint if i % 2 else Color(0.93, 0.90, 0.84))
	if is_winter:
		kit.box("plain", (low + high) / 2.0 + Vector3.UP * 0.09, Vector3(2.74, 0.14, low.distance_to(high) - 0.1), Color(0.93, 0.95, 0.98), Basis(Vector3.RIGHT, lean))
	kit.box("slats", Vector3(0, 2.28, -0.93 + 0.84 - 1.02), Vector3(1.7, 0.30, 0.03), tint.darkened(0.45))
	LightString.hang(kit, Vector3(-1.3, 2.45, -0.9), Vector3(1.3, 2.45, -0.9), 0.1)


func _block(where: Vector3, angle: float, size := Vector3(2.5, 2.2, 0.75)) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.collision_layer = CityBuilder.LAYER_PEOPLE
	body.transform = Transform3D(Basis(Vector3.UP, angle), where + Vector3.UP * size.y / 2.0)
	body.add_child(shape)
	add_child(body)


func _stock(items: Array, where: Vector3, turn: Basis) -> void:
	for i in 8:
		var thing := ShopFittings.make_item(items[i % items.size()])
		thing.transform = Transform3D(turn * Basis(Vector3.UP, PI), where + turn * Vector3(-1.0 + i * 0.285, 0.985, -0.28 + 0.16 * (i % 2)))
		thing.visibility_range_end = 32.0
		add_child(thing)


## A fir with balls and lights, and a star on top.
func _build_tree(kit: MeshKit, where: Vector3) -> void:
	kit.bar("plain", where, where + Vector3.UP * 0.9, 0.13, 0.10, 8, Color(0.30, 0.20, 0.13))
	for i in 7:
		var y := 0.65 + i * 0.50
		var wide := 1.28 - i * 0.165
		kit.bar("plain", where + Vector3.UP * y, where + Vector3.UP * (y + 0.72), wide, wide * 0.28, 13, Color(0.07, 0.24 + 0.015 * (i % 3), 0.13))
		for k in 9:
			var angle := TAU * k / 9.0 + i * 0.7
			var spot := where + Vector3(cos(angle) * wide * 0.96, y + 0.05, sin(angle) * wide * 0.96)
			if k % 3 == 0:
				kit.bar("metal", spot + Vector3.DOWN * 0.09, spot, 0.055, 0.04, 8, [Color(0.85, 0.10, 0.10), Color(0.92, 0.70, 0.20), Color(0.20, 0.40, 0.85)][(i + k / 3) % 3])
			else:
				kit.bar("lamp_glow", spot, spot + Vector3.UP * 0.05, 0.028, 0.012, 6, LightString.BULBS[(i + k) % 5])
	var star := where + Vector3.UP * 4.42
	for i in 5:
		var angle := TAU * i / 5.0
		kit.bar("lamp_glow", star, star + Vector3(sin(angle), cos(angle), 0) * 0.30, 0.075, 0.005, 5, Color(1.0, 0.86, 0.45))
