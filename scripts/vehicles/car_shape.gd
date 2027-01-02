class_name CarShape
## Draws cars as smooth curved sheets, the way real ones are pressed from metal.
##
## A car is described by a few lines: how high, how wide and how low it is at some
## points from back to front. We sweep a cross-section along those lines. One recipe
## then gives us a sedan, a van, a pickup truck and a supercar. The front is +X.
## car_trim.gd adds the lamps, grilles and wings, and car_inside.gd the seats.

## Every line is a list of points: x = how far to the front, y = the value there.
## The first lines are needed, and the rest is in USUAL when it is left out:
##   half       half of the widest spot               cabin   half width of the windows, low and high
##   flare      how far the metal swells over the front and back wheels
##   crown      how much higher the middle of the hood is than its edges. Negative: lower
##   section    "soft" or "sharp", the curve of the side
##   scoop      depth of the air intake in front of the back wheels
##   lid        what opens: a "deck" behind the window, a "hatch" with the window in it,
##              a "frunk" in the nose (the engine sits in the back), or a "gate"
##   style      which lamps and grille car_trim.gd adds
##   power ...  how it drives, see car.gd
const TYPES := {
	sedan = {
		top = [[-2.38, 0.86], [-2.28, 1.00], [-1.75, 1.03], [-0.6, 1.00], [1.0, 0.97], [1.6, 0.92], [2.12, 0.83], [2.36, 0.70]],
		roof = [[-1.74, 1.01], [-1.50, 1.13], [-1.06, 1.37], [-0.55, 1.465], [-0.1, 1.47], [0.25, 1.41], [0.70, 1.18], [1.12, 0.95]],
		pillars = [-0.36, -1.20], wheel = 0.33, axle = 1.42, seat_lift = 0.0, style = "sedan",
	},
	hatchback = {
		top = [[-2.02, 0.86], [-1.95, 0.99], [-1.6, 1.03], [-0.6, 1.02], [1.0, 1.00], [1.55, 0.95], [1.95, 0.85], [2.12, 0.72]],
		roof = [[-2.02, 0.96], [-1.88, 1.18], [-1.60, 1.42], [-0.8, 1.53], [-0.1, 1.53], [0.28, 1.45], [0.72, 1.22], [1.12, 0.98]],
		pillars = [-0.36, -1.30], wheel = 0.32, axle = 1.30, seat_lift = 0.03, lid = "hatch", style = "hatchback",
		flare = [0.02, 0.03], power = 6600.0, top_speed = 30.0, grip = 0.98,
	},
	suv = {
		top = [[-2.30, 0.96], [-2.24, 1.10], [-1.8, 1.15], [-0.6, 1.14], [1.0, 1.12], [1.65, 1.08], [2.10, 1.00], [2.28, 0.84]],
		roof = [[-2.28, 1.08], [-2.16, 1.34], [-1.98, 1.60], [-1.2, 1.72], [-0.1, 1.72], [0.32, 1.63], [0.74, 1.38], [1.14, 1.10]],
		pillars = [-0.36, -1.32], wheel = 0.37, axle = 1.42, seat_lift = 0.16, lid = "hatch", style = "suv",
		flare = [0.03, 0.03], power = 9600.0, top_speed = 30.0, grip = 0.90,
	},
	van = {
		top = [[-2.50, 0.95], [-2.46, 1.12], [-1.9, 1.15], [-0.6, 1.15], [1.2, 1.12], [1.85, 1.04], [2.25, 0.92], [2.42, 0.76]],
		roof = [[-2.50, 1.10], [-2.46, 1.70], [-2.36, 2.02], [-1.4, 2.10], [0.1, 2.08], [0.55, 1.94], [0.98, 1.56], [1.42, 1.10]],
		pillars = [-0.36, -0.40], wheel = 0.36, axle = 1.55, seat_lift = 0.18, no_back_windows = true, back_seats = false, lid = "hatch", style = "van",
		power = 8600.0, top_speed = 28.0, grip = 0.82,
	},
	pickup = {
		top = [[-2.78, 1.02], [-2.72, 1.14], [-1.9, 1.15], [-0.9, 1.15], [1.0, 1.13], [1.7, 1.11], [2.28, 1.05], [2.48, 0.86]],
		roof = [[-0.99, 1.13], [-0.94, 1.42], [-0.84, 1.68], [-0.5, 1.77], [-0.1, 1.78], [0.30, 1.69], [0.74, 1.42], [1.16, 1.11]],
		pillars = [-0.40, -0.44], wheel = 0.40, axle = 1.62, seat_lift = 0.20, back_seats = false, lid = "gate", style = "pickup",
		flare = [0.05, 0.05], power = 10800.0, top_speed = 29.0, grip = 0.84,
	},
	muscle = {
		top = [[-2.36, 0.88], [-2.27, 1.01], [-1.7, 1.03], [-1.0, 1.01], [0.0, 0.96], [1.0, 0.96], [1.7, 0.95], [2.26, 0.90], [2.44, 0.74]],
		roof = [[-1.78, 1.01], [-1.42, 1.10], [-0.92, 1.28], [-0.45, 1.365], [-0.1, 1.37], [0.20, 1.31], [0.58, 1.13], [0.98, 0.95]],
		pillars = [-0.62, -1.02], wheel = 0.35, axle = 1.43, seat_lift = -0.03, half = 0.95, section = "sharp", two_doors = true, style = "muscle", lid_low = 0.93,
		flare = [0.03, 0.05], nose_in = 0.10, tail_in = 0.10, low = 0.20, track = 0.82, tire = 1.15, rim = "five",
		power = 10500.0, top_speed = 42.0, grip = 1.06, drive = "back", voice = 0.82,
	},
	gt = {
		top = [[-2.24, 0.82], [-2.14, 0.95], [-1.6, 0.98], [-0.8, 0.93], [0.2, 0.89], [1.0, 0.88], [1.6, 0.85], [2.06, 0.74], [2.34, 0.55]],
		roof = [[-1.94, 0.96], [-1.55, 1.06], [-0.98, 1.20], [-0.45, 1.275], [-0.12, 1.28], [0.16, 1.23], [0.58, 1.06], [1.02, 0.87]],
		pillars = [-0.60, -1.05], wheel = 0.345, axle = 1.36, seat_lift = -0.10, half = 0.965, section = "sharp", two_doors = true, style = "gt", lid_low = 0.80,
		crown = [[-2.3, 0.05], [1.10, 0.05], [1.45, -0.05], [1.9, -0.02], [2.3, 0.05]],
		flare = [0.035, 0.06], low = 0.15, track = 0.83, tire = 1.2, rim = "ten", cabin = [0.80, 0.55],
		power = 12500.0, top_speed = 54.0, grip = 1.25, drive = "back", voice = 1.02,
		show_paint = Color(0.03, 0.16, 0.10), paints = "fast",
	},
	supercar = {
		top = [[-2.20, 0.80], [-2.10, 0.89], [-1.6, 0.93], [-0.9, 0.88], [0.0, 0.80], [0.8, 0.775], [1.3, 0.80], [1.75, 0.69], [2.30, 0.42]],
		roof = [[-1.98, 0.89], [-1.55, 0.97], [-0.85, 1.11], [-0.35, 1.175], [-0.06, 1.18], [0.20, 1.14], [0.70, 0.96], [1.22, 0.755]],
		pillars = [-0.52, -0.56], wheel = 0.345, axle = 1.33, seat_lift = -0.13, half = 0.99, section = "sharp", two_doors = true, style = "supercar",
		crown = [[-2.2, 0.03], [0.9, 0.04], [1.16, 0.02], [1.45, -0.13], [1.9, -0.10], [2.3, 0.0]],
		flare = [0.035, 0.05], scoop = 0.13, low = 0.12, track = 0.84, tire = 1.35, rim = "blades", cabin = [0.79, 0.50], lid = "frunk", back_seats = false,
		nose_in = 0.16, tail_in = 0.08, doors_up = true, engine_behind = true,
		power = 16500.0, top_speed = 68.0, grip = 1.45, drive = "all", voice = 1.30,
		show_paint = Color(0.93, 0.30, 0.02), paints = "fast",
	},
	hypercar = {
		top = [[-2.26, 0.84], [-2.14, 0.94], [-1.6, 0.97], [-0.9, 0.86], [0.0, 0.76], [0.8, 0.775], [1.35, 0.845], [1.80, 0.73], [2.32, 0.42]],
		roof = [[-2.05, 0.93], [-1.60, 0.99], [-0.90, 1.13], [-0.36, 1.195], [-0.04, 1.19], [0.24, 1.14], [0.74, 0.96], [1.24, 0.775]],
		pillars = [-0.52, -0.56], wheel = 0.355, axle = 1.36, seat_lift = -0.13, half = 1.0, section = "soft", two_doors = true, style = "hypercar",
		crown = [[-2.3, 0.0], [-1.7, -0.02], [-0.9, 0.05], [0.95, 0.04], [1.16, 0.0], [1.45, -0.20], [1.9, -0.16], [2.3, 0.0]],
		flare = [0.05, 0.07], scoop = 0.17, low = 0.11, track = 0.84, tire = 1.4, rim = "ten", cabin = [0.80, 0.50], lid = "frunk", back_seats = false,
		nose_in = 0.20, tail_in = 0.10, doors_up = true, engine_behind = true,
		power = 20000.0, top_speed = 76.0, grip = 1.6, drive = "all", voice = 1.42,
		show_paint = Color(0.02, 0.15, 0.62), paints = "fast",
	},
}
const USUAL := {
	half = 0.92, cabin = [0.845, 0.61], flare = [0.0, 0.0], crown = [[-3.0, 0.05], [3.0, 0.05]], section = "soft", scoop = 0.0, lid = "deck", lid_low = 0.58,
	style = "sedan", nose_in = 0.24, tail_in = 0.17, low = 0.0, track = 0.80, tire = 1.0, rim = "twin", back_seats = true, two_doors = false,
	doors_up = false, engine_behind = false, no_back_windows = false, paints = "city",
	power = 7400.0, top_speed = 31.0, grip = 1.0, drive = "front", voice = 1.0,
}
## The cross-section, from the sill up over the shoulder to the middle:
## [part of the half width, part of the height].
const SIDE: Array[Vector2] = [
	Vector2(0.86, 0.0), Vector2(0.93, 0.05), Vector2(0.965, 0.14), Vector2(0.985, 0.25), Vector2(0.995, 0.36),
	Vector2(1.0, 0.47), Vector2(1.0, 0.58), Vector2(0.995, 0.68), Vector2(0.975, 0.755), Vector2(0.972, 0.84),
	Vector2(0.95, 0.91), Vector2(0.90, 0.965), Vector2(0.80, 1.0), Vector2(0.56, 1.03), Vector2(0.28, 1.045), Vector2(0.0, 1.05),
]
## The same, with an edge along the side that catches the light.
const SHARP: Array[Vector2] = [
	Vector2(0.86, 0.0), Vector2(0.945, 0.04), Vector2(0.965, 0.12), Vector2(0.955, 0.22), Vector2(0.945, 0.34),
	Vector2(0.952, 0.46), Vector2(0.972, 0.57), Vector2(0.993, 0.67), Vector2(1.0, 0.735), Vector2(0.982, 0.80),
	Vector2(0.945, 0.88), Vector2(0.89, 0.95), Vector2(0.80, 1.0), Vector2(0.56, 1.03), Vector2(0.28, 1.045), Vector2(0.0, 1.05),
]
const FAR_SIDE: Array[int] = [0, 2, 5, 8, 10, 12, 15] ## Which of those points a far-away car keeps.
## The nose and the tail: how far they bulge out, and how finely they are drawn.
const BULGE := 0.07
const FACE_UP: Array[float] = [0.0, 0.05, 0.14, 0.25, 0.36, 0.47, 0.58, 0.68, 0.755, 0.84, 0.91, 0.965, 1.0]
const FACE_STEPS := 20
## How much of the tail opens with the lid: below it, and outside of it, metal stays.
const LID_WIDE := 0.66

enum Draw { ALL, REST, DOOR, LID }

var type: Dictionary
var name: String
var front: float
var back: float
var kit: MeshKit
var paint: Color
## ALL draws everything. REST leaves out what moves: both front doors and the lid of the
## trunk. DOOR draws the door on "door_side" (-1 is the driver's), and LID only the lid.
var doors := Draw.ALL
var door_side := -1.0
var is_see_through := false


static func get_type_names() -> Array:
	return TYPES.keys()


## One value of a type, or the usual one.
static func read_type(type_name: String, key: String) -> Variant:
	return TYPES[type_name].get(key, USUAL.get(key))


func _init(new_kit: MeshKit, type_name: String, color: Color) -> void:
	kit = new_kit
	name = type_name
	type = USUAL.merged(TYPES[type_name], true)
	paint = color
	front = type.top[-1][0]
	back = type.top[0][0]


## Everything but the wheels. "see_through" is for the car you are driving.
func draw_body(see_through: bool, is_close := true) -> void:
	is_see_through = see_through
	_draw_hull(see_through, is_close)
	_draw_cabin("car_window" if see_through else "car_glass", is_close)
	if doors != Draw.DOOR:
		_draw_face(1.0, is_close)
		_draw_face(-1.0, is_close)
	if doors == Draw.REST or doors == Draw.ALL:
		if type.lid == "gate":
			_draw_bed()
		if is_close:
			_draw_details()
	elif doors == Draw.DOOR:
		_draw_door_details(door_side)
	if doors == Draw.ALL and is_close:
		for side: float in [1.0, -1.0]:
			_draw_door_details(side)
	CarTrim.draw(self, is_close)


## The front edge of the front doors, where the hinges are.
func get_hinge() -> float:
	return type.roof[-1][0] - 0.30


## Where the lid turns, and how far it opens around Z, in radians.
func get_lid_hinge() -> Array:
	match type.lid:
		"hatch": return [Vector3(type.roof[2][0] + 0.02, type.roof[2][1] + 0.01, 0.0), -1.25]
		"frunk": return [Vector3(_get_lid_end(), get_height(_get_lid_end()) + 0.01, 0.0), 0.95]
		"gate": return [Vector3(back + 0.03, lerpf(get_bottom(back), get_height(back), 0.47), 0.0), 1.50]
	return [Vector3(_get_lid_end(), get_height(_get_lid_end()) + 0.02, 0.0), -1.15]


## Where the lid begins, on top of the car.
func _get_lid_end() -> float:
	return type.roof[-1][0] + 0.10 if type.lid == "frunk" else type.roof[0][0] - 0.02


## Is this spot on the outside part of the lid? "part" is 0 in the middle and 1 at the edge.
func _is_lid(x: float, up: float, part: float) -> bool:
	match type.lid:
		"deck": return x < _get_lid_end() and up >= 0.99 and part < 0.56
		"hatch": return x < maxf(type.roof[1][0], type.roof[0][0] + 0.14) and up >= 0.99
		"frunk": return x > _get_lid_end() and x < front - 0.30 and up >= 0.99 and part < 0.56
	return false


## Which parts of the nose and the tail belong to the lid.
func _is_face_lid(end: float, across: float, up: float) -> bool:
	if end > 0.0 or type.lid == "frunk":
		return false
	if type.lid != "deck":
		return absf(across) < 0.80 and up > 0.47
	return absf(across) < LID_WIDE and up > type.lid_low


## Should this piece of metal be drawn now?
func _is_wanted(x: float, side: float, is_low_enough: bool, is_lid := false) -> bool:
	if doors == Draw.ALL:
		return true
	if is_lid:
		return doors == Draw.LID
	var is_door: bool = is_low_enough and x > type.pillars[0] and x < get_hinge()
	if is_door:
		return doors == Draw.DOOR and side == door_side
	return doors == Draw.REST


func get_height(x: float) -> float:
	return _read(type.top, x)


func get_bottom(x: float) -> float:
	var low: float = type.low if type.low > 0.0 else type.wheel - 0.12
	var to_front := smoothstep(front - 0.45, front, x) * (0.13 if type.low == 0.0 else 0.03)
	var to_back := smoothstep(back + 0.55, back, x) * (0.20 if type.low == 0.0 else 0.14)
	return low + to_front + to_back


func get_width(x: float) -> float:
	var to_front := smoothstep(front - 0.95, front + 0.10, x)
	var to_back := smoothstep(back + 0.70, back - 0.10, x)
	return type.half - to_front * to_front * type.nose_in - to_back * to_back * type.tail_in


## Half the width of the body here, with swollen fenders and hollow intakes.
## "up" goes from 0 (sill) to 1 (shoulder).
func _get_half(x: float, part: Vector2) -> float:
	var wide := get_width(x) * part.x
	if part.y > 1.001:
		return wide
	var swell := smoothstep(0.15, 0.62, part.y)
	for i in 2:
		var away: float = (x - (type.axle if i == 0 else -type.axle)) / 0.46
		wide += type.flare[i] * swell * exp(-away * away)
	return wide - type.scoop * _get_scoop(x, part.y)


## 1 in the middle of the air intake on the side, and 0 outside of it.
func _get_scoop(x: float, up: float) -> float:
	if type.scoop == 0.0:
		return 0.0
	var rear: float = -type.axle + type.wheel + 0.05
	var along := smoothstep(rear + 0.72, rear + 0.10, x) * smoothstep(rear - 0.01, rear + 0.06, x)
	var narrow := lerpf(0.10, 0.27, smoothstep(rear + 0.75, rear + 0.1, x))
	return along * smoothstep(narrow + 0.07, narrow - 0.02, absf(up - 0.47))


func _get_side_curve() -> Array[Vector2]:
	return SHARP if type.section == "sharp" else SIDE


## The point on the outside for one corner of the cross-section.
func _get_spot(x: float, part: Vector2, side: float) -> Vector3:
	var low := get_bottom(x)
	var high := get_height(x)
	var half := _get_half(x, part)
	var y := lerpf(low, high, part.y)
	if part.y > 1.0:
		var rise := (part.y - 1.0) / 0.05
		var crown := _read(type.crown, x)
		# A low hood only dips between the wheels, so they still have room.
		y = high + (rise if crown > 0.0 else pow(rise, 2.6)) * crown * (high - low)
	# At both ends the hood bends forward in the middle, to meet the nose.
	if part.y >= 1.0:
		var near_end := smoothstep(front - 0.30, front, x) - smoothstep(back + 0.20, back, x)
		x += near_end * BULGE * 0.536 * (1.0 - pow(part.x / 0.80, 2.0))
	return Vector3(x, y, side * half)


## A point on the outside of the body. "up" goes from 0 (sill) to 1 (shoulder).
func get_side(x: float, up: float, side: float, out := 0.0) -> Vector3:
	var curve := _get_side_curve()
	for i in curve.size() - 1:
		if up <= curve[i + 1].y:
			var part := curve[i].lerp(curve[i + 1], inverse_lerp(curve[i].y, curve[i + 1].y, up))
			var spot := _get_spot(x, part, side)
			# Over the shoulder, outward is mostly up.
			return spot + Vector3(0.0, out * smoothstep(0.84, 1.0, up), side * out * (1.0 - 0.7 * smoothstep(0.84, 1.0, up)))
	return Vector3(x, get_height(x), 0.0)


## A point on top of the hood or the deck. "part" goes from -1 to 1, across.
func get_top(x: float, part: float, out := 0.0) -> Vector3:
	var curve := _get_side_curve()
	var far := absf(part) * 0.80
	for i in range(curve.size() - 1, 12, -1):
		if far <= curve[i - 1].x:
			var spot := _get_spot(x, curve[i].lerp(curve[i - 1], inverse_lerp(curve[i].x, curve[i - 1].x, far)), signf(part) if part else 1.0)
			return spot + Vector3.UP * out
	return Vector3(x, get_height(x) + out, 0.0)


## A point on the nose (end = 1) or the tail (end = -1). "across" goes from -1 to 1, and
## "up" from the chin to the edge of the hood.
func get_face(end: float, across: float, up: float, out := 0.0) -> Vector3:
	var x := front if end > 0.0 else back
	var curve := _get_side_curve()
	var wide := 0.0
	for i in 12:
		if up <= curve[i + 1].y:
			wide = _get_half(x, curve[i].lerp(curve[i + 1], inverse_lerp(curve[i].y, curve[i + 1].y, up)))
			break
	var spot := Vector3(x, lerpf(get_bottom(x), get_height(x), up), across * wide)
	spot.y += (get_top(x, across).y - get_height(x)) * pow(up, 5.0)
	var round_off := (1.0 - across * across) * lerpf(0.45, 1.0, sin(PI * clampf(up * 0.9 + 0.05, 0.0, 1.0)))
	spot.x += end * (BULGE * round_off + out)
	return spot


# ---------- The painted body ----------

func _draw_hull(see_through: bool, is_close: bool) -> void:
	var xs := _get_slices(is_close)
	var curve := _get_side_curve()
	var half: Array[Vector2] = []
	for i in curve.size():
		if is_close or i in FAR_SIDE:
			half.append(curve[i])
	var across := half.size() * 2 - 1
	var rows: Array[PackedVector3Array] = []
	var arch := get_arch()
	for x in xs:
		var row := PackedVector3Array()
		for k in across:
			var part := half[k if k < half.size() else across - 1 - k]
			var side := 1.0 if k < half.size() else -1.0
			var point := _get_spot(x, part, side)
			if is_close and part.y < 0.97:
				# Pull points near a wheel onto a neat circle around it.
				for axle: float in [type.axle, -type.axle]:
					var from := Vector2(point.x - axle, point.y - type.wheel)
					if from.length() > arch - 0.055 and from.length() < arch + 0.02:
						from = from.normalized() * arch
						point.x = axle + from.x
						point.y = type.wheel + from.y
			row.append(point)
		rows.append(row)

	var cabin_back: float = type.roof[0][0] + 0.12
	var cabin_front: float = type.roof[-1][0] - 0.12
	var has_bed: bool = type.lid == "gate"
	kit.sheet(rows, func(i: int, k: int) -> Array:
		var x := (xs[i] + xs[i + 1]) / 2.0
		var low := k if k < half.size() - 1 else across - 2 - k
		var up := (half[low].y + half[low + 1].y) / 2.0
		if not _is_wanted(x, 1.0 if k < half.size() - 1 else -1.0, up > 0.10 and up < 1.0, _is_lid(x, up, (half[low].x + half[low + 1].x) / 2.0)):
			return []
		if is_close:
			for corner: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1)]:
				var point := rows[corner.x][corner.y]
				for axle: float in [type.axle, -type.axle]:
					if Vector2(point.x - axle, point.y - type.wheel).length() < arch - 0.05:
						return []
		if see_through and up > 1.0 and x > cabin_back and x < cabin_front:
			return [] # Open, so you can look inside.
		if has_bed and up > 1.0 and x < type.roof[0][0] and x > back + 0.06:
			return []
		if up < 0.10 or _get_scoop(x, up) > 0.55:
			return ["car_dark", Color.WHITE]
		return ["car_paint", paint])


func get_arch() -> float:
	return type.wheel + (0.065 if type.low == 0.0 else 0.045)


## Closer together where the shape bends: at both ends and around the wheels.
func _get_slices(is_close: bool) -> PackedFloat32Array:
	var xs := PackedFloat32Array()
	if not is_close:
		for part: float in [0.0, 0.03, 0.11, 0.30, 0.5, 0.72, 0.88, 0.96, 1.0]:
			xs.append(lerpf(back, front, part))
		return xs
	var marks := [back, back + 0.03, back + 0.09, back + 0.20, front - 0.30, front - 0.17, front - 0.09, front - 0.035, front, type.pillars[0], get_hinge(), _get_lid_end()]
	for axle: float in [type.axle, -type.axle]:
		for i in range(-9, 10):
			marks.append(axle + i * 0.052)
	for i in 9:
		marks.append(lerpf(-type.axle + 0.52, type.axle - 0.52, i / 8.0))
	if type.scoop > 0.0:
		for i in 8:
			marks.append(-type.axle + type.wheel + 0.06 + i * 0.045)
	marks.sort()
	for mark: float in marks:
		if mark >= back and mark <= front and (xs.is_empty() or mark - xs[-1] > 0.018):
			xs.append(mark)
	return xs


# ---------- Windows and roof ----------

func _draw_cabin(glass: String, is_close: bool) -> void:
	var roof: Array = type.roof
	var last: float = roof[0][0]
	var first: float = roof[-1][0]
	var middle: float = type.pillars[0]
	var rear: float = type.pillars[1]
	var windshield: float = roof[-3][0] - 0.02 # Where the windshield meets the roof.
	var back_glass: float = roof[2][0] + 0.02
	var marks := [last, first, middle - 0.045, middle + 0.045, rear - 0.05, rear + 0.05, windshield, back_glass, first - 0.06, last + 0.05, middle, get_hinge()]
	for i in (21 if is_close else 6):
		marks.append(lerpf(last, first, i / (20.0 if is_close else 5.0)))
	marks.sort()
	var xs := PackedFloat32Array()
	for mark: float in marks:
		if xs.is_empty() or mark - xs[-1] > 0.02:
			xs.append(mark)

	# Up the side window, around the roof's edge, and over to the middle.
	var steps: Array[Vector2] = [ # [part of the height, part of the way to the middle]
		Vector2(0.0, 0.0), Vector2(0.10, 0.0), Vector2(0.45, 0.0), Vector2(0.86, 0.0), Vector2(0.955, 0.05),
		Vector2(0.99, 0.14), Vector2(1.0, 0.22), Vector2(1.02, 0.6), Vector2(1.03, 1.0),
	]
	var across := steps.size() * 2 - 1
	var tallest := 0.0
	for point: Array in roof:
		tallest = maxf(tallest, point[1])
	var rows: Array[PackedVector3Array] = []
	for x in xs:
		var base := get_height(x) - 0.015
		var rise := maxf(_read(roof, x) - base, 0.0)
		var row := PackedVector3Array()
		for k in across:
			var step := steps[k if k < steps.size() else across - 1 - k]
			var side := 1.0 if k < steps.size() else -1.0
			var y := base + rise * step.x
			# The windows lean in, and bulge out a little.
			var lean := clampf((y - base) / (tallest - base), 0.0, 1.0)
			var z: float = lerpf(type.cabin[0], type.cabin[1], pow(lean, 1.35)) * get_width(x) / 0.92
			row.append(Vector3(x, y, side * lerpf(z, 0.0, step.y)))
		rows.append(row)

	var no_back: bool = type.no_back_windows
	var hatch: float = back_glass if type.lid == "hatch" else -INF
	# What each square is made of: 0 is paint, 1 glass, 2 a dark pillar.
	var what := func(i: int, k: int) -> int:
		var x := (xs[i] + xs[i + 1]) / 2.0
		var step := k if k < steps.size() - 1 else across - 2 - k
		if step >= 6: # The top.
			if x > windshield and x < first - 0.05:
				return 1
			return 1 if x < back_glass and x > last + 0.04 and not no_back else 0
		var is_pillar := absf(x - middle) < 0.045 or absf(x - rear) < 0.05
		var is_window := step in [1, 2] and not is_pillar and x > last + 0.22 and x < first - 0.10
		if (no_back and x < middle) or (type.engine_behind and x < rear) or (type.two_doors and x < rear - 0.30):
			is_window = false
		if is_window:
			return 1
		return 2 if is_pillar and step in [1, 2] and not no_back else 0
	kit.sheet(rows, func(i: int, k: int) -> Array:
		var x := (xs[i] + xs[i + 1]) / 2.0
		var step := k if k < steps.size() - 1 else across - 2 - k
		if not _is_wanted(x, 1.0 if k < steps.size() - 1 else -1.0, step <= 2, x < hatch and step >= 5):
			return []
		match what.call(i, k):
			1: return ["engine_glass" if type.engine_behind and x < back_glass and is_close else glass, Color.WHITE]
			2: return ["car_dark", Color.WHITE]
		return ["car_paint", paint])
	if not is_close:
		return
	if glass == "car_window":
		_draw_lining(rows, across, func(i: int, k: int) -> bool:
			var x := (xs[i] + xs[i + 1]) / 2.0
			var step := k if k < steps.size() - 1 else across - 2 - k
			return step > 0 and what.call(i, k) != 1 and _is_wanted(x, 1.0 if k < steps.size() - 1 else -1.0, step <= 2, x < hatch and step >= 5))
	for side: float in [1.0, -1.0]: # A trim along the bottom of the windows.
		var from := last + 0.25 if not type.engine_behind else rear
		for i in 24:
			var a := lerpf(from, first - 0.08, i / 24.0)
			var b := lerpf(from, first - 0.08, (i + 1) / 24.0)
			if not _is_wanted((a + b) / 2.0, side, true):
				continue
			var wide: float = type.cabin[0] / 0.92
			kit.bar("car_chrome" if type.section == "soft" and not type.engine_behind else "car_dark", Vector3(a, get_height(a) - 0.016, side * (get_width(a) * wide + 0.004)), Vector3(b, get_height(b) - 0.016, side * (get_width(b) * wide + 0.004)), 0.013, 0.013, 6, Color.WHITE, false)


## The soft fabric on the inside of the roof and the pillars, so you never see bare paint.
func _draw_lining(outside: Array[PackedVector3Array], across: int, is_solid: Callable) -> void:
	var middle := Vector3((outside[0][0].x + outside[-1][0].x) / 2.0, 0.0, 0.0)
	var rows: Array[PackedVector3Array] = []
	for row in outside:
		var inner := PackedVector3Array()
		for point in row:
			var inward := Vector3(signf(middle.x - point.x) * 0.006, -0.022, -signf(point.z) * 0.022 * float(absf(point.z) > 0.05))
			inner.append(point + inward)
		inner.reverse()
		rows.append(inner)
	var color := CarInside.get_look(name).lining as Color
	kit.sheet(rows, func(i: int, k: int) -> Array:
		return ["lining", color] if is_solid.call(i, across - 2 - k) else [])


# ---------- The nose, the tail and the details ----------

func _draw_face(end: float, is_close: bool) -> void:
	var rows: Array[PackedVector3Array] = []
	var ups: Array[float] = []
	for i in FACE_UP.size():
		if is_close or i in FAR_SIDE:
			ups.append(FACE_UP[i])
	var steps := FACE_STEPS if is_close else 4
	for up in ups:
		var row := PackedVector3Array()
		for k in steps + 1:
			row.append(get_face(end, lerpf(-1.0, 1.0, k / float(steps)), up))
		rows.append(row)
	KitShapes.grid_of(kit, rows, Vector3(end, 0, 0), func(i: int, k: int) -> Array:
		var up := (ups[i] + ups[i + 1]) / 2.0
		if doors != Draw.ALL and (doors == Draw.LID) != _is_face_lid(end, lerpf(-1.0, 1.0, (k + 0.5) / steps), up):
			return []
		return ["car_dark", Color.WHITE] if up < 0.10 else ["car_paint", paint])


func _draw_details() -> void:
	var middle: float = type.pillars[0]
	var rear: float = type.pillars[1]
	for side: float in [1.0, -1.0]:
		# The gaps around the doors, following the curve of the side.
		var gaps: Array[float] = [get_hinge(), middle]
		if not type.two_doors and name != "pickup":
			gaps.append(rear - 0.06 if not type.no_back_windows else -1.45)
			_draw_handle(rear + 0.10, side)
		for x in gaps:
			_line(x, 0.10, x, 0.97, side)
		_line(gaps[-1], 0.10, gaps[0], 0.10, side)
		if type.section == "soft" and type.scoop == 0.0:
			_line(back + 0.30, 0.755, middle, 0.755, side, 0.003)
			_line(get_hinge(), 0.755, front - 0.42, 0.755, side, 0.003)
		var cap := get_side(back + 0.72, 0.84, side, 0.001)
		if side > 0.0 and not type.engine_behind:
			for i in 12:
				var a := TAU * i / 12.0
				var b := TAU * (i + 1) / 12.0
				kit.bar("car_dark", cap + Vector3(cos(a), sin(a), 0) * 0.075, cap + Vector3(cos(b), sin(b), 0) * 0.075, 0.003, 0.003, 4, Color.WHITE, false)
		var first: float = type.roof[-1][0]
		var wiper := Vector3(first - 0.02, get_height(first) + 0.012, side * 0.40)
		kit.bar("car_dark", wiper, wiper + Vector3(-0.12, 0.10, -side * 0.34), 0.008, 0.006, 4)
		# Dark wells over the wheels, and a lip around each opening.
		for axle: float in [type.axle, -type.axle]:
			var arch := get_arch()
			var lip := "car_dark" if type.style in ["suv", "pickup"] else "car_paint"
			for i in 18:
				var a := lerpf(-0.30, PI + 0.30, i / 18.0)
				var b := lerpf(-0.30, PI + 0.30, (i + 1) / 18.0)
				var pa := Vector3(axle + cos(a) * arch, type.wheel + sin(a) * arch, 0)
				var pb := Vector3(axle + cos(b) * arch, type.wheel + sin(b) * arch, 0)
				var za := _width_at(pa) * side
				var zb := _width_at(pb) * side
				var thick := 0.022 if lip == "car_dark" else 0.011
				kit.bar(lip, pa + Vector3(0, 0, za - side * 0.004), pb + Vector3(0, 0, zb - side * 0.004), thick, thick, 5, paint, false)
				var inner := Vector3(0, 0, side * (0.45 if type.low == 0.0 else 0.62))
				var well := [pa + Vector3(0, 0, za), pb + Vector3(0, 0, zb), pb + inner, pa + inner]
				if side > 0.0:
					well.reverse()
				kit.corners("car_dark", well[0], well[1], well[2], well[3])
	kit.box("car_dark", Vector3(0, get_bottom(0) + 0.0, 0), Vector3(front - back - 0.5, 0.05, 1.3))


func _draw_handle(x: float, side: float) -> void:
	var at := get_side(x, 0.83, side, 0.012)
	KitShapes.pad(kit, "car_dark", at - Vector3(0, 0.004, side * 0.014), Vector3(0.165, 0.052, 0.016), Color.WHITE, 0.6, Basis.IDENTITY, 12)
	KitShapes.pad(kit, "car_chrome", at + Vector3(0, 0.006, side * 0.010), Vector3(0.19, 0.026, 0.022), Color.WHITE, 0.4, Basis.IDENTITY, 8)


## The middle of the mirror on this side. Its glass looks back.
func get_mirror(side: float) -> Vector3:
	return get_side(type.roof[-1][0] - 0.36, 0.98, side, 0.02) + Vector3(0, 0.075, side * 0.10)


## What opens together with a front door.
func _draw_door_details(side: float) -> void:
	var middle: float = type.pillars[0]
	if type.section == "soft" and type.scoop == 0.0:
		_line(middle, 0.755, get_hinge(), 0.755, side, 0.003)
	if type.engine_behind: # Only a small button, flush with the door.
		kit.box("car_dark", get_side(middle + 0.14, 0.86, side, 0.002), Vector3(0.12, 0.022, 0.012))
	else:
		_draw_handle(middle + 0.17, side)
	var mirror := get_mirror(side)
	kit.bar("car_dark", mirror + Vector3(0, -0.07, -side * 0.16), mirror + Vector3(0, -0.02, -side * 0.06), 0.022, 0.02, 6)
	var before := kit.place
	kit.place = before * Transform3D(Basis.IDENTITY, mirror)
	KitShapes.pad(kit, "car_paint" if type.section == "soft" else "carbon", Vector3(0.012, 0, 0), Vector3(0.115, 0.125, 0.205), paint, 0.55)
	# A dark frame, and the glass in it.
	KitShapes.pad(kit, "car_dark", Vector3(-0.030, 0, 0), Vector3(0.032, 0.118, 0.196), Color.WHITE, 0.35)
	kit.box("mirror", Vector3(-0.0465, 0, 0), Vector3(0.001, 0.090, 0.165))
	kit.box("plain", Vector3(0.052, 0.004, side * 0.062), Vector3(0.03, 0.012, 0.07), Color(0.95, 0.42, 0.05))
	kit.place = before


## The open back of a pickup truck.
func _draw_bed() -> void:
	var from := back + 0.07
	var to: float = type.roof[0][0] - 0.03
	var floor_y := 0.72
	var top := get_height(-1.9) - 0.005
	var liner := Color(0.10, 0.10, 0.11)
	var middle := Vector3((from + to) / 2.0, floor_y, 0.0)
	kit.box("plain", middle, Vector3(to - from, 0.04, 1.42), liner)
	for i in 9: # Ribs, so the load does not slide.
		kit.box("plain", middle + Vector3(0, 0.026, -0.60 + i * 0.15), Vector3(to - from, 0.014, 0.05), liner.lightened(0.06))
	for side: float in [1.0, -1.0]:
		kit.box("plain", Vector3(middle.x, (floor_y + top) / 2.0, side * 0.72), Vector3(to - from, top - floor_y, 0.03), liner)
		kit.box("car_dark", Vector3(middle.x, top + 0.02, side * 0.755), Vector3(to - from + 0.02, 0.035, 0.11))
		kit.box("plain", Vector3(-type.axle, floor_y + 0.11, side * 0.62), Vector3(0.84, 0.20, 0.20), liner)
		for x: float in [from + 0.14, to - 0.14]:
			kit.bar("car_chrome", Vector3(x, top - 0.10, side * 0.705), Vector3(x + 0.06, top - 0.10, side * 0.69), 0.008, 0.008, 6)
	kit.box("plain", Vector3(to, (floor_y + top) / 2.0, 0), Vector3(0.03, top - floor_y, 1.44), liner)


## How wide the body is at this height.
func _width_at(point: Vector3) -> float:
	var up := clampf(inverse_lerp(get_bottom(point.x), get_height(point.x), point.y), 0.0, 0.99)
	return absf(get_side(point.x, up, 1.0).z)


## A thin dark line on the side of the body.
func _line(x1: float, up1: float, x2: float, up2: float, side: float, thickness := 0.0055) -> void:
	var steps := 9
	var last := get_side(x1, up1, side)
	for i in range(1, steps + 1):
		var next := get_side(lerpf(x1, x2, i / float(steps)), lerpf(up1, up2, i / float(steps)), side)
		kit.bar("car_dark", last, next, thickness, thickness, 4, Color.WHITE, false)
		last = next


## Reads a line at any spot, with smooth curves between its points (Catmull-Rom).
static func _read(line: Array, x: float) -> float:
	if x <= line[0][0]:
		return line[0][1]
	for i in line.size() - 1:
		if x <= line[i + 1][0]:
			var part := inverse_lerp(line[i][0], line[i + 1][0], x)
			var before: float = line[maxi(i - 1, 0)][1]
			var after: float = line[mini(i + 2, line.size() - 1)][1]
			return lerpf(lerpf(line[i][1], line[i + 1][1], part), cubic_interpolate(line[i][1], line[i + 1][1], before, after, part), 0.7)
	return line[-1][1]


## One wheel: tire, brake disc, and a rim. Its middle is at "center" and "side" says which
## way is out. "rim_style" is a type's "rim", and "wide" how wide the tire is.
static func draw_wheel(kit: MeshKit, center: Vector3, side: float, radius: float, is_close := true, rim_style := "twin", wide := 1.0) -> void:
	var out := Vector3.BACK * side
	var rim := radius * (0.69 if rim_style == "twin" else 0.76)
	var sides := 32 if is_close else 10
	var thick := 0.11 * wide
	kit.bar("car_dark", center - out * thick, center + out * 0.085, radius, radius, sides, Color.WHITE, false)
	kit.bar("car_dark", center + out * 0.085, center + out * 0.115, radius, radius * 0.94, sides, Color.WHITE, false)
	kit.bar("car_dark", center + out * 0.115, center + out * 0.105, radius * 0.94, rim, sides, Color.WHITE, false)
	kit.bar("car_dark", center - out * thick, center - out * (thick - 0.02), radius, 0.0, sides, Color.WHITE, false)
	if not is_close:
		kit.bar("car_chrome", center, center + out * 0.10, rim, rim * 0.9, 8)
		return
	var metal := "car_chrome" if rim_style in ["twin", "five"] else "gunmetal"
	# The rim is a bowl. You can see the brake disc between the spokes.
	for i in sides:
		var a := Vector3.UP.rotated(Vector3.BACK, TAU * i / sides) * rim
		var b := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / sides) * rim
		var ring := [center + a + out * 0.108, center + b + out * 0.108, center + b * 0.94 + out * 0.0, center + a * 0.94 + out * 0.0]
		if side > 0.0:
			ring.reverse()
		kit.corners(metal, ring[0], ring[1], ring[2], ring[3])
	kit.bar("car_dark", center - out * 0.02, center - out * 0.005, rim, rim, sides)
	kit.bar("metal", center, center + out * 0.018, rim * 0.80, rim * 0.80, sides, Color(0.45, 0.45, 0.47))
	kit.bar("car_dark", center + out * 0.017, center + out * 0.030, rim * 0.40, rim * 0.38, 16)
	if rim_style != "twin":
		for i in 24: # Holes in the disc, to keep it cool.
			var hole := Vector3.UP.rotated(Vector3.BACK, TAU * i / 24.0) * rim * (0.56 if i % 2 else 0.69)
			kit.bar("car_dark", center + hole + out * 0.0185, center + hole + out * 0.0192, 0.006, 0.006, 5)
	# The brake that grips the disc.
	var caliper: Color = {"ten": Color(0.95, 0.72, 0.02), "blades": Color(0.85, 0.05, 0.03)}.get(rim_style, Color(0.55, 0.10, 0.08))
	KitShapes.pad(kit, "painted_metal", center + Vector3(rim * 0.66, 0, 0) + out * 0.030, Vector3(0.085, 0.19, 0.05), caliper, 0.4, Basis.IDENTITY, 8)
	var count: int = {"twin": 5, "five": 5, "ten": 10, "blades": 5}[rim_style]
	for i in count:
		var angle := TAU * i / count
		match rim_style:
			"five": # Five fat spokes, like an old racing wheel.
				_add_spoke(kit, metal, center, out, angle, 0.0, rim, 0.055, 0.040)
			"blades": # Five pairs that fork toward the rim.
				for split: float in [-0.20, 0.20]:
					_add_spoke(kit, metal, center, out, angle, split, rim, 0.030, 0.020)
			"ten":
				_add_spoke(kit, metal, center, out, angle, 0.0, rim, 0.022, 0.014)
			_:
				for split: float in [-0.13, 0.13]:
					_add_spoke(kit, metal, center, out, angle, split, rim, 0.026, 0.019)
		if i < 5:
			var bolt := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 0.5) / 5.0) * 0.035
			kit.bar("car_dark", center + bolt + out * 0.09, center + bolt + out * 0.108, 0.008, 0.008, 5)
	kit.bar(metal, center + out * 0.07, center + out * 0.100, 0.066, 0.052, 16)
	kit.bar("car_chrome", center + out * 0.10, center + out * 0.106, 0.026, 0.022, 12)


## A flat spoke with a raised middle. "split" turns its outer end around the wheel.
static func _add_spoke(kit: MeshKit, metal: String, center: Vector3, out: Vector3, angle: float, split: float, rim: float, inner: float, outer: float) -> void:
	var from := Vector3.UP.rotated(Vector3.BACK, angle + split * 0.45) * 0.045
	var to := Vector3.UP.rotated(Vector3.BACK, angle + split) * rim * 0.975
	var across := (to - from).normalized().cross(out)
	var ridge_from := center + from + out * 0.098
	var ridge_to := center + to + out * 0.104
	for way: float in [1.0, -1.0]:
		var edge_from := center + from + across * inner * way + out * 0.080
		var edge_to := center + to + across * outer * way + out * 0.092
		var flat := [ridge_from, ridge_to, edge_to, edge_from]
		var wall := [edge_from, edge_to, edge_to - out * 0.035, edge_from - out * 0.035]
		for face: Array in [flat, wall]:
			var normal: Vector3 = (face[3] - face[0]).cross(face[1] - face[0])
			if normal.dot(out if face == flat else across * way) < 0.0:
				face.reverse()
			kit.corners(metal, face[0], face[1], face[2], face[3])
