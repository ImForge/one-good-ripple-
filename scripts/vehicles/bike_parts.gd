class_name BikeParts
## Builds a motorcycle and a city bicycle. The front is +Z and the ground is 0.

const DARK := Color(0.06, 0.06, 0.065)
const STEEL := Color(0.72, 0.73, 0.75)


static var _models := {}


## Building one takes a while, so every kind and color is built once and then copied.
static func make(type: String, paint: Color) -> Dictionary:
	var key := "%s %s" % [type, paint]
	if not _models.has(key):
		_models[key] = _build(type, paint)
	var model: Dictionary = _models[key]
	var frame: Node3D = model.frame
	var copy: Node3D = frame.duplicate()
	var parts := {}
	for part: String in model:
		var path := _get_path(frame, model[part])
		var node: Node = copy
		for place in path:
			node = node.get_child(place)
		parts[part] = node
	return parts


## The way down from one node to another, as "the third child, then the first".
static func _get_path(from: Node, to: Node) -> Array[int]:
	var path: Array[int] = []
	while to != from:
		path.push_front(to.get_index())
		to = to.get_parent()
	return path


static func _build(type: String, paint: Color) -> Dictionary:
	var parts := _make_motorcycle(paint) if type == "motorcycle" else _make_bicycle(paint)
	for part: MeshInstance3D in (parts.frame as Node3D).find_children("*", "MeshInstance3D", true, false):
		part.layers = 1 | EnterableBuilding.INDOOR_LAYER
		part.visibility_range_end = 110.0
	parts.light.visible = false
	parts.brake_light.visible = false
	return parts


static func _node(parent: Node3D, where: Vector3, kit: MeshKit = null) -> Node3D:
	var node := Node3D.new()
	node.position = where
	if kit:
		node.add_child(kit.make_node("Look"))
	parent.add_child(node)
	return node


static func _lamp(parent: Node3D, where: Vector3) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.position = where
	lamp.rotation = Vector3(deg_to_rad(-7.0), PI, 0.0)
	lamp.spot_range = 22.0
	lamp.spot_angle = 30.0
	lamp.light_energy = 4.0
	lamp.light_color = Color(1.0, 0.95, 0.86)
	parent.add_child(lamp)
	return lamp


## A wheel around the X axis, with a round tire. "width" is half the tire's thickness.
static func _wheel(kit: MeshKit, radius: float, width: float, spokes: int, spoke_size: float) -> void:
	var rings := 28
	for i in rings:
		var a := TAU * i / rings
		var b := TAU * (i + 1) / rings
		var from := Vector3(0, sin(a), cos(a))
		var to := Vector3(0, sin(b), cos(b))
		kit.bar("car_dark", from * (radius - width), to * (radius - width), width, width, 8, Color.WHITE, false)
		kit.bar("car_chrome", from * (radius - width * 2.1), to * (radius - width * 2.1), width * 0.55, width * 0.55, 6, Color.WHITE, false)
	for i in spokes: # From the hub to the rim, crossing left and right.
		var a := TAU * i / spokes
		var side := width * 0.9 if i % 2 else -width * 0.9
		kit.bar("car_chrome", Vector3(side, sin(a + 0.25) * 0.03, cos(a + 0.25) * 0.03), Vector3(0, sin(a), cos(a)) * (radius - width * 2.1), spoke_size, spoke_size, 4, Color.WHITE, false)


static func _disc(kit: MeshKit, x: float, radius: float) -> void:
	kit.bar("metal", Vector3(x - 0.003, 0, 0), Vector3(x + 0.003, 0, 0), radius, radius, 24, Color(0.62, 0.62, 0.64))
	for i in 12:
		var a := TAU * i / 12.0
		var spot := Vector3(x, sin(a), cos(a)) * Vector3(1, radius * 0.8, radius * 0.8)
		kit.bar("car_dark", spot - Vector3(0.005, 0, 0), spot + Vector3(0.005, 0, 0), 0.008, 0.008, 6)


# ---------- Motorcycle ----------

static func _make_motorcycle(paint: Color) -> Dictionary:
	var frame := Node3D.new()
	var kit := MeshKit.new()
	var leather := Color(0.10, 0.075, 0.06)
	# The tank, the seat and the tail.
	kit.skin("car_paint", [
		[Vector3(0, 0.80, -0.06), 0.06, 0.05], [Vector3(0, 0.84, 0.0), 0.12, 0.10], [Vector3(0, 0.88, 0.12), 0.155, 0.125],
		[Vector3(0, 0.90, 0.26), 0.165, 0.13], [Vector3(0, 0.88, 0.38), 0.13, 0.10], [Vector3(0, 0.86, 0.45), 0.05, 0.04],
	], 20, paint)
	kit.bar("car_chrome", Vector3(0, 1.02, 0.24), Vector3(0, 1.04, 0.235), 0.035, 0.032, 14)
	for side: float in [1.0, -1.0]:
		kit.box("cloth", Vector3(side * 0.158, 0.86, 0.14), Vector3(0.012, 0.09, 0.17), leather)
		kit.bar("car_chrome", Vector3(side * 0.163, 0.925, 0.10), Vector3(side * 0.160, 0.925, 0.33), 0.006, 0.006, 5)
	kit.skin("cloth", [
		[Vector3(0, 0.80, -0.66), 0.05, 0.03], [Vector3(0, 0.805, -0.58), 0.12, 0.05], [Vector3(0, 0.79, -0.42), 0.14, 0.055],
		[Vector3(0, 0.765, -0.24), 0.155, 0.06], [Vector3(0, 0.775, -0.10), 0.12, 0.055], [Vector3(0, 0.80, -0.02), 0.07, 0.04],
	], 16, leather)
	for i in 6:
		kit.bar("cloth", Vector3(-0.11, 0.848 - (0.02 if i > 2 else 0.0), -0.52 + i * 0.075), Vector3(0.11, 0.848 - (0.02 if i > 2 else 0.0), -0.52 + i * 0.075), 0.007, 0.007, 5, leather.lightened(0.15))
	kit.skin("car_paint", [[Vector3(0, 0.76, -0.52), 0.10, 0.03], [Vector3(0, 0.76, -0.70), 0.09, 0.035], [Vector3(0, 0.74, -0.82), 0.04, 0.02]], 12, paint)
	# Side panels and the steel tubes of the frame.
	for side: float in [1.0, -1.0]:
		kit.box("car_paint", Vector3(side * 0.10, 0.64, -0.20), Vector3(0.03, 0.17, 0.22), paint, Basis(Vector3.RIGHT, 0.15))
		var tube: Array[Vector3] = [Vector3(0.05, 0.86, 0.46), Vector3(0.10, 0.40, 0.33), Vector3(0.11, 0.25, 0.18), Vector3(0.11, 0.25, -0.16), Vector3(0.09, 0.45, -0.28), Vector3(0.09, 0.73, -0.60)]
		for i in tube.size() - 1:
			kit.bar("car_dark", tube[i] * Vector3(side, 1, 1), tube[i + 1] * Vector3(side, 1, 1), 0.016, 0.016, 8)
		# The arm that holds the back wheel, and its spring.
		kit.bar("car_dark", Vector3(side * 0.10, 0.36, -0.20), Vector3(side * 0.10, 0.31, -0.70), 0.024, 0.02, 8)
		kit.bar("car_chrome", Vector3(side * 0.125, 0.36, -0.62), Vector3(side * 0.125, 0.70, -0.50), 0.012, 0.012, 8)
		for i in 9:
			var spot := Vector3(side * 0.125, 0.42 + i * 0.027, -0.599 + i * 0.0095)
			kit.bar("car_paint", spot, spot + Vector3(0, 0.012, 0.004), 0.030, 0.030, 10, paint)
		# Foot pegs and turn signals.
		kit.bar("car_dark", Vector3(side * 0.10, 0.33, 0.02), Vector3(side * 0.27, 0.33, 0.02), 0.014, 0.018, 8)
		kit.bar("car_dark", Vector3(side * 0.05, 0.72, -0.70), Vector3(side * 0.15, 0.72, -0.70), 0.007, 0.007, 5)
		kit.bar("plain", Vector3(side * 0.15, 0.72, -0.73), Vector3(side * 0.15, 0.72, -0.67), 0.024, 0.018, 10, Color(0.95, 0.45, 0.05))
	# The engine: two cylinders in a V, with cooling fins, and round covers.
	kit.skin("metal", [[Vector3(0, 0.36, -0.20), 0.08, 0.08], [Vector3(0, 0.37, -0.12), 0.13, 0.12], [Vector3(0, 0.36, 0.12), 0.13, 0.12], [Vector3(0, 0.35, 0.22), 0.07, 0.08]], 16, Color(0.38, 0.38, 0.40))
	for tilt: float in [0.42, -0.42]:
		var up := Vector3(0, cos(tilt), sin(tilt))
		var base := Vector3(0, 0.42, 0.02 + tilt * 0.08)
		for i in 9:
			kit.bar("metal", base + up * (0.05 + i * 0.024), base + up * (0.062 + i * 0.024), 0.088, 0.088, 16, Color(0.30, 0.30, 0.32))
		kit.bar("metal", base, base + up * 0.27, 0.07, 0.07, 14, Color(0.45, 0.45, 0.47))
		kit.bar("car_chrome", base + up * 0.26, base + up * 0.31, 0.082, 0.05, 14)
		kit.bar("car_dark", base + up * 0.28 + Vector3(0.07, 0, 0), Vector3(0.05, 0.78, 0.05), 0.006, 0.006, 5)
	for side: float in [1.0, -1.0]:
		kit.bar("car_chrome", Vector3(side * 0.12, 0.36, 0.05), Vector3(side * 0.165, 0.36, 0.05), 0.095, 0.08, 20)
		kit.bar("car_chrome", Vector3(side * 0.12, 0.36, -0.12), Vector3(side * 0.150, 0.36, -0.12), 0.065, 0.055, 18)
		for i in 5:
			var a := TAU * i / 5.0
			kit.bar("car_dark", Vector3(side * 0.165, 0.36 + sin(a) * 0.062, 0.05 + cos(a) * 0.062), Vector3(side * 0.170, 0.36 + sin(a) * 0.062, 0.05 + cos(a) * 0.062), 0.008, 0.008, 6)
	kit.bar("car_chrome", Vector3(0.10, 0.60, 0.04), Vector3(0.17, 0.60, 0.04), 0.075, 0.07, 18) # The air filter.
	# Two exhaust pipes on the right, bending down and running to the back.
	for low: float in [0.0, 0.085]:
		var pipe: Array[Vector3] = [Vector3(-0.05, 0.60, 0.20 - low), Vector3(-0.12, 0.52, 0.30 - low), Vector3(-0.16, 0.34, 0.24 - low), Vector3(-0.18, 0.25 + low, 0.08), Vector3(-0.18, 0.25 + low, -0.28)]
		for i in pipe.size() - 1:
			kit.bar("car_chrome", pipe[i], pipe[i + 1], 0.021, 0.021, 10, Color.WHITE, false)
		kit.bar("car_chrome", Vector3(-0.18, 0.25 + low, -0.26), Vector3(-0.18, 0.28 + low, -0.82), 0.034, 0.040, 14)
		kit.bar("car_dark", Vector3(-0.18, 0.28 + low, -0.819), Vector3(-0.18, 0.28 + low, -0.823), 0.028, 0.028, 12)
	# The chain, the back mudguard with its number plate, and the stand.
	for y: float in [0.265, 0.375]:
		kit.bar("car_dark", Vector3(0.075, y, -0.70), Vector3(0.075, 0.36 + (y - 0.32) * 0.5, -0.12), 0.007, 0.007, 4)
	kit.bar("metal", Vector3(0.070, 0.31, -0.70), Vector3(0.080, 0.31, -0.70), 0.085, 0.085, 20, Color(0.5, 0.45, 0.35))
	_mudguard(kit, Vector3(0, 0.31, -0.70), 0.345, 0.075, -10.0, 135.0, paint)
	kit.box("plain", Vector3(0, 0.60, -0.98), Vector3(0.20, 0.13, 0.01), Color(0.93, 0.78, 0.30), Basis(Vector3.RIGHT, 0.25))
	kit.box("car_red", Vector3(0, 0.71, -0.845), Vector3(0.12, 0.055, 0.04))
	frame.add_child(kit.make_node("Frame"))
	var stand := MeshKit.new()
	stand.bar("car_dark", Vector3(0.10, 0.27, -0.05), Vector3(0.25, 0.03, -0.10), 0.011, 0.011, 6)
	var stand_node := stand.make_node("Stand")
	frame.add_child(stand_node)

	# Everything that turns with the handlebars.
	var steering := _node(frame, Vector3(0, 0.0, 0.0))
	var fork := MeshKit.new()
	var top := Vector3(0, 0.95, 0.46)
	for side: float in [1.0, -1.0]:
		var x := Vector3(side * 0.095, 0, 0)
		fork.bar("car_chrome", Vector3(0, 0.31, 0.70) + x, top + x, 0.019, 0.019, 12)
		fork.bar("car_dark", Vector3(0, 0.29, 0.707) + x, Vector3(0, 0.56, 0.605) + x, 0.028, 0.028, 12)
		# The bars, the rubber grips, the levers and the mirrors.
		fork.bar("car_chrome", Vector3(side * 0.04, 1.00, 0.44), Vector3(side * 0.20, 1.10, 0.40), 0.012, 0.012, 8)
		fork.bar("car_chrome", Vector3(side * 0.20, 1.10, 0.40), Vector3(side * 0.40, 1.09, 0.28), 0.012, 0.012, 8)
		fork.bar("car_dark", Vector3(side * 0.29, 1.095, 0.346), Vector3(side * 0.41, 1.09, 0.274), 0.018, 0.018, 10)
		fork.bar("car_chrome", Vector3(side * 0.24, 1.10, 0.41), Vector3(side * 0.40, 1.08, 0.345), 0.006, 0.005, 5)
		fork.bar("car_chrome", Vector3(side * 0.22, 1.11, 0.39), Vector3(side * 0.30, 1.27, 0.37), 0.006, 0.006, 6)
		fork.place = Transform3D(Basis.from_scale(Vector3(1.5, 1.0, 1.0)), Vector3(side * 0.31, 1.30, 0.37))
		fork.bar("car_dark", Vector3(0, 0, 0), Vector3(0, 0, 0.022), 0.050, 0.038, 18)
		fork.bar("mirror", Vector3(0, 0, 0), Vector3(0, 0, -0.002), 0.045, 0.045, 18)
		fork.place = Transform3D.IDENTITY
		fork.bar("plain", Vector3(side * 0.15, 0.86, 0.56), Vector3(side * 0.15, 0.86, 0.61), 0.022, 0.026, 10, Color(0.95, 0.45, 0.05))
	for y: float in [0.72, 0.94]:
		fork.box("car_dark", Vector3(0, y, 0.46 + (0.95 - y) * 0.38), Vector3(0.25, 0.035, 0.08))
	# The round headlight and two dials behind it.
	fork.skin("car_chrome", [[Vector3(0, 0.86, 0.46), 0.03, 0.03], [Vector3(0, 0.86, 0.50), 0.075, 0.075], [Vector3(0, 0.86, 0.58), 0.098, 0.098], [Vector3(0, 0.86, 0.62), 0.102, 0.102]], 22)
	fork.bar("headlight", Vector3(0, 0.86, 0.615), Vector3(0, 0.86, 0.625), 0.092, 0.088, 22)
	fork.bar("lamp_glow", Vector3(0, 0.86, 0.624), Vector3(0, 0.86, 0.628), 0.035, 0.035, 14, Color(0.85, 0.9, 1.0))
	for x: float in [0.055, -0.055]:
		var face := Vector3(x, 1.02, 0.47)
		var out := Vector3(0, 0.75, -0.66)
		fork.bar("car_chrome", face - out * 0.05, face, 0.045, 0.048, 18)
		fork.bar("plain", face, face + out * 0.002, 0.042, 0.042, 18, DARK)
		fork.box("brake_glow", face + out * 0.004 + Vector3(0.008, 0.008, 0.0), Vector3(0.003, 0.034, 0.003), Color.WHITE, Basis(Vector3.RIGHT, 0.7) * Basis(Vector3.BACK, -0.6))
		for i in 7:
			var a := deg_to_rad(-30.0 + i * 40.0)
			fork.box("lamp_glow", face + out * 0.003 + (Vector3.RIGHT * cos(a) + Vector3(0, 0.66, 0.75) * sin(a)) * 0.034, Vector3(0.004, 0.004, 0.004))
	_mudguard(fork, Vector3(0, 0.31, 0.70), 0.335, 0.058, 20.0, 145.0, paint)
	steering.add_child(fork.make_node("Fork"))

	var tire := MeshKit.new()
	_wheel(tire, 0.31, 0.050, 20, 0.004)
	tire.bar("car_chrome", Vector3(-0.07, 0, 0), Vector3(0.07, 0, 0), 0.035, 0.035, 12)
	_disc(tire, 0.062, 0.125)
	_disc(tire, -0.062, 0.125)
	var brake := MeshKit.new()
	brake.box("brake_glow", Vector3(0, 0.71, -0.868), Vector3(0.115, 0.05, 0.01))
	return {
		frame = frame, steering = steering, stand = stand_node,
		front_wheel = _node(steering, Vector3(0, 0.31, 0.70), tire), back_wheel = _node(frame, Vector3(0, 0.31, -0.70), tire),
		left_grip = _node(steering, Vector3(0.35, 1.11, 0.25)), right_grip = _node(steering, Vector3(-0.35, 1.11, 0.25)),
		left_pedal = _node(frame, Vector3(0.21, 0.33, 0.02)), right_pedal = _node(frame, Vector3(-0.21, 0.33, 0.02)),
		brake_light = _node(frame, Vector3.ZERO, brake), light = _lamp(steering, Vector3(0, 0.86, 0.66)),
	}


## A curved guard over a wheel, from one angle to another. 0 is behind, 90 is on top.
static func _mudguard(kit: MeshKit, center: Vector3, radius: float, half_width: float, from: float, to: float, paint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in 15:
		var a := deg_to_rad(lerpf(from, to, i / 14.0))
		var out := Vector3(0, sin(a), -cos(a))
		var row := PackedVector3Array()
		for k in 7:
			var side := lerpf(-1.0, 1.0, k / 6.0)
			row.append(center + out * (radius + 0.022 * (1.0 - side * side)) + Vector3(side * half_width, 0, 0))
		rows.append(row)
	kit.sheet(rows, func(_i: int, _k: int) -> Array: return ["car_paint", paint])
	for row in rows:
		row.reverse()
		for k in row.size():
			row[k] = center + (row[k] - center) * Vector3(0.98, 0.99, 0.99)
	kit.sheet(rows, func(_i: int, _k: int) -> Array: return ["car_dark", Color.WHITE])


# ---------- Bicycle ----------

static func _make_bicycle(paint: Color) -> Dictionary:
	var frame := Node3D.new()
	var kit := MeshKit.new()
	var back := Vector3(0, 0.34, -0.53)
	var pedals := Vector3(0, 0.29, -0.06)
	var saddle := Vector3(0, 0.88, -0.24)
	var head_low := Vector3(0, 0.70, 0.36)
	var head_high := Vector3(0, 0.88, 0.31)
	# The frame's tubes meet at the pedals, the saddle and the handlebars.
	kit.bar("car_paint", pedals, saddle, 0.018, 0.018, 12, paint)
	kit.bar("car_paint", pedals, head_low, 0.021, 0.021, 12, paint)
	kit.bar("car_paint", Vector3(0, 0.76, -0.202), head_high + Vector3(0, -0.04, 0), 0.017, 0.017, 12, paint)
	kit.bar("car_paint", head_low, head_high, 0.024, 0.024, 12, paint)
	for side: float in [1.0, -1.0]:
		var x := Vector3(side * 0.055, 0, 0)
		kit.bar("car_paint", pedals + x * 0.5, back + x, 0.010, 0.009, 8, paint)
		kit.bar("car_paint", Vector3(0, 0.74, -0.196) + x * 0.4, back + x, 0.009, 0.008, 8, paint)
		# The carrier over the back wheel.
		kit.bar("car_chrome", back + x, Vector3(side * 0.06, 0.74, -0.62), 0.005, 0.005, 6)
		kit.bar("car_chrome", Vector3(side * 0.06, 0.74, -0.30), Vector3(side * 0.06, 0.74, -0.78), 0.006, 0.006, 6)
	for i in 5:
		kit.bar("car_chrome", Vector3(-0.06, 0.74, -0.38 - i * 0.09), Vector3(0.06, 0.74, -0.38 - i * 0.09), 0.004, 0.004, 5)
	kit.bar("car_chrome", saddle, saddle + Vector3(0, 0.09, -0.03), 0.013, 0.013, 10)
	kit.skin("cloth", [
		[Vector3(0, 0.985, -0.42), 0.06, 0.02], [Vector3(0, 0.99, -0.38), 0.095, 0.035], [Vector3(0, 0.985, -0.30), 0.085, 0.032],
		[Vector3(0, 0.98, -0.20), 0.035, 0.026], [Vector3(0, 0.975, -0.12), 0.015, 0.014],
	], 14, Color(0.28, 0.17, 0.09))
	# The chain, its guard, a bottle and the lights.
	for y: float in [0.055, -0.045]:
		kit.bar("car_dark", pedals + Vector3(-0.045, y * 1.3, 0), back + Vector3(-0.045, y * 0.6, 0), 0.005, 0.005, 4)
	kit.box("car_paint", (pedals + back) / 2.0 + Vector3(-0.056, 0.075, 0), Vector3(0.008, 0.03, 0.46), paint, Basis(Vector3.RIGHT, 0.106))
	var hold := pedals.lerp(head_low, 0.50) + Vector3(0, 0.055, -0.025)
	var along := (head_low - pedals).normalized()
	kit.bar("plain", hold - along * 0.09, hold + along * 0.07, 0.032, 0.032, 14, Color(0.25, 0.55, 0.75))
	kit.bar("plain", hold + along * 0.07, hold + along * 0.11, 0.028, 0.012, 14, DARK)
	_mudguard(kit, back, 0.365, 0.030, 5.0, 125.0, paint)
	kit.box("car_red", Vector3(0, 0.66, -0.80), Vector3(0.05, 0.035, 0.02))
	kit.bar("car_dark", pedals + Vector3(0.03, 0, -0.08), Vector3(0.17, 0.02, -0.18), 0.007, 0.007, 6)
	frame.add_child(kit.make_node("Frame"))

	var steering := _node(frame, Vector3.ZERO)
	var fork := MeshKit.new()
	var front := Vector3(0, 0.34, 0.53)
	for side: float in [1.0, -1.0]:
		var x := Vector3(side * 0.05, 0, 0)
		fork.bar("car_paint", head_low + x, front + x, 0.013, 0.009, 10, paint)
		fork.bar("car_paint", head_low, head_low + x, 0.015, 0.015, 8, paint)
		# Swept-back city bars with cork grips and brake levers.
		fork.bar("car_chrome", Vector3(0, 1.03, 0.29), Vector3(side * 0.18, 1.08, 0.33), 0.011, 0.011, 8)
		fork.bar("car_chrome", Vector3(side * 0.18, 1.08, 0.33), Vector3(side * 0.29, 1.08, 0.14), 0.011, 0.011, 8)
		fork.bar("cloth", Vector3(side * 0.25, 1.08, 0.21), Vector3(side * 0.30, 1.08, 0.12), 0.017, 0.017, 10, Color(0.60, 0.43, 0.27))
		fork.bar("car_chrome", Vector3(side * 0.21, 1.075, 0.31), Vector3(side * 0.31, 1.05, 0.19), 0.005, 0.004, 5)
		fork.bar("car_dark", Vector3(side * 0.20, 1.075, 0.32), Vector3(side * 0.03, 0.80, 0.40), 0.003, 0.003, 4)
		# The basket's sides.
		for i in 7:
			fork.bar("car_dark", Vector3(side * 0.16, 0.80, 0.42 + i * 0.042), Vector3(side * 0.19, 1.00, 0.41 + i * 0.048), 0.0035, 0.0035, 4)
	fork.bar("car_chrome", head_high, Vector3(0, 1.04, 0.285), 0.014, 0.014, 10)
	for i in 9:
		var x := lerpf(-0.17, 0.17, i / 8.0)
		fork.bar("car_dark", Vector3(x, 0.80, 0.67), Vector3(x * 1.15, 1.00, 0.70), 0.0035, 0.0035, 4)
		fork.bar("car_dark", Vector3(x, 0.80, 0.42), Vector3(x * 1.15, 1.00, 0.41), 0.0035, 0.0035, 4)
		fork.bar("car_dark", Vector3(x, 0.80, 0.42), Vector3(x, 0.80, 0.67), 0.0035, 0.0035, 4)
	for y: float in [0.80, 0.87, 0.94, 1.00]:
		var grow := inverse_lerp(0.80, 1.00, y) * 0.03
		var corners: Array[Vector3] = [Vector3(0.16 + grow, y, 0.42 - grow * 0.3), Vector3(0.16 + grow, y, 0.67 + grow), Vector3(-0.16 - grow, y, 0.67 + grow), Vector3(-0.16 - grow, y, 0.42 - grow * 0.3)]
		for i in 4:
			fork.bar("car_dark", corners[i], corners[(i + 1) % 4], 0.005, 0.005, 5)
	fork.bar("car_chrome", Vector3(0.12, 1.085, 0.31), Vector3(0.12, 1.115, 0.305), 0.030, 0.018, 14) # The bell.
	fork.bar("car_dark", Vector3(0, 0.74, 0.42), Vector3(0, 0.74, 0.47), 0.030, 0.036, 14)
	fork.bar("lamp_glow", Vector3(0, 0.74, 0.47), Vector3(0, 0.74, 0.474), 0.031, 0.031, 14, Color(0.9, 0.93, 1.0))
	_mudguard(fork, front, 0.365, 0.030, 30.0, 135.0, paint)
	steering.add_child(fork.make_node("Fork"))

	var tire := MeshKit.new()
	_wheel(tire, 0.34, 0.021, 28, 0.0016)
	tire.bar("car_chrome", Vector3(-0.045, 0, 0), Vector3(0.045, 0, 0), 0.018, 0.018, 10)
	tire.box("plain", Vector3(0, 0.22, 0), Vector3(0.012, 0.03, 0.07), Color(0.95, 0.50, 0.08))

	var gear := MeshKit.new()
	gear.bar("metal", Vector3(-0.042, 0, 0), Vector3(-0.048, 0, 0), 0.085, 0.085, 24, STEEL)
	for i in 24:
		var a := TAU * i / 24.0
		gear.box("metal", Vector3(-0.045, sin(a) * 0.088, cos(a) * 0.088), Vector3(0.004, 0.009, 0.009), STEEL)
	gear.bar("car_chrome", Vector3(0.07, 0, 0), Vector3(0.075, 0.165, 0), 0.011, 0.009, 8)
	gear.bar("car_chrome", Vector3(-0.07, 0, 0), Vector3(-0.075, -0.165, 0), 0.011, 0.009, 8)
	gear.bar("car_chrome", Vector3(-0.075, 0, 0), Vector3(0.075, 0, 0), 0.015, 0.015, 10)
	var crank := _node(frame, pedals, gear)
	var block := MeshKit.new()
	block.box("car_dark", Vector3.ZERO, Vector3(0.09, 0.02, 0.07))
	for z: float in [0.036, -0.036]:
		block.box("plain", Vector3(0, 0, z), Vector3(0.05, 0.012, 0.004), Color(0.95, 0.50, 0.08))
	var brake := MeshKit.new()
	brake.box("brake_glow", Vector3(0, 0.66, -0.812), Vector3(0.045, 0.03, 0.008))
	return {
		frame = frame, steering = steering, crank = crank,
		front_wheel = _node(steering, front, tire), back_wheel = _node(frame, back, tire),
		left_grip = _node(steering, Vector3(0.275, 1.10, 0.10)), right_grip = _node(steering, Vector3(-0.275, 1.10, 0.10)),
		left_pedal = _node(crank, Vector3(0.125, 0.165, 0), block), right_pedal = _node(crank, Vector3(-0.125, -0.165, 0), block),
		brake_light = _node(frame, Vector3.ZERO, brake), light = _lamp(steering, Vector3(0, 0.74, 0.50)),
	}
