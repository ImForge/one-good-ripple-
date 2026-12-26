class_name CarShape
## Draws cars as smooth curved sheets, the way real ones are pressed from metal.
##
## A car is described by a few lines: how high, how wide and how low it is at some
## points from back to front. We sweep a cross-section along those lines. One recipe
## then gives us a sedan, an SUV, a hatchback and a van. The front is +X.

## Every line is a list of points: x = how far to the front, y = the value there.
const TYPES := {
	sedan = {
		top = [[-2.32, 0.80], [-2.20, 0.97], [-1.75, 1.01], [-0.6, 0.99], [1.0, 0.97], [1.6, 0.90], [2.08, 0.80], [2.30, 0.68]],
		roof = [[-1.95, 0.99], [-1.60, 1.16], [-1.10, 1.40], [-0.6, 1.47], [-0.1, 1.47], [0.25, 1.40], [0.68, 1.18], [1.08, 0.95]],
		pillars = [-0.36, -1.24], wheel = 0.33, axle = 1.42, seat_lift = 0.0,
	},
	hatchback = {
		top = [[-2.02, 0.80], [-1.95, 0.98], [-1.6, 1.03], [-0.6, 1.02], [1.0, 1.00], [1.55, 0.93], [1.95, 0.82], [2.12, 0.70]],
		roof = [[-2.02, 0.96], [-1.88, 1.18], [-1.60, 1.42], [-0.8, 1.53], [-0.1, 1.53], [0.28, 1.45], [0.72, 1.22], [1.12, 0.98]],
		pillars = [-0.36, -1.30], wheel = 0.32, axle = 1.30, seat_lift = 0.03,
	},
	suv = {
		top = [[-2.30, 0.92], [-2.24, 1.10], [-1.8, 1.15], [-0.6, 1.14], [1.0, 1.12], [1.65, 1.07], [2.10, 0.97], [2.28, 0.80]],
		roof = [[-2.28, 1.08], [-2.16, 1.34], [-1.98, 1.60], [-1.2, 1.72], [-0.1, 1.72], [0.32, 1.63], [0.74, 1.38], [1.14, 1.10]],
		pillars = [-0.36, -1.32], wheel = 0.37, axle = 1.42, seat_lift = 0.16,
	},
	van = {
		top = [[-2.50, 0.95], [-2.46, 1.12], [-1.9, 1.15], [-0.6, 1.15], [1.2, 1.12], [1.85, 1.04], [2.25, 0.92], [2.42, 0.76]],
		roof = [[-2.50, 1.10], [-2.46, 1.70], [-2.36, 2.02], [-1.4, 2.10], [0.1, 2.08], [0.55, 1.94], [0.98, 1.56], [1.42, 1.10]],
		pillars = [-0.36, -0.40], wheel = 0.36, axle = 1.55, seat_lift = 0.18, no_back_windows = true,
	},
}
## The cross-section, from the sill up over the shoulder to the middle:
## [part of the half width, part of the height].
const SIDE: Array[Vector2] = [
	Vector2(0.86, 0.0), Vector2(0.93, 0.05), Vector2(0.965, 0.14), Vector2(0.985, 0.25), Vector2(0.995, 0.36),
	Vector2(1.0, 0.47), Vector2(1.0, 0.58), Vector2(0.995, 0.68), Vector2(0.975, 0.755), Vector2(0.972, 0.84),
	Vector2(0.95, 0.91), Vector2(0.90, 0.965), Vector2(0.80, 1.0), Vector2(0.55, 1.03), Vector2(0.28, 1.045), Vector2(0.0, 1.05),
]
const FAR_SIDE: Array[int] = [0, 2, 5, 8, 10, 12, 15] ## Which of those points a far-away car keeps.
const LIGHTS_LOW := 0.60
const LIGHTS_HIGH := 0.86

var type: Dictionary
var front: float
var back: float
var kit: MeshKit
var paint: Color
## 0 draws everything. 1 leaves the two front doors out, and 2 draws just one of them:
## the one on "door_side" (-1 is the driver's).
var doors := 0
var door_side := -1.0


static func get_type_names() -> Array:
	return TYPES.keys()


func _init(new_kit: MeshKit, type_name: String, color: Color) -> void:
	kit = new_kit
	type = TYPES[type_name]
	paint = color
	front = type.top[-1][0]
	back = type.top[0][0]


## Everything but the wheels. "see_through" is for the car you are driving.
func draw_body(see_through: bool, is_close := true) -> void:
	_draw_hull(see_through, is_close)
	_draw_cabin("clear_glass" if see_through else "car_glass", is_close)
	if doors < 2:
		_draw_ends(is_close)
	if is_close:
		_draw_details()


## The front edge of the front doors, where the hinges are.
func get_hinge() -> float:
	return type.roof[-1][0] - 0.30


## Should this piece of metal be drawn now?
func _is_wanted(x: float, side: float, is_low_enough: bool) -> bool:
	if doors == 0:
		return true
	var is_door: bool = is_low_enough and x > type.pillars[0] and x < get_hinge()
	return is_door and side == door_side if doors == 2 else not is_door


func get_height(x: float) -> float:
	return _read(type.top, x)


func get_bottom(x: float) -> float:
	var low: float = type.wheel - 0.12
	var to_front := smoothstep(front - 0.45, front, x) * 0.13
	var to_back := smoothstep(back + 0.55, back, x) * 0.20
	return low + to_front + to_back


func get_width(x: float) -> float:
	var to_front := smoothstep(front - 0.95, front + 0.10, x)
	var to_back := smoothstep(back + 0.70, back - 0.10, x)
	return 0.92 - to_front * to_front * 0.24 - to_back * to_back * 0.17


## A point on the outside of the body. "up" goes from 0 (sill) to 1 (shoulder).
func get_side(x: float, up: float, side: float, out := 0.0) -> Vector3:
	for i in SIDE.size() - 1:
		if up <= SIDE[i + 1].y:
			var part := SIDE[i].lerp(SIDE[i + 1], inverse_lerp(SIDE[i].y, SIDE[i + 1].y, up))
			return Vector3(x, lerpf(get_bottom(x), get_height(x), part.y), side * (get_width(x) * part.x + out))
	return Vector3(x, get_height(x), 0.0)


# ---------- The painted body ----------

func _draw_hull(see_through: bool, is_close: bool) -> void:
	var xs := _get_slices(is_close)
	var half: Array[Vector2] = []
	for i in SIDE.size():
		if is_close or i in FAR_SIDE:
			half.append(SIDE[i])
	var across := half.size() * 2 - 1
	var rows: Array[PackedVector3Array] = []
	var arch: float = type.wheel + 0.065
	for x in xs:
		var row := PackedVector3Array()
		for k in across:
			var part := half[k if k < half.size() else across - 1 - k]
			var side := 1.0 if k < half.size() else -1.0
			var point := Vector3(x, lerpf(get_bottom(x), get_height(x), part.y), side * get_width(x) * part.x)
			if is_close and part.y < 0.9:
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
	kit.sheet(rows, func(i: int, k: int) -> Array:
		var x := (xs[i] + xs[i + 1]) / 2.0
		var low := k if k < half.size() - 1 else across - 2 - k
		var up := (half[low].y + half[low + 1].y) / 2.0
		if not _is_wanted(x, 1.0 if k < half.size() - 1 else -1.0, up > 0.10 and up < 1.0):
			return []
		if is_close:
			for corner: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1)]:
				var point := rows[corner.x][corner.y]
				for axle: float in [type.axle, -type.axle]:
					if Vector2(point.x - axle, point.y - type.wheel).length() < arch - 0.05:
						return []
		if see_through and up > 1.0 and x > cabin_back and x < cabin_front:
			return [] # Open, so you can look inside.
		if up > LIGHTS_LOW and up < LIGHTS_HIGH:
			if x > front - 0.26:
				return ["headlight", Color.WHITE]
			if x < back + 0.20:
				return ["car_red", Color.WHITE]
		if up < 0.10:
			return ["car_dark", Color.WHITE]
		return ["car_paint", paint])


## Closer together where the shape bends: at both ends and around the wheels.
func _get_slices(is_close: bool) -> PackedFloat32Array:
	var xs := PackedFloat32Array()
	if not is_close:
		for part: float in [0.0, 0.03, 0.11, 0.30, 0.5, 0.72, 0.88, 0.96, 1.0]:
			xs.append(lerpf(back, front, part))
		return xs
	var marks := [back, back + 0.03, back + 0.09, back + 0.20, front - 0.26, front - 0.17, front - 0.09, front - 0.035, front, type.pillars[0], get_hinge()]
	for axle: float in [type.axle, -type.axle]:
		for i in range(-9, 10):
			marks.append(axle + i * 0.052)
	for i in 9:
		marks.append(lerpf(-type.axle + 0.52, type.axle - 0.52, i / 8.0))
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
	for i in (17 if is_close else 6):
		marks.append(lerpf(last, first, i / (16.0 if is_close else 5.0)))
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
			var z := lerpf(0.845, 0.61, pow(lean, 1.35)) * get_width(x) / 0.92
			row.append(Vector3(x, y, side * lerpf(z, 0.0, step.y)))
		rows.append(row)

	var no_back: bool = type.get("no_back_windows", false)
	kit.sheet(rows, func(i: int, k: int) -> Array:
		var x := (xs[i] + xs[i + 1]) / 2.0
		var step := k if k < steps.size() - 1 else across - 2 - k
		if not _is_wanted(x, 1.0 if k < steps.size() - 1 else -1.0, step <= 2):
			return []
		if step >= 6: # The top.
			if x > windshield and x < first - 0.05:
				return [glass, Color.WHITE]
			if x < back_glass and x > last + 0.04 and not no_back:
				return [glass, Color.WHITE]
			return ["car_paint", paint]
		var is_pillar := absf(x - middle) < 0.045 or absf(x - rear) < 0.05
		var is_window := step in [1, 2] and not is_pillar and x > last + 0.22 and x < first - 0.10
		if no_back and x < middle:
			is_window = false
		if is_window:
			return [glass, Color.WHITE]
		if is_pillar and step in [1, 2] and not no_back:
			return ["car_dark", Color.WHITE]
		return ["car_paint", paint])

	if is_close and doors < 2:
		# A light ceiling inside, and chrome along the bottom of the windows.
		var ceiling: Array[PackedVector3Array] = []
		for i in xs.size():
			if xs[i] >= back_glass and xs[i] <= windshield:
				var row := rows[i].duplicate()
				for k in row.size():
					row[k] = row[k] * Vector3(1, 1, 0.985) + Vector3.DOWN * 0.02
				ceiling.append(row.slice(5, across - 5))
		for row in ceiling:
			row.reverse()
		kit.sheet(ceiling, func(_i: int, _k: int) -> Array: return ["plain", Color(0.62, 0.61, 0.58)])
	if is_close:
		for side: float in [1.0, -1.0]:
			var from := last + 0.25
			for i in 24:
				var a := lerpf(from, first - 0.08, i / 24.0)
				var b := lerpf(from, first - 0.08, (i + 1) / 24.0)
				if not _is_wanted((a + b) / 2.0, side, true):
					continue
				kit.bar("car_chrome", get_side(a, 0.985, side, -0.045) + Vector3.UP * 0.008, get_side(b, 0.985, side, -0.045) + Vector3.UP * 0.008, 0.010, 0.010, 5, Color.WHITE, false)


# ---------- Front and back ----------

func _draw_ends(is_close: bool) -> void:
	for end: float in [front, back]:
		var to := signf(end)
		var low := get_bottom(end)
		var high := get_height(end)
		var wide := get_width(end)
		var last := Vector3.ZERO
		var middle := Vector3(end, lerpf(low, high, 0.5), 0)
		var points := PackedVector3Array()
		for k in SIDE.size() * 2 - 1:
			var part := SIDE[k if k < SIDE.size() else SIDE.size() * 2 - 2 - k]
			points.append(Vector3(end, lerpf(low, high, part.y), (1.0 if k < SIDE.size() else -1.0) * wide * part.x))
		points.append(points[0])
		for k in points.size() - 1:
			last = points[k]
			var next := points[k + 1]
			var is_right_way := (next - middle).cross(last - middle).x * to > 0.0
			for vertex: Vector3 in ([middle, last, next] if is_right_way else [middle, next, last]):
				kit.add_vertex("car_paint", vertex, Vector3.RIGHT * to, paint)
	var nose := get_height(front)
	var chin := get_bottom(front)
	var width := get_width(front)
	# The grille, with thin bars, between the headlights.
	kit.box("car_dark", Vector3(front - 0.01, lerpf(chin, nose, 0.70), 0), Vector3(0.05, 0.15, width * 1.05))
	kit.box("car_dark", Vector3(front - 0.01, lerpf(chin, nose, 0.20), 0), Vector3(0.05, 0.12, width * 1.5))
	for side: float in [1.0, -1.0]:
		kit.box("headlight", Vector3(front - 0.005, lerpf(chin, nose, 0.73), side * width * 0.80), Vector3(0.04, 0.12, width * 0.36))
		kit.box("car_red", Vector3(back + 0.005, lerpf(get_bottom(back), get_height(back), 0.73), side * get_width(back) * 0.80), Vector3(0.04, 0.13, get_width(back) * 0.34))
	for end: float in [front + 0.02, back - 0.02]:
		var y := lerpf(chin, nose, 0.42) if end > 0.0 else lerpf(get_bottom(back), get_height(back), 0.62)
		kit.box("plain", Vector3(end, y, 0), Vector3(0.02, 0.15, 0.31), Color(0.93, 0.78, 0.30))
		if is_close:
			for i in 7: # The numbers on the plate.
				if i != 3:
					kit.box("plain", Vector3(end + signf(end) * 0.011, y - 0.005, (i - 3) * 0.036), Vector3(0.004, 0.062, 0.022), Color(0.06, 0.08, 0.22))


func _draw_details() -> void:
	for side: float in [1.0, -1.0]:
		if doors == 0 or (doors == 2 and side == door_side):
			_draw_door_details(side)
	if doors == 2:
		return
	var nose := get_height(front)
	var chin := get_bottom(front)
	var width := get_width(front)
	for i in 5:
		kit.box("car_chrome", Vector3(front + 0.018, lerpf(chin, nose, 0.70) - 0.06 + i * 0.03, 0), Vector3(0.012, 0.008, width * 1.03))
	kit.bar("car_chrome", Vector3(front + 0.015, lerpf(chin, nose, 0.70), 0), Vector3(front + 0.035, lerpf(chin, nose, 0.70), 0), 0.05, 0.045, 16)
	kit.box("car_dark", Vector3(back - 0.005, get_bottom(back) + 0.07, 0), Vector3(0.05, 0.10, get_width(back) * 1.5))
	kit.box("car_red", Vector3(type.roof[1][0] + 0.02, _read(type.roof, type.roof[1][0]) + 0.012, 0), Vector3(0.03, 0.02, 0.36))

	var first: float = type.roof[-1][0]
	var middle: float = type.pillars[0]
	var rear: float = type.pillars[1]
	for side: float in [1.0, -1.0]:
		# The gaps around the doors, following the curve of the side.
		var gaps: Array[float] = [first - 0.30, middle, rear - 0.06]
		if type.get("no_back_windows", false):
			gaps = [first - 0.30, middle, -1.45]
		for x in gaps:
			_line(x, 0.10, x, 0.97, side)
		_line(gaps[2], 0.10, gaps[0], 0.10, side)
		# The fuel cap, the crease and the door handles.
		_line(back + 0.30, 0.755, middle, 0.755, side, 0.003)
		_line(get_hinge(), 0.755, front - 0.32, 0.755, side, 0.003)
		_draw_handle(rear + 0.10, side)
		var cap := get_side(back + 0.62, 0.80, side, 0.001)
		if side > 0.0:
			for i in 12:
				var a := TAU * i / 12.0
				var b := TAU * (i + 1) / 12.0
				kit.bar("car_dark", cap + Vector3(cos(a), sin(a), 0) * 0.075, cap + Vector3(cos(b), sin(b), 0) * 0.075, 0.003, 0.003, 4, Color.WHITE, false)
		# A wiper, turn signals and an exhaust.
		var wiper := Vector3(first - 0.02, get_height(first) + 0.012, side * 0.40)
		kit.bar("car_dark", wiper, wiper + Vector3(-0.12, 0.10, -side * 0.34), 0.008, 0.006, 4)
		kit.box("plain", get_side(front - 0.14, 0.52, side, 0.0), Vector3(0.10, 0.03, 0.02), Color(0.95, 0.42, 0.05))
		kit.bar("car_chrome", Vector3(back - 0.03, get_bottom(back) + 0.03, side * 0.42), Vector3(back + 0.2, get_bottom(back) + 0.03, side * 0.42), 0.036, 0.036, 10)
		kit.bar("headlight", Vector3(front + 0.0, lerpf(chin, nose, 0.20), side * width * 0.70), Vector3(front + 0.025, lerpf(chin, nose, 0.20), side * width * 0.70), 0.045, 0.045, 12)
		# Inside each headlight: two round lamps.
		for k in 2:
			var lamp := Vector3(front + 0.012, lerpf(chin, nose, 0.73), side * width * (0.72 + 0.17 * k))
			kit.bar("car_chrome", lamp, lamp + Vector3(0.008, 0, 0), 0.048, 0.046, 14)
			kit.bar("lamp_glow", lamp + Vector3(0.006, 0, 0), lamp + Vector3(0.012, 0, 0), 0.030, 0.030, 12, Color(0.8, 0.86, 1.0))
		# Dark wells over the wheels, and a lip around each opening.
		for axle: float in [type.axle, -type.axle]:
			var arch: float = type.wheel + 0.065
			for i in 14:
				var a := lerpf(-0.30, PI + 0.30, i / 14.0)
				var b := lerpf(-0.30, PI + 0.30, (i + 1) / 14.0)
				var pa := Vector3(axle + cos(a) * arch, type.wheel + sin(a) * arch, 0)
				var pb := Vector3(axle + cos(b) * arch, type.wheel + sin(b) * arch, 0)
				var za := _width_at(pa) * side
				var zb := _width_at(pb) * side
				kit.bar("car_paint", pa + Vector3(0, 0, za - side * 0.004), pb + Vector3(0, 0, zb - side * 0.004), 0.013, 0.013, 5, paint, false)
				var inner := Vector3(0, 0, side * 0.45)
				var well := [pa + Vector3(0, 0, za), pb + Vector3(0, 0, zb), pb + inner, pa + inner]
				if side > 0.0:
					well.reverse()
				kit.corners("car_dark", well[0], well[1], well[2], well[3])
	kit.box("car_dark", Vector3(0, get_bottom(0) + 0.0, 0), Vector3(front - back - 0.5, 0.05, 1.3))


func _draw_handle(x: float, side: float) -> void:
	var at := get_side(x, 0.83, side, 0.012)
	kit.box("car_dark", at - Vector3(0, 0.004, side * 0.012), Vector3(0.17, 0.05, 0.012))
	kit.box("car_chrome", at + Vector3(0, 0.006, side * 0.012), Vector3(0.19, 0.022, 0.018))


## The middle of the mirror on this side. Its glass looks back.
func get_mirror(side: float) -> Vector3:
	return get_side(type.roof[-1][0] - 0.36, 0.98, side, 0.02) + Vector3(0, 0.075, side * 0.10)


## What opens together with a front door.
func _draw_door_details(side: float) -> void:
	var middle: float = type.pillars[0]
	_line(middle, 0.755, get_hinge(), 0.755, side, 0.003)
	_draw_handle(middle + 0.17, side)
	var mirror := get_mirror(side)
	kit.bar("car_dark", mirror + Vector3(0, -0.07, -side * 0.16), mirror + Vector3(0, -0.02, -side * 0.06), 0.022, 0.02, 6)
	var before := kit.place
	kit.place = before * Transform3D(Basis(Vector3.UP, PI / 2.0), mirror)
	kit.skin("car_paint", [[Vector3(0, 0, -0.045), 0.10, 0.065], [Vector3(0, 0, 0.02), 0.10, 0.065], [Vector3(0, 0, 0.06), 0.075, 0.045], [Vector3(0, 0, 0.075), 0.0, 0.0]], 14, paint)
	kit.place = kit.place * Transform3D(Basis.from_scale(Vector3(1.55, 1.0, 1.0)), Vector3.ZERO)
	kit.bar("mirror", Vector3(0, 0, -0.045), Vector3(0, 0, -0.047), 0.058, 0.058, 20)
	kit.place = before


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


## One wheel: tire with tread, brake disc, and a rim with five spokes. Its middle is
## at "center" and "side" says which way is out.
static func draw_wheel(kit: MeshKit, center: Vector3, side: float, radius: float, is_close := true) -> void:
	var out := Vector3.BACK * side
	var rim := radius * 0.69
	var sides := 24 if is_close else 10
	kit.bar("car_dark", center - out * 0.11, center + out * 0.085, radius, radius, sides, Color.WHITE, false)
	kit.bar("car_dark", center + out * 0.085, center + out * 0.115, radius, radius * 0.92, sides, Color.WHITE, false)
	kit.bar("car_dark", center + out * 0.115, center + out * 0.105, radius * 0.92, rim, sides, Color.WHITE, false)
	kit.bar("car_dark", center - out * 0.11, center - out * 0.09, radius, 0.0, sides, Color.WHITE, false)
	if not is_close:
		kit.bar("car_chrome", center, center + out * 0.10, rim, rim * 0.9, 8)
		return
	# The rim is a bowl. You can see the brake disc between the spokes.
	for i in sides:
		var a := Vector3.UP.rotated(Vector3.BACK, TAU * i / sides) * rim
		var b := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / sides) * rim
		var ring := [center + a + out * 0.105, center + b + out * 0.105, center + b * 0.96 + out * 0.0, center + a * 0.96 + out * 0.0]
		if side > 0.0:
			ring.reverse()
		kit.corners("car_chrome", ring[0], ring[1], ring[2], ring[3])
	kit.bar("car_dark", center - out * 0.02, center - out * 0.005, rim, rim, sides)
	kit.bar("metal", center, center + out * 0.018, rim * 0.78, rim * 0.78, sides, Color(0.45, 0.45, 0.47))
	kit.box("plain", center + Vector3(rim * 0.62, 0, 0) + out * 0.025, Vector3(0.09, 0.13, 0.05), Color(0.55, 0.10, 0.08))
	for i in 5:
		for split: float in [-0.13, 0.13]:
			var turn := Vector3.UP.rotated(Vector3.BACK, TAU * i / 5.0 + split)
			var inner := Vector3.UP.rotated(Vector3.BACK, TAU * i / 5.0 + split * 0.5) * 0.045
			kit.bar("car_chrome", center + out * 0.088 + inner, center + out * 0.092 + turn * rim * 0.97, 0.017, 0.013, 6, Color.WHITE, false)
		var bolt := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 0.5) / 5.0) * 0.035
		kit.bar("car_dark", center + bolt + out * 0.09, center + bolt + out * 0.108, 0.008, 0.008, 5)
	kit.bar("car_chrome", center + out * 0.07, center + out * 0.102, 0.06, 0.05, 14)
