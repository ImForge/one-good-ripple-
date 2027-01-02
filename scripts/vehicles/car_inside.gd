class_name CarInside
## The inside of every car: seats, dashboard, doors, console, pedals and steering wheel.
##
## Everything is measured from the ground below a normal car, with the front at +X and the
## driver at -Z. Higher cars lift all of it by their "seat_lift". The colors and materials
## of each type are in LOOKS, so a van feels like work and a supercar like a cockpit.
## car_screen.gd draws the two screens that light up in the dashboard.

## seat: the sides of the seats.  insert: their middle.  dash and lower: the dashboard.
## trim: the strip across it [material, color].  stitch: the thread.  glow: the light line.
const LOOKS := {
	sedan = {seat = Color(0.42, 0.25, 0.15), insert = Color(0.50, 0.31, 0.19), dash = Color(0.085, 0.08, 0.08), lower = Color(0.34, 0.20, 0.12), trim = ["varnish", Color(0.34, 0.17, 0.07)], stitch = Color(0.85, 0.70, 0.50), glow = Color(1.0, 0.72, 0.38), lining = Color(0.66, 0.63, 0.58), carpet = Color(0.10, 0.09, 0.085)},
	hatchback = {seat = Color(0.17, 0.18, 0.20), insert = Color(0.36, 0.39, 0.42), dash = Color(0.10, 0.105, 0.11), lower = Color(0.19, 0.20, 0.22), trim = ["gunmetal", Color(0.62, 0.80, 0.80)], stitch = Color(0.25, 0.78, 0.74), glow = Color(0.30, 0.95, 0.90), lining = Color(0.56, 0.57, 0.58), carpet = Color(0.085, 0.09, 0.10), is_cloth = true},
	suv = {seat = Color(0.70, 0.65, 0.56), insert = Color(0.76, 0.71, 0.62), dash = Color(0.13, 0.10, 0.085), lower = Color(0.62, 0.57, 0.49), trim = ["varnish", Color(0.20, 0.13, 0.09)], stitch = Color(0.38, 0.28, 0.20), glow = Color(1.0, 0.85, 0.62), lining = Color(0.72, 0.69, 0.63), carpet = Color(0.16, 0.14, 0.12)},
	van = {seat = Color(0.15, 0.16, 0.18), insert = Color(0.24, 0.27, 0.33), dash = Color(0.15, 0.155, 0.16), lower = Color(0.20, 0.205, 0.21), trim = ["plain", Color(0.30, 0.31, 0.32)], stitch = Color(0.45, 0.50, 0.58), glow = Color(0.6, 0.7, 0.9), lining = Color(0.58, 0.58, 0.57), carpet = Color(0.11, 0.11, 0.115), is_cloth = true},
	pickup = {seat = Color(0.20, 0.13, 0.09), insert = Color(0.44, 0.28, 0.17), dash = Color(0.11, 0.095, 0.085), lower = Color(0.28, 0.19, 0.13), trim = ["gunmetal", Color(0.75, 0.75, 0.75)], stitch = Color(0.88, 0.72, 0.48), glow = Color(1.0, 0.62, 0.28), lining = Color(0.55, 0.52, 0.48), carpet = Color(0.10, 0.09, 0.08)},
	muscle = {seat = Color(0.055, 0.055, 0.06), insert = Color(0.50, 0.05, 0.04), dash = Color(0.065, 0.065, 0.07), lower = Color(0.09, 0.09, 0.095), trim = ["car_chrome", Color.WHITE], stitch = Color(0.80, 0.10, 0.08), glow = Color(1.0, 0.16, 0.10), lining = Color(0.11, 0.11, 0.12), carpet = Color(0.06, 0.06, 0.065), is_sporty = true},
	gt = {seat = Color(0.62, 0.42, 0.25), insert = Color(0.69, 0.48, 0.30), dash = Color(0.055, 0.075, 0.065), lower = Color(0.58, 0.39, 0.23), trim = ["carbon", Color.WHITE], stitch = Color(0.90, 0.82, 0.68), glow = Color(1.0, 0.78, 0.45), lining = Color(0.10, 0.10, 0.10), carpet = Color(0.07, 0.065, 0.06), is_sporty = true},
	supercar = {seat = Color(0.045, 0.045, 0.05), insert = Color(0.10, 0.10, 0.11), dash = Color(0.045, 0.045, 0.05), lower = Color(0.075, 0.075, 0.08), trim = ["carbon", Color.WHITE], stitch = Color(1.0, 0.38, 0.04), glow = Color(1.0, 0.36, 0.05), lining = Color(0.055, 0.055, 0.06), carpet = Color(0.04, 0.04, 0.045), is_sporty = true, is_racer = true},
	hypercar = {seat = Color(0.055, 0.065, 0.10), insert = Color(0.60, 0.62, 0.66), dash = Color(0.05, 0.055, 0.075), lower = Color(0.09, 0.11, 0.20), trim = ["carbon", Color.WHITE], stitch = Color(0.35, 0.62, 1.0), glow = Color(0.20, 0.55, 1.0), lining = Color(0.06, 0.065, 0.08), carpet = Color(0.045, 0.05, 0.06), is_sporty = true, is_racer = true},
}
## The screens in the dashboard: behind the wheel, and in the middle. [middle, size, tilt]
const CLUSTER := [Vector3(0.580, 0.888, -0.38), Vector2(0.300, 0.115), 0.34]
const TABLET := [Vector3(0.548, 0.905, 0.0), Vector2(0.270, 0.155), 0.20]
const DARK := Color(0.045, 0.045, 0.05)

## Across a seat: [part of its half width, how far that spot sticks out].
const SEAT_CURVE: Array[Vector2] = [
	Vector2(-1.02, -0.11), Vector2(-1.13, -0.03), Vector2(-1.08, 0.7), Vector2(-0.93, 1.0), Vector2(-0.76, 0.55), Vector2(-0.64, 0.05),
	Vector2(-0.40, -0.03), Vector2(0.0, 0.0), Vector2(0.40, -0.03),
	Vector2(0.64, 0.05), Vector2(0.76, 0.55), Vector2(0.93, 1.0), Vector2(1.08, 0.7), Vector2(1.13, -0.03), Vector2(1.02, -0.11),
]


static func get_look(type: String) -> Dictionary:
	return LOOKS.get(type, LOOKS.sedan)


## "is_live" is the car you drive. It has more detail, and its doors, its steering wheel and
## its screens are parts of their own.
static func draw(kit: MeshKit, shape: CarShape, is_live: bool) -> void:
	var look := get_look(shape.name)
	var lift: float = shape.type.seat_lift
	var skin := "fabric" if look.has("is_cloth") else "leather"
	kit.block("carpet", Vector3(-0.15, 0.25, 0.0), Vector3(2.5 if shape.type.back_seats else 1.7, 0.03, 1.60), look.carpet)
	if is_live:
		for z: float in [0.40, -0.40]: # Mats with a stitched edge.
			KitShapes.pad(kit, "carpet", Vector3(0.42, 0.285, z), Vector3(0.58, 0.020, 0.44), (look.carpet as Color).lightened(0.05), 0.15)
			KitShapes.tube(kit, skin, _rectangle(Vector3(0.42, 0.293, z), 0.28, 0.21), 0.006, look.stitch, 4, true)
	for z: float in [0.38, -0.38]:
		_draw_seat(kit, look, skin, Vector3(0, 0, z), is_live)
		if not is_live:
			draw_door_panel(kit, shape, signf(z), shape.type.pillars[0] + 0.03, shape.get_hinge() - 0.02, false)
	if shape.type.back_seats:
		_draw_back_seat(kit, shape, look, skin, is_live)
	else: # A wall right behind the seats.
		var wall_x: float = -0.68 if shape.type.lid != "hatch" else -0.72
		KitShapes.pad(kit, skin if shape.type.low > 0.0 else "plain", Vector3(wall_x, 0.64, 0), Vector3(0.05, 0.82, 1.62), look.lower if shape.type.low > 0.0 else Color(0.32, 0.33, 0.34), 0.12)
		if is_live and shape.type.low > 0.0:
			for i in 9:
				KitShapes.tube(kit, skin, PackedVector3Array([Vector3(wall_x + 0.028, 0.35, (i - 4) * 0.17), Vector3(wall_x + 0.028, 0.98, (i - 4) * 0.17)]), 0.004, look.stitch, 4)
	_draw_sides(kit, shape, look, skin)
	_draw_dashboard(kit, shape, look, skin, is_live)
	_draw_console(kit, shape, look, skin, is_live)
	if is_live:
		_draw_small_things(kit, shape, look, skin, lift)


static func _rectangle(middle: Vector3, long: float, wide: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 20:
		var a := TAU * i / 20.0
		points.append(middle + Vector3(KitShapes._bend(cos(a), 0.3) * long, 0, KitShapes._bend(sin(a), 0.3) * wide))
	return points


# ---------- Seats ----------

static func _draw_seat(kit: MeshKit, look: Dictionary, skin: String, at: Vector3, is_live: bool) -> void:
	var is_racer: bool = look.has("is_racer")
	var is_sporty: bool = look.has("is_sporty")
	var bolster := 0.085 if is_racer else 0.068 if is_sporty else 0.046
	# From the front edge of the cushion, back to the crease, up the back, and over the top.
	# [x, y, half width, how much of the raised sides is left, which way is out]
	var cushion := [[0.155, 0.335, 0.195, 0.0], [0.185, 0.395, 0.205, 0.3], [0.150, 0.445, 0.21, 0.7], [0.05, 0.452, 0.215, 1.0], [-0.10, 0.438, 0.215, 1.0], [-0.24, 0.428, 0.21, 1.0], [-0.335, 0.440, 0.20, 0.8]]
	var top := 1.20 if is_racer else 1.03
	var rest := [[-0.290, 0.440, 0.20, 0.8], [-0.315, 0.54, 0.205, 1.0], [-0.350, 0.68, 0.212, 1.0], [-0.385, 0.84, 0.215, 1.0], [-0.415, 0.95, 0.20 if not is_racer else 0.185, 0.6]]
	if is_racer:
		rest.append([-0.432, 1.03, 0.145, 0.3])
		rest.append([-0.440, 1.12, 0.130, 0.25])
	rest.append([-0.445 if is_racer else -0.440, top, 0.165 if not is_racer else 0.105, 0.15])
	rest.append([-0.490, top + 0.022, 0.150 if not is_racer else 0.095, 0.0])
	_sweep(kit, look, skin, at, cushion, bolster, is_live)
	_sweep(kit, look, skin, at, rest, bolster, is_live)
	# The back of the seat, and the base it stands on.
	var shell := "carbon" if is_racer else skin
	KitShapes.pad(kit, shell, at + Vector3(-0.452, 0.72, 0), Vector3(0.12, 0.66, 0.43), (look.seat as Color).darkened(0.15), 0.35, Basis(Vector3.BACK, 0.20), 14)
	if is_racer:
		KitShapes.pad(kit, shell, at + Vector3(-0.505, 1.10, 0), Vector3(0.09, 0.26, 0.24), Color.WHITE, 0.4, Basis(Vector3.BACK, 0.12), 12)
	KitShapes.pad(kit, shell, at + Vector3(-0.08, 0.35, 0), Vector3(0.48, 0.13, 0.42), (look.seat as Color).darkened(0.25), 0.25, Basis.IDENTITY, 12)
	for side: float in [1.0, -1.0]:
		kit.box("gunmetal", at + Vector3(-0.08, 0.283, side * 0.15), Vector3(0.52, 0.03, 0.035))
	if not is_racer:
		KitShapes.pad(kit, skin, at + Vector3(-0.475, 1.145, 0), Vector3(0.105, 0.17, 0.26), look.seat, 0.5, Basis(Vector3.BACK, 0.12), 14)
		KitShapes.pad(kit, skin, at + Vector3(-0.425, 1.145, 0), Vector3(0.03, 0.12, 0.17), look.insert, 0.5, Basis(Vector3.BACK, 0.12), 12)
		for side: float in [1.0, -1.0]:
			kit.bar("car_chrome", at + Vector3(-0.465, 1.0, side * 0.065), at + Vector3(-0.475, 1.10, side * 0.065), 0.0065, 0.0065, 7)
	elif is_live: # Two slots for a racing harness.
		for side: float in [1.0, -1.0]:
			KitShapes.pad(kit, "car_dark", at + Vector3(-0.433, 1.055, side * 0.060), Vector3(0.02, 0.045, 0.065), Color.WHITE, 0.4, Basis(Vector3.BACK, 0.12), 10)
	if not is_live:
		return
	# Switches on the side, and the lock of the seat belt with its red button.
	var door := signf(at.z)
	KitShapes.pad(kit, "car_dark", at + Vector3(-0.04, 0.37, door * 0.222), Vector3(0.20, 0.05, 0.022), Color.WHITE, 0.3, Basis.IDENTITY, 8)
	KitShapes.pad(kit, "car_dark", at + Vector3(-0.27, 0.46, -door * 0.235), Vector3(0.05, 0.11, 0.030), Color.WHITE, 0.3, Basis.IDENTITY, 8)
	kit.box("plain", at + Vector3(-0.268, 0.516, -door * 0.235), Vector3(0.028, 0.008, 0.018), Color(0.85, 0.06, 0.04))


## One cushion: the curve of SEAT_CURVE, carried along a path of [x, y, half width, sides].
static func _sweep(kit: MeshKit, look: Dictionary, skin: String, at: Vector3, path: Array, bolster: float, is_live: bool) -> void:
	var fine := 4 if is_live else 1
	var spots: Array[Array] = []
	for i in path.size() - 1:
		for k in fine:
			var part := k / float(fine)
			var before: Array = path[maxi(i - 1, 0)]
			var after: Array = path[mini(i + 2, path.size() - 1)]
			spots.append(range(4).map(func(n: int) -> float: return cubic_interpolate(path[i][n], path[i + 1][n], before[n], after[n], part)))
	spots.append(path[-1])
	var rows: Array[PackedVector3Array] = []
	for i in spots.size():
		var spot: Array = spots[i]
		var along := Vector2(spots[mini(i + 1, spots.size() - 1)][0] - spots[maxi(i - 1, 0)][0], spots[mini(i + 1, spots.size() - 1)][1] - spots[maxi(i - 1, 0)][1]).normalized()
		# Out of the cushion: up from the seat, and forward from the back.
		var out := Vector3(-along.y, along.x, 0.0)
		if out.x + out.y < 0.0:
			out = -out
		# Every second seam is pulled in a little.
		var puff := 0.006 * (1.0 if i % 2 else -0.4) if is_live and i > 3 and i < spots.size() - 3 else 0.0
		var row := PackedVector3Array()
		for point in SEAT_CURVE:
			var high := point.y * bolster * float(spot[3]) if point.y > 0.0 else point.y * (0.9 if point.y < -0.05 else 0.3)
			if absf(point.x) < 0.5:
				high += puff
			row.append(at + Vector3(spot[0], spot[1], point.x * spot[2]) + out * high)
		rows.append(row)
	# Piping where the middle meets the sides, before the sheet may turn the rows around.
	if is_live:
		for k: int in [5, 9]:
			var line := PackedVector3Array()
			for i in range(2, rows.size()):
				line.append(rows[i][k] + Vector3(0.003, 0.003, 0))
			KitShapes.tube(kit, skin, line, 0.0038, look.stitch, 4)
	KitShapes.grid_of(kit, rows, Vector3(0.7, 0.7, 0), func(_i: int, k: int) -> Array:
		return ["suede" if look.has("is_sporty") else skin, look.insert] if k >= 5 and k < 9 else [skin, look.seat])


static func _draw_back_seat(kit: MeshKit, shape: CarShape, look: Dictionary, skin: String, is_live: bool) -> void:
	# A bench for three, or two small seats in a car with two doors.
	var is_small: bool = shape.type.two_doors
	var x := -0.98 if not is_small else -0.92
	var wide := 0.66 if not is_small else 0.56
	var tall := 0.98 if not is_small else 0.86
	KitShapes.pad(kit, skin, Vector3(x, 0.36, 0), Vector3(0.54, 0.17, wide * 2.0 + 0.06), look.seat, 0.25, Basis(Vector3.BACK, 0.06), 16)
	KitShapes.pad(kit, skin, Vector3(x - 0.30, (0.42 + tall) / 2.0, 0), Vector3(0.15, tall - 0.34, wide * 2.0 + 0.04), look.seat, 0.25, Basis(Vector3.BACK, 0.30), 16)
	for z: float in ([-0.43, 0.0, 0.43] if not is_small else [-0.30, 0.30]):
		var size := 0.33 if z else 0.26
		if is_small:
			size = 0.36
		for i in (4 if is_live else 1):
			var part := i / 4.0 if is_live else 0.0
			var high := 1.0 if is_live else 4.0
			KitShapes.pad(kit, skin, Vector3(x + 0.18 - part * 0.44 - (0.0 if is_live else 0.16), 0.440 - part * 0.02, z), Vector3(0.115 * high, 0.055, size), look.insert, 0.4, Basis(Vector3.BACK, 0.06), 10)
			var up := 0.53 + part * (tall - 0.42) + (0.0 if is_live else 0.17)
			KitShapes.pad(kit, skin, Vector3(x - 0.190 - (up - 0.53) * 0.30, up, z), Vector3(0.055, 0.115 * high, size), look.insert, 0.4, Basis(Vector3.BACK, 0.30), 10)
		if not is_small:
			KitShapes.pad(kit, skin, Vector3(x - 0.385, tall + 0.05, z), Vector3(0.09, 0.13, 0.22), look.seat, 0.5, Basis(Vector3.BACK, 0.25), 12)
	if shape.type.lid == "deck": # The shelf under the back window, with two speakers.
		var shelf_y: float = shape.get_height(shape.type.roof[0][0]) - shape.type.seat_lift - 0.07
		var from: float = shape.type.roof[0][0] + 0.02
		var to := x - 0.36
		kit.box("lining", Vector3((from + to) / 2.0, shelf_y, 0), Vector3(to - from, 0.025, 1.36), look.carpet)
		for side: float in [1.0, -1.0]:
			kit.bar("car_dark", Vector3((from + to) / 2.0, shelf_y + 0.012, side * 0.42), Vector3((from + to) / 2.0, shelf_y + 0.018, side * 0.42), 0.085, 0.080, 20)


## The walls next to the back seats, and soft sills under all the windows.
static func _draw_sides(kit: MeshKit, shape: CarShape, look: Dictionary, skin: String) -> void:
	var lift: float = shape.type.seat_lift
	var middle: float = shape.type.pillars[0]
	var end: float = -1.32 if shape.type.back_seats else -0.70
	for side: float in [1.0, -1.0]:
		if end < middle - 0.05:
			KitShapes.pad(kit, skin, Vector3((middle + end) / 2.0, 0.60, side * 0.81), Vector3(middle - end, 0.66, 0.06), look.lower, 0.15, Basis.IDENTITY, 12)
			if shape.type.back_seats and not shape.type.two_doors:
				KitShapes.pad(kit, skin, Vector3(-0.82, 0.68, side * 0.755), Vector3(0.44, 0.055, 0.09), look.seat, 0.4)
		_draw_sill(kit, shape, look, skin, end, middle, side, lift)
		# Plastic along the bottom of the doors, and the footwell in front of them.
		kit.box("plain", Vector3(0.2, 0.285, side * 0.795), Vector3(1.9, 0.05, 0.05), DARK)
		var hinge := shape.get_hinge()
		kit.box("carpet", Vector3(hinge + 0.16, 0.56, side * 0.80), Vector3(0.38, 0.60, 0.05), look.carpet)


## The ledge between a window and the wall below it.
static func _draw_sill(kit: MeshKit, shape: CarShape, look: Dictionary, skin: String, from: float, to: float, side: float, lift: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in 7:
		var x := lerpf(from, to, i / 6.0)
		var high := shape.get_height(x) - lift
		var glass: float = shape.type.cabin[0] * shape.get_width(x) / 0.92
		rows.append(PackedVector3Array([
			Vector3(x, high + 0.012, side * (glass - 0.005)), Vector3(x, high + 0.014, side * (glass - 0.035)),
			Vector3(x, high + 0.002, side * minf(glass - 0.06, 0.775)), Vector3(x, high - 0.045, side * minf(glass - 0.075, 0.765)), Vector3(x, 0.80, side * 0.775)]))
	KitShapes.grid(kit, skin, rows, look.dash, Vector3(0, 0.6, -side))


# ---------- Doors ----------

## The soft inside of a door: an armrest you can lean on, a handle, a pocket, a speaker
## and the switches for the windows.
static func draw_door_panel(kit: MeshKit, shape: CarShape, side: float, from: float, to: float, is_live: bool) -> void:
	var look := get_look(shape.name)
	var skin := "fabric" if look.has("is_cloth") else "leather"
	# [height, how far it stands out from the metal]: pocket, hollow, armrest, slope.
	var curve: Array[Vector2] = [Vector2(0.30, 0.045), Vector2(0.34, 0.075), Vector2(0.46, 0.080), Vector2(0.50, 0.045), Vector2(0.585, 0.040), Vector2(0.615, 0.090), Vector2(0.645, 0.105), Vector2(0.672, 0.095), Vector2(0.685, 0.050), Vector2(0.74, 0.030), Vector2(0.82, 0.035), Vector2(0.86, 0.045)]
	var rows: Array[PackedVector3Array] = []
	var steps := 12 if is_live else 4
	for i in steps + 1:
		var part := i / float(steps)
		var x := lerpf(from, to, part)
		# The armrest fades out toward the hinge, and rises a little to meet the dashboard.
		var arm := smoothstep(1.0, 0.72, part)
		var row := PackedVector3Array()
		for point in curve:
			var out := point.y if point.y < 0.07 or point.x < 0.5 else lerpf(0.045, point.y, arm)
			row.append(Vector3(x, point.x + 0.05 * part * smoothstep(0.5, 0.65, point.x), side * (0.855 - out)))
		rows.append(row)
	KitShapes.grid_of(kit, rows, Vector3(0, 0, -side), func(_i: int, k: int) -> Array:
		if k < 3:
			return ["carpet", look.carpet]
		if k >= 5 and k < 8:
			return [skin, look.seat]
		return [skin, look.lower] if k < 9 else [skin, look.dash])
	_draw_sill(kit, shape, look, skin, from, to, side, shape.type.seat_lift)
	# The strip of wood or carbon, and the line of light below it.
	var trim := PackedVector3Array()
	var line := PackedVector3Array()
	for i in 9:
		var part := i / 8.0
		trim.append(Vector3(lerpf(from + 0.05, to - 0.01, part), 0.795 + 0.05 * part, side * 0.818))
		line.append(Vector3(lerpf(from + 0.05, to - 0.01, part), 0.768 + 0.05 * part, side * 0.818))
	KitShapes.tube(kit, look.trim[0], trim, 0.022, look.trim[1], 7, false, 0.4)
	if not is_live:
		return
	KitShapes.tube(kit, "cabin_glow", line, 0.0035, look.glow, 4)
	# The handle, in a small bowl.
	var grip := Vector3(lerpf(from, to, 0.62), 0.765, side * 0.806)
	KitShapes.pad(kit, "car_dark", grip, Vector3(0.15, 0.065, 0.016), Color.WHITE, 0.5, Basis.IDENTITY, 12)
	KitShapes.tube(kit, "car_chrome", PackedVector3Array([grip + Vector3(-0.055, 0, -side * 0.006), grip + Vector3(-0.04, 0, -side * 0.020), grip + Vector3(0.04, 0, -side * 0.020), grip + Vector3(0.055, 0, -side * 0.006)]), 0.0085, Color.WHITE, 8)
	# A speaker behind a metal grille.
	var speaker := Vector3(lerpf(from, to, 0.80), 0.435, side * 0.772)
	kit.bar("car_dark", speaker + Vector3(0, 0, side * 0.01), speaker - Vector3(0, 0, side * 0.004), 0.092, 0.088, 24)
	KitShapes.tube(kit, "car_chrome", _ring(speaker - Vector3(0, 0, side * 0.004), 0.088, Vector3.RIGHT, Vector3.UP), 0.004, Color.WHITE, 5, true)
	for i in 3:
		KitShapes.tube(kit, "gunmetal", _ring(speaker - Vector3(0, 0, side * 0.006), 0.068 - i * 0.022, Vector3.RIGHT, Vector3.UP), 0.003, Color.WHITE, 4, true)
	# Window switches on the armrest. The driver has four, and the mirror's knob.
	var place := Vector3(lerpf(from, to, 0.50), 0.697, side * 0.770)
	KitShapes.pad(kit, "gloss", place, Vector3(0.19, 0.016, 0.060), DARK, 0.3, Basis(Vector3.BACK, 0.06), 10)
	for i in (4 if side < 0.0 else 1):
		KitShapes.pad(kit, "car_chrome", place + Vector3(-0.055 + 0.045 * (i % 2), 0.011, side * (0.014 - 0.028 * (i / 2))), Vector3(0.032, 0.012, 0.018), Color.WHITE, 0.4, Basis.IDENTITY, 8)
	if side < 0.0:
		kit.bar("car_chrome", place + Vector3(0.055, 0.006, 0), place + Vector3(0.055, 0.020, 0), 0.013, 0.011, 12)
	# Something to drink in the door's pocket.
	if side > 0.0:
		kit.bar("car_window", Vector3(from + 0.22, 0.36, side * 0.795), Vector3(from + 0.22, 0.53, side * 0.795), 0.030, 0.030, 14)
		kit.bar("plain", Vector3(from + 0.22, 0.42, side * 0.795), Vector3(from + 0.22, 0.48, side * 0.795), 0.0308, 0.0308, 14, Color(0.15, 0.45, 0.80), false)
		kit.bar("plain", Vector3(from + 0.22, 0.53, side * 0.795), Vector3(from + 0.22, 0.56, side * 0.795), 0.014, 0.014, 10, Color(0.15, 0.45, 0.80))


static func _ring(middle: Vector3, radius: float, a: Vector3, b: Vector3, count := 20) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in count:
		points.append(middle + (a * cos(TAU * i / count) + b * sin(TAU * i / count)) * radius)
	return points


# ---------- The dashboard ----------

static func _draw_dashboard(kit: MeshKit, shape: CarShape, look: Dictionary, skin: String, is_live: bool) -> void:
	var lift: float = shape.type.seat_lift
	var base: float = shape.type.roof[-1][0]
	var front := base - 0.05
	var front_y := minf(0.925, shape.get_height(base) - lift - 0.02)
	# From the windshield, over the top, and down to the knees. [x, y, which material]
	var curve := [[front, front_y, 0], [lerpf(front, 0.74, 0.5), lerpf(front_y, 0.928, 0.6), 0], [0.74, 0.930, 0], [0.675, 0.922, 0], [0.640, 0.902, 0], [0.630, 0.880, 1],
		[0.632, 0.835, 1], [0.638, 0.826, 2], [0.610, 0.812, 2], [0.602, 0.790, 2], [0.618, 0.735, 2], [0.655, 0.665, 2], [0.715, 0.595, 3], [0.82, 0.54, 3], [0.90, 0.40, 3]]
	var rows: Array[PackedVector3Array] = []
	var steps := 40 if is_live else 14
	for i in steps + 1:
		var z := lerpf(-0.80, 0.80, i / float(steps))
		# A hood over the gauges, and a gentle wave toward the other side.
		var hood := exp(-pow((z + 0.38) / 0.19, 4.0))
		var row := PackedVector3Array()
		for k in curve.size():
			var spot := Vector3(curve[k][0], curve[k][1], z)
			if k in [2, 3, 4]:
				spot.y += hood * [0.018, 0.034, 0.038][k - 2]
				spot.x -= hood * [0.0, 0.03, 0.055][k - 2]
			if k in [5, 6]: # Where the gauges are, the front sinks in.
				spot.x += hood * 0.02
			if k >= 8 and k <= 11: # The side without a wheel has a bigger knee pad.
				spot.x -= 0.018 * smoothstep(0.05, 0.25, z) * sin(PI * clampf((k - 7) / 5.0, 0.0, 1.0))
			# It bends toward the doors at both ends.
			spot.x -= 0.035 * pow(absf(z) / 0.80, 6.0) * float(k > 1 and k < 12)
			row.append(spot)
		rows.append(row)
	KitShapes.grid_of(kit, rows, Vector3(-0.7, 0.7, 0), func(_i: int, k: int) -> Array:
		match curve[k][2]:
			0: return [skin if skin == "leather" else "soft", look.dash]
			1: return [look.trim[0], look.trim[1]]
			2: return [skin if skin == "leather" else "soft", look.lower]
		return ["carpet", look.carpet])
	var hinge := shape.get_hinge()
	for side: float in [1.0, -1.0]: # Closed at both ends.
		kit.box("plain", Vector3(0.78, 0.72, side * 0.80), Vector3(0.24, 0.38, 0.02), DARK)
	# Behind the wheel: a screen with the gauges.
	var turn := Basis(Vector3.BACK, -float(CLUSTER[2])) # Leaning back.
	KitShapes.pad(kit, "gloss", CLUSTER[0] + turn * Vector3(0.016, 0, 0), Vector3(0.024, CLUSTER[1].y + 0.022, CLUSTER[1].x + 0.03), DARK, 0.15, turn, 10)
	# In the middle: a tablet in a thin metal frame.
	var tilt := Basis(Vector3.BACK, -float(TABLET[2]))
	KitShapes.pad(kit, "car_chrome", TABLET[0] + tilt * Vector3(0.016, 0, 0), Vector3(0.018, TABLET[1].y + 0.020, TABLET[1].x + 0.020), Color.WHITE, 0.10, tilt, 10)
	KitShapes.pad(kit, "gloss", TABLET[0] + tilt * Vector3(0.010, 0, 0), Vector3(0.018, TABLET[1].y + 0.014, TABLET[1].x + 0.014), DARK, 0.10, tilt, 10)
	if not is_live:
		kit.quad("screen", CLUSTER[0], Vector3(0, 0, CLUSTER[1].x / 2.0), turn * Vector3(0, CLUSTER[1].y / 2.0, 0), Color(0.10, 0.12, 0.16))
		kit.quad("screen", TABLET[0], Vector3(0, 0, TABLET[1].x / 2.0), tilt * Vector3(0, TABLET[1].y / 2.0, 0), Color(0.16, 0.26, 0.32))
		return
	# A seam along the edge, and a line of light below the trim.
	for spot: Array in [[Vector3(0.683, 0.928, 0), look.stitch, skin, 0.0022], [Vector3(0.627, 0.830, 0), look.glow, "cabin_glow", 0.003]]:
		var line := PackedVector3Array()
		for i in 21:
			var z := lerpf(-0.78, 0.78, i / 20.0)
			var hood := exp(-pow((z + 0.38) / 0.19, 4.0)) * float(spot[2] != "cabin_glow")
			line.append(spot[0] + Vector3(-hood * 0.026 - 0.030 * pow(absf(z) / 0.80, 6.0), hood * 0.034, z))
		KitShapes.tube(kit, spot[2], line, spot[3], spot[1], 4)
	_draw_vents(kit, look)
	# Under the tablet: two dials with a number in each, and a row of switches.
	KitShapes.pad(kit, "gloss", Vector3(0.596, 0.772, 0), Vector3(0.020, 0.052, 0.31), DARK, 0.2, Basis(Vector3.BACK, -0.15), 10)
	for side: float in [1.0, -1.0]:
		var dial := Vector3(0.586, 0.773, side * 0.122)
		kit.bar("car_chrome", dial, dial + Vector3(-0.022, 0.003, 0), 0.024, 0.022, 24)
		kit.bar("car_dark", dial + Vector3(-0.020, 0.003, 0), dial + Vector3(-0.0235, 0.0035, 0), 0.017, 0.017, 20)
		KitShapes.text(kit, "cabin_glow", "70" if side < 0.0 else "68", Transform3D(Basis(Vector3.UP, -PI / 2.0), dial + Vector3(-0.0245, 0.0035, 0)), 0.017, Color(0.9, 0.95, 1.0), 0.0008)
	for i in 5:
		KitShapes.pad(kit, "car_chrome", Vector3(0.584, 0.772, (i - 2) * 0.034), Vector3(0.010, 0.026, 0.026), Color.WHITE, 0.3, Basis(Vector3.BACK, -0.15), 8)
		if i == 2: # The red triangle for the warning lights.
			kit.bar("brake_glow", Vector3(0.580, 0.772, 0), Vector3(0.5775, 0.772, 0), 0.008, 0.008, 3)
	# The glove box: a thin gap all around, and a small handle.
	var lid := PackedVector3Array()
	for i in 24:
		var a := TAU * i / 24.0
		var y := 0.735 + KitShapes._bend(sin(a), 0.25) * 0.055
		lid.append(Vector3(lerpf(0.617, 0.588, smoothstep(0.66, 0.79, y)), y, 0.47 + KitShapes._bend(cos(a), 0.25) * 0.215))
	KitShapes.tube(kit, "car_dark", lid, 0.0028, Color.WHITE, 4, true)
	KitShapes.pad(kit, "car_chrome", Vector3(0.583, 0.770, 0.47), Vector3(0.012, 0.014, 0.085), Color.WHITE, 0.4, Basis.IDENTITY, 8)
	# Start button and light switch, left and right of the wheel.
	kit.bar("car_chrome", Vector3(0.600, 0.775, -0.20), Vector3(0.580, 0.778, -0.20), 0.021, 0.020, 20)
	kit.bar("painted_metal", Vector3(0.580, 0.778, -0.20), Vector3(0.577, 0.7785, -0.20), 0.015, 0.014, 18, Color(0.75, 0.05, 0.03) if look.has("is_sporty") else Color(0.10, 0.10, 0.11))
	kit.bar("car_dark", Vector3(0.605, 0.775, -0.62), Vector3(0.585, 0.778, -0.62), 0.024, 0.022, 18)
	# The steering column.
	KitShapes.pad(kit, "soft", Vector3(0.50, 0.800, -0.38), Vector3(0.24, 0.085, 0.085), look.dash, 0.5, Basis(Vector3.BACK, -0.38), 12)
	if hinge < 0.0:
		return


## Air vents: a dark hole, a shiny frame, and slats you could turn.
static func _draw_vents(kit: MeshKit, look: Dictionary) -> void:
	for z: float in [-0.665, -0.185, 0.185, 0.665]:
		var middle := Vector3(0.617 if absf(z) < 0.5 else 0.606, 0.860, z)
		var size := Vector2(0.046, 0.095) if absf(z) < 0.5 else Vector2(0.050, 0.140)
		if look.has("is_sporty"): # Round ones, like little turbines.
			kit.bar("car_dark", middle + Vector3(0.02, 0, 0), middle, 0.036, 0.036, 24)
			KitShapes.tube(kit, "car_chrome", _ring(middle - Vector3(0.004, 0, 0), 0.036, Vector3.UP, Vector3.BACK, 24), 0.005, Color.WHITE, 6, true)
			for i in 7:
				var way := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 7.0)
				kit.bar("gunmetal", middle + way * 0.010 - Vector3(0.002, 0, 0), middle + way * 0.034 - Vector3(0.002, 0, 0), 0.004, 0.006, 5)
			kit.bar("cabin_glow", middle - Vector3(0.003, 0, 0), middle - Vector3(0.006, 0, 0), 0.010, 0.009, 14, look.glow)
			continue
		KitShapes.pad(kit, "car_dark", middle, Vector3(0.016, size.x, size.y), Color.WHITE, 0.2, Basis.IDENTITY, 10)
		var frame := PackedVector3Array()
		for i in 20:
			var a := TAU * i / 20.0
			frame.append(middle + Vector3(-0.008, KitShapes._bend(sin(a), 0.3) * size.x / 2.0, KitShapes._bend(cos(a), 0.3) * size.y / 2.0))
		KitShapes.tube(kit, "car_chrome", frame, 0.0035, Color.WHITE, 5, true)
		for i in 4:
			kit.box("gunmetal", middle + Vector3(-0.008, (i - 1.5) * size.x * 0.23, 0), Vector3(0.012, 0.0022, size.y * 0.94), Color.WHITE, Basis(Vector3.BACK, 0.35))
		KitShapes.pad(kit, "car_chrome", middle + Vector3(-0.013, 0, 0), Vector3(0.010, 0.012, 0.016), Color.WHITE, 0.4, Basis.IDENTITY, 8)


# ---------- Between the seats ----------

static func _draw_console(kit: MeshKit, shape: CarShape, look: Dictionary, skin: String, is_live: bool) -> void:
	var racer: bool = look.has("is_racer")
	# Along the car: [x, height of its top, half width].
	var line := [[0.66, 0.700, 0.125], [0.56, 0.640, 0.120], [0.44, 0.560, 0.112], [0.30, 0.525, 0.108], [0.05, 0.515, 0.105], [-0.16, 0.515, 0.100], [-0.36, 0.520, 0.100], [-0.56, 0.520, 0.100], [-0.60, 0.46, 0.100]]
	var rows: Array[PackedVector3Array] = []
	for spot: Array in line:
		var row := PackedVector3Array()
		for point: Vector2 in [Vector2(-1.05, -9), Vector2(-1.05, -0.10), Vector2(-1.0, -0.02), Vector2(-0.9, 0.0), Vector2(0.0, 0.002), Vector2(0.9, 0.0), Vector2(1.0, -0.02), Vector2(1.05, -0.10), Vector2(1.05, -9)]:
			row.append(Vector3(spot[0], maxf(float(spot[1]) + point.y, 0.27), point.x * spot[2]))
		rows.append(row)
	KitShapes.grid_of(kit, rows, Vector3.UP, func(_i: int, k: int) -> Array:
		if k in [3, 4]:
			return [look.trim[0], look.trim[1]] if look.trim[0] != "car_chrome" else ["gloss", DARK]
		return [skin if skin == "leather" else "soft", look.lower])
	# A soft lid to rest your arm on.
	KitShapes.pad(kit, skin, Vector3(-0.40, 0.555, 0), Vector3(0.34, 0.075, 0.185), look.seat, 0.3, Basis.IDENTITY, 14)
	if not is_live:
		kit.bar("car_chrome", Vector3(0.24, 0.52, 0.0), Vector3(0.21, 0.62, 0.0), 0.011, 0.02, 8)
		return
	KitShapes.tube(kit, skin, PackedVector3Array([Vector3(-0.54, 0.590, 0.055), Vector3(-0.40, 0.594, 0.055), Vector3(-0.26, 0.590, 0.055)]), 0.002, look.stitch, 4)
	KitShapes.tube(kit, skin, PackedVector3Array([Vector3(-0.54, 0.590, -0.055), Vector3(-0.40, 0.594, -0.055), Vector3(-0.26, 0.590, -0.055)]), 0.002, look.stitch, 4)
	for side: float in [1.0, -1.0]: # Shiny rails along both edges.
		var rail := PackedVector3Array()
		for spot: Array in line.slice(0, 7):
			rail.append(Vector3(spot[0], float(spot[1]) + 0.004, side * float(spot[2]) * 0.97))
		KitShapes.tube(kit, "car_chrome", rail, 0.0045, Color.WHITE, 6)
	if racer:
		# Three buttons for the gears, and a red cover over the start button.
		for i in 3:
			KitShapes.pad(kit, "gunmetal", Vector3(0.24, 0.530, (i - 1) * 0.052), Vector3(0.050, 0.020, 0.040), Color.WHITE, 0.3, Basis.IDENTITY, 10)
			KitShapes.text(kit, "cabin_glow", ["R", "N", "D"][i], Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.24, 0.5412, (i - 1) * 0.052)), 0.022, Color(1, 1, 1), 0.0008)
		KitShapes.pad(kit, "painted_metal", Vector3(0.355, 0.560, 0), Vector3(0.075, 0.030, 0.060), Color(0.80, 0.04, 0.02), 0.35, Basis(Vector3.BACK, 0.25), 12)
		for i in 4:
			kit.bar("car_chrome", Vector3(0.455, 0.585, (i - 1.5) * 0.036), Vector3(0.440, 0.612, (i - 1.5) * 0.036), 0.005, 0.0065, 8)
	else:
		# The gear lever in its leather boot.
		KitShapes.tube(kit, "car_chrome", _rectangle(Vector3(0.22, 0.523, 0), 0.062, 0.050), 0.004, Color.WHITE, 5, true)
		kit.bar(skin, Vector3(0.22, 0.518, 0), Vector3(0.212, 0.575, 0), 0.050, 0.014, 14, (look.dash as Color), false)
		kit.bar("car_chrome", Vector3(0.212, 0.565, 0), Vector3(0.200, 0.625, 0), 0.0085, 0.0085, 10)
		KitShapes.pad(kit, skin, Vector3(0.196, 0.650, 0), Vector3(0.062, 0.062, 0.050), look.dash, 0.75, Basis.IDENTITY, 14)
		kit.bar("car_chrome", Vector3(0.194, 0.6775, 0), Vector3(0.1935, 0.6825, 0), 0.014, 0.012, 14)
		KitShapes.pad(kit, "gloss", Vector3(0.335, 0.540, 0), Vector3(0.075, 0.016, 0.13), DARK, 0.25, Basis(Vector3.BACK, 0.18), 10)
		for i in 3:
			KitShapes.pad(kit, "car_chrome", Vector3(0.335, 0.551, (i - 1) * 0.038), Vector3(0.022, 0.008, 0.026), Color.WHITE, 0.3, Basis(Vector3.BACK, 0.18), 8)
	# Two cup holders. One holds a coffee, with its paper sleeve.
	for i in 2:
		var hole := Vector3(0.085 - i * 0.100, 0.519, 0)
		kit.bar("car_dark", hole - Vector3(0, 0.002, 0), hole + Vector3(0, 0.0015, 0), 0.043, 0.043, 24)
		KitShapes.tube(kit, "car_chrome", _ring(hole + Vector3(0, 0.002, 0), 0.043, Vector3.RIGHT, Vector3.BACK, 22), 0.0035, Color.WHITE, 5, true)
		KitShapes.tube(kit, "cabin_glow", _ring(hole + Vector3(0, 0.0018, 0), 0.037, Vector3.RIGHT, Vector3.BACK, 22), 0.0016, look.glow, 4, true)
	var cup := Vector3(0.085, 0.50, 0)
	kit.bar("plain", cup, cup + Vector3(0, 0.115, 0), 0.030, 0.038, 20, Color(0.93, 0.91, 0.86))
	kit.bar("fabric", cup + Vector3(0, 0.038, 0), cup + Vector3(0, 0.085, 0), 0.0338, 0.0368, 20, Color(0.50, 0.34, 0.20), false)
	kit.bar("plain", cup + Vector3(0, 0.115, 0), cup + Vector3(0, 0.124, 0), 0.041, 0.040, 20, Color(0.10, 0.09, 0.09))
	kit.bar("plain", cup + Vector3(0, 0.124, 0), cup + Vector3(0, 0.131, 0), 0.034, 0.032, 20, Color(0.10, 0.09, 0.09))
	# A phone lies there and charges, if the lever leaves room for it.
	KitShapes.pad(kit, "gloss", Vector3(-0.145, 0.524, 0.0), Vector3(0.075, 0.010, 0.145), DARK, 0.12, Basis(Vector3.UP, 0.12), 10)
	if shape.type.lid == "gate":
		return
	# The button for the parking brake.
	kit.box("car_chrome", Vector3(0.385, 0.556, 0.062), Vector3(0.022, 0.008, 0.026), Color.WHITE, Basis(Vector3.BACK, 0.35))


# ---------- Small things only you get to see ----------

static func _draw_small_things(kit: MeshKit, shape: CarShape, look: Dictionary, skin: String, lift: float) -> void:
	# Pedals of bare metal with rubber studs, and a rest for the left foot.
	for spot: Array in [[Vector3(0.735, 0.43, -0.28), Vector2(0.055, 0.15)], [Vector3(0.72, 0.44, -0.40), Vector2(0.095, 0.075)], [Vector3(0.76, 0.38, -0.60), Vector2(0.08, 0.20)]]:
		var turn := Basis(Vector3.BACK, -0.55)
		KitShapes.pad(kit, "car_chrome", spot[0], Vector3(0.012, spot[1].y, spot[1].x), Color.WHITE, 0.2, turn, 10)
		for i in 6:
			var stud: Vector3 = spot[0] + turn * Vector3(-0.008, (i / 2 - 1) * spot[1].y * 0.28, (i % 2 - 0.5) * spot[1].x * 0.5)
			kit.bar("car_dark", stud, stud + turn * Vector3(-0.005, 0, 0), 0.0075, 0.0065, 8)
	# Seat belts: from the roof, over the shoulder's height, down to the floor.
	var roof_y: float = CarShape._read(shape.type.roof, shape.type.pillars[0]) - lift
	for side: float in [1.0, -1.0]:
		var x: float = minf(shape.type.pillars[0] - 0.06, -0.50)
		var ring := Vector3(x, minf(roof_y - 0.20, 1.12), side * (0.66 if shape.type.low == 0.0 else 0.60))
		KitShapes.pad(kit, "car_dark", ring, Vector3(0.05, 0.05, 0.025), Color.WHITE, 0.3, Basis.IDENTITY, 8)
		var belt: Array[PackedVector3Array] = []
		for point: Vector3 in [ring, ring.lerp(Vector3(x + 0.02, 0.42, side * 0.70), 0.5) + Vector3(0.01, 0, 0), Vector3(x + 0.02, 0.42, side * 0.70)]:
			belt.append(PackedVector3Array([point - Vector3(0.023, 0, side * 0.016), point + Vector3(0, 0, -side * 0.017), point + Vector3(0.023, 0, -side * 0.016)]))
		KitShapes.grid(kit, "fabric", belt, look.stitch if look.has("is_racer") else Color(0.06, 0.06, 0.065), Vector3(0, 0, -side))
	# The mirror in the windshield, two lamps in the ceiling, and sun visors.
	var glass: float = shape.type.roof[-3][0]
	var high: float = shape.type.roof[-3][1] - lift
	kit.bar("car_dark", Vector3(glass + 0.05, high - 0.05, 0.0), Vector3(0.405, 1.225, 0.0), 0.010, 0.008, 8)
	KitShapes.pad(kit, "car_dark", Vector3(0.403, 1.20, 0.0), Vector3(0.034, 0.078, 0.275), Color.WHITE, 0.25, Basis.IDENTITY, 14)
	kit.box("mirror", Vector3(0.3855, 1.20, 0.0), Vector3(0.001, 0.058, 0.250))
	if shape.type.low == 0.0:
		var ceiling: float = CarShape._read(shape.type.roof, glass - 0.10) - lift
		KitShapes.pad(kit, "lining", Vector3(glass - 0.12, ceiling - 0.045, 0), Vector3(0.14, 0.03, 0.20), (look.lining as Color).darkened(0.15), 0.3, Basis.IDENTITY, 12)
		for side: float in [1.0, -1.0]:
			KitShapes.pad(kit, "lamp_glow", Vector3(glass - 0.12, ceiling - 0.060, side * 0.045), Vector3(0.05, 0.008, 0.05), Color(0.9, 0.86, 0.78), 0.4, Basis.IDENTITY, 10)
			KitShapes.pad(kit, "lining", Vector3(glass - 0.13, high - 0.040, side * 0.34), Vector3(0.155, 0.018, 0.34), (look.lining as Color).lightened(0.08), 0.2, Basis(Vector3.BACK, -0.14), 12)
	# Each car has something personal hanging from its mirror or standing on the dashboard.
	match shape.name:
		"sedan":
			kit.bar("plain", Vector3(0.40, 1.165, 0.0), Vector3(0.40, 1.10, 0.0), 0.0015, 0.0015, 4, DARK)
			for i in 3: # An air freshener shaped like a tree.
				kit.bar("fabric", Vector3(0.40, 1.040 + i * 0.019, 0.0), Vector3(0.40, 1.064 + i * 0.019, 0.0), 0.021 - i * 0.005, 0.002, 4, Color(0.10, 0.42, 0.18))
		"suv", "van":
			# A bobblehead dog.
			KitShapes.pad(kit, "fabric", Vector3(0.74, 0.958, 0.16), Vector3(0.07, 0.05, 0.045), Color(0.55, 0.36, 0.20), 0.7)
			KitShapes.pad(kit, "fabric", Vector3(0.70, 0.995, 0.16), Vector3(0.05, 0.05, 0.05), Color(0.60, 0.40, 0.23), 0.8)
			for side: float in [1.0, -1.0]:
				KitShapes.pad(kit, "fabric", Vector3(0.705, 0.995, 0.16 + side * 0.027), Vector3(0.022, 0.04, 0.010), Color(0.32, 0.19, 0.10), 0.7)
				kit.bar("gloss", Vector3(0.677, 1.000, 0.16 + side * 0.012), Vector3(0.674, 1.000, 0.16 + side * 0.012), 0.004, 0.003, 8, DARK)
			KitShapes.pad(kit, "gloss", Vector3(0.673, 0.990, 0.16), Vector3(0.010, 0.010, 0.012), DARK, 0.9)
		"muscle":
			for side: float in [1.0, -1.0]: # Fuzzy dice.
				kit.bar("plain", Vector3(0.40, 1.165, 0.0), Vector3(0.40, 1.085 + side * 0.012, side * 0.026), 0.0015, 0.0015, 4, Color(0.8, 0.8, 0.8))
				KitShapes.pad(kit, "fabric", Vector3(0.40, 1.060 + side * 0.012, side * 0.026), Vector3(0.042, 0.042, 0.042), Color(0.85, 0.08, 0.06), 0.2, Basis(Vector3(1, 1, 0).normalized(), side * 0.5), 10)
				for i in 3:
					kit.bar("plain", Vector3(0.379, 1.050 + i * 0.010 + side * 0.012, side * 0.026 + (i - 1) * 0.010), Vector3(0.376, 1.050 + i * 0.010 + side * 0.012, side * 0.026 + (i - 1) * 0.010), 0.0035, 0.0035, 7, Color.WHITE)
		"pickup":
			KitShapes.pad(kit, "fabric", Vector3(0.80, 0.950, 0.36), Vector3(0.26, 0.018, 0.26), Color(0.62, 0.46, 0.28), 0.6) # A cowboy hat.
			KitShapes.pad(kit, "fabric", Vector3(0.80, 0.990, 0.36), Vector3(0.13, 0.085, 0.11), Color(0.62, 0.46, 0.28), 0.6)
	if shape.type.back_seats:
		KitShapes.pad(kit, skin, Vector3(-0.595, 0.49, 0), Vector3(0.02, 0.09, 0.14), look.dash, 0.3, Basis.IDENTITY, 8)


# ---------- The steering wheel ----------

## Turns around its own Z. Its middle is at 0, and the driver looks at it from -Z.
static func make_steering_wheel(type: String) -> MeshInstance3D:
	var look := get_look(type)
	var kit := MeshKit.new()
	var skin := "fabric" if look.has("is_cloth") else "leather"
	var sporty: bool = look.has("is_sporty")
	var rim := PackedVector3Array()
	for i in 40:
		var a := TAU * i / 40.0
		var spot := Vector3(cos(a), sin(a), 0.0) * 0.18
		if sporty: # Flat at the bottom, like in a racing car.
			spot.y = maxf(spot.y, -0.142)
		rim.append(spot)
	KitShapes.tube(kit, "leather", rim, 0.0155, Color(0.05, 0.05, 0.055), 10, true)
	for side: float in [1.0, -1.0]:
		# Thicker and softer where the hands hold it.
		var grip := PackedVector3Array()
		for i in 7:
			var a := lerpf(-0.30, 0.42, i / 6.0)
			grip.append(Vector3(side * cos(a), sin(a), 0.0) * 0.18)
		KitShapes.tube(kit, "suede" if sporty else skin, grip, 0.0185, look.dash if not sporty else Color(0.08, 0.08, 0.085), 10)
		# The thread on the inside of the rim.
		var seam := PackedVector3Array()
		for i in 15:
			var a := lerpf(-0.6, PI * 0.5, i / 14.0)
			seam.append(Vector3(side * cos(a), sin(a), 0.0) * 0.1645 + Vector3(0, 0, -0.004))
		KitShapes.tube(kit, skin, seam, 0.0018, look.stitch, 4)
		# A flat spoke with four buttons, and a paddle behind it to change gears.
		KitShapes.pad(kit, "gunmetal", Vector3(side * 0.110, -0.004, 0.004), Vector3(0.115, 0.046, 0.016), Color.WHITE, 0.25, Basis(Vector3.BACK, side * 0.10), 12)
		for i in 4:
			var spot := Vector3(side * (0.098 + 0.028 * (i % 2)), 0.008 - 0.020 * (i / 2), -0.006)
			KitShapes.pad(kit, "gloss", spot, Vector3(0.022, 0.015, 0.008), DARK, 0.3, Basis.IDENTITY, 8)
		KitShapes.pad(kit, "gunmetal", Vector3(side * 0.122, 0.040, 0.034), Vector3(0.040, 0.095 if sporty else 0.05, 0.007), Color.WHITE, 0.4, Basis(Vector3.BACK, -side * 0.25), 10)
		# Stalks for the wipers and the turn signals stay behind the wheel.
		KitShapes.tube(kit, "car_dark", PackedVector3Array([Vector3(side * 0.03, 0.01, 0.060), Vector3(side * 0.10, 0.020, 0.058), Vector3(side * 0.150, 0.030, 0.054)]), 0.008, Color.WHITE, 8)
	for side: float in ([1.0, -1.0] if sporty else [0.0]): # One spoke down, or two.
		KitShapes.pad(kit, "gunmetal", Vector3(side * 0.028, -0.095, 0.004), Vector3(0.020 if sporty else 0.042, 0.115, 0.014), Color.WHITE, 0.25, Basis(Vector3.BACK, side * 0.12), 10)
	# The soft middle, with the badge on it.
	KitShapes.pad(kit, skin, Vector3(0, -0.006, 0.000), Vector3(0.128, 0.112 if not sporty else 0.095, 0.046), look.dash, 0.45, Basis.IDENTITY, 18)
	kit.bar("car_chrome", Vector3(0, 0.0, -0.018), Vector3(0, 0.0, -0.0265), 0.021, 0.019, 24)
	kit.bar("gloss", Vector3(0, 0.0, -0.026), Vector3(0, 0.0, -0.0275), 0.016, 0.016, 20, DARK)
	KitShapes.text(kit, "car_chrome", "R", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.0, -0.0285)), 0.022, Color.WHITE, 0.001)
	kit.bar("car_dark", Vector3(0, 0, 0.01), Vector3(0, 0, 0.14), 0.034, 0.040, 14)
	return kit.make_node("SteeringWheel")
