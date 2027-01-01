class_name MountainTrain
extends Node3D
## A small steam train that goes around the gorge by itself, and stops at the halt long
## enough for you to take a seat.

const CRUISE := 8.5            ## Meters per second.
const WAITS := 16.0            ## Seconds at the halt.
const HALT := 8                ## Which sample of the railway the engine stops at.
## Every vehicle: [length, distance between its two sets of wheels].
const SIZES: Array[Vector2] = [Vector2(8.0, 4.4), Vector2(4.8, 2.6), Vector2(8.6, 5.6), Vector2(8.6, 5.6)]
const GAP := 0.7
const WHEEL := 0.62

var speed := 0.0
var travelled := 0.0           ## Meters along the track.
var is_waiting := true
var seats: Array[TrainSeat] = []
var bolt_count := 0

var _map: LandMap
var _left := WAITS
var _gone := 0.0               ## Meters since it left the halt.
var _bodies: Array[AnimatableBody3D] = []
var _wheels: Array[Node3D] = []
var _rods: Array[Node3D] = []
var _spin := 0.0
var _smoke: RaySmoke
var _chuff: AudioStreamPlayer3D
var _whistle: AudioStreamPlayer3D
var _lamp: SpotLight3D


func build(map: LandMap) -> void:
	_map = map
	for i in SIZES.size():
		var body := AnimatableBody3D.new()
		body.name = ["Engine", "Tender", "Coach1", "Coach2"][i]
		body.sync_to_physics = false
		body.collision_layer = CityBuilder.LAYER_WORLD
		add_child(body)
		_bodies.append(body)
	_build_engine(_bodies[0])
	_build_tender(_bodies[1])
	_build_coach(_bodies[2], Color(0.42, 0.10, 0.08))
	_build_coach(_bodies[3], Color(0.10, 0.26, 0.17))
	travelled = HALT * 2.0
	_place()
	for body in _bodies:
		body.reset_physics_interpolation()


## The railway as one long line that closes on itself.
func _get_spot(meters: float) -> Vector3:
	var at := fposmod(meters, _map.rail.size() * 2.0) / 2.0
	var i := int(at)
	return _map.rail[i % _map.rail.size()].lerp(_map.rail[(i + 1) % _map.rail.size()], at - i)


func get_length() -> float:
	return _map.rail.size() * 2.0


## Where you step out: on the platform, next to this spot of the train.
func get_platform_spot(from: Vector3) -> Vector3:
	var place := LandMap.get_place(_map.rail, LandMap.find_nearest(_map.rail, from))
	return place * Vector3(2.5, 0.72, 0.0)


func _physics_process(delta: float) -> void:
	if is_waiting:
		_left -= delta
		speed = 0.0
		if _left <= 0.0:
			is_waiting = false
			_gone = 0.0
			_whistle.play()
	else:
		var to_go := fposmod(HALT * 2.0 - travelled, get_length())
		# Brake so that it just comes to a stop at the halt.
		var allowed := sqrt(2.0 * 0.9 * to_go) + 0.15
		speed = move_toward(speed, CRUISE, delta * 0.7)
		if _gone > 30.0:
			speed = minf(speed, allowed)
			if to_go < 0.25:
				is_waiting = true
				_left = WAITS
	_gone += speed * delta
	travelled = fposmod(travelled + speed * delta, get_length())
	_place()
	_turn_wheels(delta)
	_chuff.pitch_scale = clampf(speed / 6.0, 0.3, 1.6)
	_chuff.volume_db = lerpf(-22.0, -3.0, clampf(speed / CRUISE, 0.0, 1.0))
	_smoke.flow = Vector3.BACK
	_smoke.speed = 1.2 + speed
	_smoke.set_thickness(lerpf(0.9, 1.9, clampf(speed / CRUISE, 0.0, 1.0)))
	_lamp.visible = DayTime.is_dim(self)


## Each vehicle hangs between its front and its back wheels, so curves look right.
func _place() -> void:
	var at := travelled
	for i in _bodies.size():
		var half := SIZES[i].x / 2.0
		at -= half if i > 0 else 0.0
		var front := _get_spot(at + SIZES[i].y / 2.0)
		var back := _get_spot(at - SIZES[i].y / 2.0)
		_bodies[i].global_transform = Transform3D(Basis.looking_at(front - back, Vector3.UP), (front + back) / 2.0)
		at -= half + GAP


func _turn_wheels(delta: float) -> void:
	_spin = fposmod(_spin - speed * delta / WHEEL, TAU)
	for wheel in _wheels:
		wheel.rotation.x = _spin * WHEEL / float(wheel.get_meta("radius"))
	for rod in _rods:
		var angle: float = _spin + rod.get_meta("ahead")
		rod.position = (rod.get_meta("home") as Vector3) + Vector3(0.0, sin(-angle), cos(-angle)) * 0.26


# ---------- The engine ----------
# The front is -Z. Zero is the top of the rails.

func _build_engine(body: AnimatableBody3D) -> void:
	var kit := MeshKit.new()
	var rivets := Bolts.new()
	var black := Color(0.17, 0.17, 0.18)
	var green := Color(0.10, 0.24, 0.17)
	var middle := 1.95
	# The boiler: rings of plate, riveted together, with brass bands.
	kit.bar("lacquer", Vector3(0, middle, 1.3), Vector3(0, middle, -2.3), 0.66, 0.64, 26, green)
	kit.bar("cast_iron", Vector3(0, middle, -2.3), Vector3(0, middle, -3.35), 0.69, 0.69, 26, black)
	kit.bar("cast_iron", Vector3(0, middle, -3.35), Vector3(0, middle, -3.43), 0.62, 0.52, 26, black)
	kit.bar("bare_iron", Vector3(0, middle, -3.43), Vector3(0, middle, -3.50), 0.09, 0.07, 12, Color(0.5, 0.5, 0.5))
	kit.box("bare_iron", Vector3(0.0, middle, -3.46), Vector3(0.05, 0.9, 0.03), Color(0.5, 0.5, 0.5), Basis(Vector3.BACK, 0.5))
	rivets.ring(Vector3(0, middle, -3.38), Vector3.FORWARD, 0.575, 24, 0.020)
	for z: float in [1.1, 0.2, -0.7, -1.6, -2.25]:
		kit.bar("brass", Vector3(0, middle, z), Vector3(0, middle, z - 0.05), 0.672, 0.672, 26, Color(0.86, 0.66, 0.30), false)
		for i in 26:
			var way := Vector3.UP.rotated(Vector3.BACK, TAU * i / 26.0)
			rivets.add(Vector3(0, middle, z - 0.11) + way * 0.655, way, 0.016)
	for i in 30:
		var way := Vector3.UP.rotated(Vector3.BACK, TAU * i / 30.0)
		rivets.add(Vector3(0, middle, -2.40) + way * 0.69, way, 0.018)
		rivets.add(Vector3(0, middle, -3.27) + way * 0.69, way, 0.018)
	# Chimney, two domes and a bell.
	kit.bar("cast_iron", Vector3(0, 2.58, -2.85), Vector3(0, 2.72, -2.85), 0.30, 0.20, 18, black)
	kit.bar("cast_iron", Vector3(0, 2.72, -2.85), Vector3(0, 3.42, -2.85), 0.18, 0.24, 18, black)
	kit.bar("brass", Vector3(0, 3.42, -2.85), Vector3(0, 3.50, -2.85), 0.29, 0.27, 18, Color(0.86, 0.66, 0.30))
	for z: float in [-1.15, 0.45]:
		kit.bar("brass" if z < 0.0 else "lacquer", Vector3(0, 2.55, z), Vector3(0, 2.88, z), 0.27, 0.25, 18, Color(0.86, 0.66, 0.30) if z < 0.0 else green)
		kit.bar("brass" if z < 0.0 else "lacquer", Vector3(0, 2.88, z), Vector3(0, 3.02, z), 0.25, 0.06, 18, Color(0.86, 0.66, 0.30) if z < 0.0 else green)
		rivets.ring(Vector3(0, 2.62, z), Vector3.UP, 0.285, 12, 0.014)
	kit.bar("brass", Vector3(0, 2.92, -0.35), Vector3(0, 2.74, -0.35), 0.05, 0.12, 14, Color(0.9, 0.7, 0.32))
	for side: float in [-1.0, 1.0]:
		kit.bar("bare_iron", Vector3(side * 0.16, 2.58, -0.35), Vector3(side * 0.16, 2.94, -0.35), 0.015, 0.015, 6, black)
		# Handrail, running board, pipes, steam cylinders and steps.
		kit.bar("bright_steel", Vector3(side * 0.74, 2.30, 1.2), Vector3(side * 0.74, 2.30, -3.2), 0.018, 0.018, 7, Color(0.75, 0.75, 0.77))
		for i in 5:
			kit.bar("bright_steel", Vector3(side * 0.60, 2.28, 1.0 - i), Vector3(side * 0.74, 2.30, 1.0 - i), 0.012, 0.012, 5, Color(0.75, 0.75, 0.77))
		kit.box("cast_iron", Vector3(side * 0.93, 1.38, -1.0), Vector3(0.52, 0.05, 4.7), black)
		kit.box("lacquer", Vector3(side * 1.18, 1.33, -1.0), Vector3(0.03, 0.16, 4.7), Color(0.55, 0.09, 0.06))
		rivets.row(Vector3(side * 1.197, 1.33, 1.2), Vector3(side * 1.197, 1.33, -3.2), Vector3(side, 0, 0), 24, 0.014)
		kit.bar("bare_iron", Vector3(side * 0.66, 1.65, 1.2), Vector3(side * 0.72, 1.60, -2.6), 0.035, 0.035, 8, Color(0.55, 0.36, 0.22))
		kit.bar("cast_iron", Vector3(side * 0.95, 0.72, -2.35), Vector3(side * 0.95, 0.72, -3.15), 0.27, 0.27, 18, black)
		kit.bar("bright_steel", Vector3(side * 0.95, 0.72, -3.15), Vector3(side * 0.95, 0.72, -3.20), 0.28, 0.24, 18, Color(0.7, 0.7, 0.72))
		kit.bar("bright_steel", Vector3(side * 0.95, 0.72, -2.35), Vector3(side * 0.95, 0.66, -1.45), 0.03, 0.03, 8, Color(0.75, 0.75, 0.77))
		rivets.ring(Vector3(side * 0.95, 0.72, -3.19), Vector3.FORWARD, 0.20, 8, 0.016)
		kit.box("cast_iron", Vector3(side * 0.42, 0.95, -0.9), Vector3(0.10, 0.34, 5.6), black)
		rivets.row(Vector3(side * 0.475, 0.98, 1.6), Vector3(side * 0.475, 0.98, -3.4), Vector3(side, 0, 0), 22, 0.016)
		kit.box("bare_iron", Vector3(side * 1.02, 0.55, 2.4), Vector3(0.34, 0.04, 0.30), black)
	# Front beam, buffers and the cow catcher.
	kit.box("enamel", Vector3(0, 1.05, -3.75), Vector3(2.3, 0.34, 0.12), Color(0.72, 0.10, 0.06))
	rivets.row(Vector3(-1.0, 1.15, -3.815), Vector3(1.0, 1.15, -3.815), Vector3.FORWARD, 14, 0.018)
	for i in 11:
		var x := (i - 5) * 0.20
		kit.bar("cast_iron", Vector3(x, 0.82, -3.80), Vector3(x * 0.92, 0.16, -4.55 + absf(x) * 0.62), 0.022, 0.022, 6, black)
	kit.bar("cast_iron", Vector3(0, 0.16, -4.57), Vector3(0.95, 0.16, -3.95), 0.03, 0.03, 6, black)
	kit.bar("cast_iron", Vector3(0, 0.16, -4.57), Vector3(-0.95, 0.16, -3.95), 0.03, 0.03, 6, black)
	# The headlamp.
	kit.box("cast_iron", Vector3(0, 2.86, -3.22), Vector3(0.34, 0.36, 0.30), black)
	kit.bar("brass", Vector3(0, 2.86, -3.37), Vector3(0, 2.86, -3.42), 0.155, 0.16, 18, Color(0.86, 0.66, 0.30))
	kit.bar("lamp_glow", Vector3(0, 2.86, -3.42), Vector3(0, 2.86, -3.425), 0.12, 0.12, 16)
	# The cab.
	for side: float in [-1.0, 1.0]:
		kit.box("lacquer", Vector3(side * 1.10, 1.85, 2.15), Vector3(0.05, 1.0, 1.7), green)
		kit.box("lacquer", Vector3(side * 1.10, 2.80, 1.38), Vector3(0.05, 0.9, 0.16), green)
		kit.box("lacquer", Vector3(side * 1.10, 2.80, 2.92), Vector3(0.05, 0.9, 0.16), green)
		kit.box("brass", Vector3(side * 1.13, 1.90, 2.15), Vector3(0.01, 0.20, 0.62), Color(0.86, 0.66, 0.30))
		rivets.row(Vector3(side * 1.13, 2.28, 1.38), Vector3(side * 1.13, 2.28, 2.92), Vector3(side, 0, 0), 12, 0.014)
		rivets.row(Vector3(side * 1.13, 1.42, 1.38), Vector3(side * 1.13, 1.42, 2.92), Vector3(side, 0, 0), 12, 0.014)
	kit.box("lacquer", Vector3(0, 1.95, 1.32), Vector3(2.2, 1.2, 0.05), green)
	kit.box("lacquer", Vector3(0, 3.12, 1.32), Vector3(2.2, 0.26, 0.05), green)
	kit.box("cast_iron", Vector3(0, 1.36, 2.15), Vector3(2.2, 0.06, 1.8), black)
	var roof: Array[PackedVector3Array] = []
	for z: float in [1.10, 3.20]:
		var row := PackedVector3Array()
		for i in 13:
			var a := lerpf(-0.72, 0.72, i / 12.0)
			row.append(Vector3(sin(a) * 1.9, 1.62 + cos(a) * 1.85, z))
		roof.append(row)
	kit.sheet(roof, func(_i: int, _k: int) -> Array: return ["cast_iron", black])
	body.add_child(kit.make_node("Look"))
	body.add_child(rivets.make_node("cast_iron", 45.0, true))
	bolt_count += rivets.size()

	for z: float in [1.1, -0.35, -1.75]:
		for side: float in [-1.0, 1.0]:
			_add_wheel(body, Vector3(side * 0.62, WHEEL, z), WHEEL, side, true)
	for side: float in [-1.0, 1.0]:
		_add_wheel(body, Vector3(side * 0.60, 0.36, -3.1), 0.36, side, false)
		var rod_kit := MeshKit.new()
		rod_kit.box("bright_steel", Vector3.ZERO, Vector3(0.05, 0.11, 3.1), Color(0.72, 0.72, 0.74))
		for z: float in [1.43, 0.0, -1.42]:
			rod_kit.bar("bright_steel", Vector3(-0.035, 0, z), Vector3(0.035, 0, z), 0.09, 0.09, 12, Color(0.72, 0.72, 0.74))
		var rod := rod_kit.make_node("Rod")
		rod.set_meta("home", Vector3(side * 0.80, WHEEL, -0.33))
		rod.set_meta("ahead", 0.0 if side < 0.0 else PI / 2.0)
		body.add_child(rod)
		_rods.append(rod)
	MountainBridge._add_box(body, Vector3(0, 1.9, 0.0), Vector3(2.3, 2.6, 7.6))

	_smoke = RaySmoke.make_trail(20.0, 0.22, 0.75, Color(0.82, 0.82, 0.84))
	_smoke.put(Vector3(0, 3.5, -2.85))
	body.add_child(_smoke)
	_chuff = _add_sound(body, "train_chuff", true)
	_whistle = _add_sound(body, "train_whistle", false)
	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0, 2.86, -3.5)
	_lamp.spot_range = 36.0
	_lamp.spot_angle = 26.0
	_lamp.light_energy = 6.0
	_lamp.light_color = Color(1.0, 0.86, 0.62)
	_lamp.visible = false
	body.add_child(_lamp)


func _add_sound(body: Node3D, what: String, is_loop: bool) -> AudioStreamPlayer3D:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = Sounds.get_loop(what) if is_loop else load("res://assets/sounds/%s.ogg" % what)
	speaker.bus = &"Effects"
	speaker.unit_size = 9.0
	speaker.max_distance = 160.0 if is_loop else 420.0
	speaker.autoplay = is_loop
	body.add_child(speaker)
	return speaker


func _add_wheel(body: Node3D, where: Vector3, radius: float, side: float, has_weight: bool) -> void:
	var kit := MeshKit.new()
	var red := Color(0.50, 0.09, 0.06)
	kit.bar("bright_steel", Vector3(side * 0.05, 0, 0), Vector3(-side * 0.06, 0, 0), radius, radius, 26, Color(0.66, 0.66, 0.68), false)
	kit.bar("bright_steel", Vector3(-side * 0.06, 0, 0), Vector3(-side * 0.085, 0, 0), radius * 1.06, radius * 1.06, 26, Color(0.5, 0.5, 0.52))
	kit.bar("enamel", Vector3(side * 0.05, 0, 0), Vector3(side * 0.05, 0, 0) * 0.99, radius, radius * 0.86, 26, Color(0.66, 0.66, 0.68), false)
	kit.bar("enamel", Vector3(side * 0.05, 0, 0), Vector3(-side * 0.05, 0, 0), radius * 0.87, radius * 0.87, 26, red, false)
	kit.bar("enamel", Vector3(side * 0.08, 0, 0), Vector3(-side * 0.06, 0, 0), radius * 0.22, radius * 0.22, 14, red)
	for i in 12:
		var way := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 12.0)
		kit.bar("enamel", way * radius * 0.2, way * radius * 0.88, 0.028, 0.022, 5, red, false)
	if has_weight:
		# A heavy piece opposite the rod, so the wheel runs smoothly.
		for i in 6:
			var way := Vector3.BACK.rotated(Vector3.RIGHT, PI + (i - 2.5) * 0.2)
			kit.box("enamel", way * radius * 0.72, Vector3(0.09, 0.16, 0.16), red, Basis(Vector3.RIGHT, PI + (i - 2.5) * 0.2))
		kit.bar("bright_steel", Vector3(side * 0.05, 0, 0.26), Vector3(side * 0.20, 0, 0.26), 0.05, 0.05, 10, Color(0.7, 0.7, 0.72))
	var wheel := kit.make_node("Wheel")
	wheel.position = where
	wheel.set_meta("radius", radius)
	body.add_child(wheel)
	_wheels.append(wheel)


func _build_tender(body: AnimatableBody3D) -> void:
	var kit := MeshKit.new()
	var rivets := Bolts.new()
	var green := Color(0.10, 0.24, 0.17)
	kit.box("cast_iron", Vector3(0, 0.95, 0), Vector3(2.0, 0.22, 4.7), Color(0.17, 0.17, 0.18))
	kit.box("lacquer", Vector3(0, 1.72, 0.1), Vector3(2.2, 1.3, 4.3), green)
	for side: float in [-1.0, 1.0]:
		kit.box("lacquer", Vector3(side * 1.08, 2.46, -0.3), Vector3(0.05, 0.22, 3.5), green)
		for y: float in [1.16, 2.28]:
			rivets.row(Vector3(side * 1.105, y, -1.95), Vector3(side * 1.105, y, 2.15), Vector3(side, 0, 0), 26, 0.015)
		kit.box("brass", Vector3(side * 1.105, 1.72, 0.1), Vector3(0.012, 0.03, 3.9), Color(0.86, 0.66, 0.30))
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	for i in 70: # Coal, heaped up in the middle.
		var spot := Vector3(dice.randf_range(-0.9, 0.9), 0.0, dice.randf_range(-1.9, 1.3))
		spot.y = 2.36 + 0.38 * (1.0 - absf(spot.x)) * (1.0 - absf(spot.z + 0.3) / 2.2)
		kit.box("coal", spot, Vector3.ONE * dice.randf_range(0.18, 0.36), Color(0.09, 0.09, 0.10), Basis(Vector3(1, 1, 0).normalized(), dice.randf() * 3.0) * Basis(Vector3.UP, dice.randf() * 3.0))
	body.add_child(kit.make_node("Look"))
	body.add_child(rivets.make_node("cast_iron", 45.0, true))
	bolt_count += rivets.size()
	for z: float in [-1.3, 1.3]:
		for side: float in [-1.0, 1.0]:
			_add_wheel(body, Vector3(side * 0.60, 0.42, z), 0.42, side, false)
	MountainBridge._add_box(body, Vector3(0, 1.5, 0.0), Vector3(2.2, 2.0, 4.6))


## An open coach with a roof and wooden benches, so you can see the mountains.
func _build_coach(body: AnimatableBody3D, color: Color) -> void:
	var kit := MeshKit.new()
	var rivets := Bolts.new()
	var wood := Color(0.66, 0.50, 0.34)
	var long := 8.2
	kit.box("cast_iron", Vector3(0, 0.88, 0), Vector3(1.9, 0.20, long), Color(0.17, 0.17, 0.18))
	for i in 20:
		kit.box("timber", Vector3(0, 1.01, -long / 2.0 + (i + 0.5) * long / 20.0), Vector3(2.3, 0.05, long / 20.0 - 0.015), wood.darkened(0.08 * (i % 3)))
	for side: float in [-1.0, 1.0]:
		for i in 24:
			kit.box("lacquer", Vector3(side * 1.15, 1.46, -long / 2.0 + 0.8 + (i + 0.5) * (long - 1.6) / 24.0), Vector3(0.05, 0.84, (long - 1.6) / 24.0 - 0.01), color)
		kit.box("timber", Vector3(side * 1.15, 1.91, 0), Vector3(0.12, 0.06, long - 1.5), wood)
		rivets.row(Vector3(side * 1.178, 1.10, -3.2), Vector3(side * 1.178, 1.10, 3.2), Vector3(side, 0, 0), 24, 0.014)
		for z: float in [-3.3, -1.1, 1.1, 3.3]:
			kit.box("timber", Vector3(side * 1.15, 2.45, z), Vector3(0.09, 1.1, 0.09), wood.darkened(0.1))
		for z: float in [-4.0, 4.0]:
			kit.bar("bright_steel", Vector3(side * 1.10, 1.0, z), Vector3(side * 1.10, 3.0, z), 0.02, 0.02, 7, Color(0.7, 0.7, 0.72))
	var roof: Array[PackedVector3Array] = []
	for z: float in [-long / 2.0 - 0.1, long / 2.0 + 0.1]:
		var row := PackedVector3Array()
		for i in 13:
			var a := lerpf(-0.62, 0.62, i / 12.0)
			row.append(Vector3(sin(a) * 2.25, 1.35 + cos(a) * 2.0, z))
		roof.append(row)
	kit.sheet(roof, func(_i: int, _k: int) -> Array: return ["cast_iron", Color(0.62, 0.60, 0.55)])
	for z: float in [-2.2, 0.0, 2.2]:
		for side: float in [-1.0, 1.0]:
			for i in 4:
				kit.box("timber", Vector3(side * 0.62, 1.47, z + 0.05 + i * 0.11), Vector3(0.86, 0.03, 0.09), wood.lightened(0.05 * (i % 2)))
				kit.box("timber", Vector3(side * 0.62, 1.60 + i * 0.13, z + 0.47 + i * 0.015), Vector3(0.86, 0.10, 0.03), wood.lightened(0.05 * (i % 2)))
			kit.box("bare_iron", Vector3(side * 0.24, 1.24, z + 0.25), Vector3(0.04, 0.45, 0.40), Color(0.2, 0.2, 0.2))
			kit.box("bare_iron", Vector3(side * 1.0, 1.24, z + 0.25), Vector3(0.04, 0.45, 0.40), Color(0.2, 0.2, 0.2))
			var seat := TrainSeat.new()
			seat.train = self
			seat.position = Vector3(side * 0.62, 1.03, z + 0.18)
			body.add_child(seat)
			seats.append(seat)
	body.add_child(kit.make_node("Look"))
	body.add_child(rivets.make_node("bare_iron", 45.0, true))
	bolt_count += rivets.size()
	for z: float in [-2.8, 2.8]:
		for side: float in [-1.0, 1.0]:
			_add_wheel(body, Vector3(side * 0.60, 0.40, z), 0.40, side, false)
	MountainBridge._add_box(body, Vector3(0, 0.62, 0), Vector3(2.3, 0.80, long))
