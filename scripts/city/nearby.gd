class_name Nearby
extends RefCounted
## Answers "which of these thousands of things are close to here?" quickly.
##
## Checking every lamp on a big map takes too long. So the map is cut into squares,
## and every square keeps a list of the numbers of the things in it. Then only a few
## squares have to be looked at, however big the map gets.

const SQUARE := 40.0

var _squares := {}             ## Vector2i: PackedInt32Array


func add(number: int, where: Vector3) -> void:
	_put(number, _find_square(where.x, where.z))


## For something larger, like a street: it is in every square its box touches.
func add_area(number: int, area: Rect2) -> void:
	var low := _find_square(area.position.x, area.position.y)
	var high := _find_square(area.end.x, area.end.y)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			_put(number, Vector2i(x, z))


## Everything in the squares within this distance. Some of it can be a little farther
## away, so check the real distance if it matters. Nothing is in the list twice.
func find(where: Vector3, distance: float) -> PackedInt32Array:
	var found := {}
	var low := _find_square(where.x - distance, where.z - distance)
	var high := _find_square(where.x + distance, where.z + distance)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			for number: int in _squares.get(Vector2i(x, z), PackedInt32Array()):
				found[number] = true
	return PackedInt32Array(found.keys())


func _find_square(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / SQUARE), floori(z / SQUARE))


func _put(number: int, square: Vector2i) -> void:
	if not _squares.has(square):
		_squares[square] = PackedInt32Array()
	_squares[square].append(number)
