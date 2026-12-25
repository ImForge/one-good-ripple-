class_name CarParts
## The pieces of a car you can drive: a body with see-through windows, seats and a
## dashboard, wheels that turn, and lights. car_shape.gd draws the outside.


static func make_body(type: String, paint: Color, is_taxi: bool) -> Node3D:
	var kit := MeshKit.new()
	var shape := CarShape.new(kit, type, paint)
	shape.draw_body(true)
	if is_taxi:
		StreetProps.add_taxi_sign(kit, shape)
	kit.place = Transform3D(Basis.IDENTITY, Vector3.UP * shape.type.seat_lift)
	_add_inside(kit, shape)
	var body := kit.make_node("Body")
	body.layers = 1 | EnterableBuilding.INDOOR_LAYER
	return body


static func _add_inside(kit: MeshKit, shape: CarShape) -> void:
	var leather := Color(0.20, 0.15, 0.12)
	var dark := Color(0.07, 0.07, 0.08)
	var soft := Color(0.13, 0.13, 0.14)
	kit.block("cloth", Vector3(-0.25, 0.25, 0.0), Vector3(2.6, 0.03, 1.55), dark)
	for z: float in [0.38, -0.38]:
		# The seats: a cushion with raised edges, a back, and a headrest on two pins.
		kit.block("cloth", Vector3(-0.12, 0.28, z), Vector3(0.52, 0.16, 0.42), leather)
		kit.box("cloth", Vector3(-0.42, 0.72, z), Vector3(0.12, 0.62, 0.40), leather, Basis(Vector3.BACK, 0.22))
		for edge: float in [-0.23, 0.23]:
			kit.bar("cloth", Vector3(-0.36, 0.44, z + edge), Vector3(0.12, 0.43, z + edge), 0.045, 0.045, 8, leather.darkened(0.3))
			kit.bar("cloth", Vector3(-0.30, 0.46, z + edge * 0.95), Vector3(-0.44, 1.02, z + edge * 0.8), 0.045, 0.04, 8, leather.darkened(0.3))
			kit.bar("car_chrome", Vector3(-0.49, 1.0, z + edge * 0.3), Vector3(-0.51, 1.08, z + edge * 0.3), 0.007, 0.007, 5)
		for i in 4: # Stitching.
			kit.box("cloth", Vector3(-0.355 - i * 0.03, 0.55 + i * 0.13, z), Vector3(0.012, 0.006, 0.36), leather.lightened(0.35), Basis(Vector3.BACK, 0.22))
		kit.box("cloth", Vector3(-0.53, 1.13, z), Vector3(0.09, 0.16, 0.25), leather, Basis(Vector3.BACK, 0.22))
		# Door panels with an armrest, a handle and a speaker.
		var side := signf(z)
		kit.box("cloth", Vector3(-0.05, 0.62, side * 0.80), Vector3(1.5, 0.58, 0.04), soft)
		kit.box("cloth", Vector3(0.05, 0.66, side * 0.75), Vector3(0.55, 0.06, 0.09), leather)
		kit.box("car_chrome", Vector3(0.28, 0.80, side * 0.77), Vector3(0.12, 0.025, 0.03))
		kit.bar("plain", Vector3(0.38, 0.45, side * 0.78), Vector3(0.38, 0.45, side * 0.765), 0.08, 0.08, 14, dark)
		# Sun visors and seat belts.
		kit.box("plain", Vector3(0.22, 1.33, z), Vector3(0.16, 0.015, 0.34), Color(0.62, 0.61, 0.58), Basis(Vector3.BACK, -0.35))
		kit.bar("plain", Vector3(-0.40, 1.14, side * 0.70), Vector3(-0.38, 0.40, side * 0.70), 0.018, 0.018, 4, dark)
		# Air vents.
		kit.box("car_dark", Vector3(0.575, 0.86, side * 0.66), Vector3(0.02, 0.07, 0.12))
		kit.box("car_dark", Vector3(0.575, 0.89, side * 0.12), Vector3(0.02, 0.05, 0.10))
		for i in 3:
			kit.box("car_chrome", Vector3(0.563, 0.84 + i * 0.02, side * 0.66), Vector3(0.006, 0.004, 0.11))
	if not shape.type.get("no_back_windows", false):
		kit.block("cloth", Vector3(-1.10, 0.28, 0.0), Vector3(0.48, 0.18, 1.3), leather)
		kit.box("cloth", Vector3(-1.38, 0.70, 0.0), Vector3(0.14, 0.55, 1.3), leather, Basis(Vector3.BACK, 0.3))
		kit.box("plain", Vector3(-1.66, 0.92, 0.0), Vector3(0.36, 0.03, 1.3), dark)

	# The dashboard: a padded top, the instruments, a screen and a glove box.
	kit.box("plain", Vector3(0.80, 0.79, 0.0), Vector3(0.44, 0.22, 1.56), soft)
	kit.box("plain", Vector3(0.80, 0.905, 0.0), Vector3(0.50, 0.03, 1.56), dark)
	kit.box("plain", Vector3(0.62, 0.945, -0.38), Vector3(0.18, 0.05, 0.42), dark)
	kit.box("car_dark", Vector3(0.578, 0.87, -0.38), Vector3(0.012, 0.12, 0.38))
	for k in 2: # The speed and the engine's revs, with needles.
		var dial := Vector3(0.570, 0.87, -0.28 - 0.20 * k)
		kit.bar("car_chrome", dial, dial + Vector3(-0.004, 0, 0), 0.055, 0.055, 18)
		kit.bar("plain", dial, dial + Vector3(-0.006, 0, 0), 0.050, 0.050, 18, Color(0.03, 0.03, 0.035))
		for i in 9:
			var a := deg_to_rad(-40.0 + i * 32.5)
			kit.box("lamp_glow", dial + Vector3(-0.007, sin(a) * 0.041, cos(a) * 0.041), Vector3(0.002, 0.004, 0.004), Color(0.9, 0.95, 1.0))
		kit.box("brake_glow", dial + Vector3(-0.008, 0.012, 0.012), Vector3(0.002, 0.045, 0.004), Color.WHITE, Basis(Vector3.RIGHT, 0.8))
	kit.box("car_dark", Vector3(0.565, 0.90, 0.0), Vector3(0.02, 0.15, 0.25))
	kit.box("screen", Vector3(0.553, 0.90, 0.0), Vector3(0.004, 0.13, 0.23), Color(0.30, 0.52, 0.62))
	kit.box("screen", Vector3(0.550, 0.89, 0.02), Vector3(0.003, 0.09, 0.012), Color(0.95, 0.85, 0.35), Basis(Vector3.RIGHT, 0.6))
	for i in 3:
		kit.bar("car_chrome", Vector3(0.575, 0.755, (i - 1) * 0.08), Vector3(0.545, 0.755, (i - 1) * 0.08), 0.026, 0.024, 14)
	kit.box("plain", Vector3(0.578, 0.76, 0.42), Vector3(0.012, 0.12, 0.42), dark)
	kit.box("car_chrome", Vector3(0.568, 0.80, 0.42), Vector3(0.012, 0.014, 0.10))
	# Between the seats: the gear stick, a hand brake and two paper cups.
	kit.block("plain", Vector3(0.12, 0.28, 0.0), Vector3(1.0, 0.20, 0.20), soft)
	kit.bar("car_chrome", Vector3(0.24, 0.48, 0.0), Vector3(0.20, 0.60, 0.0), 0.011, 0.011, 8)
	kit.bar("plain", Vector3(0.20, 0.59, 0.0), Vector3(0.195, 0.65, 0.0), 0.024, 0.028, 12, dark)
	kit.bar("plain", Vector3(-0.30, 0.50, 0.03), Vector3(-0.10, 0.56, 0.03), 0.016, 0.018, 8, dark)
	for z: float in [-0.04, 0.05]:
		kit.bar("plain", Vector3(0.02, 0.46, z), Vector3(0.02, 0.56, z), 0.030, 0.037, 12, Color(0.92, 0.90, 0.86))
		kit.bar("plain", Vector3(0.02, 0.56, z), Vector3(0.02, 0.57, z), 0.040, 0.038, 12, dark)
	# The rear-view mirror with something hanging from it, and the pedals.
	kit.bar("plain", Vector3(0.28, 1.40, 0.0), Vector3(0.24, 1.33, 0.0), 0.008, 0.008, 5, dark)
	kit.box("plain", Vector3(0.235, 1.31, 0.0), Vector3(0.025, 0.065, 0.24), dark)
	kit.box("mirror", Vector3(0.221, 1.31, 0.0), Vector3(0.004, 0.052, 0.225))
	kit.bar("plain", Vector3(0.235, 1.28, 0.0), Vector3(0.235, 1.21, 0.0), 0.002, 0.002, 3, dark)
	kit.box("plain", Vector3(0.235, 1.18, 0.0), Vector3(0.006, 0.07, 0.045), Color(0.15, 0.50, 0.22))
	for z: float in [-0.28, -0.42]:
		kit.box("car_dark", Vector3(0.74, 0.40, z), Vector3(0.03, 0.10, 0.07), Color.WHITE, Basis(Vector3.BACK, -0.4))


static func make_wheel(side: float, radius: float) -> MeshInstance3D:
	var kit := MeshKit.new()
	CarShape.draw_wheel(kit, Vector3.ZERO, side, radius)
	var wheel := kit.make_node("Look")
	wheel.rotation.y = -PI / 2.0
	return wheel


static func make_steering_wheel() -> Node3D:
	var kit := MeshKit.new()
	var dark := Color(0.05, 0.05, 0.055)
	for i in 16:
		var a := TAU * i / 16.0
		var b := TAU * (i + 1) / 16.0
		kit.bar("plain", Vector3(cos(a), sin(a), 0.0) * 0.18, Vector3(cos(b), sin(b), 0.0) * 0.18, 0.014, 0.014, 6, dark, false)
	for a: float in [0.0, PI, PI * 1.5]:
		kit.bar("plain", Vector3.ZERO, Vector3(cos(a), sin(a), 0.0) * 0.18, 0.016, 0.012, 5, dark, false)
	kit.bar("plain", Vector3(0, 0, 0.0), Vector3(0, 0, -0.03), 0.055, 0.045, 10, dark)
	kit.bar("plain", Vector3(0, 0, 0.0), Vector3(0, 0, 0.30), 0.03, 0.03, 8, dark)
	var tilted := Node3D.new()
	tilted.position = Vector3(0.38, 0.85, 0.36)
	tilted.rotation.x = deg_to_rad(22.0)
	var wheel := kit.make_node("SteeringWheel")
	var turning := Node3D.new()
	turning.add_child(wheel)
	tilted.add_child(turning)
	return tilted


static func make_brake_lights(type: String) -> MeshInstance3D:
	var kit := MeshKit.new()
	var shape := CarShape.new(kit, type, Color.WHITE)
	var y := lerpf(shape.get_bottom(shape.back), shape.get_height(shape.back), 0.73)
	for side: float in [-1.0, 1.0]:
		kit.box("brake_glow", Vector3(shape.back - 0.005, y, side * shape.get_width(shape.back) * 0.80), Vector3(0.04, 0.10, shape.get_width(shape.back) * 0.31))
	return kit.make_node("BrakeLights")


## Real light on the road ahead, for driving through the shade.
static func make_headlights(type: String) -> Node3D:
	var lights := Node3D.new()
	var top: Array = CarShape.TYPES[type].top
	for side: float in [-0.55, 0.55]:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(side, top[-1][1] - 0.05, top[-1][0] + 0.05)
		lamp.rotation = Vector3(deg_to_rad(-6.0), PI, 0.0)
		lamp.spot_range = 26.0
		lamp.spot_angle = 32.0
		lamp.light_energy = 5.0
		lamp.light_color = Color(1.0, 0.95, 0.86)
		lights.add_child(lamp)
	return lights
