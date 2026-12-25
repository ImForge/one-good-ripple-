class_name GymBuilder
extends Object
## Fills the ground floor of a building with a neighborhood gym.

const IRON := Color(0.13, 0.13, 0.14)
const RED := Color(0.72, 0.10, 0.10)
const PLATES: Array[Color] = [Color(0.10, 0.10, 0.11), Color(0.60, 0.10, 0.10), Color(0.12, 0.22, 0.50)]


static func furnish(home: EnterableBuilding, root: Node3D, kit: MeshKit) -> void:
	InteriorBuilder.add_hall_and_bathroom(home, root, kit, 0)
	var y := home.floor_y(0)
	var top := y + home.story - EnterableBuilding.SLAB
	var x0 := home.strip_right + EnterableBuilding.PARTITION
	var middle_x := (x0 + home.right) / 2.0
	kit.place = Transform3D.IDENTITY

	_add_lights(home, root, kit, x0, top)
	_add_mirror(home, root, kit, x0, y)

	# In front of the mirror: dumbbells and squats, both facing it.
	var gym := Node3D.new()
	gym.name = "Gym"
	root.add_child(gym)
	var facing_mirror := PI / 2.0
	_add_station(gym, "curl", Vector3(x0 + 1.55, y, home.stair_front - 0.35), facing_mirror)
	_add_squat_rack(gym, kit, Vector3(x0 + 2.05, y, home.stair_back + 0.55), facing_mirror)
	_add_dumbbell_rack(kit, Vector3(home.right - 0.28, y, home.stair_front - 0.35))

	# Treadmills look out of the front windows, so the whole street sees you sweat.
	var count := clampi(floori((home.right - x0 - 1.7) / 1.15), 1, 4)
	for i in count:
		_add_treadmill(gym, kit, Vector3(home.right - 0.65 - i * 1.15, y, home.front - 1.30))

	# The back room.
	var back_start := home.stair_back - 2.2
	var benches := 2 if home.right - x0 > 7.0 else 1
	for i in benches:
		_add_bench(gym, kit, Vector3(home.right - 1.15 - i * 3.2, y, back_start - 1.0))
	_add_pull_up_bar(gym, kit, Vector3(home.right - 1.2, y, home.back + 1.1), top)
	_add_bag(gym, kit, Vector3(x0 + 1.1, y, home.back + 1.9), top)
	_add_extras(home, root, kit, x0, y, middle_x)
	if home.right - x0 > 7.0:
		_fill_big_room(home, kit, y, middle_x)

	kit.place = Transform3D.IDENTITY
	var crew := GymCrew.new()
	crew.home = home
	gym.add_child(crew)


static func _add_station(gym: Node3D, exercise: String, spot: Vector3, turn: float, bar: Node3D = null) -> GymStation:
	var station := GymStation.new()
	station.name = exercise.to_pascal_case()
	station.position = spot
	station.rotation.y = turn
	station.setup(exercise, bar)
	gym.add_child(station, true)
	return station


static func _add_lights(home: EnterableBuilding, root: Node3D, kit: MeshKit, x0: float, top: float) -> void:
	var z := home.front - 1.6
	kit.collide = false
	while z > home.back + 0.8:
		var middle := Vector3((x0 + home.right) / 2.0, top, z)
		kit.box("strobe", middle + Vector3.DOWN * 0.03, Vector3((home.right - x0) * 0.7, 0.03, 0.07))
		kit.box("car_dark", middle + Vector3.DOWN * 0.012, Vector3((home.right - x0) * 0.7 + 0.06, 0.024, 0.13))
		var light := OmniLight3D.new()
		light.position = middle + Vector3.DOWN * 0.5
		light.light_color = Color(0.93, 0.96, 1.0)
		light.light_energy = 1.5
		light.omni_attenuation = 0.8
		light.omni_range = 6.5
		light.light_cull_mask = EnterableBuilding.INDOOR_LAYER | Mirror.ONLY_MIRRORS
		light.name = "Lamp"
		root.add_child(light, true)
		z -= 3.4
	# A pink strip along the wall, because every gym has one.
	kit.box("pink_glow", Vector3(home.right - 0.012, top - 0.35, (home.front + home.back) / 2.0), Vector3(0.02, 0.035, home.front - home.back - 0.4))
	kit.collide = true


## Between the gym door and the locker room door.
static func _add_mirror(home: EnterableBuilding, root: Node3D, kit: MeshKit, x0: float, y: float) -> void:
	var from := home.stair_back - 0.66
	var to := home.stair_front + 0.66
	var mirror := Mirror.new()
	mirror.name = "Mirror"
	mirror.size = Vector2(to - from, 2.15)
	mirror.position = Vector3(x0 + 0.03, y + 0.12 + 2.15 / 2.0, (from + to) / 2.0)
	mirror.rotation.y = PI / 2.0
	root.add_child(mirror)
	kit.collide = false
	for edge: float in [from - 0.02, to + 0.02]:
		kit.box("car_dark", Vector3(x0 + 0.02, y + 1.195, edge), Vector3(0.04, 2.19, 0.04))
	for edge: float in [y + 0.10, y + 2.29]:
		kit.box("car_dark", Vector3(x0 + 0.02, edge, (from + to) / 2.0), Vector3(0.04, 0.04, to - from + 0.08))
	kit.collide = true


static func _add_dumbbell_rack(kit: MeshKit, spot: Vector3) -> void:
	kit.place = Transform3D(Basis.IDENTITY, spot)
	for z: float in [-1.0, 1.0]:
		kit.box("painted_metal", Vector3(0.0, 0.45, z), Vector3(0.40, 0.90, 0.05), IRON)
	for row in 3:
		var y := 0.22 + row * 0.32
		kit.box("painted_metal", Vector3(0.0, y, 0.0), Vector3(0.36, 0.03, 2.0), IRON, Basis(Vector3.BACK, 0.18))
		kit.collide = false
		var big := 0.075 - row * 0.012
		for i in 7:
			var z := -0.84 + i * 0.28
			for side: float in [-1.0, 1.0]:
				kit.bar("car_dark", Vector3(side * 0.09, y + 0.06 + big + side * 0.016, z), Vector3(side * 0.17, y + 0.06 + big + side * 0.030, z), big, big, 6)
				kit.bar("painted_metal", Vector3(side * 0.17, y + 0.06 + big + side * 0.03, z), Vector3(side * 0.172, y + 0.06 + big + side * 0.03, z), big * 0.5, big * 0.5, 10, PLATES[(i + row) % 3].lightened(0.25))
			kit.bar("car_chrome", Vector3(-0.09, y + 0.06 + big - 0.016, z), Vector3(0.09, y + 0.06 + big + 0.016, z), 0.014, 0.014, 8)
		kit.collide = true
	kit.place = Transform3D.IDENTITY


## A long steel bar with plates. It moves, so it is a node of its own.
static func _make_barbell(plates: int) -> MeshInstance3D:
	var kit := MeshKit.new()
	kit.bar("car_chrome", Vector3(-0.98, 0, 0), Vector3(0.98, 0, 0), 0.014, 0.014, 10)
	for side: float in [-1.0, 1.0]:
		kit.bar("car_chrome", Vector3(side * 0.66, 0, 0), Vector3(side * 0.98, 0, 0), 0.025, 0.025, 12)
		for i in plates:
			var x := side * (0.70 + i * 0.045)
			var size := 0.225 - i * 0.035
			kit.bar("rubber", Vector3(x, 0, 0), Vector3(x + side * 0.038, 0, 0), size, size, 26, PLATES[i % 3].lightened(0.5))
			kit.bar("metal", Vector3(x + side * 0.038, 0, 0), Vector3(x + side * 0.040, 0, 0), size * 0.35, size * 0.33, 18, Color(0.7, 0.7, 0.72))
		var clip := side * (0.70 + plates * 0.045 + 0.02)
		kit.bar("painted_metal", Vector3(clip - 0.012, 0, 0), Vector3(clip + 0.012, 0, 0), 0.036, 0.036, 10, RED)
	var bar := kit.make_node("Bar")
	bar.layers = EnterableBuilding.INDOOR_LAYER
	return bar


static func _add_squat_rack(gym: Node3D, kit: MeshKit, spot: Vector3, turn: float) -> void:
	_add_station(gym, "squat", spot, turn, _make_barbell(3)).exit = Vector3(0.0, 0.0, 0.8)
	kit.place = Transform3D(Basis(Vector3.UP, turn), spot)
	for x: float in [-0.58, 0.58]:
		kit.box("painted_metal", Vector3(x, 1.05, -0.32), Vector3(0.07, 2.10, 0.07), RED)
		kit.box("painted_metal", Vector3(x, 0.03, 0.0), Vector3(0.07, 0.06, 0.9), RED)
		kit.collide = false
		kit.box("metal", Vector3(x, 1.42, -0.24), Vector3(0.05, 0.03, 0.13), Color(0.6, 0.6, 0.62))
		kit.box("metal", Vector3(x, 1.46, -0.18), Vector3(0.05, 0.08, 0.02), Color(0.6, 0.6, 0.62))
		for i in 12:
			kit.box("car_dark", Vector3(x, 0.35 + i * 0.14, -0.283), Vector3(0.022, 0.022, 0.004))
		kit.collide = true
	kit.box("painted_metal", Vector3(0, 2.07, -0.32), Vector3(1.23, 0.07, 0.07), RED)
	kit.place = Transform3D.IDENTITY


static func _add_bench(gym: Node3D, kit: MeshKit, spot: Vector3) -> void:
	# The head end points to the right wall.
	var turn := PI / 2.0
	var station := _add_station(gym, "bench", spot, turn, _make_barbell(3))
	station.exit = Vector3(0.75, 0.0, -0.55)
	kit.place = Transform3D(Basis(Vector3.UP, turn), spot)
	kit.box("cloth", Vector3(0, 0.42, 0.02), Vector3(0.29, 0.08, 1.24), Color(0.10, 0.10, 0.11))
	kit.collide = false
	kit.box("painted_metal", Vector3(0, 0.36, 0.02), Vector3(0.08, 0.05, 1.2), RED)
	for z: float in [-0.45, 0.50]:
		kit.box("painted_metal", Vector3(0, 0.18, z), Vector3(0.07, 0.36, 0.07), RED)
		kit.box("painted_metal", Vector3(0, 0.025, z), Vector3(0.55, 0.05, 0.07), RED)
	for x: float in [-0.52, 0.52]:
		kit.box("painted_metal", Vector3(x, 0.54, 0.60), Vector3(0.06, 1.08, 0.06), RED)
		kit.box("metal", Vector3(x, 1.07, 0.53), Vector3(0.05, 0.025, 0.12), Color(0.6, 0.6, 0.62))
	kit.box("painted_metal", Vector3(0, 0.36, 0.60), Vector3(1.04, 0.05, 0.05), RED)
	kit.collide = true
	kit.place = Transform3D.IDENTITY


static func _add_treadmill(gym: Node3D, kit: MeshKit, spot: Vector3) -> void:
	var station := _add_station(gym, "run", spot, PI)
	station.exit = Vector3(0.0, 0.0, 1.25)
	var stripes := MeshKit.new()
	for i in 5:
		stripes.box("plain", Vector3(0, 0.1665, -0.72 + i * 0.30), Vector3(0.46, 0.001, 0.02), Color(0.34, 0.34, 0.36))
	var belt := stripes.make_node("Belt")
	belt.layers = EnterableBuilding.INDOOR_LAYER
	station.add_child(belt)
	station.set_belt(belt)
	kit.place = Transform3D(Basis(Vector3.UP, PI), spot)
	kit.box("car_dark", Vector3(0, 0.08, 0), Vector3(0.72, 0.16, 1.75))
	kit.collide = false
	kit.box("rubber", Vector3(0, 0.1615, 0.02), Vector3(0.48, 0.008, 1.62), Color(0.5, 0.5, 0.52))
	kit.box("painted_metal", Vector3(0, 0.14, -0.86), Vector3(0.74, 0.18, 0.22), Color(0.72, 0.73, 0.75))
	for x: float in [-0.33, 0.33]:
		kit.bar("painted_metal", Vector3(x, 0.18, -0.82), Vector3(x, 1.18, -0.74), 0.028, 0.024, 8, Color(0.72, 0.73, 0.75))
		kit.bar("car_dark", Vector3(x, 1.0, -0.74), Vector3(x, 0.96, -0.28), 0.020, 0.020, 8)
	kit.box("car_dark", Vector3(0, 1.22, -0.76), Vector3(0.74, 0.34, 0.06), Color.WHITE, Basis(Vector3.RIGHT, -0.35))
	kit.box("screen", Vector3(0, 1.235, -0.726), Vector3(0.36, 0.20, 0.006), Color(0.6, 1.0, 0.8), Basis(Vector3.RIGHT, -0.35))
	kit.box("brake_glow", Vector3(0.26, 1.18, -0.735), Vector3(0.06, 0.06, 0.02), Color.WHITE, Basis(Vector3.RIGHT, -0.35))
	kit.collide = true
	kit.place = Transform3D.IDENTITY


static func _add_pull_up_bar(gym: Node3D, kit: MeshKit, spot: Vector3, _top: float) -> void:
	_add_station(gym, "pull_up", spot, PI).exit = Vector3(0.0, 0.0, -0.8)
	kit.place = Transform3D(Basis(Vector3.UP, PI), spot)
	for x: float in [-0.62, 0.62]:
		kit.box("painted_metal", Vector3(x, 1.17, 0.0), Vector3(0.07, 2.34, 0.07), IRON)
		kit.box("painted_metal", Vector3(x, 0.03, 0.0), Vector3(0.07, 0.06, 1.0), IRON)
	kit.collide = false
	kit.bar("car_chrome", Vector3(-0.62, 2.30, 0), Vector3(0.62, 2.30, 0), 0.017, 0.017, 10)
	for x: float in [-0.36, 0.36]:
		kit.bar("rubber", Vector3(x - 0.07, 2.30, 0), Vector3(x + 0.07, 2.30, 0), 0.021, 0.021, 10, Color(0.4, 0.4, 0.4))
	kit.collide = true
	kit.place = Transform3D.IDENTITY


static func _add_bag(gym: Node3D, kit: MeshKit, spot: Vector3, top: float) -> void:
	var station := _add_station(gym, "punch", spot, 0.0)
	var high := top - spot.y
	var skin := MeshKit.new()
	skin.bar("cloth", Vector3(0, 0.72 - high, 0), Vector3(0, 1.90 - high, 0), 0.165, 0.165, 22, Color(0.45, 0.07, 0.07))
	skin.bar("cloth", Vector3(0, 1.22 - high, 0), Vector3(0, 1.36 - high, 0), 0.167, 0.167, 22, Color(0.85, 0.82, 0.75))
	for i in 4:
		var a := TAU * i / 4.0
		skin.bar("metal", Vector3(cos(a) * 0.15, 1.90 - high, sin(a) * 0.15), Vector3(0, 2.18 - high, 0), 0.006, 0.006, 5, Color(0.6, 0.6, 0.62))
	skin.bar("metal", Vector3(0, 2.18 - high, 0), Vector3.ZERO, 0.012, 0.012, 6, Color(0.6, 0.6, 0.62))
	var bag := skin.make_node("Bag")
	bag.layers = EnterableBuilding.INDOOR_LAYER
	bag.position = Vector3(0, high, -0.83)
	station.add_child(bag)
	station.set_bag(bag)
	station.exit = Vector3(0.0, 0.0, 0.5)
	kit.place = Transform3D(Basis.IDENTITY, spot)
	kit.box("painted_metal", Vector3(0, high - 0.03, -0.83), Vector3(0.24, 0.06, 0.24), IRON)
	kit.place = Transform3D.IDENTITY


static func _add_extras(home: EnterableBuilding, root: Node3D, kit: MeshKit, x0: float, y: float, middle_x: float) -> void:
	# A water cooler, a shelf of towels and a stack of plates against the back wall.
	kit.place = Transform3D(Basis.IDENTITY, Vector3(middle_x, y, home.back + 0.2))
	kit.block("painted_metal", Vector3.ZERO, Vector3(0.32, 1.0, 0.32), Color(0.92, 0.93, 0.94))
	kit.bar("clear_glass", Vector3(0, 1.0, 0), Vector3(0, 1.38, 0), 0.135, 0.135, 18)
	kit.collide = false
	kit.box("car_dark", Vector3(0, 0.74, 0.162), Vector3(0.22, 0.16, 0.01))
	kit.box("brake_glow", Vector3(-0.05, 0.79, 0.17), Vector3(0.03, 0.03, 0.02))
	kit.box("screen", Vector3(0.05, 0.79, 0.17), Vector3(0.03, 0.03, 0.02), Color(0.3, 0.6, 1.0))
	for i in 5:
		kit.bar("cloth", Vector3(0.45, 0.07 + i * 0.075, 0.0), Vector3(0.80, 0.07 + i * 0.075, 0.0), 0.040, 0.040, 10, Color(0.92, 0.92, 0.90) if i % 2 else Color(0.30, 0.55, 0.62))
	kit.collide = true
	kit.place = Transform3D.IDENTITY

	_add_text(root, "ONE GOOD REP", Vector3(home.right - 0.02, y + 2.05, home.stair_front - 0.35), -PI / 2.0, 150, Color(1.0, 0.30, 0.50))
	_add_text(root, "RACK YOUR WEIGHTS.\nYOUR MOM DOESN'T LIFT HERE.\n(she lifts on Tuesdays)", Vector3(home.right - 0.02, y + 1.95, home.stair_back - 4.6), -PI / 2.0, 52, Color(0.10, 0.10, 0.12))
	_add_text(root, "GYM RULES\n1. Say hi.\n2. Spot each other.\n3. No one laughs at beginners.", Vector3((x0 + home.right) / 2.0 + 1.1, y + 1.85, home.back + 0.02), 0.0, 48, Color(0.10, 0.10, 0.12))


## Mats, balls and kettlebells for the open floor, and lockers along the wall.
static func _fill_big_room(home: EnterableBuilding, kit: MeshKit, y: float, middle_x: float) -> void:
	kit.place = Transform3D(Basis.IDENTITY, Vector3(middle_x + 0.6, y, home.stair_front - 2.6))
	kit.collide = false
	for i in 4:
		var color: Color = [Color(0.16, 0.42, 0.46), Color(0.45, 0.20, 0.42)][i % 2]
		kit.box("cloth", Vector3((i - 1.5) * 1.05, 0.010, 0.0), Vector3(0.66, 0.020, 1.80), color)
	for i in 6: # Kettlebells, from light to heavy.
		var size := 0.070 + i * 0.010
		var spot := Vector3(-1.5 + i * 0.32, size, -1.7)
		kit.bar("car_dark", spot - Vector3.UP * size, spot, size * 0.75, size, 14)
		kit.bar("car_dark", spot, spot + Vector3.UP * size * 0.8, size, size * 0.5, 14)
		kit.bar("painted_metal", spot + Vector3(0, -0.012, 0), spot + Vector3(0, 0.012, 0), size * 1.02, size * 1.02, 14, PLATES[i % 3].lightened(0.3))
		for side: float in [-1.0, 1.0]:
			kit.bar("car_dark", spot + Vector3(side * size * 0.45, size * 0.7, 0), spot + Vector3(side * size * 0.55, size * 1.7, 0), 0.011, 0.011, 6)
		kit.bar("car_dark", spot + Vector3(-size * 0.55, size * 1.7, 0), spot + Vector3(size * 0.55, size * 1.7, 0), 0.013, 0.013, 6)
	for i in 3: # Big exercise balls.
		var size := 0.30 + i * 0.03
		var rings := []
		for k in 13:
			var a := PI * k / 12.0
			rings.append([Vector3(1.1 + i * 0.72, size, -1.8 - cos(a) * size), sin(a) * size, sin(a) * size])
		kit.skin("cloth", rings, 20, [Color(0.75, 0.30, 0.20), Color(0.30, 0.45, 0.70), Color(0.75, 0.70, 0.25)][i])
	kit.collide = true
	# Lockers, some with stickers, one never closed properly.
	for i in 6:
		kit.place = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(home.right, y, home.stair_back - 0.2 - i * 0.42))
		kit.block("painted_metal", Vector3(0, 0, 0.22), Vector3(0.41, 1.85, 0.42), Color(0.20, 0.32, 0.40))
		kit.collide = false
		kit.box("painted_metal", Vector3(0, 0.95, 0.435), Vector3(0.37, 1.70, 0.012), Color(0.26, 0.42, 0.52), Basis(Vector3.UP, 0.12 if i == 3 else 0.0))
		for k in 4:
			kit.box("car_dark", Vector3(0, 1.62 - k * 0.04, 0.443), Vector3(0.20, 0.010, 0.004))
		kit.box("metal", Vector3(0.13, 1.0, 0.45), Vector3(0.03, 0.09, 0.02), Color(0.7, 0.7, 0.7))
		if i % 2:
			kit.box("plain", Vector3(-0.06, 1.25, 0.4425), Vector3(0.11, 0.08, 0.003), Color.from_hsv(i * 0.17, 0.6, 0.9), Basis(Vector3.BACK, 0.2))
		kit.collide = true
	kit.place = Transform3D.IDENTITY


static func _add_text(root: Node3D, words: String, spot: Vector3, turn: float, size: int, color: Color) -> void:
	var text := Label3D.new()
	text.text = words
	text.font_size = size
	text.pixel_size = 0.0022
	text.outline_size = 0
	text.modulate = color
	text.position = spot
	text.rotation.y = turn
	text.layers = EnterableBuilding.INDOOR_LAYER
	root.add_child(text)


## The sign over the windows, seen from the street.
static func make_sign(home: EnterableBuilding) -> Node3D:
	var sign := Node3D.new()
	sign.name = "GymSign"
	var kit := MeshKit.new()
	var x := (home.strip_right + home.right) / 2.0
	var z := home.depth / 2.0
	kit.box("car_dark", Vector3(x, 3.02, z + 0.10), Vector3(3.5, 0.62, 0.12))
	for y: float in [2.73, 3.31]:
		kit.box("pink_glow", Vector3(x, y, z + 0.165), Vector3(3.46, 0.025, 0.02))
	# A small dumbbell on each end.
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(x + side * 1.45, 3.02, z + 0.18)
		kit.box("strobe", middle, Vector3(0.20, 0.03, 0.02))
		for end: float in [-1.0, 1.0]:
			kit.box("strobe", middle + Vector3(end * 0.08, 0, 0), Vector3(0.035, 0.17, 0.02))
			kit.box("strobe", middle + Vector3(end * 0.12, 0, 0), Vector3(0.025, 0.11, 0.02))
	sign.add_child(kit.make_node("Board"))
	var text := Label3D.new()
	text.text = "RIPPLE GYM"
	text.font_size = 130
	text.pixel_size = 0.0028
	text.outline_size = 0
	text.modulate = Color(1.0, 0.95, 0.96)
	text.position = Vector3(x, 3.01, z + 0.175)
	text.visibility_range_end = 120.0
	sign.add_child(text)
	return sign
