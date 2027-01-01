class_name HandThings
## Small things people hold or wear: phones, coffee, newspapers, headphones, hats.
##
## In a hand, +X points to the fingertips, +Y out of the palm and +Z to the thumb.
## On a head, +X points up and +Y to the face.

const SCARVES: Array[Color] = [Color(0.72, 0.18, 0.20), Color(0.16, 0.26, 0.45), Color(0.30, 0.42, 0.30), Color(0.78, 0.62, 0.30), Color(0.55, 0.55, 0.58), Color(0.40, 0.22, 0.42)]

static var _meshes := {}


static func make(what: String) -> MeshInstance3D:
	if not _meshes.has(what):
		var kit := MeshKit.new()
		match what:
			"phone": _draw_phone(kit)
			"cup": _draw_cup(kit)
			"newspaper": _draw_newspaper(kit)
			"headphones": _draw_headphones(kit)
			"cigarette": _draw_cigarette(kit)
			"brush": _draw_brush(kit)
			"fedora": _draw_hat(kit, 0.055, Color(0.09, 0.09, 0.10), Color(0.35, 0.05, 0.06))
			"sun_hat": _draw_hat(kit, 0.17, Color(0.98, 0.45, 0.70), Color(0.98, 0.85, 0.2))
			"cannoli": _draw_cannoli(kit)
			"dumbbell": _draw_dumbbell(kit)
			"sunglasses": _draw_sunglasses(kit)
			"backpack": _draw_backpack(kit)
			"scarf": _draw_scarf(kit, SCARVES[0])
			"earpiece": kit.box("plain", Vector3(0.045, 0.0, 0.082), Vector3(0.03, 0.012, 0.012), Color(0.05, 0.05, 0.05))
		_meshes[what] = kit.make_mesh()
	var thing := MeshInstance3D.new()
	thing.mesh = _meshes[what]
	thing.layers = 1 | EnterableBuilding.INDOOR_LAYER
	thing.visibility_range_end = 45.0
	return thing


static func _draw_sunglasses(kit: MeshKit) -> void:
	var dark := Color(0.04, 0.04, 0.05)
	for side: float in [-1.0, 1.0]:
		kit.bar("car_glass", Vector3(0.062, 0.112, side * 0.032), Vector3(0.062, 0.118, side * 0.032), 0.026, 0.026, 14)
		kit.bar("plain", Vector3(0.070, 0.110, side * 0.058), Vector3(0.066, 0.010, side * 0.078), 0.003, 0.003, 5, dark)
	kit.bar("plain", Vector3(0.068, 0.118, -0.012), Vector3(0.068, 0.118, 0.012), 0.003, 0.003, 5, dark)


## On the back: +X points up along the spine, and +Y to the chest.
static func _draw_backpack(kit: MeshKit) -> void:
	var cloth := Color(0.62, 0.24, 0.14)
	kit.box("cloth", Vector3(-0.02, -0.20, 0), Vector3(0.44, 0.15, 0.29), cloth)
	kit.box("cloth", Vector3(-0.10, -0.29, 0), Vector3(0.22, 0.06, 0.22), cloth.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		kit.box("cloth", Vector3(0.12, 0.13, side * 0.11), Vector3(0.20, 0.012, 0.045), cloth.darkened(0.45), Basis(Vector3.BACK, 0.25))
		kit.box("cloth", Vector3(0.215, -0.02, side * 0.11), Vector3(0.015, 0.28, 0.045), cloth.darkened(0.45))


## A scarf in any color, for the winter.
static func make_scarf() -> MeshInstance3D:
	var wool: Color = SCARVES.pick_random()
	if not _meshes.has(wool):
		var kit := MeshKit.new()
		_draw_scarf(kit, wool)
		_meshes[wool] = kit.make_mesh()
	var thing := make("scarf")
	thing.mesh = _meshes[wool]
	return thing


static func _draw_scarf(kit: MeshKit, wool: Color) -> void:
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		kit.bar("cloth", Vector3(0.02, cos(a) * 0.085 + 0.01, sin(a) * 0.085), Vector3(0.02, cos(b) * 0.085 + 0.01, sin(b) * 0.085), 0.036, 0.036, 8, wool.lightened(0.06 * (i % 2)), false)
	kit.box("cloth", Vector3(-0.14, 0.125, 0.05), Vector3(0.30, 0.02, 0.08), wool, Basis(Vector3.BACK, 0.12))


## Held up: +Z of the hand points along the thumb.
static func draw_umbrella(kit: MeshKit, cloth: Color) -> void:
	kit.bar("car_chrome", Vector3(0.08, 0.03, -0.12), Vector3(0.08, 0.03, 0.80), 0.006, 0.006, 7)
	kit.bar("wood", Vector3(0.08, 0.03, -0.14), Vector3(0.08, 0.03, 0.02), 0.013, 0.013, 8, Color(0.5, 0.35, 0.22))
	var rings: Array[Vector2] = [Vector2(0.02, 0.82), Vector2(0.22, 0.78), Vector2(0.40, 0.68), Vector2(0.52, 0.54)]
	for r in 3:
		for i in 10:
			var a := TAU * i / 10.0
			var b := TAU * (i + 1) / 10.0
			var p := [Vector3(0.08 + cos(a) * rings[r].x, 0.03 + sin(a) * rings[r].x, rings[r].y), Vector3(0.08 + cos(b) * rings[r].x, 0.03 + sin(b) * rings[r].x, rings[r].y),
				Vector3(0.08 + cos(b) * rings[r + 1].x, 0.03 + sin(b) * rings[r + 1].x, rings[r + 1].y), Vector3(0.08 + cos(a) * rings[r + 1].x, 0.03 + sin(a) * rings[r + 1].x, rings[r + 1].y)]
			var tint := cloth.lightened(0.05 * (i % 2))
			kit.corners("cloth", p[0], p[1], p[2], p[3], tint)
			kit.corners("cloth", p[3], p[2], p[1], p[0], tint.darkened(0.3))


static func _draw_phone(kit: MeshKit) -> void:
	var middle := Vector3(0.095, 0.038, 0.0)
	kit.box("car_dark", middle, Vector3(0.150, 0.008, 0.074))
	kit.box("car_chrome", middle, Vector3(0.146, 0.005, 0.0765))
	kit.box("screen", middle + Vector3.UP * 0.0045, Vector3(0.140, 0.001, 0.067), Color(0.75, 0.85, 1.0))
	# Three lenses on the back.
	for spot: Vector2 in [Vector2(0.055, 0.02), Vector2(0.055, 0.0), Vector2(0.037, 0.01)]:
		kit.bar("car_glass", middle + Vector3(spot.x, -0.003, spot.y), middle + Vector3(spot.x, -0.007, spot.y), 0.007, 0.007, 8)


static func _draw_cup(kit: MeshKit) -> void:
	var middle := Vector3(0.085, 0.045, 0.0)
	kit.bar("plain", middle - Vector3.BACK * 0.055, middle + Vector3.BACK * 0.060, 0.029, 0.040, 14, Color(0.93, 0.92, 0.88))
	kit.bar("cloth", middle - Vector3.BACK * 0.022, middle + Vector3.BACK * 0.030, 0.0335, 0.0385, 14, Color(0.50, 0.34, 0.20))
	kit.bar("plain", middle + Vector3.BACK * 0.060, middle + Vector3.BACK * 0.070, 0.042, 0.039, 14, Color(0.12, 0.10, 0.09))
	kit.box("plain", middle + Vector3(0.0, 0.026, 0.071), Vector3(0.012, 0.006, 0.002), Color(0.02, 0.02, 0.02))


static func _draw_newspaper(kit: MeshKit) -> void:
	var paper := Color(0.86, 0.84, 0.78)
	var ink := Color(0.30, 0.30, 0.31)
	var middle := Vector3(0.11, 0.035, 0.05)
	kit.box("plain", middle, Vector3(0.36, 0.010, 0.27), paper)
	kit.box("plain", middle + Vector3(0.135, 0.0055, 0.0), Vector3(0.035, 0.001, 0.23), Color(0.06, 0.06, 0.07))
	kit.box("plain", middle + Vector3(0.055, 0.0055, 0.055), Vector3(0.09, 0.001, 0.11), Color(0.45, 0.47, 0.50))
	for row in 11:
		for column: float in [-0.065, 0.055]:
			if column < 0.0 or row < 6:
				kit.box("plain", middle + Vector3(-0.165 + row * 0.022, 0.0055, column), Vector3(0.007, 0.001, 0.10), ink)


static func _draw_headphones(kit: MeshKit) -> void:
	var color := Color(0.75, 0.10, 0.12)
	var last := Vector3.ZERO
	for i in 13:
		var a := PI * i / 12.0
		var point := Vector3(0.075 + sin(a) * 0.125, 0.005, cos(a) * 0.092)
		if i > 0:
			kit.bar("car_dark", last, point, 0.009, 0.009, 6)
		last = point
	for side: float in [-1.0, 1.0]:
		kit.bar("cloth", Vector3(0.062, 0.005, side * 0.074), Vector3(0.062, 0.005, side * 0.094), 0.036, 0.038, 16, Color(0.08, 0.08, 0.08))
		kit.bar("painted_metal", Vector3(0.062, 0.005, side * 0.094), Vector3(0.062, 0.005, side * 0.110), 0.038, 0.028, 16, color)


static func _draw_cigarette(kit: MeshKit) -> void:
	kit.bar("plain", Vector3(0.150, 0.046, 0.012), Vector3(0.150, 0.022, 0.012), 0.0042, 0.0042, 6, Color(0.80, 0.52, 0.25))
	kit.bar("plain", Vector3(0.150, 0.022, 0.012), Vector3(0.150, -0.030, 0.012), 0.0040, 0.0040, 6, Color(0.95, 0.95, 0.93))
	kit.bar("brake_glow", Vector3(0.150, -0.030, 0.012), Vector3(0.150, -0.035, 0.012), 0.0042, 0.0036, 6)


static func _draw_brush(kit: MeshKit) -> void:
	kit.bar("painted_metal", Vector3(0.09, 0.035, -0.05), Vector3(0.09, 0.035, 0.09), 0.004, 0.005, 6, Color(0.10, 0.08, 0.10))
	kit.bar("car_chrome", Vector3(0.09, 0.035, 0.09), Vector3(0.09, 0.035, 0.11), 0.006, 0.008, 8)
	kit.bar("cloth", Vector3(0.09, 0.035, 0.11), Vector3(0.09, 0.035, 0.145), 0.008, 0.014, 8, Color(0.90, 0.35, 0.55))


## A crown with a band, and a brim that is as wide as you like.
static func _draw_hat(kit: MeshKit, brim: float, color: Color, band: Color) -> void:
	var up := Vector3.RIGHT
	var base := Vector3(0.150, 0.018, 0.0)
	kit.bar("cloth", base, base + up * 0.004, 0.105 + brim, 0.100 + brim, 24, color)
	kit.bar("cloth", base + up * 0.004, base + up * 0.075, 0.106, 0.098, 20, color)
	kit.bar("cloth", base + up * 0.075, base + up * 0.100, 0.098, 0.070, 20, color)
	kit.bar("cloth", base + up * 0.006, base + up * 0.034, 0.1085, 0.1065, 20, band)


static func _draw_dumbbell(kit: MeshKit) -> void:
	var middle := Vector3(0.095, 0.035, 0.0)
	kit.bar("car_chrome", middle - Vector3.BACK * 0.07, middle + Vector3.BACK * 0.07, 0.014, 0.014, 10)
	for side: float in [-1.0, 1.0]:
		var out := Vector3.BACK * side
		kit.bar("car_dark", middle + out * 0.065, middle + out * 0.095, 0.050, 0.062, 6)
		kit.bar("car_dark", middle + out * 0.095, middle + out * 0.135, 0.062, 0.062, 6)
		kit.bar("car_dark", middle + out * 0.135, middle + out * 0.150, 0.062, 0.046, 6)
		kit.bar("painted_metal", middle + out * 0.150, middle + out * 0.151, 0.030, 0.030, 12, Color(0.85, 0.65, 0.15))


static func _draw_cannoli(kit: MeshKit) -> void:
	var middle := Vector3(0.10, 0.045, 0.0)
	kit.bar("cloth", middle - Vector3.BACK * 0.055, middle + Vector3.BACK * 0.055, 0.017, 0.017, 10, Color(0.72, 0.44, 0.20))
	for side: float in [-1.0, 1.0]:
		kit.bar("plain", middle + Vector3.BACK * side * 0.050, middle + Vector3.BACK * side * 0.068, 0.016, 0.006, 10, Color(0.97, 0.95, 0.88))
