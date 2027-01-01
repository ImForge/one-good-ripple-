class_name GroundMap
extends RefCounted
## Answers "what is the ground here?" quickly: road, pavement, path, grass or lot.
##
## The city's ground is thousands of triangles. Checking all of them for every small thing
## would take seconds, so they are first sorted into squares, and only the few triangles
## of one square have to be checked.

const SQUARE := 8.0

var _squares := {} ## Vector2i: the corners of every triangle that touches this square.


## "points" is a flat list from city.json: x, z, x, z, ... Every three are a triangle.
func _init(points: Array) -> void:
	for i in range(0, points.size(), 6):
		var a := Vector2(points[i], points[i + 1])
		var b := Vector2(points[i + 2], points[i + 3])
		var c := Vector2(points[i + 4], points[i + 5])
		var low := (a.min(b).min(c) / SQUARE).floor()
		var high := (a.max(b).max(c) / SQUARE).floor()
		for x in range(int(low.x), int(high.x) + 1):
			for z in range(int(low.y), int(high.y) + 1):
				var key := Vector2i(x, z)
				if not _squares.has(key):
					_squares[key] = PackedVector2Array()
				_squares[key].append_array(PackedVector2Array([a, b, c]))


func has(spot: Vector3) -> bool:
	var point := Vector2(spot.x, spot.z)
	var near: PackedVector2Array = _squares.get(Vector2i((point / SQUARE).floor()), PackedVector2Array())
	for i in range(0, near.size(), 3):
		if Geometry2D.point_is_inside_triangle(point, near[i], near[i + 1], near[i + 2]):
			return true
	return false
