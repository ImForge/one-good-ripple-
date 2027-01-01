class_name RuggedParts
## Builds the mountain car out of the parts a real one has: a ladder frame, axles on leaf
## springs, panels screwed onto it, and everything people strap to a roof. No model file
## is loaded. Every part below is a line or two of numbers: procedural modeling.
##
## Like in car_shape.gd, the front is +X while drawing, and the driver sits at -Z.

const FRONT := 2.10
const BACK := -2.14
const AXLE := 1.42
const WHEEL := MountainCar.WHEEL
const SILL := 0.58
const BELT := 1.17             ## Where the windows start.
const ROOF := 1.90
const WIDE := 0.90
const HINGE := 0.84            ## Front edge of the doors. Same as for the suv in car_shape.gd.
const LATCH := -0.36
const REAR_POST := -1.24
const ARCH := 0.56             ## Size of the cutouts for the wheels.

static var _shared := {}


static func make_body(paint: Color) -> Node3D:
	var body := Node3D.new()
	body.name = "Body"
	var bolts := Bolts.new()
	var kit := MeshKit.new()
	_add_frame(kit, bolts)
	for x: float in [AXLE, -AXLE]:
		_add_axle(kit, bolts, x)
	_add_tub(kit, bolts, paint)
	_add_hood(kit, bolts, paint)
	_add_front(kit, bolts, paint)
	_add_back(kit, bolts, paint)
	_add_windows(kit, bolts, paint)
	_add_roof(kit, bolts, paint)
	_add_luggage(kit, bolts)
	# Seats, dashboard and pedals are the same as in every other car.
	var shape := CarShape.new(kit, "suv", paint)
	kit.place = Transform3D(Basis.IDENTITY, Vector3.UP * shape.type.seat_lift)
	CarParts._add_inside(kit, shape, true)
	kit.place = Transform3D.IDENTITY
	var look := kit.make_node("Panels")
	look.layers = 1 | EnterableBuilding.INDOOR_LAYER
	body.add_child(look)
	body.add_child(bolts.make_node("bright_steel", 28.0))
	# Both doors and all five wheels have bolts of their own.
	body.set_meta("bolts", bolts.size() + 2 * 14 + 5 * 6)
	return body


# ---------- Underneath ----------

static func _add_frame(kit: MeshKit, bolts: Bolts) -> void:
	var black := Color(0.16, 0.16, 0.17)
	for z: float in [-0.42, 0.42]:
		kit.box("bare_iron", Vector3(0.0, 0.52, z), Vector3(4.1, 0.13, 0.07), black)
		bolts.row(Vector3(-1.9, 0.52, z + signf(z) * 0.036), Vector3(1.9, 0.52, z + signf(z) * 0.036), Vector3(0, 0, signf(z)), 15, 0.011)
	for x: float in [-2.0, -1.1, -0.3, 0.55, 1.2, 2.0]:
		kit.box("bare_iron", Vector3(x, 0.52, 0.0), Vector3(0.09, 0.09, 0.84), black)
	# Gearbox, and the shafts that turn both axles.
	kit.skin("cast_iron", [[Vector3(0, 0.50, -0.16), 0.0, 0.0], [Vector3(0, 0.50, -0.15), 0.15, 0.10], [Vector3(0, 0.50, 0.15), 0.13, 0.09], [Vector3(0, 0.50, 0.16), 0.0, 0.0]], 12, Color(0.45, 0.45, 0.46))
	kit.bar("bare_iron", Vector3(0.1, 0.50, 0.10), Vector3(AXLE - 0.1, 0.43, 0.16), 0.035, 0.035, 8, Color(0.4, 0.4, 0.42))
	kit.bar("bare_iron", Vector3(-0.1, 0.50, 0.0), Vector3(-AXLE + 0.1, 0.43, 0.0), 0.035, 0.035, 8, Color(0.4, 0.4, 0.42))
	# Fuel tank and exhaust.
	kit.box("cast_iron", Vector3(-1.72, 0.50, 0.12), Vector3(0.50, 0.24, 0.60), Color(0.2, 0.2, 0.21))
	kit.bar("old_iron", Vector3(1.0, 0.44, 0.30), Vector3(-0.7, 0.42, 0.30), 0.028, 0.028, 8, Color(0.45, 0.42, 0.40))
	kit.bar("old_iron", Vector3(-0.7, 0.43, 0.30), Vector3(-1.15, 0.43, 0.30), 0.09, 0.09, 12, Color(0.45, 0.42, 0.40))
	kit.bar("old_iron", Vector3(-1.15, 0.43, 0.30), Vector3(-2.22, 0.45, 0.56), 0.028, 0.030, 8, Color(0.45, 0.42, 0.40))
	# Floor, and steps along the sides.
	kit.box("car_dark", Vector3(-0.35, 0.60, 0.0), Vector3(3.3, 0.03, 1.66))
	for side: float in [-1.0, 1.0]:
		kit.bar("bare_iron", Vector3(0.72, 0.44, side * 0.94), Vector3(-0.72, 0.44, side * 0.94), 0.035, 0.035, 8, black)
		for x: float in [-0.55, 0.0, 0.55]:
			kit.bar("bare_iron", Vector3(x, 0.52, side * 0.45), Vector3(x, 0.44, side * 0.94), 0.02, 0.02, 6, black)


## A solid axle: a tube, the round housing with the gears, leaf springs and dampers.
static func _add_axle(kit: MeshKit, bolts: Bolts, x: float) -> void:
	var iron := Color(0.22, 0.22, 0.23)
	kit.bar("cast_iron", Vector3(x, WHEEL, -0.70), Vector3(x, WHEEL, 0.70), 0.045, 0.045, 10, iron)
	var off := 0.16 if x > 0.0 else 0.0
	kit.bar("cast_iron", Vector3(x - 0.10, WHEEL, off), Vector3(x + 0.07, WHEEL, off), 0.14, 0.16, 14, iron)
	kit.bar("cast_iron", Vector3(x + 0.07, WHEEL, off), Vector3(x + 0.15, WHEEL, off), 0.16, 0.06, 14, iron)
	bolts.ring(Vector3(x + 0.07, WHEEL, off), Vector3.RIGHT, 0.145, 10, 0.011)
	for z: float in [-0.52, 0.52]:
		# Four leaves, each shorter than the one above it.
		for leaf in 4:
			var half := 0.56 - leaf * 0.12
			for i in 6:
				var a := lerpf(-half, half, i / 6.0)
				var b := lerpf(-half, half, (i + 1) / 6.0)
				var from := Vector3(x + a, WHEEL + 0.04 + a * a * 0.30 - leaf * 0.016 + 0.06, z)
				var to := Vector3(x + b, WHEEL + 0.04 + b * b * 0.30 - leaf * 0.016 + 0.06, z)
				kit.box("bare_iron", (from + to) / 2.0, Vector3(from.distance_to(to) + 0.004, 0.012, 0.06), iron, Basis(Vector3.BACK, atan2(to.y - from.y, to.x - from.x)))
		for end: float in [-0.03, 0.03]: # The clamps that hold spring and axle together.
			kit.box("bare_iron", Vector3(x + end * 1.6, WHEEL + 0.03, z), Vector3(0.014, 0.17, 0.085), iron)
			bolts.add(Vector3(x + end * 1.6, WHEEL - 0.055, z + 0.03), Vector3.DOWN, 0.011)
			bolts.add(Vector3(x + end * 1.6, WHEEL - 0.055, z - 0.03), Vector3.DOWN, 0.011)
		# A damper with a coil around it.
		var low := Vector3(x - 0.13, WHEEL - 0.02, z * 1.08)
		var high := Vector3(x - 0.05, WHEEL + 0.42, z * 0.98)
		kit.bar("bright_steel", low, high, 0.014, 0.014, 6, Color(0.8, 0.8, 0.82))
		kit.bar("enamel", low, low.lerp(high, 0.5), 0.030, 0.030, 8, Color(0.85, 0.62, 0.05))
		var turns := 48
		for i in turns:
			var a := TAU * i / 8.0
			var b := TAU * (i + 1) / 8.0
			kit.bar("enamel", low.lerp(high, 0.12 + 0.8 * i / turns) + Vector3(cos(a), 0, sin(a)) * 0.05, low.lerp(high, 0.12 + 0.8 * (i + 1) / turns) + Vector3(cos(b), 0, sin(b)) * 0.05, 0.007, 0.007, 4, Color(0.75, 0.10, 0.06), false)
	# Steering rod in front.
	if x > 0.0:
		kit.bar("bright_steel", Vector3(x + 0.17, WHEEL - 0.03, -0.62), Vector3(x + 0.17, WHEEL - 0.03, 0.62), 0.016, 0.016, 7, Color(0.6, 0.6, 0.62))


# ---------- The body ----------

## How low the side reaches here: up and over the wheels, and down to the sill between.
static func _get_low(x: float) -> float:
	for axle: float in [AXLE, -AXLE]:
		var gap := absf(x - axle)
		if gap < ARCH:
			return maxf(SILL, WHEEL + sqrt(ARCH * ARCH - gap * gap) * 0.98)
	return SILL


## A piece of the side, pressed from sheet metal: flat, with a soft edge at the top, and
## a ridge that keeps it stiff.
static func _add_side(kit: MeshKit, from: float, to: float, side: float, paint: Color, top := BELT) -> void:
	var steps := maxi(int((to - from) / 0.045), 2)
	var rows: Array[PackedVector3Array] = []
	for i in steps + 1:
		var x := lerpf(from, to, i / float(steps))
		var low := minf(_get_low(x), top - 0.06)
		var row := PackedVector3Array()
		for part: Array in [[0.0, -0.02], [0.10, 0.0], [0.62, 0.0], [0.68, 0.016], [0.74, 0.016], [0.80, 0.0], [0.94, -0.004], [1.0, -0.035]]:
			row.append(Vector3(x, lerpf(low, top, part[0]), side * (WIDE + part[1])))
		rows.append(row)
	if side < 0.0:
		rows.reverse()
	kit.sheet(rows, func(_i: int, _k: int) -> Array: return ["lacquer", paint])


static func _add_tub(kit: MeshKit, bolts: Bolts, paint: Color) -> void:
	var dark := Color(0.10, 0.10, 0.105)
	for side: float in [-1.0, 1.0]:
		var out := Vector3(0, 0, side)
		_add_side(kit, BACK, LATCH - 0.01, side, paint)
		_add_side(kit, HINGE + 0.01, FRONT - 0.04, side, paint, BELT - 0.02)
		bolts.row(Vector3(BACK + 0.06, BELT - 0.07, side * WIDE), Vector3(LATCH - 0.08, BELT - 0.07, side * WIDE), out, 13, 0.010)
		bolts.row(Vector3(HINGE + 0.07, BELT - 0.09, side * WIDE), Vector3(FRONT - 0.1, BELT - 0.09, side * WIDE), out, 9, 0.010)
		bolts.row(Vector3(-0.44, SILL + 0.06, side * WIDE), Vector3(-0.80, SILL + 0.06, side * WIDE), out, 4, 0.010)
		# Wide black flares over the wheels, each held by nine bolts.
		for axle: float in [AXLE, -AXLE]:
			var last := []
			for i in 15:
				var angle := lerpf(-0.12, PI + 0.12, i / 14.0)
				var way := Vector3(cos(angle), sin(angle), 0.0)
				var middle := Vector3(axle, WHEEL, 0.0)
				var inner := middle + way * (ARCH - 0.015) + out * (WIDE - 0.02)
				var edge := middle + way * (ARCH + 0.05) + out * (WIDE + 0.005)
				var lip := middle + way * (ARCH + 0.015) + out * (WIDE + 0.14)
				var under := middle + way * (ARCH - 0.02) + out * (WIDE + 0.135)
				if not last.is_empty():
					for face: Array in [[last[1], edge, lip, last[2]], [last[2], lip, under, last[3]], [last[3], under, inner, last[0]]]:
						if side < 0.0:
							face.reverse()
						kit.corners("tire", face[0], face[1], face[2], face[3], dark)
				if i % 2 == 1:
					bolts.add(middle + way * (ARCH + 0.040) + out * (WIDE + 0.05), (way + out * 0.6).normalized(), 0.011)
				last = [inner, edge, lip, under]
			# The dark well above the wheel, and a mud flap behind it.
			for i in 10:
				var a := lerpf(-0.1, PI + 0.1, i / 10.0)
				var b := lerpf(-0.1, PI + 0.1, (i + 1) / 10.0)
				var pa := Vector3(axle + cos(a) * ARCH, WHEEL + sin(a) * ARCH, side * WIDE)
				var pb := Vector3(axle + cos(b) * ARCH, WHEEL + sin(b) * ARCH, side * WIDE)
				var deep := Vector3(0, 0, -side * 0.36)
				kit.corners("car_dark", pa, pb, pb + deep, pa + deep)
			kit.box("tire", Vector3(axle - 0.52, 0.42, side * 0.83), Vector3(0.015, 0.34, 0.26), dark)
			bolts.row(Vector3(axle - 0.51, 0.56, side * 0.74), Vector3(axle - 0.51, 0.56, side * 0.92), Vector3.RIGHT, 3, 0.010)
		# Shiny plates with a diamond pattern on the corners.
		kit.box("bright_steel", Vector3(BACK + 0.12, 0.70, side * (WIDE + 0.006)), Vector3(0.22, 0.24, 0.008), Color(0.62, 0.63, 0.65))
		bolts.ring(Vector3(BACK + 0.12, 0.70, side * (WIDE + 0.01)), out, 0.11, 4, 0.009)
	# Fuel cap on a hinge.
	kit.bar("bare_iron", Vector3(-1.86, 1.0, WIDE), Vector3(-1.86, 1.0, WIDE + 0.03), 0.07, 0.066, 18, dark)
	bolts.ring(Vector3(-1.86, 1.0, WIDE + 0.02), Vector3.BACK, 0.085, 5, 0.008)
	# The snorkel, so the engine can breathe above deep snow.
	var pipe := Color(0.09, 0.09, 0.095)
	kit.bar("tire", Vector3(1.30, 1.02, WIDE), Vector3(1.24, 1.14, WIDE + 0.07), 0.05, 0.045, 10, pipe)
	kit.bar("tire", Vector3(1.24, 1.14, WIDE + 0.07), Vector3(0.80, 1.92, 0.86), 0.045, 0.045, 10, pipe)
	kit.box("tire", Vector3(0.82, 1.98, 0.86), Vector3(0.15, 0.17, 0.11), pipe)
	for i in 5:
		kit.box("bare_iron", Vector3(0.898, 1.92 + i * 0.03, 0.86), Vector3(0.004, 0.008, 0.10), Color(0.5, 0.5, 0.5))
	bolts.row(Vector3(1.12, 1.33, 0.91), Vector3(0.92, 1.70, 0.91), Vector3.BACK, 3, 0.010)
	# A whip antenna.
	kit.bar("tire", Vector3(1.55, 1.14, -0.84), Vector3(1.55, 1.20, -0.84), 0.016, 0.012, 7, pipe)
	kit.bar("bare_iron", Vector3(1.55, 1.20, -0.84), Vector3(1.45, 2.35, -0.86), 0.004, 0.002, 4, Color(0.3, 0.3, 0.3))


static func _add_hood(kit: MeshKit, bolts: Bolts, paint: Color) -> void:
	# A gently curved lid with a raised middle.
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var x := lerpf(1.06, FRONT, i / 8.0)
		var fall := 0.055 * pow(i / 8.0, 2.0)
		var row := PackedVector3Array()
		for z: float in [0.865, 0.84, 0.50, 0.46, 0.0, -0.46, -0.50, -0.84, -0.865]:
			var rise := 0.035 if absf(z) < 0.48 else 0.0
			row.append(Vector3(x, BELT - 0.05 - fall + rise + 0.022 * (1.0 - z * z) - (0.03 if absf(z) > 0.85 else 0.0), z))
		rows.append(row)
	kit.sheet(rows, func(_i: int, _k: int) -> Array: return ["lacquer", paint])
	for side: float in [-1.0, 1.0]:
		for i in 6: # Slots that let the heat out.
			kit.box("car_dark", Vector3(1.32 + i * 0.07, 1.142 - i * 0.002, side * 0.68), Vector3(0.022, 0.010, 0.20), Color.WHITE, Basis(Vector3.BACK, 0.35))
			kit.box("lacquer", Vector3(1.335 + i * 0.07, 1.149 - i * 0.002, side * 0.68), Vector3(0.030, 0.006, 0.21), paint, Basis(Vector3.BACK, 0.30))
		# Hinges and rubber latches.
		kit.box("bare_iron", Vector3(1.09, BELT - 0.02, side * 0.55), Vector3(0.10, 0.018, 0.07), Color(0.25, 0.25, 0.26))
		bolts.row(Vector3(1.065, BELT - 0.01, side * 0.55), Vector3(1.115, BELT - 0.012, side * 0.55), Vector3.UP, 2, 0.011)
		kit.box("tire", Vector3(1.94, 1.07, side * 0.885), Vector3(0.05, 0.13, 0.025), Color(0.08, 0.08, 0.08))
		kit.box("bright_steel", Vector3(1.94, 1.01, side * 0.905), Vector3(0.07, 0.02, 0.02), Color(0.7, 0.7, 0.7))
		bolts.add(Vector3(1.94, 1.13, side * 0.895), Vector3(0, 0, side), 0.011)
	# A coiled tow rope.
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		for loop: float in [0.0, 0.022]:
			kit.bar("canvas", Vector3(1.62 + cos(a) * 0.15, 1.17 + loop, sin(a) * 0.19), Vector3(1.62 + cos(b) * 0.15, 1.17 + loop, sin(b) * 0.19), 0.013, 0.013, 5, Color(0.82, 0.46, 0.10), false)


static func _add_front(kit: MeshKit, bolts: Bolts, paint: Color) -> void:
	var black := Color(0.12, 0.12, 0.125)
	# The face: a flat plate with seven slots.
	kit.box("lacquer", Vector3(FRONT - 0.02, 0.86, 0.0), Vector3(0.05, 0.50, 1.76), paint)
	for i in 7:
		var z := (i - 3) * 0.105
		kit.box("car_dark", Vector3(FRONT + 0.004, 0.89, z), Vector3(0.012, 0.32, 0.052))
		for y: float in [0.73, 1.05]:
			kit.bar("car_dark", Vector3(FRONT + 0.0, y, z), Vector3(FRONT + 0.010, y, z), 0.026, 0.026, 10)
	bolts.row(Vector3(FRONT + 0.006, 1.085, -0.80), Vector3(FRONT + 0.006, 1.085, 0.80), Vector3.RIGHT, 12, 0.010)
	for side: float in [-1.0, 1.0]:
		# Round headlights: a chrome ring, a bowl, a bulb and glass with ribs.
		var lamp := Vector3(FRONT, 0.92, side * 0.60)
		kit.bar("bright_steel", lamp, lamp + Vector3(0.045, 0, 0), 0.135, 0.125, 24, Color(0.85, 0.85, 0.87))
		kit.bar("headlight", lamp + Vector3(0.046, 0, 0), lamp + Vector3(0.060, 0, 0), 0.112, 0.085, 24)
		kit.bar("lamp_glow", lamp + Vector3(0.060, 0, 0), lamp + Vector3(0.064, 0, 0), 0.045, 0.035, 14, Color(0.9, 0.92, 1.0))
		for i in 5:
			kit.box("bright_steel", lamp + Vector3(0.062, 0.0, (i - 2) * 0.035), Vector3(0.006, 0.16 - absf(i - 2.0) * 0.018, 0.004), Color(0.7, 0.72, 0.75))
		bolts.ring(lamp + Vector3(0.035, 0, 0), Vector3.RIGHT, 0.130, 6, 0.008)
		kit.bar("plain", lamp + Vector3(0.0, -0.19, side * 0.14), lamp + Vector3(0.03, -0.19, side * 0.14), 0.045, 0.038, 14, Color(0.95, 0.45, 0.05))
		# Tow hooks.
		var hook := Vector3(FRONT + 0.20, 0.50, side * 0.46)
		kit.box("enamel", hook, Vector3(0.10, 0.05, 0.05), Color(0.80, 0.10, 0.06))
		kit.bar("enamel", hook + Vector3(0.05, 0, 0), hook + Vector3(0.09, 0.06, 0), 0.02, 0.016, 7, Color(0.80, 0.10, 0.06))
	# The bumper: a steel channel, with a winch on top.
	kit.box("cast_iron", Vector3(FRONT + 0.14, 0.60, 0.0), Vector3(0.05, 0.17, 1.80), black)
	kit.box("cast_iron", Vector3(FRONT + 0.06, 0.68, 0.0), Vector3(0.18, 0.02, 1.80), black)
	kit.box("cast_iron", Vector3(FRONT + 0.06, 0.52, 0.0), Vector3(0.18, 0.02, 1.80), black)
	for side: float in [-1.0, 1.0]:
		bolts.row(Vector3(FRONT + 0.167, 0.65, side * 0.50), Vector3(FRONT + 0.167, 0.65, side * 0.84), Vector3.RIGHT, 4, 0.013)
		bolts.row(Vector3(FRONT + 0.167, 0.55, side * 0.50), Vector3(FRONT + 0.167, 0.55, side * 0.84), Vector3.RIGHT, 4, 0.013)
	kit.bar("bare_iron", Vector3(FRONT + 0.07, 0.755, -0.15), Vector3(FRONT + 0.07, 0.755, 0.15), 0.05, 0.05, 14, Color(0.5, 0.5, 0.52))
	for i in 11: # Turns of steel cable on the drum.
		kit.bar("bright_steel", Vector3(FRONT + 0.07, 0.755, -0.14 + i * 0.026), Vector3(FRONT + 0.07, 0.755, -0.118 + i * 0.026), 0.057, 0.057, 12, Color(0.55, 0.55, 0.57), false)
	for side: float in [-1.0, 1.0]:
		kit.box("cast_iron", Vector3(FRONT + 0.07, 0.755, side * 0.22), Vector3(0.15, 0.14, 0.12), black)
		bolts.ring(Vector3(FRONT + 0.147, 0.755, side * 0.22), Vector3.RIGHT, 0.042, 4, 0.009)
	kit.box("bright_steel", Vector3(FRONT + 0.17, 0.60, 0.0), Vector3(0.02, 0.07, 0.24), Color(0.6, 0.6, 0.62))
	kit.bar("enamel", Vector3(FRONT + 0.18, 0.60, 0.0), Vector3(FRONT + 0.25, 0.57, 0.0), 0.018, 0.022, 8, Color(0.80, 0.10, 0.06))
	# A bar over the winch, and two fog lamps.
	kit.bar("cast_iron", Vector3(FRONT + 0.14, 0.68, -0.42), Vector3(FRONT + 0.12, 0.86, -0.36), 0.024, 0.024, 8, black)
	kit.bar("cast_iron", Vector3(FRONT + 0.12, 0.86, -0.36), Vector3(FRONT + 0.12, 0.86, 0.36), 0.024, 0.024, 8, black)
	kit.bar("cast_iron", Vector3(FRONT + 0.12, 0.86, 0.36), Vector3(FRONT + 0.14, 0.68, 0.42), 0.024, 0.024, 8, black)
	_add_plate(kit, Vector3(FRONT + 0.172, 0.60, -0.28), 1.0)


static func _add_plate(kit: MeshKit, at: Vector3, way: float) -> void:
	kit.box("plain", at, Vector3(0.010, 0.11, 0.24), Color(0.93, 0.93, 0.90))
	for i in 6:
		if i != 2:
			kit.box("plain", at + Vector3(way * 0.007, 0.0, (i - 2.5) * 0.034), Vector3(0.004, 0.055, 0.020), Color(0.08, 0.20, 0.12))


static func _add_back(kit: MeshKit, bolts: Bolts, paint: Color) -> void:
	var black := Color(0.12, 0.12, 0.125)
	# The rear door, hung on three hinges, with a window.
	kit.box("lacquer", Vector3(BACK + 0.02, 0.88, 0.0), Vector3(0.04, 0.60, 1.74), paint)
	for z: float in [-0.80, 0.80]:
		kit.box("lacquer", Vector3(BACK + 0.03, 1.52, z), Vector3(0.05, 0.72, 0.12), paint)
	kit.box("lacquer", Vector3(BACK + 0.03, 1.81, 0.0), Vector3(0.05, 0.12, 1.6), paint)
	kit.quad("clear_glass", Vector3(BACK + 0.02, 1.47, 0.0), Vector3(0, 0, -0.74), Vector3(0, 0.29, 0))
	for y: float in [0.72, 1.05, 1.70]:
		kit.bar("bare_iron", Vector3(BACK - 0.012, y - 0.05, 0.84), Vector3(BACK - 0.012, y + 0.05, 0.84), 0.016, 0.016, 8, black)
		kit.box("bare_iron", Vector3(BACK - 0.006, y, 0.76), Vector3(0.012, 0.06, 0.15), black)
		bolts.row(Vector3(BACK - 0.012, y, 0.71), Vector3(BACK - 0.012, y, 0.79), Vector3.LEFT, 2, 0.010)
	# The spare wheel on its carrier.
	kit.box("bare_iron", Vector3(BACK - 0.05, 1.0, -0.12), Vector3(0.10, 0.20, 0.20), black)
	var before := kit.place
	kit.place = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(BACK - 0.20, 1.02, -0.12))
	_draw_wheel(kit, -1.0, WHEEL * 0.94)
	kit.place = before
	# Jerrycan, with the cross pressed into it.
	var can := Color(0.24, 0.30, 0.18)
	kit.box("enamel", Vector3(BACK - 0.12, 0.90, 0.58), Vector3(0.16, 0.42, 0.32), can)
	kit.box("enamel", Vector3(BACK - 0.205, 0.90, 0.58), Vector3(0.012, 0.03, 0.34), can.lightened(0.1), Basis(Vector3.RIGHT, 0.85))
	kit.box("enamel", Vector3(BACK - 0.205, 0.90, 0.58), Vector3(0.012, 0.03, 0.34), can.lightened(0.1), Basis(Vector3.RIGHT, -0.85))
	for i in 3:
		kit.bar("enamel", Vector3(BACK - 0.17 + i * 0.05, 1.15, 0.50), Vector3(BACK - 0.17 + i * 0.05, 1.15, 0.64), 0.010, 0.010, 6, can)
	kit.box("canvas", Vector3(BACK - 0.12, 0.98, 0.58), Vector3(0.175, 0.03, 0.335), Color(0.15, 0.13, 0.10))
	# Bumper, a tow ball, lights.
	kit.box("cast_iron", Vector3(BACK - 0.10, 0.56, 0.0), Vector3(0.14, 0.14, 1.78), black)
	bolts.row(Vector3(BACK - 0.172, 0.56, -0.82), Vector3(BACK - 0.172, 0.56, 0.82), Vector3.LEFT, 12, 0.012)
	kit.bar("bright_steel", Vector3(BACK - 0.22, 0.52, 0.0), Vector3(BACK - 0.22, 0.60, 0.0), 0.014, 0.014, 8, Color(0.7, 0.7, 0.7))
	kit.bar("bright_steel", Vector3(BACK - 0.22, 0.60, 0.0), Vector3(BACK - 0.22, 0.65, 0.0), 0.028, 0.018, 10, Color(0.75, 0.75, 0.75))
	for side: float in [-1.0, 1.0]:
		for lamp: Array in [["car_red", 0.0], ["plain", 0.13]]:
			var spot := Vector3(BACK, 0.84 + lamp[1], side * 0.82)
			kit.bar("bright_steel", spot, spot + Vector3(-0.03, 0, 0), 0.056, 0.056, 16, Color(0.7, 0.7, 0.72))
			kit.bar(lamp[0], spot + Vector3(-0.03, 0, 0), spot + Vector3(-0.045, 0, 0), 0.046, 0.036, 16, Color(0.95, 0.45, 0.05))
	_add_plate(kit, Vector3(BACK - 0.176, 0.56, -0.52), -1.0)
	# A ladder up to the roof.
	for z: float in [-0.80, -0.56]:
		kit.bar("bare_iron", Vector3(BACK - 0.05, 0.66, z), Vector3(BACK - 0.05, 2.02, z), 0.013, 0.013, 7, black)
	for i in 6:
		kit.bar("bare_iron", Vector3(BACK - 0.05, 0.76 + i * 0.23, -0.80), Vector3(BACK - 0.05, 0.76 + i * 0.23, -0.56), 0.011, 0.011, 6, black)


static func _add_windows(kit: MeshKit, bolts: Bolts, paint: Color) -> void:
	var dark := Color(0.07, 0.07, 0.075)
	# The windshield stands almost upright, in a frame with two hinges.
	var low := Vector3(1.05, BELT, 0.0)
	var high := Vector3(0.84, ROOF - 0.06, 0.0)
	kit.quad("clear_glass", (low + high) / 2.0, Vector3(0, 0, -0.78), (high - low) / 2.0)
	for side: float in [-1.0, 1.0]:
		var edge := Vector3(0, 0, side * 0.82)
		kit.box("lacquer", (low + high) / 2.0 + edge, Vector3(0.07, low.distance_to(high) + 0.04, 0.09), paint, Basis(Vector3.BACK, atan2(low.x - high.x, high.y - low.y)))
		# Wipers, with a rubber blade.
		var foot := low + Vector3(0.03, 0.02, side * 0.42)
		kit.bar("bare_iron", foot, foot + Vector3(-0.055, 0.20, -side * 0.30), 0.006, 0.004, 5, dark)
		kit.box("tire", foot + Vector3(-0.055, 0.20, -side * 0.30), Vector3(0.010, 0.014, 0.42), dark, Basis(Vector3.RIGHT, side * 0.5))
		# The frame around the back windows, with glass between.
		kit.box("lacquer", Vector3(LATCH - 0.05, (BELT + ROOF) / 2.0, side * 0.86), Vector3(0.09, ROOF - BELT, 0.05), paint)
		kit.box("lacquer", Vector3(REAR_POST, (BELT + ROOF) / 2.0, side * 0.86), Vector3(0.09, ROOF - BELT, 0.05), paint)
		kit.box("lacquer", Vector3(BACK + 0.05, (BELT + ROOF) / 2.0, side * 0.86), Vector3(0.10, ROOF - BELT, 0.05), paint)
		kit.box("lacquer", Vector3((LATCH + BACK) / 2.0, ROOF - 0.05, side * 0.86), Vector3(LATCH - BACK, 0.09, 0.05), paint)
		for pane: Array in [[LATCH - 0.10, REAR_POST + 0.05], [REAR_POST - 0.05, BACK + 0.10]]:
			var middle := Vector3((pane[0] + pane[1]) / 2.0, 1.49, side * 0.858)
			var wide: float = (pane[0] - pane[1]) / 2.0
			kit.quad("clear_glass", middle, Vector3(wide * side, 0, 0), Vector3(0, 0.32, 0))
			for y: float in [-0.315, 0.315]: # Rubber seals.
				kit.box("tire", middle + Vector3(0, y, side * 0.012), Vector3(wide * 2.0, 0.018, 0.018), dark)
			for x: float in [-wide, wide]:
				kit.box("tire", middle + Vector3(x, 0, side * 0.012), Vector3(0.018, 0.64, 0.018), dark)
		bolts.row(Vector3(LATCH - 0.05, BELT + 0.1, side * 0.888), Vector3(LATCH - 0.05, ROOF - 0.12, side * 0.888), Vector3(0, 0, side), 5, 0.008)
		bolts.row(Vector3(REAR_POST, BELT + 0.1, side * 0.888), Vector3(REAR_POST, ROOF - 0.12, side * 0.888), Vector3(0, 0, side), 5, 0.008)
	kit.box("lacquer", high + Vector3(0.0, 0.02, 0.0), Vector3(0.09, 0.09, 1.66), paint)
	kit.box("lacquer", low + Vector3(0.0, -0.01, 0.0), Vector3(0.12, 0.06, 1.72), paint)
	bolts.row(low + Vector3(0.062, -0.01, -0.78), low + Vector3(0.062, -0.01, 0.78), Vector3.RIGHT, 9, 0.009)


static func _add_roof(kit: MeshKit, bolts: Bolts, paint: Color) -> void:
	var white := Color(0.86, 0.84, 0.78)
	var middle := (0.86 + BACK) / 2.0
	# A sheet with pressed ribs, rain gutters, and a light ceiling.
	var rows: Array[PackedVector3Array] = []
	for x: float in [BACK - 0.02, BACK + 0.05, 0.80, 0.88]:
		var row := PackedVector3Array()
		for i in 29:
			var z := lerpf(0.90, -0.90, i / 28.0)
			var rib := 0.014 if i % 4 in [1, 2] and i > 2 and i < 26 and x > BACK and x < 0.85 else 0.0
			row.append(Vector3(x, ROOF + 0.035 * (1.0 - z * z / 0.81) + rib - (0.03 if x > 0.85 or x < BACK else 0.0), z))
		rows.append(row)
	kit.sheet(rows, func(_i: int, _k: int) -> Array: return ["lacquer", white])
	kit.box("plain", Vector3(middle, ROOF - 0.03, 0.0), Vector3(2.96, 0.02, 1.70), Color(0.62, 0.61, 0.58))
	for side: float in [-1.0, 1.0]:
		kit.box("lacquer", Vector3(middle, ROOF - 0.005, side * 0.905), Vector3(3.04, 0.022, 0.035), paint)
		bolts.row(Vector3(0.78, ROOF + 0.012, side * 0.885), Vector3(BACK + 0.08, ROOF + 0.012, side * 0.885), Vector3.UP, 20, 0.008)


static func _add_luggage(kit: MeshKit, bolts: Bolts) -> void:
	var black := Color(0.11, 0.11, 0.115)
	var floor_y := ROOF + 0.13
	# The rack.
	for side: float in [-1.0, 1.0]:
		for y: float in [floor_y, floor_y + 0.15]:
			kit.bar("bare_iron", Vector3(0.62, y, side * 0.80), Vector3(-1.96, y, side * 0.80), 0.015, 0.015, 7, black)
		for i in 6:
			var x := lerpf(0.60, -1.94, i / 5.0)
			kit.bar("bare_iron", Vector3(x, ROOF + 0.01, side * 0.86), Vector3(x, floor_y + 0.15, side * 0.80), 0.012, 0.012, 6, black)
			kit.box("bare_iron", Vector3(x, ROOF + 0.012, side * 0.87), Vector3(0.07, 0.02, 0.06), black)
			bolts.add(Vector3(x - 0.02, ROOF + 0.022, side * 0.88), Vector3.UP, 0.009)
			bolts.add(Vector3(x + 0.02, ROOF + 0.022, side * 0.88), Vector3.UP, 0.009)
	for x: float in [0.62, -1.96]:
		for y: float in [floor_y, floor_y + 0.15]:
			kit.bar("bare_iron", Vector3(x, y, -0.80), Vector3(x, y, 0.80), 0.015, 0.015, 7, black)
	for i in 13:
		kit.box("bare_iron", Vector3(lerpf(0.5, -1.85, i / 12.0), floor_y, 0.0), Vector3(0.035, 0.012, 1.58), black)
	# Four round lamps in front.
	for i in 4:
		var lamp := Vector3(0.66, floor_y + 0.13, (i - 1.5) * 0.36)
		kit.bar("bare_iron", lamp + Vector3(-0.07, 0, 0), lamp, 0.045, 0.085, 16, black)
		kit.bar("bright_steel", lamp, lamp + Vector3(0.02, 0, 0), 0.090, 0.086, 18, Color(0.8, 0.8, 0.82))
		kit.bar("headlight", lamp + Vector3(0.02, 0, 0), lamp + Vector3(0.028, 0, 0), 0.078, 0.06, 18)
		bolts.add(lamp + Vector3(-0.03, -0.085, 0.0), Vector3.DOWN, 0.010)
	# A wooden crate, a rolled tent, a canvas bag, and two planks for getting unstuck.
	var wood := Color(0.62, 0.46, 0.30)
	var crate := Vector3(-0.15, floor_y + 0.02, -0.38)
	for i in 4:
		for side: float in [-1.0, 1.0]:
			kit.box("timber", crate + Vector3(0.0, 0.05 + i * 0.085, side * 0.25), Vector3(0.70, 0.075, 0.02), wood.darkened(0.06 * (i % 2)))
			kit.box("timber", crate + Vector3(side * 0.34, 0.05 + i * 0.085, 0.0), Vector3(0.02, 0.075, 0.48), wood.darkened(0.06 * ((i + 1) % 2)))
	kit.box("timber", crate + Vector3(0, 0.36, 0), Vector3(0.72, 0.02, 0.54), wood)
	for x: float in [-0.33, 0.33]:
		for side: float in [-1.0, 1.0]:
			kit.box("bare_iron", crate + Vector3(x, 0.19, side * 0.256), Vector3(0.05, 0.36, 0.012), black)
			bolts.row(crate + Vector3(x, 0.05, side * 0.262), crate + Vector3(x, 0.32, side * 0.262), Vector3(0, 0, side), 4, 0.007)
	var tent := Color(0.30, 0.36, 0.22)
	kit.bar("canvas", Vector3(-0.02, floor_y + 0.17, 0.42), Vector3(-1.02, floor_y + 0.17, 0.42), 0.15, 0.15, 14, tent)
	kit.bar("canvas", Vector3(-0.01, floor_y + 0.17, 0.42), Vector3(-1.03, floor_y + 0.17, 0.42), 0.09, 0.09, 12, tent.darkened(0.25))
	for x: float in [-0.25, -0.78]:
		kit.bar("canvas", Vector3(x - 0.02, floor_y + 0.17, 0.42), Vector3(x + 0.02, floor_y + 0.17, 0.42), 0.156, 0.156, 14, Color(0.20, 0.13, 0.08))
		kit.box("brass", Vector3(x, floor_y + 0.322, 0.42), Vector3(0.05, 0.012, 0.05), Color(0.85, 0.65, 0.30))
	kit.skin("canvas", [[Vector3(-1.45, floor_y + 0.14, -0.72), 0.0, 0.0], [Vector3(-1.45, floor_y + 0.14, -0.68), 0.24, 0.10], [Vector3(-1.45, floor_y + 0.16, -0.40), 0.30, 0.16], [Vector3(-1.45, floor_y + 0.14, 0.05), 0.27, 0.12], [Vector3(-1.45, floor_y + 0.14, 0.12), 0.0, 0.0]], 14, Color(0.50, 0.34, 0.18))
	for z: float in [0.30, 0.52]:
		kit.box("enamel", Vector3(-1.52, floor_y + 0.04, z), Vector3(0.80, 0.03, 0.19), Color(0.85, 0.40, 0.06))
		for i in 7:
			kit.box("car_dark", Vector3(-1.82 + i * 0.10, floor_y + 0.057, z), Vector3(0.05, 0.004, 0.11))


# ---------- Moving parts ----------

static func make_door(paint: Color, side: float) -> Node3D:
	var hinge := Vector3(HINGE, 0.0, side * 0.86)
	var kit := MeshKit.new()
	var bolts := Bolts.new()
	kit.place = Transform3D(Basis.IDENTITY, -hinge)
	_add_side(kit, LATCH, HINGE, side, paint)
	var dark := Color(0.07, 0.07, 0.075)
	# The frame of the window, and the glass.
	var top := ROOF - 0.05
	for bar: Array in [[Vector3(LATCH + 0.03, BELT, 0), Vector3(LATCH + 0.03, top, 0)], [Vector3(LATCH + 0.03, top, 0), Vector3(0.80, top, 0)], [Vector3(0.80, top, 0), Vector3(HINGE - 0.02, BELT, 0)]]:
		var from: Vector3 = bar[0]
		var to: Vector3 = bar[1]
		kit.box("lacquer", (from + to) / 2.0 + Vector3(0, 0, side * 0.865), Vector3(from.distance_to(to) + 0.05, 0.05, 0.04), paint, Basis(Vector3.BACK, atan2(to.y - from.y, to.x - from.x)))
	kit.quad("clear_glass", Vector3(0.23, (BELT + top) / 2.0, side * 0.862), Vector3(side * 0.56, 0, 0), Vector3(0, (top - BELT) / 2.0, 0))
	kit.box("tire", Vector3(0.23, BELT + 0.005, side * 0.882), Vector3(1.10, 0.022, 0.022), dark)
	# Hinges on the outside, as on every car that has to be repaired in the field.
	for y: float in [0.72, 1.02]:
		kit.bar("bare_iron", Vector3(HINGE, y - 0.06, side * 0.915), Vector3(HINGE, y + 0.06, side * 0.915), 0.014, 0.014, 8, dark)
		kit.box("bare_iron", Vector3(HINGE - 0.09, y, side * 0.907), Vector3(0.17, 0.06, 0.012), dark)
		for i in 3:
			bolts.add(Vector3(HINGE - 0.15 + i * 0.05, y, side * 0.913) - hinge, Vector3(0, 0, side), 0.011)
	bolts.row(Vector3(LATCH + 0.06, SILL + 0.06, side * WIDE) - hinge, Vector3(HINGE - 0.08, SILL + 0.06, side * WIDE) - hinge, Vector3(0, 0, side), 8, 0.009)
	kit.box("bare_iron", Vector3(LATCH + 0.16, 1.04, side * 0.925), Vector3(0.17, 0.035, 0.022), dark)
	kit.bar("bright_steel", Vector3(LATCH + 0.06, 1.04, side * 0.905), Vector3(LATCH + 0.06, 1.04, side * 0.930), 0.018, 0.016, 12, Color(0.75, 0.75, 0.77))
	# The mirror. Its glass sits where car_mirrors.gd expects it.
	var mirror := CarShape.new(null, "suv", paint).get_mirror(side)
	kit.bar("bare_iron", Vector3(0.76, 1.10, side * 0.90), mirror + Vector3(0.02, -0.05, 0), 0.011, 0.011, 7, dark)
	kit.box("tire", mirror + Vector3(0.005, 0, 0), Vector3(0.085, 0.13, 0.205), dark)
	kit.box("mirror", mirror + Vector3(-0.0385, 0, 0), Vector3(0.004, 0.105, 0.18))
	var lift: float = CarShape.TYPES.suv.seat_lift
	kit.place = Transform3D(Basis.IDENTITY, -hinge + Vector3.UP * lift)
	CarParts._add_door_panel(kit, side, LATCH + 0.03, HINGE - 0.02)
	var door := Node3D.new()
	door.position = hinge
	var look := kit.make_node("Door")
	look.layers = 1 | EnterableBuilding.INDOOR_LAYER
	door.add_child(look)
	door.add_child(bolts.make_node("bright_steel", 28.0))
	return door


## A tire with blocks of rubber, on a steel rim with holes, a hub and six nuts.
static func _draw_wheel(kit: MeshKit, side: float, radius: float) -> void:
	var out := Vector3.BACK * side
	var rubber := Color(0.085, 0.085, 0.09)
	var half := 0.135
	var rim := radius * 0.56
	kit.bar("tire", -out * half * 0.86, out * half * 0.86, radius * 0.95, radius * 0.95, 30, rubber, false)
	for face: float in [-1.0, 1.0]:
		kit.bar("tire", out * face * half * 0.86, out * face * half, radius * 0.95, radius * 0.86, 30, rubber, false)
		kit.bar("tire", out * face * half, out * face * half * 1.04, radius * 0.86, radius * 0.70, 30, rubber, false)
		kit.bar("tire", out * face * half * 1.04, out * face * half * 0.86, radius * 0.70, rim, 30, rubber, false)
	for i in 26: # Tread: two rows in the middle and a block on each shoulder.
		var turn := Basis(Vector3.BACK, TAU * i / 26.0)
		var other := Basis(Vector3.BACK, TAU * (i + 0.5) / 26.0)
		kit.box("tire", turn * Vector3(0, radius * 0.972, 0) + out * 0.036, Vector3(0.066, 0.030, 0.062), rubber.lightened(0.03), turn * Basis(Vector3.UP, 0.35))
		kit.box("tire", other * Vector3(0, radius * 0.972, 0) - out * 0.036, Vector3(0.066, 0.030, 0.062), rubber.lightened(0.03), other * Basis(Vector3.UP, -0.35))
		for face: float in [-1.0, 1.0]:
			var spin := turn if face > 0.0 else other
			kit.box("tire", spin * Vector3(0, radius * 0.945, 0) + out * face * half * 0.86, Vector3(0.055, 0.060, 0.050), rubber.lightened(0.03), spin)
	# A thin white line around the side.
	kit.bar("tire", out * half * 1.041, out * half * 1.043, radius * 0.80, radius * 0.785, 30, Color(0.55, 0.55, 0.53), false)
	var steel := Color(0.80, 0.79, 0.74)
	kit.bar("enamel", out * half * 0.90, out * half * 0.45, rim, rim * 0.93, 26, steel, false)
	kit.bar("enamel", out * half * 0.92, out * half * 0.90, rim * 1.05, rim, 26, steel, false)
	kit.bar("enamel", out * half * 0.44, out * half * 0.45, rim * 0.95, rim * 0.95, 26, steel)
	kit.bar("enamel", out * half * 0.45, out * half * 0.72, rim * 0.62, rim * 0.42, 22, steel)
	for i in 8:
		var hole := Vector3.UP.rotated(Vector3.BACK, TAU * i / 8.0) * rim * 0.77
		kit.bar("car_dark", hole + out * half * 0.44, hole + out * half * 0.462, 0.030, 0.030, 10)
	kit.bar("bare_iron", out * half * 0.70, out * half * 1.02, 0.046, 0.040, 14, Color(0.35, 0.35, 0.36))
	for i in 6:
		var nut := Vector3.UP.rotated(Vector3.BACK, TAU * i / 6.0) * rim * 0.33
		kit.bar("bright_steel", nut + out * half * 0.71, nut + out * half * 0.84, 0.014, 0.014, 6, Color(0.75, 0.75, 0.77))
	# Brake drum on the inside.
	kit.bar("old_iron", -out * half * 0.7, out * half * 0.40, rim * 0.82, rim * 0.82, 18, Color(0.4, 0.38, 0.36))


static func make_wheel(side: float, radius: float) -> Node3D:
	var key := "wheel %s" % side
	if not _shared.has(key):
		var kit := MeshKit.new()
		_draw_wheel(kit, side, radius)
		_shared[key] = kit.make_mesh()
	var wheel := MeshInstance3D.new()
	wheel.name = "Look"
	wheel.mesh = _shared[key]
	wheel.rotation.y = -PI / 2.0
	return wheel


static func make_brake_lights() -> MeshInstance3D:
	var kit := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		kit.bar("brake_glow", Vector3(BACK - 0.045, 0.84, side * 0.82), Vector3(BACK - 0.052, 0.84, side * 0.82), 0.044, 0.036, 16)
	return kit.make_node("BrakeLights")


static func make_signals() -> Array[Node3D]:
	var pairs: Array[Node3D] = []
	for side: float in [1.0, -1.0]: # The left of the car is +X here, and its front +Z.
		var kit := MeshKit.new()
		kit.bar("amber_glow", Vector3(side * 0.74, 0.73, FRONT + 0.03), Vector3(side * 0.74, 0.73, FRONT + 0.036), 0.040, 0.034, 14)
		kit.bar("amber_glow", Vector3(side * 0.82, 0.97, BACK - 0.045), Vector3(side * 0.82, 0.97, BACK - 0.052), 0.044, 0.036, 14)
		var lamp := kit.make_node("Signal")
		lamp.visible = false
		pairs.append(lamp)
	return pairs


static func make_headlights() -> Node3D:
	var lights := Node3D.new()
	for side: float in [-0.60, 0.60]:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(side, 0.92, FRONT + 0.10)
		lamp.rotation = Vector3(deg_to_rad(-5.0), PI, 0.0)
		lamp.spot_range = 34.0
		lamp.spot_angle = 32.0
		lamp.light_energy = 6.0
		lamp.light_color = Color(1.0, 0.93, 0.80)
		lights.add_child(lamp)
	return lights
