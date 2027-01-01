class_name OpenHouses
extends Object
## Finds more buildings that can have a real inside.
##
## The map itself marks a few. This looks at all the others while the game loads: a
## building qualifies when it is shaped like a box, faces a street, and nothing stands
## in front of its door. Small ones become homes, and big ones office towers.

const BOX := 0.88              ## How much of its surrounding box it must fill.
## Only this far from the middle of the map. All 790 on the big map would take a phone
## too much memory: the game needed 720 MB instead of 370 MB.
const REACH := 250.0
const CELL := 8.0              ## The sidewalk is sorted into squares this wide.

var _city: Dictionary
var _pavement := {}            ## Square: the triangles of raised ground that touch it.
var _outlines: Array[PackedVector2Array] = []
var _boxes: Array[Rect2] = []
var _obstacles := {}           ## Square: things that stand there.


## Gives buildings an "entrance" like the ones from the map. "taken" has the numbers
## of buildings that are used for something else, like a shop.
static func open(city: Dictionary, taken: Array[int]) -> void:
	var finder := OpenHouses.new()
	finder._city = city
	finder._sort_sidewalk()
	for number in city.buildings.size():
		var building: Dictionary = city.buildings[number]
		if building.entrance or number in taken or building.rings.size() != 1:
			continue
		if maxf(absf(building.rings[0].points[0]), absf(building.rings[0].points[1])) > REACH:
			continue
		var entrance := finder._find_entrance(building, number)
		if entrance:
			building.entrance = entrance
	finder.free()


func _sort_sidewalk() -> void:
	for layer: String in ["pavement", "lot", "path"]: # All as high as the curb.
		var points: Array = _city.ground[layer]
		for i in range(0, points.size(), 6):
			var triangle := PackedVector2Array([Vector2(points[i], points[i + 1]), Vector2(points[i + 2], points[i + 3]), Vector2(points[i + 4], points[i + 5])])
			var low := (triangle[0].min(triangle[1]).min(triangle[2]) / CELL).floor()
			var high := (triangle[0].max(triangle[1]).max(triangle[2]) / CELL).floor()
			for x in range(int(low.x), int(high.x) + 1):
				for y in range(int(low.y), int(high.y) + 1):
					_pavement.get_or_add(Vector2i(x, y), []).append(triangle)
	for building: Dictionary in _city.buildings:
		var outline := _get_outline(building)
		var box := Rect2(outline[0], Vector2.ZERO)
		for point in outline:
			box = box.expand(point)
		_outlines.append(outline)
		_boxes.append(box)
	for kind: String in ["trees", "lamps", "hydrants", "bins", "benches", "bike_racks"]:
		var things: Array = _city.get(kind, [])
		for i in range(0, things.size(), 3):
			var spot := Vector2(things[i], things[i + 1])
			_obstacles.get_or_add(Vector2i((spot / CELL).floor()), []).append(spot)


static func _get_outline(building: Dictionary) -> PackedVector2Array:
	var points: Array = building.rings[0].points
	var outline := PackedVector2Array()
	for i in range(0, points.size() - 2, 2):
		outline.append(Vector2(points[i], points[i + 1]))
	return outline


## Is this spot inside some other building?
func _is_taken(spot: Vector2, own_number: int) -> bool:
	for i in _boxes.size():
		if i != own_number and _boxes[i].has_point(spot) and Geometry2D.is_point_in_polygon(spot, _outlines[i]):
			return true
	return false


func _find_entrance(building: Dictionary, number: int) -> Dictionary:
	var ring: Dictionary = building.rings[0]
	var points := _outlines[number]
	var area := 0.0
	for i in points.size():
		area += points[i].cross(points[(i + 1) % points.size()]) / 2.0
	# The smallest box around it has one side along one of the walls.
	var along := Vector2.ZERO
	var smallest := INF
	for i in points.size():
		var edge := points[(i + 1) % points.size()] - points[i]
		if edge.length() < 1.0:
			continue
		var size := _measure(points, edge.normalized()).size
		if size.x * size.y < smallest:
			smallest = size.x * size.y
			along = edge.normalized()
	if absf(area) < smallest * BOX:
		return {}
	for point in points: # The invisible wall around the map must not cut through a room.
		if maxf(absf(point.x), absf(point.y)) > _city.half_size - 2.5:
			return {}
	# The corners it does not fill may not reach into a neighbor, or onto the road.
	var whole := _measure(points, along).grow(-0.35)
	for x in 9:
		for y in 9:
			if x % 8 and y % 8:
				continue
			var at := whole.position + whole.size * Vector2(x, y) / 8.0
			var spot := along * at.x + Vector2(-along.y, along.x) * at.y
			if not Geometry2D.is_point_in_polygon(spot, points) and (_is_taken(spot, number) or not _is_raised(spot)):
				return {}

	var best := {}
	var best_width := 0.0
	for turn in 4:
		var side := along.rotated(turn * PI / 2.0).snapped(Vector2.ONE * 1e-6).normalized()
		var out := Vector2(-side.y, side.x)
		var box := _measure(points, side)
		var width := box.size.x
		var depth := box.size.y
		var kind := _get_kind(width, depth, building.height)
		if kind.is_empty() or width < best_width:
			continue
		if _count_walls(ring, out, 2) < width * 0.6:
			continue # Not on a street.
		var door := 1.5 if kind == "home" else width / 2.0
		if not _is_clear(side * (box.position.x + door) + out * box.end.y, side, out, 0.75 if kind == "home" else 1.2, number):
			continue
		var middle := side * box.get_center().x + out * box.get_center().y
		best_width = width
		best = {
			"x": middle.x, "z": middle.y, "width": width, "depth": depth,
			"angle": atan2(out.x, out.y), "kind": kind,
			"blank": {
				"right": _count_walls(ring, side, 1) > depth * 0.4,
				"back": _count_walls(ring, -out, 1) > width * 0.4,
				"left": _count_walls(ring, -side, 1) > depth * 0.4,
			},
		}
	return best


static func _get_kind(width: float, depth: float, height: float) -> String:
	if width >= 6.4 and width <= 16.0 and depth >= 11.0 and depth <= 31.0 and height >= 6.0 and height <= 27.0:
		return "home"
	if width >= 15.0 and width <= 56.0 and depth >= 10.0 and depth <= 40.0 and height >= 12.0:
		return "tower"
	return ""


## How far it reaches: x is measured along one wall and y straight out of it.
static func _measure(points: PackedVector2Array, along: Vector2) -> Rect2:
	var out := Vector2(-along.y, along.x)
	var box := Rect2(points[0].dot(along), points[0].dot(out), 0.0, 0.0)
	for point in points:
		box = box.expand(Vector2(point.dot(along), point.dot(out)))
	return box


## The length of all walls of this kind that face this way: 1 touches the neighbors
## and 2 faces a street.
static func _count_walls(ring: Dictionary, out: Vector2, kind: int) -> float:
	var total := 0.0
	for i in ring.walls.size():
		if int(ring.walls[i]) != kind:
			continue
		var edge := Vector2(ring.points[i * 2 + 2] - ring.points[i * 2], ring.points[i * 2 + 3] - ring.points[i * 2 + 1])
		if edge.length() > 0.01 and Vector2(-edge.y, edge.x).normalized().dot(out) > 0.9:
			total += edge.length()
	return total


## Is there free sidewalk in front of the door?
func _is_clear(door: Vector2, side: Vector2, out: Vector2, half: float, number: int) -> bool:
	for far: float in [0.6, 1.2, 1.8]:
		for x: float in [-half, 0.0, half]:
			var spot := door + out * far + side * x
			if not _is_raised(spot) or _is_taken(spot, number):
				return false
	var cell := Vector2i((door / CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for thing: Vector2 in _obstacles.get(cell + Vector2i(x, y), []):
				var offset := thing - door
				if absf(offset.dot(side)) < half + 0.5 and offset.dot(out) > -0.5 and offset.dot(out) < 2.4:
					return false
	return true


func _is_raised(point: Vector2) -> bool:
	for triangle: PackedVector2Array in _pavement.get(Vector2i((point / CELL).floor()), []):
		if Geometry2D.point_is_inside_triangle(point, triangle[0], triangle[1], triangle[2]):
			return true
	return false
