class_name CarTrim
## Everything that is fastened to a car's body: lamps, grilles, bumpers, badges, wings and
## exhausts. Each style in car_shape.gd has its own face.
##
## Most of it are patches: small sheets that follow the curve of the metal below them.

const PLATE := Color(0.93, 0.78, 0.30)
const INK := Color(0.06, 0.08, 0.22)
const LED := Color(0.86, 0.92, 1.0)
## The name on the tail. None of these are real brands.
const BADGES := {
	sedan = "HUDSON", hatchback = "PIP", suv = "CATSKILL", van = "MERCER", pickup = "MONTAUK",
	muscle = "BRAWLER", gt = "BLEECKER GT", supercar = "RIPPLE V10", hypercar = "SONDER",
}


## "shape.doors" says which parts are wanted now, as everywhere in car_shape.gd.
static func draw(shape: CarShape, is_close: bool) -> void:
	var draws_rest := shape.doors in [CarShape.Draw.ALL, CarShape.Draw.REST]
	var draws_lid := shape.doors in [CarShape.Draw.ALL, CarShape.Draw.LID]
	if draws_rest:
		_draw_nose(shape, is_close)
		for lamp in get_tail_lamps(shape):
			_draw_patch(shape, "car_red", lamp, 0.0, Color.WHITE, is_close)
			if is_close: # A thin line of light in each, and a dark frame.
				_draw_patch(shape, "car_dark", lamp, -0.012, Color.WHITE, false, 1.10)
				_draw_patch(shape, "tail_glow", lamp, 0.003, Color.WHITE, is_close, 0.16)
		_draw_tail(shape, is_close)
		if is_close:
			_draw_extras(shape)
	# The number plate and the name sit on the lid, if there is a lid at the back.
	var is_on_lid: bool = shape.type.lid in ["deck", "hatch", "gate"] and shape.type.lid_low < 0.7
	if draws_lid if is_on_lid else draws_rest:
		_draw_plate(shape, is_close)


# ---------- Patches ----------

## A patch on the nose or the tail, from "a" to "b" across and from "low" to "high".
## "lean" raises the end at "b", and "thin" makes that end smaller.
static func face(end: float, a: float, b: float, low: float, high: float, lean := 0.0, thin := 1.0) -> Dictionary:
	return {end = end, a = a, b = b, low = low, high = high, lean = lean, thin = thin, side = 0.0}


## A patch on one side, from x = "a" to x = "b".
static func flank(side: float, a: float, b: float, low: float, high: float, lean := 0.0, thin := 1.0) -> Dictionary:
	return {end = 0.0, a = a, b = b, low = low, high = high, lean = lean, thin = thin, side = side}


## "size" scales its height around its middle.
static func _draw_patch(shape: CarShape, material: String, patch: Dictionary, out: float, color := Color.WHITE, is_fine := true, size := 1.0) -> void:
	var along := 10 if is_fine else 4
	var up_steps := 4 if is_fine and size > 0.3 else 2
	var rows: Array[PackedVector3Array] = []
	for i in along + 1:
		var part := i / float(along)
		var middle: float = (patch.low + patch.high) / 2.0 + patch.lean * part
		var half: float = (patch.high - patch.low) / 2.0 * size * lerpf(1.0, patch.thin, part)
		var row := PackedVector3Array()
		for k in up_steps + 1:
			var up := middle + half * lerpf(-1.0, 1.0, k / float(up_steps))
			var at := lerpf(patch.a, patch.b, part)
			row.append(shape.get_face(patch.end, at, up, out + 0.004) if patch.end else shape.get_side(at, up, patch.side, out + 0.004))
		rows.append(row)
	KitShapes.grid(shape.kit, material, rows, color, Vector3(patch.end, 0, patch.side))


## A tube that follows the middle of a patch.
static func _draw_line(shape: CarShape, material: String, patch: Dictionary, out: float, radius: float, color := Color.WHITE) -> void:
	var points := PackedVector3Array()
	for i in 11:
		var at := lerpf(patch.a, patch.b, i / 10.0)
		var up: float = (patch.low + patch.high) / 2.0 + patch.lean * i / 10.0
		points.append(shape.get_face(patch.end, at, up, out) if patch.end else shape.get_side(at, up, patch.side, out))
	KitShapes.tube(shape.kit, material, points, radius, color, 5)


## A round lamp on the nose or the tail.
static func _draw_ring(shape: CarShape, end: float, across: float, up: float, radius: float, glass: String, glow: String) -> void:
	var at := shape.get_face(end, across, up)
	var out := Vector3(end, 0, 0)
	shape.kit.bar("car_dark", at - out * 0.05, at + out * 0.016, radius * 1.14, radius * 1.12, 22)
	shape.kit.bar(glass, at, at + out * 0.020, radius, radius * 0.96, 22)
	if glow:
		var ring := PackedVector3Array()
		for i in 20:
			ring.append(at + out * 0.022 + Vector3(0, sin(TAU * i / 20.0), cos(TAU * i / 20.0)) * radius * 0.72)
		KitShapes.tube(shape.kit, glow, ring, radius * 0.11, LED if glow == "lamp_glow" else Color.WHITE, 5, true)


# ---------- The tail ----------

## Where the red lamps are. car_parts.gd draws the same patches brighter for the brakes.
static func get_tail_lamps(shape: CarShape) -> Array[Dictionary]:
	var back := shape.back
	var lamps: Array[Dictionary] = []
	for side: float in [1.0, -1.0]:
		match shape.type.style:
			"supercar":
				lamps.append(face(-1.0, side * 0.34, side * 0.97, 0.79, 0.86, 0.02, 0.9))
				lamps.append(face(-1.0, side * 0.60, side * 0.93, 0.66, 0.71, 0.04, 0.8))
			"hypercar":
				lamps.append(face(-1.0, side * 0.0, side * 0.97, 0.845, 0.885, 0.0, 1.5))
			"gt":
				lamps.append(face(-1.0, side * 0.46, side * 0.98, 0.64, 0.74, 0.03, 0.8))
				lamps.append(flank(side, back + 0.015, back + 0.20, 0.66, 0.74, 0.01, 0.4))
			"muscle":
				for i in 3:
					lamps.append(face(-1.0, side * (0.38 + i * 0.19), side * (0.53 + i * 0.19), 0.62, 0.84))
			"suv", "van", "pickup":
				lamps.append(face(-1.0, side * 0.82, side * 0.99, 0.48, 0.90))
				lamps.append(flank(side, back + 0.01, back + 0.10, 0.50, 0.90, 0.0, 0.9))
			"hatchback":
				lamps.append(face(-1.0, side * 0.82, side * 0.99, 0.62, 0.88))
				lamps.append(flank(side, back + 0.01, back + 0.22, 0.62, 0.88, 0.04, 0.5))
			_:
				lamps.append(face(-1.0, side * 0.68, side * 0.99, 0.64, 0.84, 0.0, 1.0))
				lamps.append(flank(side, back + 0.01, back + 0.26, 0.64, 0.84, 0.04, 0.45))
	return lamps


static func _draw_tail(shape: CarShape, is_close: bool) -> void:
	var kit := shape.kit
	var style: String = shape.type.style
	var is_fast: bool = shape.type.low > 0.0
	# The lower bumper, and for fast cars a diffuser: fins that guide the air out.
	_draw_patch(shape, "carbon" if is_fast else "car_dark", face(-1.0, -0.86, 0.86, 0.05, 0.40 if is_fast else 0.26), 0.004, Color.WHITE, is_close)
	if not is_close:
		return
	var low := shape.get_face(-1.0, 0.0, 0.05)
	if is_fast:
		for i in 7:
			kit.box("carbon", Vector3(low.x + 0.10, low.y + 0.045, (i - 3) * 0.17), Vector3(0.34, 0.13, 0.014))
	if style == "supercar" or style == "hypercar":
		_draw_patch(shape, "car_dark", face(-1.0, -0.90, 0.90, 0.50, 0.76), 0.001, Color.WHITE, is_close)
		for i in 3: # Open slats: the engine behind them gets hot.
			_draw_line(shape, "gunmetal", face(-1.0, -0.86, 0.86, 0.53 + i * 0.05, 0.55 + i * 0.05), 0.008, 0.007)
	if style == "muscle":
		_draw_patch(shape, "car_dark", face(-1.0, -0.96, 0.96, 0.58, 0.88), 0.000, Color.WHITE, is_close)
	# Exhausts.
	var pipes := {"sedan": [0.66], "hatchback": [0.60], "suv": [0.70, 0.56], "gt": [0.68, 0.56], "muscle": [0.66, 0.54], "supercar": [0.16, 0.05], "hypercar": [0.0], "pickup": [], "van": []}
	var width := shape.get_width(shape.back)
	for across: float in pipes.get(style, []):
		for side: float in [1.0, -1.0]:
			if style in ["hatchback", "pickup", "van"] and side < 0.0:
				continue
			var up := 0.30 if style in ["supercar", "hypercar"] else 0.16
			var size := 0.075 if style == "hypercar" else 0.046 if is_fast else 0.034
			var at := shape.get_face(-1.0, across, up)
			at.z = side * (across * width if across > 0.0 else 0.0)
			kit.bar("car_chrome", at + Vector3(0.16, 0, 0), at + Vector3(-0.045, 0, 0), size, size, 18, Color.WHITE, false)
			kit.bar("car_dark", at + Vector3(-0.02, 0, 0), at + Vector3(-0.018, 0, 0), size * 0.9, size * 0.9, 18)
			KitShapes.tube(kit, "car_chrome", _circle(at + Vector3(-0.045, 0, 0), size), 0.005, Color.WHITE, 5, true)


static func _circle(middle: Vector3, radius: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 18:
		points.append(middle + Vector3(0, sin(TAU * i / 18.0), cos(TAU * i / 18.0)) * radius)
	return points


static func _draw_plate(shape: CarShape, is_close: bool) -> void:
	var kit := shape.kit
	var up: float = {"supercar": 0.63, "hypercar": 0.63, "gt": 0.42, "muscle": 0.42, "sedan": 0.70, "hatchback": 0.66}.get(shape.type.style, 0.66)
	var at := shape.get_face(-1.0, 0.0, up, 0.012)
	_draw_number(kit, at, -1.0, is_close)
	if not is_close:
		return
	var words: String = BADGES[shape.name]
	var high := {"gt": 0.88, "muscle": 0.72, "supercar": 0.93, "hypercar": 0.95}.get(shape.type.style, 0.91) as float
	var spot := shape.get_face(-1.0, 0.0, high, 0.004)
	KitShapes.text(kit, "car_chrome", words, Transform3D(Basis(Vector3.UP, -PI / 2.0), spot), 0.048, Color.WHITE, 0.006)


static func _draw_number(kit: MeshKit, at: Vector3, end: float, is_close: bool) -> void:
	kit.box("plain", at, Vector3(0.012, 0.15, 0.31), PLATE)
	if is_close:
		var turn := Basis(Vector3.UP, end * PI / 2.0)
		KitShapes.text(kit, "plain", "RPL 2027", Transform3D(turn, at + Vector3(end * 0.008, -0.008, 0)), 0.078, INK, 0.002)
		KitShapes.text(kit, "plain", "NEW YORK", Transform3D(turn, at + Vector3(end * 0.008, 0.053, 0)), 0.030, INK, 0.002)


# ---------- The nose ----------

static func _draw_nose(shape: CarShape, is_close: bool) -> void:
	var kit := shape.kit
	var front := shape.front
	match shape.type.style:
		"supercar":
			_draw_intakes(shape, is_close, 0.28, 0.94, 0.10, 0.62)
			_draw_patch(shape, "car_dark", face(1.0, -0.20, 0.20, 0.12, 0.42), 0.002, Color.WHITE, is_close)
			for side: float in [1.0, -1.0]: # Lamps like a narrow eye, with a line of light bent like a Y.
				var eye := flank(side, front - 0.04, front - 0.50, 0.80, 0.93, 0.03, 0.45)
				_draw_patch(shape, "headlight", eye, 0.003, Color.WHITE, is_close)
				if is_close:
					_draw_line(shape, "lamp_glow", flank(side, front - 0.06, front - 0.30, 0.84, 0.86, 0.035), 0.010, 0.006, LED)
					_draw_line(shape, "lamp_glow", flank(side, front - 0.30, front - 0.46, 0.87, 0.90, 0.05), 0.010, 0.005, LED)
					_draw_line(shape, "lamp_glow", flank(side, front - 0.30, front - 0.42, 0.87, 0.90, -0.05), 0.010, 0.005, LED)
			_draw_splitter(shape)
		"hypercar":
			_draw_intakes(shape, is_close, 0.34, 0.95, 0.10, 0.70)
			_draw_patch(shape, "car_dark", face(1.0, -0.24, 0.24, 0.12, 0.56), 0.002, Color.WHITE, is_close)
			for side: float in [1.0, -1.0]:
				# Tall lamps standing on the fenders.
				_draw_patch(shape, "headlight", flank(side, front - 0.10, front - 0.62, 0.84, 0.985, 0.0, 0.5), 0.003, Color.WHITE, is_close)
				if is_close:
					for i in 4: # Four small squares of light, and a line below them.
						var x := front - 0.20 - i * 0.085
						kit.box("lamp_glow", shape.get_side(x, 0.925, side, 0.010), Vector3(0.045, 0.012, 0.030), LED)
					_draw_line(shape, "lamp_glow", flank(side, front - 0.12, front - 0.58, 0.845, 0.855, 0.03), 0.008, 0.005, LED)
			_draw_splitter(shape)
		"gt":
			# A wide, low mouth.
			_draw_patch(shape, "car_dark", face(1.0, -0.62, 0.62, 0.12, 0.60), 0.003, Color.WHITE, is_close)
			if is_close:
				for i in 7:
					_draw_line(shape, "car_chrome", face(1.0, -0.60, 0.60, 0.18 + i * 0.058, 0.19 + i * 0.058), 0.010, 0.0035)
				_draw_frame(shape, 0.62, 0.12, 0.60)
			for side: float in [1.0, -1.0]:
				_draw_patch(shape, "headlight", flank(side, front - 0.06, front - 0.52, 0.78, 0.94, 0.035, 0.55), 0.003, Color.WHITE, is_close)
				_draw_patch(shape, "car_dark", face(1.0, side * 0.72, side * 0.95, 0.14, 0.40), 0.003, Color.WHITE, is_close)
				if is_close:
					_draw_line(shape, "lamp_glow", flank(side, front - 0.08, front - 0.48, 0.80, 0.82, 0.075), 0.009, 0.006, LED)
			_draw_splitter(shape)
		"muscle":
			_draw_patch(shape, "car_dark", face(1.0, -0.98, 0.98, 0.56, 0.88), 0.003, Color.WHITE, is_close)
			_draw_patch(shape, "car_dark", face(1.0, -0.70, 0.70, 0.10, 0.34), 0.003, Color.WHITE, is_close)
			for side: float in [1.0, -1.0]:
				_draw_ring(shape, 1.0, side * 0.80, 0.72, 0.085, "headlight", "lamp_glow")
				_draw_ring(shape, 1.0, side * 0.55, 0.72, 0.070, "headlight", "")
			if is_close:
				for i in 4:
					_draw_line(shape, "gunmetal", face(1.0, -0.42, 0.42, 0.61 + i * 0.07, 0.62 + i * 0.07), 0.010, 0.006)
				_draw_line(shape, "car_chrome", face(1.0, -0.98, 0.98, 0.885, 0.895), 0.006, 0.008)
				_draw_line(shape, "car_chrome", face(1.0, -0.98, 0.98, 0.55, 0.56), 0.006, 0.008)
			_draw_splitter(shape)
		"suv", "pickup":
			var is_big: bool = shape.type.style == "pickup"
			_draw_patch(shape, "car_dark", face(1.0, -0.62, 0.62, 0.42, 0.92), 0.004, Color.WHITE, is_close)
			_draw_patch(shape, "car_dark", face(1.0, -0.90, 0.90, 0.05, 0.30), 0.006, Color.WHITE, is_close)
			if is_close:
				for i in (3 if is_big else 5):
					_draw_line(shape, "car_chrome", face(1.0, -0.60, 0.60, (0.54 if is_big else 0.48) + i * (0.13 if is_big else 0.09), (0.55 if is_big else 0.49) + i * (0.13 if is_big else 0.09)), 0.014, 0.014 if is_big else 0.007)
				_draw_frame(shape, 0.62, 0.42, 0.92)
				_draw_patch(shape, "gunmetal", face(1.0, -0.46, 0.46, 0.06, 0.18), 0.016, Color.WHITE, true)
			_draw_lamps(shape, is_close, 0.66, 0.60, 0.88, 0.26)
			_add_badge(shape, 0.67)
		"van":
			_draw_patch(shape, "car_dark", face(1.0, -0.58, 0.58, 0.52, 0.82), 0.004, Color.WHITE, is_close)
			_draw_patch(shape, "car_dark", face(1.0, -0.90, 0.90, 0.05, 0.36), 0.004, Color.WHITE, is_close)
			if is_close:
				for i in 3:
					_draw_line(shape, "car_chrome", face(1.0, -0.56, 0.56, 0.58 + i * 0.09, 0.59 + i * 0.09), 0.010, 0.006)
			_draw_lamps(shape, is_close, 0.62, 0.56, 0.86, 0.34)
			_add_badge(shape, 0.67)
		_:
			var is_small: bool = shape.type.style == "hatchback"
			if is_small: # A smile below, and only a thin bar between the lamps.
				_draw_patch(shape, "car_dark", face(1.0, -0.60, 0.60, 0.68, 0.78), 0.004, Color.WHITE, is_close)
				_draw_patch(shape, "car_dark", face(1.0, -0.72, 0.72, 0.10, 0.46), 0.004, Color.WHITE, is_close)
			else:
				_draw_patch(shape, "car_dark", face(1.0, -0.48, 0.48, 0.44, 0.88), 0.004, Color.WHITE, is_close)
				_draw_patch(shape, "car_dark", face(1.0, -0.84, 0.84, 0.08, 0.28), 0.004, Color.WHITE, is_close)
			if is_close:
				for i in (4 if is_small else 7):
					var up := (0.16 + i * 0.075) if is_small else (0.50 + i * 0.056)
					_draw_line(shape, "car_chrome" if not is_small else "gunmetal", face(1.0, -0.46 if not is_small else -0.68, 0.46 if not is_small else 0.68, up, up + 0.01), 0.010, 0.005)
				if not is_small:
					_draw_frame(shape, 0.48, 0.44, 0.88)
				for side: float in [1.0, -1.0]:
					_draw_ring(shape, 1.0, side * 0.84, 0.24, 0.040, "headlight", "")
			_draw_lamps(shape, is_close, 0.56 if not is_small else 0.62, 0.62, 0.88, 0.40)
			_add_badge(shape, 0.72 if not is_small else 0.73)
	if shape.type.low == 0.0:
		_draw_number(kit, shape.get_face(1.0, 0.0, 0.35 if shape.type.style != "van" else 0.44, 0.012), 1.0, is_close)


## Headlights that reach from the nose around the corner.
static func _draw_lamps(shape: CarShape, is_close: bool, inner: float, low: float, high: float, reach: float) -> void:
	for side: float in [1.0, -1.0]:
		var nose := face(1.0, side * inner, side * 0.995, low, high, 0.0, 1.0)
		var corner := flank(side, shape.front - 0.005, shape.front - reach, low, high, 0.05, 0.45)
		for patch: Dictionary in [nose, corner]:
			_draw_patch(shape, "headlight", patch, 0.004, Color.WHITE, is_close)
			if is_close:
				# A line of light along the lower edge.
				var line := patch.duplicate()
				line.low = low + 0.03
				line.high = low + 0.03
				line.lean = patch.lean + (high - low) / 2.0 * (1.0 - float(patch.thin))
				_draw_line(shape, "lamp_glow", line, 0.008, 0.005, LED)
		if is_close:
			for k in 2: # Two round lenses inside.
				var at := shape.get_face(1.0, side * lerpf(inner + 0.10, 0.90, k), lerpf(low, high, 0.60), 0.006)
				shape.kit.bar("car_dark", at, at + Vector3(0.008, 0, 0), 0.040, 0.038, 16)
				shape.kit.bar("car_chrome", at + Vector3(0.006, 0, 0), at + Vector3(0.010, 0, 0), 0.031, 0.029, 16)
				shape.kit.bar("lamp_glow", at + Vector3(0.008, 0, 0), at + Vector3(0.013, 0, 0), 0.018, 0.015, 12, LED)


static func _draw_frame(shape: CarShape, across: float, low: float, high: float) -> void:
	for up: float in [low, high]:
		_draw_line(shape, "car_chrome", face(1.0, -across, across, up, up), 0.010, 0.008)
	for side: float in [1.0, -1.0]:
		var points := PackedVector3Array()
		for i in 5:
			points.append(shape.get_face(1.0, side * across, lerpf(low, high, i / 4.0), 0.010))
		KitShapes.tube(shape.kit, "car_chrome", points, 0.008, Color.WHITE, 5)


static func _add_badge(shape: CarShape, up: float) -> void:
	var at := shape.get_face(1.0, 0.0, up, 0.010)
	shape.kit.bar("car_chrome", at, at + Vector3(0.016, 0, 0), 0.052, 0.046, 20)
	shape.kit.bar("car_dark", at + Vector3(0.014, 0, 0), at + Vector3(0.018, 0, 0), 0.036, 0.036, 18)
	shape.kit.bar("car_chrome", at + Vector3(0.016, 0, 0), at + Vector3(0.021, 0, 0), 0.016, 0.014, 12)


## Two big holes for air, with slats in them.
static func _draw_intakes(shape: CarShape, is_close: bool, inner: float, outer: float, low: float, high: float) -> void:
	for side: float in [1.0, -1.0]:
		_draw_patch(shape, "car_dark", face(1.0, side * inner, side * outer, low, high - 0.10, 0.03, 1.25), 0.003, Color.WHITE, is_close)
		if is_close:
			for i in 2:
				_draw_line(shape, "carbon", face(1.0, side * (inner + 0.02), side * (outer - 0.02), low + 0.14 + i * 0.16, low + 0.15 + i * 0.16, 0.03), 0.014, 0.010)


## A blade just over the road.
static func _draw_splitter(shape: CarShape) -> void:
	var rows: Array[PackedVector3Array] = []
	for out: float in [-0.14, 0.055]:
		var row := PackedVector3Array()
		for k in 13:
			var spot := shape.get_face(1.0, lerpf(-0.97, 0.97, k / 12.0), 0.0, out)
			row.append(Vector3(spot.x, shape.get_bottom(shape.front) - 0.004, spot.z * 1.04))
		rows.append(row)
	KitShapes.grid(shape.kit, "carbon", rows, Color.WHITE, Vector3.UP)
	KitShapes.tube(shape.kit, "carbon", rows[1], 0.008, Color.WHITE, 5)


# ---------- What only some cars have ----------

static func _draw_extras(shape: CarShape) -> void:
	var kit := shape.kit
	var style: String = shape.type.style
	var back := shape.back
	# Skirts along the sills of everything fast.
	if shape.type.low > 0.0:
		for side: float in [1.0, -1.0]:
			var from: float = -shape.type.axle + shape.type.wheel + 0.07
			var to: float = shape.type.axle - shape.type.wheel - 0.07
			kit.box("carbon", Vector3((from + to) / 2.0, shape.get_bottom(0.0) + 0.012, side * shape.type.half * 0.93), Vector3(to - from, 0.022, 0.14))
	match style:
		"sedan", "hatchback": # The third brake light and an antenna like a fin.
			kit.box("car_red", Vector3(shape.type.roof[2][0] - 0.01, shape.type.roof[2][1] + 0.012, 0), Vector3(0.03, 0.02, 0.36))
			KitShapes.pad(kit, "car_dark", Vector3(-0.85, CarShape._read(shape.type.roof, -0.85) + 0.045, 0), Vector3(0.14, 0.05, 0.03), Color.WHITE, 0.8)
		"suv":
			for side: float in [1.0, -1.0]:
				var rail := PackedVector3Array()
				for i in 9:
					var x := lerpf(-1.75, 0.15, i / 8.0)
					rail.append(Vector3(x, CarShape._read(shape.type.roof, x) + (0.055 if i % 8 else 0.0), side * 0.50))
				KitShapes.tube(kit, "car_chrome", rail, 0.014, Color.WHITE, 7)
		"pickup": # A roll bar with lamps.
			for side: float in [1.0, -1.0]:
				KitShapes.tube(kit, "car_dark", PackedVector3Array([Vector3(-1.75, 1.16, side * 0.66), Vector3(-1.30, 1.62, side * 0.60), Vector3(-1.15, 1.72, side * 0.52), Vector3(-1.12, 1.74, 0)]), 0.030, Color.WHITE, 8)
			for i in 4:
				var at := Vector3(-1.10, 1.82, (i - 1.5) * 0.22)
				kit.bar("car_dark", at - Vector3(0.05, 0, 0), at, 0.05, 0.065, 14)
				kit.bar("headlight", at, at + Vector3(0.008, 0, 0), 0.058, 0.055, 14)
		"muscle":
			_draw_stripes(shape)
			# A scoop on the hood and a small lip on the tail.
			KitShapes.pad(kit, "car_paint", Vector3(1.50, 1.00, 0), Vector3(0.62, 0.11, 0.46), shape.paint, 0.5)
			kit.box("car_dark", Vector3(1.795, 1.000, 0), Vector3(0.03, 0.045, 0.36))
			KitShapes.pad(kit, "car_dark", shape.get_face(-1.0, 0.0, 1.0) + Vector3(0.10, 0.045, 0), Vector3(0.20, 0.035, 1.56), Color.WHITE, 0.35)
		"gt":
			for side: float in [1.0, -1.0]: # Gills behind the front wheels, and vents in the hood.
				for i in 3:
					_draw_patch(shape, "car_dark", flank(side, 0.84 - i * 0.07, 0.80 - i * 0.07, 0.50, 0.68, 0.0), 0.003)
				for i in 4:
					kit.box("car_dark", shape.get_top(1.50 - i * 0.07, side * 0.55, 0.004), Vector3(0.03, 0.008, 0.20))
		"supercar":
			_draw_engine(shape)
			for side: float in [1.0, -1.0]:
				# Fins over the engine, and blades in the air intakes.
				for i in 3:
					var x := -1.02 - i * 0.24
					kit.box("carbon", Vector3(x, CarShape._read(shape.type.roof, x) + 0.040, side * 0.0), Vector3(0.16, 0.012, 0.86), Color.WHITE, Basis(Vector3.BACK, 0.10)) if side > 0.0 else null
				_draw_line(shape, "carbon", flank(side, -1.02, -0.62, 0.47, 0.48), 0.10, 0.010)
			var tail := shape.get_face(-1.0, 0.0, 1.0)
			KitShapes.pad(kit, "carbon", tail + Vector3(0.12, 0.075, 0), Vector3(0.26, 0.028, 1.62), Color.WHITE, 0.35, Basis(Vector3.BACK, -0.12))
			for side: float in [1.0, -1.0]:
				kit.box("carbon", tail + Vector3(0.12, 0.03, side * 0.55), Vector3(0.13, 0.09, 0.02))
		"hypercar":
			_draw_engine(shape)
			_draw_wing(shape)
			# A fin from the roof to the tail.
			var fin: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
			for i in 9:
				var x := lerpf(-0.45, back + 0.20, i / 8.0)
				var y := maxf(CarShape._read(shape.type.roof, x) * 1.0, shape.get_height(x))
				fin[0].append(Vector3(x, y, 0.0))
				fin[1].append(Vector3(x - 0.02, y + 0.035 + 0.13 * i / 8.0, 0.0))
			KitShapes.grid(kit, "carbon", fin, Color.WHITE, Vector3.BACK)


## Two wide white stripes from nose to tail.
static func _draw_stripes(shape: CarShape) -> void:
	for side: float in [1.0, -1.0]:
		for part: Array in [[shape.type.roof[-1][0] + 0.06, shape.front - 0.02, 12], [shape.back + 0.02, shape.type.roof[0][0] - 0.04, 5]]:
			var rows: Array[PackedVector3Array] = []
			for i in part[2] + 1:
				var x: float = lerpf(part[0], part[1], i / float(part[2]))
				rows.append(PackedVector3Array([shape.get_top(x, side * 0.05, 0.004), shape.get_top(x, side * 0.19, 0.004), shape.get_top(x, side * 0.33, 0.004)]))
			if part[0] > 0.0 or shape.doors == CarShape.Draw.ALL:
				KitShapes.grid(shape.kit, "car_stripe", rows, Color.WHITE, Vector3.UP)


## The engine, which you can see through the window behind the seats.
static func _draw_engine(shape: CarShape) -> void:
	if not shape.is_see_through:
		return
	var kit := shape.kit
	kit.block("car_dark", Vector3(-1.25, 0.24, 0), Vector3(1.20, 0.10, 1.30))
	for z: float in [0.66, -0.66]:
		kit.box("car_dark", Vector3(-1.25, 0.55, z), Vector3(1.20, 0.55, 0.03))
	KitShapes.pad(kit, "gunmetal", Vector3(-1.22, 0.50, 0), Vector3(0.80, 0.36, 0.52), Color.WHITE, 0.3)
	for side: float in [1.0, -1.0]:
		var tilt := Basis(Vector3.RIGHT, side * 0.62)
		KitShapes.pad(kit, "painted_metal", Vector3(-1.22, 0.68, side * 0.24), Vector3(0.78, 0.13, 0.20), Color(0.72, 0.05, 0.03), 0.25, tilt)
		for i in 5:
			# One pipe for every cylinder, and a coil on top.
			var x := -0.94 - i * 0.14
			KitShapes.tube(kit, "gunmetal", PackedVector3Array([Vector3(x, 0.72, side * 0.02), Vector3(x, 0.79, side * 0.08), Vector3(x, 0.76, side * 0.17)]), 0.026, Color.WHITE, 8)
			kit.box("car_dark", Vector3(x, 0.745, side * 0.27), Vector3(0.05, 0.03, 0.05), Color.WHITE, tilt)
			KitShapes.tube(kit, "metal", PackedVector3Array([Vector3(x, 0.62, side * 0.36), Vector3(x - 0.02, 0.58, side * 0.47), Vector3(x - 0.05, 0.44, side * 0.50)]), 0.021, Color(0.70, 0.55, 0.40), 7)
	KitShapes.pad(kit, "carbon", Vector3(-1.22, 0.775, 0), Vector3(0.66, 0.07, 0.13), Color.WHITE, 0.3)
	KitShapes.text(kit, "car_chrome", "V10" if shape.type.style == "supercar" else "W16", Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(-1.22, 0.813, 0)), 0.08, Color.WHITE, 0.004)
	KitShapes.tube(kit, "car_chrome", PackedVector3Array([Vector3(-0.72, 0.80, 0.52), Vector3(-1.2, 0.85, 0.44), Vector3(-1.75, 0.80, 0.52)]), 0.018, Color.WHITE, 8)
	KitShapes.tube(kit, "car_chrome", PackedVector3Array([Vector3(-0.72, 0.80, -0.52), Vector3(-1.2, 0.85, -0.44), Vector3(-1.75, 0.80, -0.52)]), 0.018, Color.WHITE, 8)


static func _draw_wing(shape: CarShape) -> void:
	var rows: Array[PackedVector3Array] = []
	var x := shape.back + 0.10
	for point: Vector2 in [Vector2(0.17, 0.000), Vector2(0.12, 0.028), Vector2(0.0, 0.030), Vector2(-0.15, 0.055), Vector2(0.0, 0.006), Vector2(0.12, -0.008), Vector2(0.17, 0.000)]:
		var row := PackedVector3Array()
		for k in 9:
			var z := lerpf(-0.86, 0.86, k / 8.0)
			row.append(Vector3(x + point.x, 1.17 + point.y - z * z * 0.05, z))
		rows.append(row)
	KitShapes.grid(shape.kit, "carbon", rows, Color.WHITE, Vector3.DOWN)
	for side: float in [1.0, -1.0]:
		shape.kit.box("carbon", Vector3(x + 0.0, 1.15, side * 0.865), Vector3(0.36, 0.13, 0.012))
		KitShapes.tube(shape.kit, "carbon", PackedVector3Array([Vector3(x + 0.18, 0.90, side * 0.42), Vector3(x + 0.05, 1.06, side * 0.42), Vector3(x + 0.03, 1.17, side * 0.42)]), 0.022, Color.WHITE, 7, false, 0.45)
