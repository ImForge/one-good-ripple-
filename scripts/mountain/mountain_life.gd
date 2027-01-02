class_name MountainLife
extends Node3D
## Who lives on the pass, and who is on vacation there: people around a campfire, a hill
## with sleds, hikers along the road, two small cabins and a herd of deer.
##
## The crowd of the city needs sidewalks. Up here it is simpler: everybody has one thing
## to do, and mountain.gd's map says how high the snow is where they walk.

const FIRE := Vector2(-229.0, 217.0)
const HILL_TOP := Vector2(-205.0, 265.0)
const HILL_END := Vector2(-239.5, 230.5)
const CABINS: Array[Vector3] = [Vector3(-211.0, 224.0, 200.0), Vector3(-279.0, 226.0, 160.0)] ## x, z and turn.
const HIKER_LINES: Array[String] = ["Beautiful day for it!", "The bridge? Drive fast and don't look down.", "My feet are wet, and I regret nothing.", "We saw deer, right by the road!", "Is that fire still burning down there?", "Only eleven more miles. I think."]
const FIRE_LINES: Array[String] = ["Come closer, there's room.", "I burned the marshmallow. Again.", "You hear the train? Always on time.", "No phone signal. It's wonderful.", "They say the old bridge groans at night."]

var hikers: Array[Dictionary] = [] ## {model, along, way, pace, side, wait, words}
var sledders: Array[Dictionary] = [] ## {model, sled, part, is_up, speed, lane, wait}
var deer: Array[Deer] = []
var ride: SledRide

var _map: LandMap
var _player: Player
var _talkers: Array[Label3D] = []
var _next_line := 4.0
var _fire_light: OmniLight3D
var _flames: Array[Node3D] = []
var _time := 0.0


func build(map: LandMap, player: Player) -> void:
	_map = map
	_player = player
	_build_fire()
	for place in CABINS:
		_build_cabin(place)
	_add_hikers(4 if MountainLook.is_phone() else 7)
	_add_sledders(2 if MountainLook.is_phone() else 4)
	_add_deer()
	_add_ride()


func get_ground(x: float, z: float) -> Vector3:
	return Vector3(x, _map.get_height(x, z), z)


func _physics_process(delta: float) -> void:
	_time += delta
	for hiker in hikers:
		_hike(hiker, delta)
	for sledder in sledders:
		_sled(sledder, delta)
	_next_line -= delta
	if _next_line <= 0.0:
		_next_line = randf_range(5.0, 9.0)
		_say_something(_talkers, FIRE_LINES, 14.0)
	for i in _flames.size():
		_flames[i].scale = Vector3(1.0, 0.85 + 0.3 * sin(_time * (9.0 + i * 2.3) + i), 1.0)
	_fire_light.light_energy = 2.2 + 0.5 * sin(_time * 11.0) * sin(_time * 7.3)


# ---------- People ----------

func _make_person(file: String, scarf := true) -> CharacterModel:
	var look := Looks.find(file)
	var model := CharacterModel.new()
	model.person = Looks.get_scene(look)
	model.is_woman = Looks.is_woman(look)
	add_child(model)
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	if scarf:
		model.give(HandThings.make_scarf(), "Bip01 Neck")
	return model


func _make_words(parent: Node3D, height := 2.05) -> Label3D:
	var words := Label3D.new()
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.font_size = 34
	words.outline_size = 10
	words.pixel_size = 0.004
	words.width = 520.0
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	words.position.y = height
	words.visible = false
	parent.add_child(words)
	return words


func _say(words: Label3D, text: String) -> void:
	words.text = text
	words.visible = true
	get_tree().create_timer(2.0 + text.length() * 0.05).timeout.connect(func() -> void:
		if is_instance_valid(words) and words.text == text:
			words.visible = false)


func _say_something(who: Array[Label3D], lines: Array[String], reach: float) -> void:
	var close := who.filter(func(words: Label3D) -> bool: return words.global_position.distance_to(_player.global_position) < reach)
	if not close.is_empty():
		_say(close.pick_random(), lines.pick_random())


## Up and down the road in twos and threes, on the side without the pines.
func _add_hikers(amount: int) -> void:
	var files: Array[String] = ["male_adult_18", "female_adult_08", "male_adult_04", "gardener_male_01", "female_adult_17", "male_adult_13", "male_adult_20"]
	for i in amount:
		var model := _make_person(files[i])
		model.give(_make_backpack(), "Bip01 Spine2")
		var words := _make_words(model)
		var hiker := {model = model, along = 10.0 + (i / 2) * 27.0 + (i % 2) * 0.7, way = 1.0 if (i / 2) % 2 == 0 else -1.0, pace = 1.15 + (i / 2) * 0.08, side = 6.4 + (i % 2) * 0.95, wait = 0.0}
		var hello := UseSpot.make("Say hello", func(_who: Player) -> void:
			hiker.wait = 4.0
			model.show_move("greet")
			_say(words, HIKER_LINES.pick_random()))
		model.add_child(hello)
		hikers.append(hiker)


func _make_backpack() -> Node3D:
	var kit := MeshKit.new()
	var tint: Color = [Color(0.75, 0.30, 0.10), Color(0.15, 0.35, 0.50), Color(0.25, 0.42, 0.22)].pick_random()
	# Along the spine of these models is X, and behind them is -Y.
	kit.box("canvas", Vector3(0.06, -0.24, 0), Vector3(0.44, 0.20, 0.30), tint)
	kit.bar("canvas", Vector3(0.33, -0.24, -0.20), Vector3(0.33, -0.24, 0.20), 0.07, 0.07, 9, tint.lightened(0.25))
	return kit.make_node("Backpack")


func _hike(hiker: Dictionary, delta: float) -> void:
	var model: CharacterModel = hiker.model
	hiker.wait -= delta
	var place := _get_trail(hiker.along, hiker.side)
	if hiker.wait > 0.0:
		var offset := _player.global_position - model.global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-offset.x, -offset.z), 6.0 * delta)
		model.global_position = place.origin
		return
	hiker.along += hiker.way * hiker.pace * delta
	if hiker.along > 205.0 or hiker.along < 4.0:
		hiker.way = -hiker.way
		hiker.along = clampf(hiker.along, 4.0, 205.0)
	model.global_position = place.origin
	var ahead: Vector3 = -place.basis.z * hiker.way
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-ahead.x, -ahead.z), 4.0 * delta)
	model.animate(hiker.pace, true, delta)


func _get_trail(meters: float, side: float) -> Transform3D:
	var at := meters / 2.0
	var place := LandMap.get_place(_map.road, int(at)).interpolate_with(LandMap.get_place(_map.road, int(at) + 1), at - int(at))
	var spot := place * Vector3(side, 0.0, 0.0)
	return Transform3D(place.basis, get_ground(spot.x, spot.z))


# ---------- The sledding hill ----------

static func make_sled(tint: Color) -> Node3D:
	var kit := MeshKit.new()
	for x: float in [-0.24, 0.24]:
		kit.bar("bare_iron", Vector3(x, 0.03, 0.55), Vector3(x, 0.03, -0.50), 0.014, 0.014, 6, Color(0.5, 0.5, 0.52))
		kit.bar("bare_iron", Vector3(x, 0.03, -0.50), Vector3(x, 0.24, -0.72), 0.014, 0.014, 6, Color(0.5, 0.5, 0.52))
		for z: float in [-0.35, 0.35]:
			kit.bar("timber", Vector3(x, 0.03, z), Vector3(x, 0.20, z), 0.018, 0.018, 6, Color(0.50, 0.34, 0.20))
	for i in 5:
		kit.box("timber", Vector3(-0.22 + i * 0.11, 0.21, -0.03), Vector3(0.09, 0.025, 1.15), tint)
	var sled := Node3D.new()
	sled.name = "Sled"
	sled.add_child(kit.make_node("Look"))
	return sled


func _add_sledders(amount: int) -> void:
	for i in amount:
		var model := _make_person(["female_adult_05", "male_adult_12", "female_adult_14", "male_adult_06"][i])
		var sled := make_sled([Color(0.70, 0.15, 0.12), Color(0.15, 0.35, 0.62), Color(0.85, 0.62, 0.15), Color(0.20, 0.48, 0.25)][i])
		add_child(sled)
		sledders.append({model = model, sled = sled, words = _make_words(model), part = i / float(amount), is_up = i % 2 == 0, speed = 0.0, lane = i * 1.5 - 1.0, wait = 0.0})


## A spot on the hill: 0 is the top and 1 the bottom, and "lane" is meters to the side.
func get_hill(part: float, lane: float) -> Transform3D:
	var way := (HILL_END - HILL_TOP).normalized()
	var flat := HILL_TOP.lerp(HILL_END, part) + way.orthogonal() * lane
	var here := get_ground(flat.x, flat.y)
	var ahead := get_ground(flat.x + way.x, flat.y + way.y)
	return Transform3D(Basis.looking_at(ahead - here, Vector3.UP), here)


func _sled(one: Dictionary, delta: float) -> void:
	var model: CharacterModel = one.model
	var long := HILL_TOP.distance_to(HILL_END)
	one.wait -= delta
	if one.is_up: # Pulling it back up, next to the run.
		if one.wait <= 0.0:
			one.part -= 1.45 * delta / long
		var place := get_hill(one.part, one.lane + 6.5)
		model.global_position = place.origin
		var back := place.basis.z
		model.rotation = Vector3(0.0, atan2(-back.x, -back.z), 0.0)
		model.animate(1.45 if one.wait <= 0.0 else 0.0, true, delta)
		var behind := get_hill(minf(one.part + 1.5 / long, 1.0), one.lane + 6.5)
		one.sled.global_transform = Transform3D(behind.basis.rotated(Vector3.UP, PI), behind.origin)
		if one.part <= 0.0:
			one.is_up = false
			one.part = 0.0
			one.speed = 0.6
			one.wait = randf_range(1.0, 4.0)
		return
	var place := get_hill(one.part, one.lane)
	if one.wait <= 0.0:
		one.speed = clampf(one.speed + slide(place, one.part) * delta, 0.4, 11.0)
		one.part += one.speed * delta / long
	one.sled.global_transform = place
	# The seat of a bench is higher than a sled, so they sink a little.
	model.global_position = place * Vector3(0, -0.24, 0.1)
	model.rotation = place.basis.get_euler()
	model.show_move("sit")
	if one.wait <= 0.0 and randf() < delta * 0.25 and model.global_position.distance_to(_player.global_position) < 45.0:
		_say(one.words, ["WOOOOO!", "Out of the way!", "I can't steer this thing!", "Faster! No! Slower!"].pick_random())
	if one.part >= 1.0:
		one.is_up = true
		one.part = 1.0
		one.wait = randf_range(1.0, 3.0)
		_say(one.words, ["Again!", "Did you see that?", "I have snow in my ears."].pick_random())


## How much faster a sled gets here, in meters per second, every second.
static func slide(place: Transform3D, part: float) -> float:
	var steep := place.basis.z.y # How much it goes down with every meter.
	return 6.0 * steep - 0.45 - 6.0 * smoothstep(0.80, 1.0, part)


func _add_ride() -> void:
	ride = SledRide.new()
	ride.life = self
	add_child(ride)
	var post := Node3D.new()
	var at := HILL_END + Vector2(6.0, 1.5)
	post.position = get_ground(at.x, at.y)
	post.rotation.y = PI * 0.85
	add_child(post)
	MountainStop.make_sign(post, "SLED HILL", "a free sled waits at the top")


# ---------- The campfire ----------

func _build_fire() -> void:
	var camp := Node3D.new()
	camp.name = "Campfire"
	camp.position = get_ground(FIRE.x, FIRE.y)
	add_child(camp)
	var kit := MeshKit.new()
	for i in 11: # Stones around it, and logs in it.
		var angle := TAU * i / 11.0
		kit.box("masonry", Vector3(cos(angle) * 0.62, 0.07, sin(angle) * 0.62), Vector3(0.24, 0.20, 0.20), Color(0.42, 0.41, 0.40).darkened(0.08 * (i % 3)), Basis(Vector3.UP, angle * 1.7))
	kit.bar("plain", Vector3(0, 0.02, 0), Vector3(0, 0.035, 0), 0.60, 0.60, 16, Color(0.10, 0.08, 0.07))
	for i in 5:
		var angle := TAU * i / 5.0
		kit.bar("timber", Vector3(cos(angle) * 0.44, 0.06, sin(angle) * 0.44), Vector3(cos(angle + 2.9) * 0.06, 0.52, sin(angle + 2.9) * 0.06), 0.055, 0.045, 7, Color(0.24, 0.16, 0.11))
	camp.add_child(kit.make_node("Hearth"))
	for i in 5:
		var flame := MeshKit.new()
		var tint: Color = [Color(1.0, 0.45, 0.08), Color(1.0, 0.62, 0.15), Color(1.0, 0.80, 0.35)][i % 3]
		flame.bar("lamp_glow", Vector3.ZERO, Vector3(0, 0.30, 0), 0.10, 0.13, 7, tint, false)
		flame.bar("lamp_glow", Vector3(0, 0.30, 0), Vector3(0.03, 0.85 - i * 0.08, 0.0), 0.13, 0.0, 7, tint, false)
		var node := flame.make_node("Flame")
		node.position = Vector3(cos(i * 1.256) * 0.16, 0.12, sin(i * 1.256) * 0.16)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		camp.add_child(node)
		_flames.append(node)
	_fire_light = OmniLight3D.new()
	_fire_light.position.y = 1.1
	_fire_light.light_color = Color(1.0, 0.58, 0.25)
	_fire_light.omni_range = 11.0
	camp.add_child(_fire_light)
	var smoke := RaySmoke.make_trail(7.0, 0.22, 1.5, Color(0.72, 0.72, 0.74))
	smoke.speed = 1.2
	smoke.put(Vector3(0, 0.95, 0))
	camp.add_child(smoke)
	# Logs to sit on. One is always left for you.
	var logs := MeshKit.new()
	logs.collide = true
	var files: Array[String] = ["male_adult_08", "female_adult_12", "male_adult_09", "female_adult_07"]
	for i in 5:
		var angle := TAU * (i + 0.25) / 5.0
		var spot := Vector3(cos(angle), 0, sin(angle)) * 1.95
		var side := Vector3(-sin(angle), 0, cos(angle))
		logs.bar("timber", spot - side * 0.72 + Vector3.UP * 0.25, spot + side * 0.72 + Vector3.UP * 0.25, 0.23, 0.21, 11, Color(0.46, 0.33, 0.22))
		var facing := atan2(spot.x, spot.z)
		if i == 4:
			var seat := Seat.new()
			seat.position = spot + Vector3.UP * 0.02
			seat.rotation.y = facing
			seat.sat_down.connect(_warm_up)
			camp.add_child(seat)
			continue
		var model := _make_person(files[i])
		model.position = camp.position + spot + Vector3.UP * 0.02
		model.rotation.y = facing
		model.start_anywhere(["sit_talk", "sit_look", "sit", "sit_think"][i])
		_talkers.append(_make_words(model, 1.6))
	camp.add_child(logs.make_node("Logs"))
	camp.add_child(logs.make_body("LogsSolid"))


func _warm_up() -> void:
	_player.fighter.health = minf(_player.fighter.health + 30.0, Fighter.FULL)
	_say(_talkers.pick_random(), ["Welcome! Hold your hands to the fire.", "Sit, sit. Want a marshmallow?"].pick_random())


# ---------- Cabins ----------

## Smaller than the lodge, with light in the windows and smoke from the chimney.
func _build_cabin(place: Vector3) -> void:
	var cabin := Node3D.new()
	cabin.name = "Cabin"
	cabin.position = get_ground(place.x, place.y)
	cabin.rotation.y = deg_to_rad(place.z)
	add_child(cabin)
	var wood := MountainPlaces.WOOD
	var kit := MeshKit.new()
	kit.collide = true
	kit.block("masonry", Vector3(0, -1.2, 0), Vector3(5.4, 1.4, 4.6), Color(0.56, 0.54, 0.52))
	kit.box("timber", Vector3(0, 1.35, 0), Vector3(4.9, 2.4, 4.1), wood.darkened(0.3))
	kit.collide = false
	for i in 9:
		for side: float in [-1.0, 1.0]:
			kit.bar("timber", Vector3(-2.75, 0.32 + i * 0.27, side * 2.1), Vector3(2.75, 0.32 + i * 0.27, side * 2.1), 0.14, 0.14, 8, wood.darkened(0.1 * (i % 3)))
			kit.bar("timber", Vector3(side * 2.5, 0.44 + i * 0.27, -2.4), Vector3(side * 2.5, 0.44 + i * 0.27, 2.4), 0.14, 0.14, 8, wood.darkened(0.1 * ((i + 1) % 3)))
	for i in 7: # The gables.
		var wide := 4.5 * (1.0 - i / 7.5)
		for side: float in [-1.0, 1.0]:
			kit.box("timber", Vector3(side * 2.45, 2.75 + i * 0.29, 0), Vector3(0.16, 0.29, wide), wood.darkened(0.08 * (i % 3)))
	for side: float in [-1.0, 1.0]:
		var low := Vector3(0, 2.25, side * 2.95)
		var high := Vector3(0, 4.85, 0)
		var turn := Basis(Vector3.RIGHT, side * atan2(high.y - low.y, 2.95))
		kit.box("timber", (low + high) / 2.0, Vector3(6.3, 0.14, low.distance_to(high) + 0.1), wood.darkened(0.45), turn)
		kit.box("plain", (low + high) / 2.0 + Vector3(0, 0.22, side * 0.08), Vector3(6.2, 0.28, low.distance_to(high) - 0.05), Color(0.93, 0.95, 0.98), turn)
	kit.box("timber", Vector3(-0.9, 1.25, -2.27), Vector3(1.0, 2.1, 0.08), [Color(0.16, 0.32, 0.26), Color(0.45, 0.14, 0.11)][int(place.x < -250.0)])
	for window: Vector3 in [Vector3(1.0, 1.55, -2.26), Vector3(0.0, 1.55, 2.26)]:
		kit.box("lamp_glow", window, Vector3(1.1, 0.95, 0.04), Color(1.0, 0.72, 0.40))
		for bar: float in [-0.56, 0.0, 0.56]:
			kit.box("timber", window + Vector3(bar, 0, signf(window.z) * 0.03), Vector3(0.08, 1.06, 0.05), Color(0.86, 0.83, 0.77))
		for bar: float in [-0.49, 0.0, 0.49]:
			kit.box("timber", window + Vector3(0, bar, signf(window.z) * 0.03), Vector3(1.2, 0.07, 0.05), Color(0.86, 0.83, 0.77))
	kit.block("masonry", Vector3(1.5, 0, 1.0), Vector3(0.75, 5.3, 0.75), Color(0.52, 0.48, 0.45))
	# Skis by the door, and a pile of wood.
	for i in 4:
		kit.box("lacquer", Vector3(-2.0 - i * 0.14, 1.05, -2.33), Vector3(0.09, 1.8, 0.02), [Color(0.80, 0.16, 0.12), Color(0.14, 0.34, 0.70)][i / 2], Basis(Vector3.BACK, 0.05 * (i % 2)))
	for row in 4:
		for i in 7 - row % 2:
			kit.bar("timber", Vector3(2.75, 0.15 + row * 0.18, -1.2 + i * 0.2 + row % 2 * 0.1), Vector3(3.3, 0.15 + row * 0.18, -1.2 + i * 0.2 + row % 2 * 0.1), 0.09, 0.09, 7, Color(0.60, 0.44, 0.28).darkened(0.1 * ((row + i) % 3)))
	cabin.add_child(kit.make_node("Look"))
	cabin.add_child(kit.make_body("Solid"))
	if not MountainLook.is_phone():
		var smoke := RaySmoke.make_trail(9.0, 0.24, 1.0, Color(0.86, 0.87, 0.90))
		smoke.speed = 1.2
		smoke.put(Vector3(1.5, 5.45, 1.0))
		cabin.add_child(smoke)
	var snowman := Snowman.new()
	cabin.add_child(snowman)
	snowman.position = Vector3(1.9, 0, -5.0)
	snowman.position.y = cabin.to_local(get_ground(snowman.global_position.x, snowman.global_position.z)).y - 0.05
	snowman.finish()
	snowman.make_solid()


# ---------- Deer ----------

func _add_deer() -> void:
	var middle := Vector2(-150.0, 139.0)
	for i in 3 if MountainLook.is_phone() else 6:
		var one := Deer.new()
		one.has_antlers = i % 3 == 0
		add_child(one)
		one.live_at(_map, middle + Vector2.from_angle(i * 1.9) * (2.0 + i * 0.9), _player)
		deer.append(one)
