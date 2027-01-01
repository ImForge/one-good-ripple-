class_name HouseDetails
extends RefCounted
## Everything that sticks to the ordinary buildings: stone trim, air conditioners, flower
## boxes, drainpipes, shop signs, posters, graffiti, flags, and the machines on the roofs.
##
## The walls and windows are made in city_builder.gd. This walks along the same walls with
## the same sums, so that an air conditioner lands exactly in a window. It works on one block
## at a time, when detail_stream.gd asks for it.

const CURB := CityBuilder.CURB_HEIGHT
const BLOCK := 100.0
const VISIBLE_TO := 220.0
## name: [free space around it, size of its solid box]
const ROOF_THINGS := {
	"roof_house": [2.1, Vector3(2.5, 2.5, 2.9)],
	"roof_cooler": [1.5, Vector3(2.0, 1.4, 1.3)],
	"roof_skylight": [1.5, Vector3(2.2, 0.75, 1.4)],
	"roof_chimney": [0.8, Vector3(0.75, 2.0, 0.75)],
	"roof_pipes": [0.8, Vector3.ZERO],
	"roof_antenna": [0.9, Vector3.ZERO],
}

## How many of each thing there are so far. For the tests.
var counts := {}
## Block: the chimneys on its roofs. city_smoke.gd lets the closest ones smoke.
var chimneys := {}

var _city: Dictionary
var _shop_spots: Dictionary
var _blocks := {}            ## Vector2i: the numbers of the houses in this block.
var _rng := RandomNumberGenerator.new()
var _trim: DetailBatch       ## Stone bands: big and flat.
var _walls: DetailBatch
var _small: DetailBatch
var _roofs: DetailBatch
var _found_chimneys: Array[Vector3] = []
var _solid := {}             ## Size: where solid boxes of that size are.


func _init(city: Dictionary, shop_spots: Dictionary) -> void:
	_city = city
	_shop_spots = shop_spots
	for number in city.buildings.size():
		var building: Dictionary = city.buildings[number]
		if building.entrance:
			continue # These have real rooms, and look after themselves.
		var corner: Array = building.rings[0].points
		var key := Vector2i(floori(corner[0] / BLOCK), floori(corner[1] / BLOCK))
		if not _blocks.has(key):
			_blocks[key] = []
		_blocks[key].append(number)


func add_to(stream: DetailStream) -> void:
	stream.add_layer(BLOCK, VISIBLE_TO, _blocks.keys(), make_block)


## Runs on another processor core, and never twice at the same time.
func make_block(key: Vector2i) -> Dictionary:
	_trim = DetailBatch.new("Trim", BLOCK, VISIBLE_TO, false)
	_walls = DetailBatch.new("OnWalls", 50.0, 105.0, true)
	_small = DetailBatch.new("SmallOnWalls", 50.0, 75.0, false)
	_roofs = DetailBatch.new("OnRoofs", BLOCK, VISIBLE_TO, true)
	_solid = {}
	_found_chimneys = []
	for number: int in _blocks[key]:
		# Each house has its own luck, so changing one never changes the others.
		_rng.seed = 5000 + number
		_dress_building(_city.buildings[number], number)
		_fill_roof(_city.buildings[number])
	var nodes: Array[GeometryInstance3D] = []
	for batch: DetailBatch in [_trim, _walls, _small, _roofs]:
		for square: Vector2i in batch.get_squares():
			nodes.append_array(batch.make(square))
	if not _found_chimneys.is_empty():
		_remember_chimneys.call_deferred(key, _found_chimneys)
	return {nodes = nodes, boxes = _solid}


func _remember_chimneys(key: Vector2i, found: Array[Vector3]) -> void:
	chimneys[key] = found


func _add(batch: DetailBatch, kind: String, place: Transform3D, size := Vector3.ZERO) -> void:
	batch.add(kind, place)
	counts[kind] = counts.get(kind, 0) + 1
	if size != Vector3.ZERO:
		if not _solid.has(size):
			_solid[size] = [] as Array[Transform3D]
		_solid[size].append(place.translated_local(Vector3.UP * size.y / 2.0))


## One wall, with the same numbers that city_builder.gd uses.
class Wall:
	var from: Vector3
	var along: Vector3
	var out: Vector3
	var length: float
	var columns: int
	var column: float          ## How wide the piece of wall around one window is.
	var has_windows: bool
	var on_street: bool
	var shop: Array            ## [first column, columns, ...] when a real shop is here.
	var turn: Basis

	func at(distance: float, height: float) -> Transform3D:
		return Transform3D(turn, from + along * distance + Vector3.UP * height)

	func has_shop_at(k: int) -> bool:
		return not shop.is_empty() and k >= shop[0] and k < shop[0] + shop[1]


func _find_walls(building: Dictionary, number: int) -> Array[Wall]:
	var walls: Array[Wall] = []
	for r in building.rings.size():
		var points: Array = building.rings[r].points
		var kinds: Array = building.rings[r].walls
		for i in kinds.size():
			var wall := Wall.new()
			wall.from = Vector3(points[i * 2], 0.0, points[i * 2 + 1])
			var to := Vector3(points[i * 2 + 2], 0.0, points[i * 2 + 3])
			wall.length = wall.from.distance_to(to)
			if wall.length < 0.01:
				continue
			wall.along = (to - wall.from) / wall.length
			wall.out = Vector3(-wall.along.z, 0.0, wall.along.x)
			wall.turn = Basis(wall.along, Vector3.UP, wall.out)
			var columns := floori(wall.length / CityBuilder.WINDOW_SPACING + 0.3)
			wall.has_windows = kinds[i] != 1 and columns > 0
			wall.on_street = kinds[i] == 2
			wall.columns = maxi(columns, 1)
			wall.column = wall.length / wall.columns
			wall.shop = _shop_spots.get("%d %d %d" % [number, r, i], [])
			walls.append(wall)
	return walls


func _dress_building(building: Dictionary, number: int) -> void:
	var height: float = building.height
	var floors := maxi(1, roundi(height / CityBuilder.FLOOR_HEIGHT))
	var story := height / floors
	var seed_value: float = roundf(building.seed * 255.0) / 255.0
	var paint := Color(building.color[0], building.color[1], building.color[2])
	var is_shop := seed_value > 0.45
	var is_tall := height > 32.0
	var has_escape := is_shop and not is_tall and floors >= 4 and floors <= 7
	var walls := _find_walls(building, number)
	var longest: Wall = null # The fire escape hangs here.
	for wall in walls:
		if wall.on_street and wall.length > 3.5 and (longest == null or wall.length > longest.length):
			longest = wall

	var coolers := _rng.randf_range(0.03, 0.20)         # How many windows have one.
	var gardeners := _rng.randf_range(0.0, 0.30) if not is_shop else _rng.randf_range(0.0, 0.10)
	var has_corner_stones := not is_tall and floors >= 3 and _rng.randf() < 0.45
	var kit := MeshKit.new()
	for wall in walls:
		if wall.length > 4.0 and (wall.on_street or (is_tall and wall.has_windows)):
			_add_trim(kit, wall, paint, height, floors, story, is_tall, has_corner_stones)
		if wall.has_windows:
			_dress_windows(wall, floors, story, coolers, gardeners, longest if has_escape else null)
			if not is_tall and wall.length > 5.0 and _rng.randf() < 0.7:
				_add_drainpipe(kit, wall, height)
		if wall.on_street:
			if is_shop:
				_dress_shops(wall, story, building.seed)
			else:
				_dress_ground_floor(wall)
		elif wall.length > 4.0 and _rng.randf() < 0.35:
			var size := minf(wall.length * 0.5, _rng.randf_range(1.6, 2.8))
			_add(_small, "graffiti%d" % (_rng.randi() % 5),
				wall.at(_rng.randf_range(size / 2.0, wall.length - size / 2.0), 1.45).scaled_local(Vector3(size, size, 1.0)))
	if longest and longest.length > 6.0:
		if floors >= 5 and not longest.has_shop_at(0):
			_add(_small, "standpipe", longest.at(longest.column * 0.06 + 0.25, CURB))
		if (is_tall and _rng.randf() < 0.7) or (not has_escape and _rng.randf() < 0.10):
			for k: int in [0, 1] if is_tall else [0]:
				var middle := longest.columns / 2 + k * 2
				if middle < longest.columns:
					_add(_walls, "wall_flag", longest.at(longest.column * middle, story * 1.18))
	if not kit.is_empty():
		_trim.add_kit(kit, walls[0].from)


## Bands of stone around the building, strips between the windows of tall ones, and big
## pale stones at the corners of some brick ones.
func _add_trim(kit: MeshKit, wall: Wall, paint: Color, height: float, floors: int, story: float, is_tall: bool, has_corner_stones: bool) -> void:
	var half := wall.length / 2.0
	if is_tall:
		# The walls are less colorful than their paint. See facade.gdshader.
		var gray := paint.get_luminance()
		var pale := paint.lerp(Color(gray, gray, gray), 0.5).lightened(0.06)
		for level: int in [3, floors - 2]:
			var band := wall.at(half, story * level)
			kit.box("trim_stone", band.origin + wall.out * 0.10, Vector3(wall.length + 0.2, 0.34, 0.24), pale, wall.turn)
			kit.box("trim_stone", band.origin + wall.out * 0.16 + Vector3.UP * 0.20, Vector3(wall.length + 0.3, 0.10, 0.36), pale.lightened(0.1), wall.turn)
		if wall.columns >= 4:
			# A strip at both ends, and one after every second or third window between them.
			var every := 2 if wall.columns % 2 == 0 else 3
			var low := story * 3.0
			var high := story * (floors - 2)
			for k in range(0, wall.columns + 1):
				if k != 0 and k != wall.columns and k % every != 0:
					continue
				var x := clampf(k * wall.column, 0.22, wall.length - 0.22)
				kit.box("trim_stone", wall.at(x, (low + high) / 2.0).origin + wall.out * 0.05, Vector3(0.42, high - low, 0.12), pale, wall.turn)
	elif floors >= 4:
		var band := wall.at(half, story * (floors - 1) + story * 0.06)
		kit.box("trim_stone", band.origin + wall.out * 0.05, Vector3(wall.length, 0.16, 0.12), Color(0.56, 0.53, 0.47), wall.turn)
	if has_corner_stones and wall.columns >= 2:
		var y := story + 0.34
		var wide := true
		while y < height - 0.5:
			var size := 0.46 if wide else 0.28
			for x: float in [size / 2.0, wall.length - size / 2.0]:
				kit.box("plain", wall.at(x, y).origin + wall.out * 0.012, Vector3(size, 0.36, 0.05), Color(0.70, 0.67, 0.60), wall.turn)
			y += 0.42
			wide = not wide


func _add_drainpipe(kit: MeshKit, wall: Wall, height: float) -> void:
	var metal: Color = [Color(0.17, 0.18, 0.18), Color(0.42, 0.44, 0.42), Color(0.28, 0.40, 0.34)][_rng.randi() % 3]
	var x := 0.13 if _rng.randf() < 0.5 else wall.length - 0.13
	# A real shop's wall starts right at its columns, so keep off those.
	if wall.has_shop_at(0 if x < 1.0 else wall.columns - 1):
		return
	var base := wall.at(x, 0.0).origin + wall.out * 0.09
	kit.bar("enamel", base + Vector3.UP * 0.35, base + Vector3.UP * (height + 0.2), 0.05, 0.05, 6, metal, false)
	kit.bar("enamel", base + Vector3.UP * 0.35, base + Vector3.UP * 0.18 + wall.out * 0.14, 0.05, 0.05, 6, metal)
	kit.box("enamel", base + Vector3.UP * (height + 0.25), Vector3(0.24, 0.22, 0.18), metal, wall.turn)
	var y := 1.6
	while y < height:
		kit.box("enamel", base + Vector3.UP * y - wall.out * 0.02, Vector3(0.16, 0.05, 0.14), metal, wall.turn)
		y += 2.8
	counts["drainpipe"] = counts.get("drainpipe", 0) + 1


func _dress_windows(wall: Wall, floors: int, story: float, coolers: float, gardeners: float, escape: Wall) -> void:
	# Higher up than this, nobody could see them from the street.
	for level in mini(floors, 12):
		if level == 0 and (wall.on_street or wall.columns < 2):
			continue
		for k in wall.columns:
			var first := maxi(0, (wall.columns - 2) / 2)
			if wall == escape and (k == first or k == first + 1):
				continue
			var sill := wall.at(wall.column * (k + 0.5), story * (level + 0.515 - 0.26))
			var luck := _rng.randf()
			if luck < coolers:
				_add(_walls, "air_conditioner", sill.translated(Vector3.UP * 0.02))
			elif wall.on_street and level <= 4 and luck < coolers + gardeners:
				var variant := _rng.randi() % 3
				_add(_small, "flower_box%d" % variant, sill.translated(Vector3.DOWN * 0.03))


func _dress_shops(wall: Wall, story: float, building_seed: float) -> void:
	var k := 0
	while k < wall.columns:
		var wide := mini(2, wall.columns - k)
		var is_real := wall.has_shop_at(k) or wall.has_shop_at(k + wide - 1)
		if wide == 2 and not is_real:
			# The same sum as for the name over the window, so sign and name match.
			var kind := (roundi(roundf(building_seed * 255.0)) * 5 + k / 2 * 3) % 7
			if _rng.randf() < 0.6:
				_add(_walls, "shop_sign%d" % kind, wall.at(k * wall.column + 0.1, story * 1.13))
			var front := wall.at((k + 1) * wall.column, CURB)
			if kind in [3, 5] and _rng.randf() < 0.8:
				_add(_walls, "shop_stand%d" % kind, front, Vector3(1.7, 0.7, 0.9) if kind == 3 else Vector3(1.7, 0.5, 0.7))
			elif kind in [0, 6] and _rng.randf() < 0.7:
				_add(_walls, "menu_board", front.translated_local(Vector3(wall.column * 0.8, 0, 0)))
			elif _rng.randf() < 0.4:
				_add(_small, "hatch", front.translated_local(Vector3(0, 0, 0.95)))
			for side: float in [0.10, 0.90]:
				if _rng.randf() < 0.35:
					_add(_small, "wall_lamp", wall.at((k + side * 2.0) * wall.column, story * 0.985))
		k += 2


## The ground floor of a building where people live or work.
func _dress_ground_floor(wall: Wall) -> void:
	for k in range(1, wall.columns):
		var spot := wall.at(k * wall.column, 0.0)
		var luck := _rng.randf()
		if luck < 0.16:
			_add(_small, "wall_lamp", spot.translated(Vector3.UP * 2.35))
		elif luck < 0.25:
			for i in _rng.randi_range(1, 2):
				var place := spot.translated_local(Vector3((i - 0.5) * 0.44 - 0.22, 1.60 + _rng.randf_range(-0.08, 0.08), 0))
				place.basis = place.basis * Basis(Vector3.BACK, _rng.randf_range(-0.05, 0.05))
				_add(_small, "poster%d" % (_rng.randi() % 4), place)
		elif luck < 0.29:
			_add(_small, "graffiti%d" % (2 + _rng.randi() % 3), spot.translated(Vector3.UP * 1.25).scaled_local(Vector3(0.9, 0.9, 1.0)))
		if _rng.randf() < 0.35:
			var variant := _rng.randi() % 2
			_add(_small, "weeds%d" % variant, spot.translated_local(Vector3(_rng.randf_range(-0.8, 0.8), CURB, 0.06)))


# ---------- Roofs ----------

func _fill_roof(building: Dictionary) -> void:
	var roof: Array = building.roof
	var height: float = building.height
	var total := 0.0
	var sizes := PackedFloat32Array()
	for i in range(0, roof.size(), 6):
		var a := Vector2(roof[i], roof[i + 1])
		total += absf((Vector2(roof[i + 2], roof[i + 3]) - a).cross(Vector2(roof[i + 4], roof[i + 5]) - a)) / 2.0
		sizes.append(total)
	if total < 30.0:
		return
	var taken: Array[Vector3] = [] # x, z and how much space it needs.
	var towers: Array = _city.water_towers
	for i in range(0, towers.size(), 3):
		taken.append(Vector3(towers[i], towers[i + 1], 2.6))
	# tests/city_test.gd measures the height of every roof here, so it stays empty.
	taken.append(Vector3((roof[0] + roof[2] + roof[4]) / 3.0, (roof[1] + roof[3] + roof[5]) / 3.0, 1.2))

	var is_tall := height > 32.0
	var wanted: Array[String] = ["roof_house"]
	for i in clampi(int(total / 70.0), 2, 12):
		var luck := _rng.randf()
		if luck < (0.45 if is_tall else 0.20):
			wanted.append("roof_cooler")
		elif luck < 0.55:
			wanted.append("roof_pipes")
		elif luck < 0.70:
			wanted.append("roof_skylight")
		elif luck < 0.84:
			wanted.append("roof_antenna")
		else:
			wanted.append("roof_pipes" if is_tall else "roof_chimney")
	var first: Array = building.rings[0].points
	var angle := -atan2(first[3] - first[1], first[2] - first[0])
	for kind in wanted:
		var space: float = ROOF_THINGS[kind][0]
		for attempt in 12:
			var i := mini(sizes.bsearch(_rng.randf() * total), sizes.size() - 1) * 6
			var u := _rng.randf()
			var v := _rng.randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var a := Vector2(roof[i], roof[i + 1])
			var spot := a + (Vector2(roof[i + 2], roof[i + 3]) - a) * u + (Vector2(roof[i + 4], roof[i + 5]) - a) * v
			if not taken.all(func(other: Vector3) -> bool: return spot.distance_to(Vector2(other.x, other.y)) > space + other.z):
				continue
			if _distance_to_edge(building, spot) < space + 0.3:
				continue
			taken.append(Vector3(spot.x, spot.y, space))
			var place := Transform3D(Basis(Vector3.UP, angle + PI / 2.0 * (_rng.randi() % 4)), Vector3(spot.x, height, spot.y))
			_add(_roofs, kind, place, ROOF_THINGS[kind][1])
			if kind == "roof_chimney":
				_found_chimneys.append(place * Vector3(0.0, 2.05, 0.0))
			break


func _distance_to_edge(building: Dictionary, spot: Vector2) -> float:
	var nearest := INF
	for ring: Dictionary in building.rings:
		var points: Array = ring.points
		for i in range(0, points.size() - 2, 2):
			var on_edge := Geometry2D.get_closest_point_to_segment(spot, Vector2(points[i], points[i + 1]), Vector2(points[i + 2], points[i + 3]))
			nearest = minf(nearest, on_edge.distance_to(spot))
	return nearest
