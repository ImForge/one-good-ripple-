class_name StreetProps
extends Object
## The shapes of things found on the street. Each function returns one mesh, which
## the city then draws in many places. They stand on y = 0 and face +Z.

const IRON := Color(0.10, 0.12, 0.11)


## A New York "bishop's crook" lamp. Its arm reaches over the road.
static func lamp() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.25, 0), 0.24, 0.20, 10, IRON)
	kit.bar("painted_metal", Vector3(0, 0.25, 0), Vector3(0, 1.0, 0), 0.15, 0.10, 10, IRON)
	kit.bar("painted_metal", Vector3(0, 1.0, 0), Vector3(0, 6.4, 0), 0.075, 0.05, 8, IRON, false)
	# The crook: half a circle, made of short straight pieces.
	var last := Vector3(0, 6.4, 0)
	for i in range(1, 9):
		var angle := PI * i / 8.0
		var next := Vector3(0, 6.4 + sin(angle) * 0.75, 0.6 - cos(angle) * 0.6)
		kit.bar("painted_metal", last, next, 0.045, 0.045, 6, IRON, false)
		last = next
	kit.bar("painted_metal", last, last + Vector3.DOWN * 0.18, 0.05, 0.16, 8, IRON)
	kit.bar("painted_metal", last + Vector3.DOWN * 0.18, last + Vector3.DOWN * 0.26, 0.24, 0.24, 10, IRON)
	kit.bar("lamp_glow", last + Vector3.DOWN * 0.26, last + Vector3.DOWN * 0.60, 0.19, 0.09, 10, Color(0.95, 0.93, 0.88))
	return kit.make_mesh()


## A park lamp: a slim post with a glass globe.
static func park_lamp() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.12, 0), 0.20, 0.18, 8, IRON)
	kit.bar("painted_metal", Vector3(0, 0.12, 0), Vector3(0, 0.75, 0), 0.12, 0.07, 8, IRON)
	kit.bar("painted_metal", Vector3(0, 0.75, 0), Vector3(0, 3.25, 0), 0.05, 0.04, 8, IRON, false)
	kit.bar("painted_metal", Vector3(0, 3.25, 0), Vector3(0, 3.38, 0), 0.05, 0.13, 10, IRON)
	var rings := []
	for i in 9:
		var angle := PI * i / 8.0
		rings.append([Vector3(0, 3.57 - cos(angle) * 0.21, 0), sin(angle) * 0.19, sin(angle) * 0.19])
	for i in 8:
		kit.bar("lamp_glow", rings[i][0], rings[i + 1][0], maxf(rings[i][1], 0.001), maxf(rings[i + 1][1], 0.001), 12, Color(0.95, 0.93, 0.88), false)
	kit.bar("painted_metal", Vector3(0, 3.77, 0), Vector3(0, 3.90, 0), 0.07, 0.01, 8, IRON)
	return kit.make_mesh()


static func hydrant() -> ArrayMesh:
	var kit := MeshKit.new()
	var red := Color(0.55, 0.10, 0.08)
	var silver := Color(0.62, 0.62, 0.62)
	kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.08, 0), 0.19, 0.19, 10, IRON)
	kit.bar("painted_metal", Vector3(0, 0.08, 0), Vector3(0, 0.58, 0), 0.125, 0.115, 10, red)
	kit.bar("painted_metal", Vector3(0, 0.58, 0), Vector3(0, 0.63, 0), 0.16, 0.16, 10, silver)
	kit.bar("painted_metal", Vector3(0, 0.63, 0), Vector3(0, 0.76, 0), 0.14, 0.05, 10, silver)
	kit.bar("painted_metal", Vector3(0, 0.76, 0), Vector3(0, 0.82, 0), 0.035, 0.035, 5, silver)
	kit.bar("painted_metal", Vector3(0, 0.42, 0), Vector3(0, 0.42, 0.21), 0.075, 0.075, 8, silver)
	kit.bar("painted_metal", Vector3(-0.2, 0.44, 0), Vector3(0.2, 0.44, 0), 0.05, 0.05, 8, silver)
	return kit.make_mesh()


## The green wire bin on New York's corners.
static func bin() -> ArrayMesh:
	var kit := MeshKit.new()
	var green := Color(0.10, 0.22, 0.15)
	const RIBS := 18
	for i in RIBS:
		var out := Vector3(cos(TAU * i / RIBS), 0, sin(TAU * i / RIBS))
		kit.bar("painted_metal", out * 0.24 + Vector3.UP * 0.03, out * 0.31 + Vector3.UP * 0.88, 0.009, 0.009, 4, green, false)
	for ring: Vector2 in [Vector2(0.05, 0.25), Vector2(0.45, 0.28), Vector2(0.88, 0.315)]:
		kit.bar("painted_metal", Vector3(0, ring.x - 0.025, 0), Vector3(0, ring.x + 0.025, 0), ring.y, ring.y + 0.004, 18, green, ring.x < 0.1)
	kit.bar("plain", Vector3(0, 0.06, 0), Vector3(0, 0.60, 0), 0.21, 0.26, 12, Color(0.12, 0.12, 0.13))
	return kit.make_mesh()


static func bench() -> ArrayMesh:
	var kit := MeshKit.new()
	var slat := Color(0.62, 0.66, 0.55)
	for i in 4:
		kit.box("wood", Vector3(0, 0.45, -0.12 + i * 0.115), Vector3(1.8, 0.035, 0.09), slat)
	for i in 3:
		var tilt := Basis(Vector3.RIGHT, -0.18)
		kit.box("wood", Vector3(0, 0.60 + i * 0.13, -0.20 - i * 0.024), Vector3(1.8, 0.10, 0.03), slat, tilt)
	for x: float in [-0.75, 0.0, 0.75]:
		kit.box("painted_metal", Vector3(x, 0.215, 0.20), Vector3(0.05, 0.43, 0.05), IRON)
		kit.box("painted_metal", Vector3(x, 0.45, -0.20), Vector3(0.05, 0.90, 0.05), IRON, Basis(Vector3.RIGHT, -0.12))
		kit.box("painted_metal", Vector3(x, 0.42, 0.02), Vector3(0.05, 0.03, 0.44), IRON)
		kit.box("painted_metal", Vector3(x, 0.66, 0.02), Vector3(0.05, 0.03, 0.44), IRON)
		kit.box("painted_metal", Vector3(x, 0.55, 0.22), Vector3(0.05, 0.24, 0.03), IRON)
	return kit.make_mesh()


## A parked car, 4.6 m long, pointing along +X.
## A parked car. Far away, a much simpler one is drawn.
static func car(type: String, is_taxi: bool, is_close: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var shape := CarShape.new(kit, type, Color.WHITE)
	shape.draw_body(false, is_close)
	if is_taxi:
		add_taxi_sign(kit, shape)
	for x: float in [-shape.type.axle, shape.type.axle]:
		for side: float in [-1.0, 1.0]:
			CarShape.draw_wheel(kit, Vector3(x, shape.type.wheel, 0.79 * side), side, shape.type.wheel, is_close)
	return kit.make_mesh()


static func add_taxi_sign(kit: MeshKit, shape: CarShape) -> void:
	var top := CarShape._read(shape.type.roof, -0.40) + 0.03
	kit.block("car_dark", Vector3(-0.40, top, 0.0), Vector3(0.22, 0.03, 0.70))
	kit.block("lamp_glow", Vector3(-0.40, top + 0.03, 0.0), Vector3(0.16, 0.13, 0.62))
	for side: float in [-1.0, 1.0]: # A row of small black squares along the doors.
		for i in 16:
			kit.box("car_dark", shape.get_side(-1.05 + i * 0.13, 0.62 + 0.06 * (i % 2), side, 0.001), Vector3(0.065, 0.045, 0.012))


## The raised frame around a window, 1 m by 1 m. The city stretches it to fit.
static func window_frame() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box("plain", Vector3(-0.53, 0.0, 0.035), Vector3(0.09, 1.06, 0.07))
	kit.box("plain", Vector3(0.53, 0.0, 0.035), Vector3(0.09, 1.06, 0.07))
	kit.box("plain", Vector3(0, 0.0, 0.02), Vector3(1.0, 0.035, 0.04))
	kit.box("plain", Vector3(0, 0.57, 0.06), Vector3(1.28, 0.11, 0.12))
	kit.box("plain", Vector3(0, -0.55, 0.085), Vector3(1.24, 0.06, 0.17))
	return kit.make_mesh()


## One tree, 10 m tall. "variant" changes where its branches go.
## From far away a third of the leaves, drawn larger, and a bare trunk look the same.
static func tree(variant: int, is_far := false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + variant
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_limb(bark, Vector3(0, -0.1, 0), Vector3(0, 0.5, 0), 0.30, 0.21, 9)
	_limb(bark, Vector3(0, 0.5, 0), Vector3(0.05, 3.6, 0), 0.21, 0.16, 9)
	_limb(bark, Vector3(0.05, 3.6, 0), Vector3(-0.05, 7.6, 0.1), 0.16, 0.05, 7)
	var clumps: Array[Vector3] = [Vector3(0, 8.3, 0)]
	for i in 8:
		var angle := TAU * i / 8.0 + rng.randf_range(-0.3, 0.3)
		var start := Vector3(0, rng.randf_range(3.3, 5.6), 0)
		var reach := rng.randf_range(1.5, 2.4)
		var end := Vector3(cos(angle) * reach, start.y + rng.randf_range(1.0, 2.3), sin(angle) * reach)
		if not is_far:
			_limb(bark, start, end, 0.085, 0.025, 5)
		clumps.append(end)
		clumps.append(end * Vector3(0.55, 1.0, 0.55) + Vector3.UP * rng.randf_range(0.5, 1.4))
	bark.generate_tangents()
	var mesh := bark.commit()

	# Leaves: cards facing every way, crowded around the ends of the branches.
	var middle := Vector3(0, 6.2, 0)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	for clump in clumps:
		for i in 6:
			# Kept within a meter, so no card floats alone outside the tree.
			var drift := Vector3(rng.randfn(0, 0.55), rng.randfn(0, 0.45), rng.randfn(0, 0.55)).limit_length(0.9)
			var center := clump + drift
			var turn := Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
			var half := rng.randf_range(0.75, 1.15) * (1.45 if is_far else 1.0)
			if is_far and i % 3:
				continue
			var outward := ((center - middle) * Vector3(1, 0.9, 1)).normalized()
			# Leaves deep inside the tree get less light.
			var light := clampf(0.45 + 0.24 * (center - middle).length(), 0.5, 1.15)
			leaves.set_color(Color(light, light, light))
			for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
				leaves.set_uv(corner * Vector2(0.5, -0.5) + Vector2(0.5, 0.5))
				leaves.set_normal((outward + turn * Vector3(corner.x, corner.y, 0) * 0.35).normalized())
				leaves.add_vertex(center + turn * Vector3(corner.x, corner.y, 0) * half)
	leaves.commit(mesh)
	return mesh


static func _limb(tool: SurfaceTool, from: Vector3, to: Vector3, radius_from: float, radius_to: float, sides: int) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.FORWARD).normalized()
	var other := along.cross(side)
	for i in sides:
		for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]:
			var angle := TAU * (i + k.x) / sides
			var out := side * cos(angle) + other * sin(angle)
			tool.set_normal(out)
			tool.set_uv(Vector2(float(i + k.x) / sides * 2.0, (0.0 if k.y == 0 else from.distance_to(to)) * 0.7))
			tool.add_vertex((from + out * radius_from) if k.y == 0 else (to + out * radius_to))
