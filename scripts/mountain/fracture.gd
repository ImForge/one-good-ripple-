class_name Fracture
## Breaks a flat slab into pieces that nobody drew: procedural destruction.
##
## It throws a few random points onto the slab. Every point then owns the part that is
## closer to it than to any other point, which gives the sharp-edged shapes that real
## concrete breaks into. These shapes are called Voronoi cells.

## The outlines of the pieces, seen from above, for a slab this wide and long.
static func split(size: Vector2, pieces: int, dice: RandomNumberGenerator) -> Array[PackedVector2Array]:
	var seeds := PackedVector2Array()
	for i in pieces:
		seeds.append(Vector2(dice.randf_range(-0.5, 0.5), dice.randf_range(-0.5, 0.5)) * size)
	var shapes: Array[PackedVector2Array] = []
	for own in seeds:
		var half := size / 2.0
		var shape := PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
		for other in seeds:
			if other != own:
				shape = _cut(shape, (own + other) / 2.0, (other - own).normalized())
		if shape.size() >= 3:
			shapes.append(shape)
	return shapes


## Keeps only what lies behind a line.
static func _cut(shape: PackedVector2Array, on_line: Vector2, away: Vector2) -> PackedVector2Array:
	var left := PackedVector2Array()
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var far_a := (a - on_line).dot(away)
		var far_b := (b - on_line).dot(away)
		if far_a <= 0.0:
			left.append(a)
		if (far_a < 0.0 and far_b > 0.0) or (far_a > 0.0 and far_b < 0.0):
			left.append(a.lerp(b, far_a / (far_a - far_b)))
	return left


static func get_area(shape: PackedVector2Array) -> float:
	var area := 0.0
	for i in shape.size():
		area += shape[i].cross(shape[(i + 1) % shape.size()]) / 2.0
	return absf(area)


static func get_middle(shape: PackedVector2Array) -> Vector2:
	var middle := Vector2.ZERO
	for point in shape:
		middle += point / shape.size()
	return middle


## One piece with thickness. "top" and "inside" are MeshKit materials. The broken edge is
## lighter than the old surface, and the lower side is a little smaller than the upper.
static func draw(kit: MeshKit, shape: PackedVector2Array, thick: float, top: String, inside: String) -> PackedVector3Array:
	var middle := get_middle(shape)
	var upper := PackedVector3Array()
	var lower := PackedVector3Array()
	for point in shape:
		var from := point - middle
		upper.append(Vector3(from.x, thick / 2.0, from.y))
		lower.append(Vector3(from.x * 0.9, -thick / 2.0, from.y * 0.9))
	for i in shape.size():
		var next := (i + 1) % shape.size()
		for face: Array in [[top, Vector3(0.0, thick / 2.0, 0.0), upper[i], upper[next], Vector3.UP, Color(0.42, 0.42, 0.44)], [inside, Vector3(0.0, -thick / 2.0, 0.0), lower[next], lower[i], Vector3.DOWN, Color(0.55, 0.54, 0.52)]]:
			for point: Vector3 in [face[1], face[2], face[3]]:
				kit.add_vertex(face[0], point, face[4], face[5])
		kit.corners(inside, lower[next], upper[next], upper[i], lower[i], Color(0.72, 0.70, 0.66))
	upper.append_array(lower)
	return upper
