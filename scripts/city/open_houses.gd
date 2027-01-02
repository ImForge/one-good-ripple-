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
	finder._open_the_middle(taken)
	finder.free()


# ---------- Close to where the game starts ----------

const START_REACH := 215.0     ## From the middle of the park.
const APART := 34.0            ## Meters between the doors this makes and the other ones.
const MOST := 16
const PART_WIDTHS: Array[float] = [24.0, 20.5, 18.5, 15.5]
const PART_DEPTHS: Array[float] = [18.0, 15.0, 12.5, 10.5]


## The houses around the park are big and have odd shapes, so none of them passes the
## test above. Out of some of those this cuts a piece shaped like a box, along the
## street. The piece becomes a tower with a lift, and the rest stays as it was.
func _open_the_middle(taken: Array[int]) -> void:
	if _city.get("is_middle_open", false):
		return # The city file is still in memory from last time, pieces and all.
	_city.is_middle_open = true
	var start := Vector2(_city.fountain.x, _city.fountain.z)
	var doors: Array[Vector2] = []
	var found: Array[Array] = [] # [how far, number]
	for number in _city.buildings.size():
		var building: Dictionary = _city.buildings[number]
		if building.entrance:
			var turn: float = building.entrance.angle
			doors.append(Vector2(building.entrance.x, building.entrance.z) + Vector2(sin(turn), cos(turn)) * building.entrance.depth / 2.0)
			continue
		if number in taken or building.rings.size() != 1 or building.height < 12.0 or building.height > 90.0:
			continue
		var far := INF
		for point in _outlines[number]:
			far = minf(far, point.distance_to(start))
		if far < START_REACH:
			found.append([far, number])
	found.sort()
	var made := 0
	for candidate in found + found: # A building as long as the whole block gets two.
		if made >= MOST:
			break
		var number: int = candidate[1]
		var part := _find_part(number, start, doors)
		if part.is_empty():
			continue
		if _cut_out(number, part):
			doors.append(part.door)
			made += 1


## The widest box along a street wall of this building with a free sidewalk in front.
func _find_part(number: int, start: Vector2, doors: Array[Vector2]) -> Dictionary:
	var building: Dictionary = _city.buildings[number]
	var ring: Dictionary = building.rings[0]
	var outline := _outlines[number]
	for width in PART_WIDTHS:
		var best := {}
		var nearest := INF
		for i in ring.walls.size():
			if int(ring.walls[i]) != 2:
				continue
			var from := Vector2(ring.points[i * 2], ring.points[i * 2 + 1])
			var to := Vector2(ring.points[i * 2 + 2], ring.points[i * 2 + 3])
			var length := from.distance_to(to)
			# Some wall stays on both sides, so no thin slices are left over.
			if length < width + 5.0:
				continue
			var side := (to - from) / length
			var out := Vector2(-side.y, side.x)
			var along := 2.5
			while along + width + 2.5 <= length:
				var door := from + side * (along + width / 2.0)
				var far := door.distance_to(start)
				if far < nearest and doors.all(func(other: Vector2) -> bool: return other.distance_to(door) > APART) \
						and _is_clear(door, side, out, 1.2, number):
					for depth in PART_DEPTHS:
						if _fits(outline, from + side * along, side, out, width, depth):
							nearest = far
							best = {corner = from + side * along, side = side, out = out, width = width, depth = depth, door = door}
							break
				along += 2.0
		if not best.is_empty():
			return best
	return {}


## Is all of this box inside the building, with some of the building left behind it?
func _fits(outline: PackedVector2Array, corner: Vector2, side: Vector2, out: Vector2, width: float, depth: float) -> bool:
	var box := PackedVector2Array([corner - side * 1.5 - out * 0.05, corner + side * (width + 1.5) - out * 0.05,
		corner + side * (width + 1.5) - out * (depth + 1.5), corner - side * 1.5 - out * (depth + 1.5)])
	return Geometry2D.clip_polygons(box, outline).is_empty()


func _cut_out(number: int, part: Dictionary) -> bool:
	var building: Dictionary = _city.buildings[number]
	var old: Dictionary = building.rings[0]
	var outline := _outlines[number]
	var side: Vector2 = part.side
	var out: Vector2 = part.out
	var a: Vector2 = part.corner
	var b: Vector2 = a + side * part.width
	# It reaches out over the street a little, so nothing thin remains in front of it.
	var hole := PackedVector2Array([a + out, b + out, b - out * part.depth, a - out * part.depth])
	var left := Geometry2D.clip_polygons(outline, hole)
	if left.size() != 1:
		return false
	var rest := left[0]
	if Geometry2D.is_polygon_clockwise(rest) != Geometry2D.is_polygon_clockwise(outline):
		rest.reverse()

	var points := []
	var walls := []
	for i in rest.size():
		var next := rest[(i + 1) % rest.size()]
		points.append_array([rest[i].x, rest[i].y])
		# A new wall is the same kind as the old one it was part of. The ones around
		# the hole touch the new piece, so they have no windows.
		var middle := (rest[i] + next) / 2.0
		var kind := 1
		for k in old.walls.size():
			var from := Vector2(old.points[k * 2], old.points[k * 2 + 1])
			var to := Vector2(old.points[k * 2 + 2], old.points[k * 2 + 3])
			if Geometry2D.get_closest_point_to_segment(middle, from, to).distance_to(middle) < 0.03:
				kind = int(old.walls[k])
				break
		walls.append(kind)
	points.append_array([rest[0].x, rest[0].y])
	var roof := []
	for corner in Geometry2D.triangulate_polygon(rest):
		roof.append_array([rest[corner].x, rest[corner].y])
	if roof.is_empty():
		return false

	var piece := building.duplicate(true)
	var at: Vector2 = a + side * part.width / 2.0 - out * part.depth / 2.0
	var back_a: Vector2 = a - out * part.depth
	var back_b: Vector2 = b - out * part.depth
	piece.entrance = {
		"x": at.x, "z": at.y, "width": part.width, "depth": part.depth, "angle": atan2(out.x, out.y),
		"kind": "tower", "blank": {"right": true, "back": true, "left": true},
	}
	piece.rings = [{"points": [a.x, a.y, b.x, b.y, back_b.x, back_b.y, back_a.x, back_a.y, a.x, a.y], "walls": [2, 1, 1, 1]}]
	piece.roof = [a.x, a.y, b.x, b.y, back_b.x, back_b.y, a.x, a.y, back_b.x, back_b.y, back_a.x, back_a.y]
	piece.bin = building.bin + str(_city.buildings.size() % 10) # Names and looks come from this number.
	building.rings = [{"points": points, "walls": walls}]
	building.roof = roof
	# At the end of the list, so every other building keeps its number.
	_city.buildings.append(piece)
	_outlines[number] = rest
	return true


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
