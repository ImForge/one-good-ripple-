class_name HelicopterParts
## The pieces of the helicopter. Its front is +Z and its skids stand at height 0.

const PAINT := Color(0.10, 0.34, 0.62)
const STRIPE := Color(0.96, 0.78, 0.20)
const DARK := Color(0.07, 0.07, 0.08)
const BLADE := 4.7


static func make_body() -> MeshInstance3D:
	var kit := MeshKit.new()
	# The cabin runs from the engine to the nose. The front half is a glass bubble.
	kit.skin("car_paint", [
		[Vector3(0, 1.62, -1.55), 0.22, 0.24], [Vector3(0, 1.52, -1.2), 0.48, 0.55],
		[Vector3(0, 1.38, -0.6), 0.74, 0.80], [Vector3(0, 1.32, 0.1), 0.80, 0.86],
	], 20, PAINT)
	kit.skin("clear_glass", [
		[Vector3(0, 1.32, 0.1), 0.80, 0.86], [Vector3(0, 1.30, 0.8), 0.80, 0.85],
		[Vector3(0, 1.24, 1.35), 0.70, 0.74], [Vector3(0, 1.14, 1.75), 0.50, 0.54],
		[Vector3(0, 1.06, 1.95), 0.26, 0.30], [Vector3(0, 1.03, 2.0), 0.0, 0.0],
	], 20)
	# The painted floor tub, the door frames, and a yellow stripe down the side.
	var tub: Array[PackedVector3Array] = []
	for ring: Array in [[0.0, 0.70, 0.37], [0.8, 0.70, 0.37], [1.3, 0.58, 0.32], [1.65, 0.36, 0.22], [1.82, 0.12, 0.08]]:
		var row := PackedVector3Array()
		for k in 13:
			var a := PI + PI * k / 12.0
			row.append(Vector3(cos(a) * ring[1], 0.82 + sin(a) * ring[2], ring[0]))
		tub.append(row)
	kit.sheet(tub, func(_i: int, _k: int) -> Array: return ["car_paint", PAINT])
	for row in tub: # The same again, a bit smaller and facing in.
		row.reverse()
		for k in row.size():
			row[k] = Vector3(row[k].x * 0.96, 0.82 + (row[k].y - 0.82) * 0.95, row[k].z * 0.99)
	kit.sheet(tub, func(_i: int, _k: int) -> Array: return ["plain", Color(0.20, 0.20, 0.21)])
	kit.block("metal", Vector3(0, 0.53, 0.72), Vector3(1.05, 0.02, 1.35), Color(0.32, 0.32, 0.33))
	for i in 9:
		kit.block("metal", Vector3(0, 0.55, 0.16 + i * 0.14), Vector3(1.0, 0.006, 0.02), Color(0.5, 0.5, 0.5))
	for x: float in [1.0, -1.0]:
		for z: float in [0.1, 1.02]:
			var last := Vector3(x * 0.70, 0.88, z)
			for i in range(1, 7): # Follows the curve of the glass up to the roof.
				var a := deg_to_rad(-28.0 + i * 19.0)
				var next := Vector3(x * 0.81 * cos(a), 1.31 + 0.86 * sin(a), z)
				kit.bar("car_paint", last, next, 0.03, 0.03, 6, PAINT, false)
				last = next
		kit.box("car_chrome", Vector3(x * 0.82, 1.14, 0.32), Vector3(0.03, 0.03, 0.14))
		kit.bar("car_paint", Vector3(x * 0.745, 1.30, -0.62), Vector3(x * 0.805, 1.27, 0.08), 0.05, 0.05, 6, STRIPE)
	kit.bar("car_paint", Vector3(0, 2.16, 0.1), Vector3(0, 2.13, 0.85), 0.03, 0.03, 6, PAINT)

	# The tail.
	kit.bar("car_paint", Vector3(0, 1.62, -1.45), Vector3(0, 1.85, -5.2), 0.23, 0.10, 14, PAINT)
	kit.bar("car_paint", Vector3(0, 1.73, -3.2), Vector3(0, 1.755, -3.6), 0.172, 0.158, 14, STRIPE)
	kit.box("car_paint", Vector3(0, 2.22, -5.15), Vector3(0.07, 0.95, 0.46), PAINT, Basis(Vector3.RIGHT, -0.35))
	kit.box("car_paint", Vector3(0, 1.52, -5.05), Vector3(0.06, 0.50, 0.34), PAINT, Basis(Vector3.RIGHT, 0.35))
	kit.box("car_paint", Vector3(0, 1.80, -4.4), Vector3(1.5, 0.05, 0.34), STRIPE)
	kit.box("brake_glow", Vector3(0, 2.72, -5.35), Vector3(0.08, 0.08, 0.08))

	# The mast, the engine and its exhaust.
	kit.box("car_paint", Vector3(0, 2.24, -0.25), Vector3(0.56, 0.32, 1.1), PAINT)
	kit.bar("metal", Vector3(0, 2.36, 0), Vector3(0, 2.75, 0), 0.07, 0.055, 10, Color(0.55, 0.56, 0.58))
	kit.box("car_dark", Vector3(0, 2.25, 0.31), Vector3(0.40, 0.18, 0.03))
	for x: float in [0.2, -0.2]:
		kit.bar("metal", Vector3(x, 2.18, -0.75), Vector3(x * 1.3, 2.30, -1.15), 0.07, 0.08, 10, Color(0.35, 0.33, 0.32))

	# The skids, with a step on each side.
	for x: float in [0.95, -0.95]:
		kit.bar("car_dark", Vector3(x, 0.05, -1.25), Vector3(x, 0.05, 1.75), 0.045, 0.045, 8)
		kit.bar("car_dark", Vector3(x, 0.05, 1.75), Vector3(x, 0.22, 2.05), 0.045, 0.03, 8)
		for z: float in [-0.6, 1.0]:
			kit.bar("car_dark", Vector3(x, 0.05, z), Vector3(x * 0.45, 0.58, z), 0.035, 0.04, 8)
		kit.box("car_dark", Vector3(x * 0.93, 0.32, 0.65), Vector3(0.20, 0.03, 0.5))

	_add_inside(kit)
	_add_outside(kit)
	var body := kit.make_node("Body")
	body.layers = 1 | EnterableBuilding.INDOOR_LAYER
	return body


## Small things that make it look built by people: doors, rivets, vents and lights.
static func _add_outside(kit: MeshKit) -> void:
	kit.bar("car_dark", Vector3(0, 0.56, 1.30), Vector3(0, 0.48, 1.36), 0.09, 0.10, 16) # Landing light.
	kit.bar("lamp_glow", Vector3(0, 0.48, 1.36), Vector3(0, 0.475, 1.365), 0.085, 0.085, 16, Color(0.9, 0.93, 1.0))
	kit.bar("car_chrome", Vector3(0.12, 0.92, 1.85), Vector3(0.12, 0.90, 2.25), 0.008, 0.006, 6) # Measures airspeed.
	for x: float in [1.0, -1.0]:
		# The bottom of the door, its handle, hinges and window rail.
		var last := Vector3.ZERO
		for i in 7:
			var a := deg_to_rad(-34.0 - i * 5.5)
			var next := Vector3(x * 0.815 * cos(a), 1.32 + 0.875 * sin(a), 0.12)
			var next_front := Vector3(x * 0.815 * cos(a), 1.31 + 0.868 * sin(a), 1.0)
			if i > 0:
				kit.bar("car_dark", last, next, 0.006, 0.006, 4)
				kit.bar("car_dark", last + Vector3(0, 0, 0.88), next_front, 0.006, 0.006, 4)
			last = next
		kit.bar("car_dark", last, last + Vector3(0, 0, 0.88), 0.006, 0.006, 4)
		for z: float in [0.98, 0.92]:
			kit.box("car_chrome", Vector3(x * 0.80, 1.05 if z > 0.95 else 1.52, 1.02), Vector3(0.03, 0.09, 0.05))
		kit.bar("car_paint", Vector3(x * 0.815, 1.20, 0.10), Vector3(x * 0.80, 1.18, 1.02), 0.018, 0.018, 6, PAINT)
		# Rows of rivets along the cabin and the tail.
		for i in 16:
			var a := deg_to_rad(-60.0 + i * 9.0)
			var ring := Vector3(x * 0.745 * cos(a), 1.38 + 0.805 * sin(a), -0.58)
			kit.bar("car_chrome", ring, ring + Vector3(x * cos(a), sin(a), 0) * 0.006, 0.009, 0.006, 5)
		for i in 22:
			var part := i / 21.0
			var spot := Vector3(x * lerpf(0.215, 0.105, part), lerpf(1.63, 1.845, part), lerpf(-1.7, -5.0, part))
			kit.bar("car_chrome", spot, spot + Vector3(x * 0.006, 0, 0), 0.008, 0.005, 5)
		# Air intakes, a service hatch, and the lights every aircraft must have:
		# red on the left, green on the right.
		for i in 6:
			kit.box("car_dark", Vector3(x * 0.60, 1.62 + i * 0.045, -0.92), Vector3(0.10, 0.020, 0.32), Color.WHITE, Basis(Vector3.UP, x * 0.30))
		kit.box("car_dark", Vector3(x * 0.665, 1.18, -0.86), Vector3(0.012, 0.30, 0.008))
		kit.box("car_dark", Vector3(x * 0.735, 1.18, -0.56), Vector3(0.012, 0.30, 0.008))
		kit.box("brake_glow" if x > 0.0 else "green_glow", Vector3(x * 0.76, 1.80, -4.4), Vector3(0.05, 0.05, 0.09))
		# Cross-braces under the cabin.
		kit.bar("car_dark", Vector3(x * 0.72, 0.30, -0.6), Vector3(x * 0.45, 0.58, 1.0), 0.016, 0.016, 6)
	kit.bar("car_dark", Vector3(0, 0.46, -0.6), Vector3(0, 0.46, 1.0), 0.02, 0.02, 6)
	# Ribs around the tail, a guard under it, and two aerials.
	for i in 6:
		var part := (i + 0.5) / 6.0
		var ring := Vector3(0, lerpf(1.62, 1.85, part), lerpf(-1.45, -5.2, part))
		var radius := lerpf(0.23, 0.10, part) + 0.004
		kit.bar("car_dark", ring, ring + Vector3(0, 0.0006, -0.012), radius, radius, 14)
	kit.bar("car_dark", Vector3(0, 1.75, -4.9), Vector3(0, 1.10, -5.5), 0.018, 0.014, 6)
	kit.bar("car_dark", Vector3(0, 1.10, -5.5), Vector3(0, 1.35, -5.75), 0.014, 0.012, 6)
	kit.bar("car_dark", Vector3(0, 1.90, -2.4), Vector3(0, 2.18, -2.55), 0.008, 0.003, 5)
	kit.bar("car_dark", Vector3(0, 0.50, -0.2), Vector3(0, 0.32, -0.3), 0.010, 0.004, 5)
	# The fuel cap.
	kit.bar("car_chrome", Vector3(-0.70, 1.62, -0.30), Vector3(-0.735, 1.64, -0.30), 0.05, 0.045, 14)


static func _add_inside(kit: MeshKit) -> void:
	var leather := Color(0.32, 0.20, 0.12)
	for x: float in [0.36, -0.36]:
		kit.block("cloth", Vector3(x, 0.70, 0.60), Vector3(0.44, 0.16, 0.50), leather)
		kit.box("cloth", Vector3(x, 1.22, 0.30), Vector3(0.42, 0.72, 0.12), leather, Basis(Vector3.RIGHT, -0.12))
		for edge: float in [-0.22, 0.22]:
			kit.bar("cloth", Vector3(x + edge, 0.84, 0.38), Vector3(x + edge, 0.84, 0.84), 0.04, 0.04, 8, leather.darkened(0.3))
			kit.bar("cloth", Vector3(x + edge, 0.90, 0.38), Vector3(x + edge, 1.54, 0.30), 0.04, 0.04, 8, leather.darkened(0.3))
			# Shoulder belts.
			kit.box("plain", Vector3(x + edge * 0.45, 1.25, 0.375), Vector3(0.045, 0.60, 0.008), DARK, Basis(Vector3.RIGHT, -0.12))
		for i in 5:
			kit.box("cloth", Vector3(x, 1.00 + i * 0.11, 0.388 - i * 0.013), Vector3(0.36, 0.006, 0.008), leather.lightened(0.3))
		kit.box("cloth", Vector3(x, 1.66, 0.24), Vector3(0.24, 0.16, 0.09), leather)
		# The stick between the knees, with a trigger and a red button.
		var stick := Vector3(x - 0.14, 1.20, 1.16)
		kit.bar("plain", Vector3(x - 0.12, 0.60, 1.10), stick, 0.014, 0.016, 8, DARK)
		kit.bar("cloth", stick + Vector3(0, -0.10, -0.01), stick + Vector3(0, 0.02, 0), 0.022, 0.024, 10, DARK)
		kit.bar("brake_glow", stick + Vector3(0, 0.02, 0), stick + Vector3(0, 0.028, 0), 0.009, 0.009, 8)
		for foot: float in [0.10, -0.10]: # The pedals turn the tail.
			kit.bar("car_dark", Vector3(x + foot, 0.60, 1.60), Vector3(x + foot, 0.52, 1.50), 0.010, 0.010, 6)
			kit.box("car_chrome", Vector3(x + foot, 0.62, 1.58), Vector3(0.09, 0.11, 0.015), Color.WHITE, Basis(Vector3.RIGHT, 0.4))
		# A headset on a hook behind each seat.
		kit.bar("car_dark", Vector3(x - 0.08, 1.82, 0.16), Vector3(x + 0.08, 1.82, 0.16), 0.012, 0.012, 6)
		for ear: float in [0.08, -0.08]:
			kit.bar("plain", Vector3(x + ear, 1.76, 0.16), Vector3(x + ear * 1.35, 1.76, 0.16), 0.040, 0.036, 12, Color(0.15, 0.40, 0.25))
	kit.bar("plain", Vector3(0.64, 0.72, 0.55), Vector3(0.66, 1.00, 1.02), 0.018, 0.022, 8, DARK)
	kit.bar("cloth", Vector3(0.655, 0.95, 0.93), Vector3(0.66, 1.00, 1.02), 0.025, 0.026, 10, DARK)
	kit.block("plain", Vector3(0.0, 0.62, 0.72), Vector3(0.20, 0.26, 0.80), Color(0.14, 0.14, 0.15))

	# The instrument panel: six dials with ticks and needles, a map, and lamps.
	var lean := Basis(Vector3.RIGHT, 0.25)
	var panel := Transform3D(lean, Vector3(0.0, 1.00, 1.42))
	var before := kit.place
	kit.place = before * panel
	kit.box("plain", Vector3.ZERO, Vector3(0.62, 0.46, 0.14), Color(0.13, 0.13, 0.14))
	kit.box("cloth", Vector3(0, 0.245, 0.0), Vector3(0.68, 0.04, 0.24), DARK)
	for row in 2:
		for column in 3:
			var dial := Vector3(0.21 - column * 0.135, 0.13 - row * 0.135, -0.071)
			kit.bar("car_chrome", dial, dial + Vector3(0, 0, -0.008), 0.060, 0.058, 22)
			kit.bar("plain", dial, dial + Vector3(0, 0, -0.010), 0.053, 0.053, 22, Color(0.02, 0.02, 0.025))
			if row == 0 and column == 1: # The horizon: sky above, ground below.
				kit.box("screen", dial + Vector3(0, 0.018, -0.011), Vector3(0.076, 0.034, 0.002), Color(0.25, 0.50, 0.75))
				kit.box("screen", dial + Vector3(0, -0.018, -0.011), Vector3(0.076, 0.034, 0.002), Color(0.45, 0.28, 0.14))
				kit.box("lamp_glow", dial + Vector3(0, 0, -0.013), Vector3(0.05, 0.004, 0.002))
				continue
			for i in 11:
				var a := deg_to_rad(-50.0 + i * 28.0)
				kit.box("lamp_glow", dial + Vector3(cos(a) * 0.045, sin(a) * 0.045, -0.011), Vector3(0.004, 0.004, 0.002), Color.WHITE)
			var needle := Basis(Vector3.BACK, row * 1.7 + column * 0.9)
			kit.box("lamp_glow", dial + needle * Vector3(0, 0.016, 0) + Vector3(0, 0, -0.013), Vector3(0.004, 0.040, 0.002), Color(1.0, 0.75, 0.35), needle)
	kit.box("car_dark", Vector3(-0.225, 0.06, -0.072), Vector3(0.14, 0.22, 0.01))
	kit.box("screen", Vector3(-0.225, 0.06, -0.079), Vector3(0.12, 0.19, 0.004), Color(0.16, 0.36, 0.28))
	for i in 4:
		kit.box("screen", Vector3(-0.225, -0.01 + i * 0.045, -0.082), Vector3(0.11, 0.005, 0.002), Color(0.55, 0.72, 0.50))
		kit.box("screen", Vector3(-0.265 + i * 0.027, 0.06, -0.082), Vector3(0.004, 0.17, 0.002), Color(0.55, 0.72, 0.50))
	kit.box("brake_glow", Vector3(-0.215, 0.05, -0.084), Vector3(0.010, 0.010, 0.002))
	for i in 9:
		var spot := Vector3(0.24 - i * 0.06, -0.165, -0.071)
		kit.box("car_dark", spot, Vector3(0.026, 0.045, 0.006))
		kit.bar("car_chrome", spot, spot + Vector3(0, 0.014 if i % 3 else -0.014, -0.022), 0.004, 0.005, 6)
		var lamps := ["green_glow", "lamp_glow", "brake_glow"]
		kit.bar(lamps[i % 3], spot + Vector3(0, -0.035, 0), spot + Vector3(0, -0.035, -0.006), 0.007, 0.007, 8, Color(1.0, 0.8, 0.4))
	# Switches overhead, between the seats.
	kit.place = before * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 2.07, 0.55))
	kit.box("plain", Vector3.ZERO, Vector3(0.24, 0.05, 0.44), Color(0.13, 0.13, 0.14))
	for row in 5:
		for column in 4:
			var spot := Vector3(-0.08 + column * 0.053, -0.026, -0.16 + row * 0.08)
			kit.bar("car_chrome", spot, spot + Vector3(0, -0.020, 0.010 if (row + column) % 3 else -0.010), 0.004, 0.005, 6)
			kit.box("lamp_glow", spot + Vector3(0, 0, 0.026), Vector3(0.018, 0.003, 0.006), Color(0.8, 0.9, 1.0))
	kit.place = before
	# A little compass on the windshield frame.
	kit.bar("car_dark", Vector3(0, 1.98, 1.06), Vector3(0, 1.98, 0.99), 0.04, 0.045, 14)
	kit.bar("lamp_glow", Vector3(0, 1.98, 0.99), Vector3(0, 1.98, 0.987), 0.034, 0.034, 14, Color(0.7, 0.9, 0.8))


static func make_rotor() -> Node3D:
	var kit := MeshKit.new()
	kit.bar("metal", Vector3(0, -0.06, 0), Vector3(0, 0.08, 0), 0.13, 0.10, 12, Color(0.4, 0.4, 0.42))
	for i in 3:
		var turn := Basis(Vector3.UP, TAU * i / 3.0)
		kit.box("car_dark", turn * Vector3(BLADE / 2.0, 0.02, 0), Vector3(BLADE, 0.025, 0.20), Color.WHITE, turn * Basis(Vector3.RIGHT, 0.08))
		kit.box("car_paint", turn * Vector3(BLADE - 0.2, 0.021, 0), Vector3(0.38, 0.03, 0.205), STRIPE, turn * Basis(Vector3.RIGHT, 0.08))
		# Where each blade meets the hub: a grip, bolts and the rod that tilts it.
		kit.box("metal", turn * Vector3(0.24, 0.02, 0), Vector3(0.34, 0.07, 0.13), Color(0.38, 0.38, 0.40), turn)
		for bolt: float in [0.16, 0.32]:
			kit.bar("car_chrome", turn * Vector3(bolt, 0.05, 0.03), turn * Vector3(bolt, 0.075, 0.03), 0.014, 0.014, 6)
		kit.bar("car_chrome", turn * Vector3(0.17, -0.34, 0.09), turn * Vector3(0.20, 0.01, 0.10), 0.010, 0.010, 6)
		kit.box("car_chrome", turn * Vector3(BLADE * 0.55, 0.03, 0.095), Vector3(BLADE * 0.85, 0.012, 0.012), Color.WHITE, turn)
	kit.bar("metal", Vector3(0, -0.36, 0), Vector3(0, -0.32, 0), 0.20, 0.20, 20, Color(0.45, 0.45, 0.47))
	kit.bar("car_chrome", Vector3(0, 0.08, 0), Vector3(0, 0.14, 0), 0.06, 0.03, 10)
	return kit.make_node("Rotor")


## The lights that blink: a red one on top and a white one on the tail.
static func make_beacons() -> Node3D:
	var beacons := Node3D.new()
	for spot: Array in [["brake_glow", Vector3(0, 2.44, -0.72)], ["strobe", Vector3(0, 2.74, -5.36)]]:
		var kit := MeshKit.new()
		kit.bar(spot[0], Vector3.ZERO, Vector3(0, 0.07, 0), 0.045, 0.025, 10)
		var lamp := kit.make_node("Beacon")
		lamp.position = spot[1]
		beacons.add_child(lamp)
	return beacons


## Its name, painted on the tail.
static func make_name(body: Node3D) -> void:
	for side: float in [1.0, -1.0]:
		var label := Label3D.new()
		label.text = "RIPPLE 1"
		label.font_size = 72
		label.outline_size = 0
		label.pixel_size = 0.0026
		label.double_sided = false
		label.position = Vector3(side * 0.225, 1.69, -2.3)
		label.rotation = Vector3(0.0, side * PI / 2.0 + side * 0.035, side * -0.06)
		label.visibility_range_end = 60.0
		body.add_child(label)


static func make_tail_rotor() -> Node3D:
	var kit := MeshKit.new()
	for i in 2:
		var turn := Basis(Vector3.RIGHT, PI * i)
		kit.box("car_dark", turn * Vector3(0, 0.36, 0), Vector3(0.02, 0.72, 0.09))
	kit.bar("metal", Vector3(-0.14, 0, 0), Vector3(0.04, 0, 0), 0.05, 0.05, 8, Color(0.4, 0.4, 0.42))
	var rotor := kit.make_node("TailRotor")
	rotor.position = Vector3(0.20, 1.86, -5.2)
	return rotor


## At full speed your eyes can't follow the blades. You see a faint disc instead.
static func make_blur() -> MeshInstance3D:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = BLADE
	mesh.bottom_radius = BLADE
	mesh.height = 0.02
	mesh.cap_bottom = false
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/rotor.gdshader")
	mesh.material = look
	disc.mesh = mesh
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.visible = false
	return disc


static func make_dust() -> GPUParticles3D:
	var dust := GPUParticles3D.new()
	dust.amount = 90
	dust.lifetime = 1.5
	dust.emitting = false
	dust.local_coords = false
	dust.visibility_aabb = AABB(Vector3(-14, -2, -14), Vector3(28, 8, 28))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = 3.5
	process.emission_ring_inner_radius = 1.5
	process.emission_ring_height = 0.1
	process.direction = Vector3.UP
	process.spread = 60.0
	process.initial_velocity_min = 0.3
	process.initial_velocity_max = 1.2
	process.radial_velocity_min = 4.0
	process.radial_velocity_max = 7.0
	process.gravity = Vector3(0, 0.4, 0)
	process.scale_min = 0.6
	process.scale_max = 1.8
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.2, 1.0]
	fade.colors = [Color(0.80, 0.76, 0.68, 0.0), Color(0.80, 0.76, 0.68, 0.16), Color(0.80, 0.76, 0.68, 0.0)]
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	dust.process_material = process
	dust.draw_pass_1 = make_puff(0.9)
	return dust


## A soft round dot that always faces you. Also used for smoke.
static func make_puff(size: float) -> QuadMesh:
	var soft := Gradient.new()
	soft.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	var dot := GradientTexture2D.new()
	dot.gradient = soft
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = dot
	look.roughness = 1.0
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = look
	return quad
