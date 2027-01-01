@tool
class_name CityBuilder
extends Node3D
## Builds the neighborhood from city/city.json.
##
## The file holds flat outlines and numbers, made from New York's own map data
## (see city/README.md). This script gives them height, materials and solid walls.
## "@tool" lets it run in the editor too, so you can see the city there.

const CITY_FILE := "res://city/city.json"

## The sidewalk is this much higher than the road, in meters.
const CURB_HEIGHT := 0.12
const FLOOR_HEIGHT := 3.5
const WINDOW_SPACING := 2.4
## Walls go a little above the roof, like on real New York buildings.
const PARAPET := 0.9
## Things are grouped into squares this wide. Each group is one object for the
## graphics card, and groups you can't see are skipped.
const CHUNK_SIZE := 100.0
const SMALL_CHUNK := 50.0

## Physics layers: the camera ignores the invisible walls at the map's edge.
const LAYER_WORLD := 1
const LAYER_MAP_EDGE := 2
const LAYER_PEOPLE := 4
const LAYER_LOOSE := 8

const CAR_COLORS: Array[Color] = [
	Color(0.80, 0.80, 0.79), Color(0.08, 0.08, 0.09), Color(0.33, 0.34, 0.36), Color(0.62, 0.63, 0.65),
	Color(0.12, 0.17, 0.30), Color(0.42, 0.06, 0.06), Color(0.16, 0.22, 0.18), Color(0.55, 0.50, 0.42),
]
const CAR_TYPES: Array[String] = ["sedan", "suv", "hatchback", "sedan", "suv", "van"]
const CLOSE_CARS := 48.0 ## Farther away than this, parked cars are drawn simpler.
const TAXI_YELLOW := Color(1.0, 0.80, 0.10)
## Every shop gets one of these over its window. They are all made up.
## In the same order as "kind" in shaders/rooms.gdshaderinc, so sign and window match.
const SHOPS: Array[Array] = [
	["BAKERY", "CAFE", "CAKES & PIES"], ["BOOKS", "RECORDS", "COMICS"], ["TAILOR", "LAUNDROMAT", "THRIFT SHOP", "SHOES"],
	["FRUIT MARKET", "DELI & GROCERY", "CORNER STORE"], ["PHARMACY", "BARBER", "OPTICIAN"], ["FLOWERS", "PLANTS & POTS"],
	["PIZZA", "NOODLES", "DINER", "TACOS"],
]

var city: Dictionary
## Which of the buildings you can enter have a gym downstairs.
const GYMS: Array[int] = [3, 6, 10]

var enterable: Array[EnterableBuilding] = []
var park_lamps: Array[Transform3D] = []
var shops: Array[ShopRoom] = []
var gas_stations: Array[GasStation] = []
var courts: Array[Court] = []
## How many ordinary buildings get a real shop you can enter, and what they sell.
const SHOP_COUNT := 20
const SHOP_KINDS: Array[String] = ["deli", "coffee", "thrift", "books", "pizza", "clothes", "flowers", "hardware"]
const SHOP_APART := 34.0

## A tree as street_props.gd makes it, 10 m tall: how far its leaves reach, and where they
## begin. Trunks stay at least TRUNK_ROOM away from a wall.
const CROWN_RADIUS := 4.5
const CROWN_BOTTOM := 3.8
const TRUNK_ROOM := 0.9
const HOUSE_SQUARE := 20.0

var tree_places: Array[Array] = [] ## [where and how it stands, which of the shapes]
var _houses_in := {}           ## Square of HOUSE_SQUARE meters: the houses a tree there could touch.
var _shop_spots := {}          ## "building ring wall": [first column, columns, kind, depth].


func _ready() -> void:
	city = (load(CITY_FILE) as JSON).data
	_build_ground()
	if not Engine.is_editor_hint():
		_plan_shops()
		_build_places()
	_build_buildings()
	_build_arch()
	_build_fountain()
	_build_trees()
	_build_water_towers()
	_build_street_things()
	_build_signs()
	_build_map_edge()
	if not Engine.is_editor_hint():
		add_child(StreetDetails.new(city, _shop_spots))


# ---------- Ground ----------

func _build_ground() -> void:
	var mesh := ArrayMesh.new()
	var solid := PackedVector3Array()
	for layer: String in ["road", "pavement", "path", "grass", "lot"]:
		var height := 0.0 if layer == "road" else CURB_HEIGHT
		_add_flat_surface(mesh, layer, city.ground[layer], height, solid)
	_add_flat_surface(mesh, "road_paint", city.crosswalks, 0.012, PackedVector3Array())
	_add_mesh("Ground", mesh)

	# The granite curbs: a small vertical face and a pale strip on top.
	var kit := MeshKit.new()
	kit.collide = true
	var granite := Color(0.78, 0.77, 0.75)
	var curbs: Array = city.curbs
	for i in range(0, curbs.size(), 4):
		# The road is on the other side here, so start and end are swapped.
		var from := Vector3(curbs[i + 2], 0.0, curbs[i + 3])
		var to := Vector3(curbs[i], 0.0, curbs[i + 1])
		var middle := (from + to) / 2.0 + Vector3.UP * CURB_HEIGHT / 2.0
		var half := (to - from) / 2.0
		kit.quad("stone", middle, half, Vector3.UP * CURB_HEIGHT / 2.0, granite)
		kit.collide = false
		var inward := half.normalized().cross(Vector3.UP) * -0.08
		kit.quad("stone", middle + Vector3.UP * (CURB_HEIGHT / 2.0 + 0.004) + inward, half, inward, granite)
		kit.collide = true
	add_child(kit.make_node("Curbs"))
	solid.append_array(kit.solid)
	add_child(MeshKit.solid_body("GroundBody", solid))

	# Where two map shapes meet there can be a gap thinner than a finger.
	# This solid floor just below makes sure nobody can ever fall through one.
	var safety := WorldBoundaryShape3D.new()
	safety.plane = Plane(Vector3.UP, -0.05)
	_add_shape("SafetyFloor", safety)

	# Plain ground that continues past the edge into the haze.
	var beyond := PlaneMesh.new()
	beyond.size = Vector2(1600, 1600)
	beyond.material = Surfaces.find("lot")
	_add_mesh("GroundBeyond", beyond).position.y = -0.3


func _add_flat_surface(mesh: ArrayMesh, material: String, points: Array, height: float, solid: PackedVector3Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_color(Color.WHITE)
	for i in range(0, points.size(), 2):
		var vertex := Vector3(points[i], height, points[i + 1])
		tool.add_vertex(vertex)
		solid.append(vertex)
	tool.set_material(Surfaces.find(material))
	tool.commit(mesh)


## The gas stations and courts we put on empty lots.
func _build_places() -> void:
	for place: Dictionary in city.places:
		if place.kind == "gas":
			var station := GasStation.new()
			station.name = "GasStation%d" % (gas_stations.size() + 1)
			station.setup(place)
			add_child(station)
			gas_stations.append(station)
		elif place.kind == "court":
			var court := Court.new()
			court.name = "Court%d" % (courts.size() + 1)
			court.setup(place)
			add_child(court)
			courts.append(court)


# ---------- Shops ----------

## Finds walls along the street with enough room behind them for a whole shop.
func _plan_shops() -> void:
	var found: Array[Dictionary] = []
	for number in city.buildings.size():
		var building: Dictionary = city.buildings[number]
		if building.entrance:
			continue
		for r in building.rings.size():
			var points: Array = building.rings[r].points
			var kinds: Array = building.rings[r].walls
			for i in kinds.size():
				if kinds[i] != 2:
					continue
				var from := Vector3(points[i * 2], 0.0, points[i * 2 + 1])
				var to := Vector3(points[i * 2 + 2], 0.0, points[i * 2 + 3])
				var length := from.distance_to(to)
				var columns := floori(length / WINDOW_SPACING + 0.3)
				if columns < 2 or length > 60.0:
					continue
				var column := length / columns
				var wide := 2 if column * 2.0 > 4.6 else 3
				if wide > columns:
					continue
				var along := (to - from) / length
				var out := Vector3(-along.z, 0.0, along.x)
				for start: int in [(columns - wide) / 2, 0, columns - wide]:
					var middle := from + along * column * (start + wide / 2.0)
					var deep := 0.0
					for depth: float in [7.6, 6.2, 5.2]:
						if _has_room_behind(building, middle, along, out, column * wide, depth):
							deep = depth
							break
					if deep > 0.0:
						found.append({key = "%d %d %d" % [number, r, i], middle = middle, start = start, wide = wide, depth = deep})
						break
	# The same shops every time, spread out over the whole map.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in range(found.size() - 1, 0, -1):
		var k := rng.randi() % (i + 1)
		var other := found[i]
		found[i] = found[k]
		found[k] = other
	# The first ones are close to where the game starts.
	var start_spot := Vector3(city.fountain.x, 0.0, city.fountain.z)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return roundi(a.middle.distance_to(start_spot) / 60.0) < roundi(b.middle.distance_to(start_spot) / 60.0))
	var chosen: Array[Vector3] = []
	for spot in found:
		if chosen.size() >= SHOP_COUNT:
			break
		if chosen.all(func(other: Vector3) -> bool: return other.distance_to(spot.middle) > SHOP_APART):
			_shop_spots[spot.key] = [spot.start, spot.wide, SHOP_KINDS[chosen.size() % SHOP_KINDS.size()], spot.depth]
			chosen.append(spot.middle)


func _has_room_behind(building: Dictionary, middle: Vector3, along: Vector3, out: Vector3, wide: float, deep: float) -> bool:
	var rings: Array[PackedVector2Array] = []
	for ring: Dictionary in building.rings:
		var line := PackedVector2Array()
		for i in range(0, ring.points.size() - 2, 2):
			line.append(Vector2(ring.points[i], ring.points[i + 1]))
		rings.append(line)
	for x: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		for z: float in [0.3, deep * 0.5, deep + 0.2]:
			var point := middle + along * x * (wide - 0.04) - out * z
			for r in rings.size():
				if Geometry2D.is_point_in_polygon(Vector2(point.x, point.z), rings[r]) != (r == 0):
					return false
	return true


func _add_shop(plan: Array, from: Vector3, along: Vector3, out: Vector3, column: float, story: float) -> void:
	var shop := ShopRoom.new()
	shop.name = "Shop%d" % (shops.size() + 1)
	shop.setup(plan[2], Vector3(column * plan[1], story * 0.94, plan[3]))
	shop.transform = Transform3D(Basis(along, Vector3.UP, out), from + along * column * (plan[0] + plan[1] / 2.0) + Vector3.UP * CURB_HEIGHT)
	add_child(shop)
	shops.append(shop)


# ---------- Buildings ----------

func _build_buildings() -> void:
	# Sort the buildings into chunks by where their first corner is.
	var chunks := {}
	for number in city.buildings.size():
		var building: Dictionary = city.buildings[number]
		if building.entrance:
			var home := EnterableBuilding.new()
			home.name = "Building%s" % building.bin
			home.has_gym = enterable.size() in GYMS
			home.setup(building)
			add_child(home)
			enterable.append(home)
			continue
		var corner: Array = building.rings[0].points
		var key := Vector2i(floori(corner[0] / CHUNK_SIZE), floori(corner[1] / CHUNK_SIZE))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(number)

	var frames := {}
	for key: Vector2i in chunks:
		var walls := {"brick": SurfaceTool.new(), "stone": SurfaceTool.new()}
		var solid := PackedVector3Array()
		var details := MeshKit.new() # Roofs, cornices, awnings and fire escapes.
		for material: String in walls:
			walls[material].begin(Mesh.PRIMITIVE_TRIANGLES)
		for number: int in chunks[key]:
			var building: Dictionary = city.buildings[number]
			var material := "stone" if building.height > 32.0 else "brick"
			_add_building(building, number, walls[material], details, solid, frames)
		var mesh := ArrayMesh.new()
		for material: String in walls:
			walls[material].set_material(_wall_material(material))
			walls[material].commit(mesh)
		var suffix := "_%d_%d" % [key.x, key.y]
		_add_mesh("Buildings" + suffix, mesh)
		add_child(details.make_node("BuildingDetails" + suffix))
		add_child(MeshKit.solid_body("BuildingsBody" + suffix, solid))

	# Real, raised window frames up close. Farther away the painted ones are enough.
	var frame := StreetProps.window_frame()
	for key: Vector2i in frames:
		var node := _add_many("WindowFrames_%d_%d" % [key.x, key.y], frame, frames[key][0], frames[key][1])
		node.visibility_range_end = 75.0
		node.visibility_range_end_margin = 5.0


func _add_building(building: Dictionary, number: int, walls: SurfaceTool, details: MeshKit, solid: PackedVector3Array, frames: Dictionary) -> void:
	var height: float = building.height
	var floors := maxi(1, roundi(height / FLOOR_HEIGHT))
	var story := height / floors
	var seed_value: float = roundf(building.seed * 255.0) / 255.0
	# A quarter more, so it is the same whole number after any kind of rounding.
	var color := Color(building.color[0], building.color[1], building.color[2], (seed_value * 255.0 + 0.25) / 255.0)
	var paint := Color(building.color[0], building.color[1], building.color[2])
	# These must match shaders/facade.gdshader, which draws the flat version.
	var trim := Color(0.80, 0.78, 0.73) if seed_value < 0.62 else Color(0.25, 0.25, 0.26)
	var is_shop := seed_value > 0.45
	var is_tall := height > 32.0
	var has_escape := is_shop and not is_tall and floors >= 4 and floors <= 7
	var longest_street := 0.0
	var escape := []

	for r in building.rings.size():
		var ring: Dictionary = building.rings[r]
		var points: Array = ring.points
		var kinds: Array = ring.walls
		for i in kinds.size():
			var from := Vector3(points[i * 2], 0.0, points[i * 2 + 1])
			var to := Vector3(points[i * 2 + 2], 0.0, points[i * 2 + 3])
			var length := from.distance_to(to)
			if length < 0.01:
				continue
			# Fit a whole number of windows, so none is cut in half at a corner.
			var columns := floori(length / WINDOW_SPACING + 0.3)
			var has_windows: bool = kinds[i] != 1 and columns > 0
			var on_street: bool = kinds[i] == 2
			columns = maxi(columns, 1)
			var column := length / columns
			var code := floors + (0.25 if on_street else 0.0)

			walls.set_color(color)
			walls.set_uv2(Vector2(column, code if has_windows else -code))
			var tall := height + PARAPET
			var uv_size := Vector2(columns, floors * tall / height)
			var shop: Array = _shop_spots.get("%d %d %d" % [number, r, i], [])
			if shop.is_empty():
				_add_wall(walls, solid, from, to, Rect2(0, 0, 1, 1), tall, uv_size)
			else: # Leaves a hole for the shop.
				var a: float = float(shop[0]) / columns
				var b: float = float(shop[0] + shop[1]) / columns
				_add_wall(walls, solid, from, to, Rect2(0, 0, a, 1), tall, uv_size)
				_add_wall(walls, solid, from, to, Rect2(b, 0, 1.0 - b, 1), tall, uv_size)
				var top := story * 0.94 / tall
				_add_wall(walls, solid, from, to, Rect2(a, top, b - a, 1.0 - top), tall, uv_size)
				_add_shop(shop, from, (to - from) / length, Vector3(-(to - from).z, 0.0, (to - from).x) / length, column, story)

			var along := (to - from) / length
			var out := Vector3(-along.z, 0.0, along.x)
			var turn := Basis(along, Vector3.UP, out)
			var middle := (from + to) / 2.0
			details.quad("stone", middle + Vector3.UP * (height + PARAPET) - out * 0.12, along * length / 2.0, -out * 0.13, Color(0.7, 0.67, 0.6))
			if not has_windows:
				continue

			for level in floors:
				if level == 0 and on_street:
					continue # Doors and shops: the shader draws those.
				for k in columns:
					var spot := from + along * column * (k + 0.5) + Vector3.UP * story * (level + 0.515)
					var key := Vector2i(floori(spot.x / SMALL_CHUNK), floori(spot.z / SMALL_CHUNK))
					if not frames.has(key):
						frames[key] = [[] as Array[Transform3D], PackedColorArray()]
					frames[key][0].append(Transform3D(turn.scaled_local(Vector3(column * 0.40, story * 0.52, 1.0)), spot))
					frames[key][1].append(trim)

			if length > 3.5:
				# The cornice along the top, and a ledge above the ground floor.
				var top := height + PARAPET - 0.18
				var deep := 0.30 if is_tall else 0.42
				if on_street or is_tall:
					var ledge := paint.lightened(0.25) if is_tall else trim
					details.box("plain", middle + Vector3.UP * top + out * deep / 2.0, Vector3(length + 0.1, 0.18, deep), ledge, turn)
					details.box("plain", middle + Vector3.UP * (top - 0.24) + out * deep / 4.0, Vector3(length, 0.32, deep / 2.0), ledge.darkened(0.12), turn)
				if on_street:
					details.box("stone", middle + Vector3.UP * (story * 0.97) + out * 0.06, Vector3(length, 0.20, 0.14), Color(0.72, 0.68, 0.60), turn)
					var base: Array[Vector2] = [Vector2(0.0, length)]
					if not shop.is_empty():
						base = [Vector2(0.0, shop[0] * column), Vector2((shop[0] + shop[1]) * column, length)]
					for part in base:
						if part.y - part.x > 0.05:
							details.box("stone", from + along * (part.x + part.y) / 2.0 + Vector3.UP * 0.32 + out * 0.03, Vector3(part.y - part.x, 0.40, 0.07), Color(0.60, 0.57, 0.52), turn)
					if is_shop:
						_add_awnings(details, from, along, out, turn, columns, column, story, building.seed, shop)
					if length > longest_street:
						longest_street = length
						escape = [from, along, out, turn, columns, column]

	if has_escape and longest_street > 4.5:
		_add_fire_escape(details, escape, floors, story)

	var roof: Array = building.roof
	for i in range(0, roof.size(), 6):
		var a := Vector3(roof[i], height, roof[i + 1])
		var b := Vector3(roof[i + 2], height, roof[i + 3])
		var c := Vector3(roof[i + 4], height, roof[i + 5])
		for vertex: Vector3 in [a, b, c]:
			details.add_vertex("roof", vertex, Vector3.UP, Color.WHITE)
			solid.append(vertex)


## Adds an upright rectangle. Seen from outside, "from" is the left end. "part" says
## which piece of the wall to make: 0, 0, 1, 1 is all of it.
func _add_wall(tool: SurfaceTool, solid: PackedVector3Array, start: Vector3, end: Vector3, part: Rect2, height: float, uv_size: Vector2) -> void:
	if part.size.x < 0.001:
		return
	var up := Vector3.UP * height * part.size.y
	var from := start.lerp(end, part.position.x) + Vector3.UP * height * part.position.y
	var to := start.lerp(end, part.end.x) + Vector3.UP * height * part.position.y
	var direction := (to - from).normalized()
	# A rectangle is two triangles, so six corners.
	var corners: Array[Vector3] = [from, from + up, to + up, from, to + up, to]
	var low := part.position * uv_size
	var high := part.end * uv_size
	var uvs: Array[Vector2] = [
		low, Vector2(low.x, high.y), high,
		low, high, Vector2(high.x, low.y),
	]
	tool.set_normal(Vector3(-direction.z, 0.0, direction.x))
	for i in 6:
		tool.set_uv(uvs[i])
		tool.add_vertex(corners[i])
		solid.append(corners[i])


func _add_awnings(kit: MeshKit, from: Vector3, along: Vector3, out: Vector3, turn: Basis, columns: int, column: float, story: float, seed_value: float, shop: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value * 1000.0) + columns
	var cloth := Color.from_hsv(rng.randf(), 0.65, 0.36)
	# Shops are two windows wide. Not every shop has its awning out.
	var k := 0
	while k < columns:
		var wide := mini(2, columns - k)
		var has_awning := rng.randf() < 0.6
		var number := rng.randi()
		if not shop.is_empty() and k < shop[0] + shop[1] and k + wide > shop[0]:
			cloth = Color.from_hsv(rng.randf(), 0.65, 0.36) # A real shop is here already.
			k += wide
			continue
		if has_awning:
			var center := from + along * column * (k + wide / 2.0) + Vector3.UP * story * 0.76
			var span := column * wide - 0.3
			kit.box("cloth", center + out * 0.55 + Vector3.DOWN * 0.08, Vector3(span, 0.04, 1.15), cloth, turn * Basis(Vector3.RIGHT, 0.32))
			kit.box("cloth", center + out * 1.09 + Vector3.DOWN * 0.36, Vector3(span, 0.22, 0.02), cloth.lightened(0.08), turn)
		if column * wide > 2.4:
			var name_sign := Label3D.new()
			var names: Array = SHOPS[(roundi(seed_value * 255.0) * 5 + k / 2 * 3) % SHOPS.size()]
			name_sign.text = names[number % names.size()]
			name_sign.font_size = 72
			name_sign.outline_size = 0
			name_sign.pixel_size = minf(0.0052, (column * wide - 0.4) / (name_sign.text.length() * 50.0))
			name_sign.modulate = Color(0.95, 0.90, 0.78)
			name_sign.double_sided = false
			name_sign.transform = Transform3D(turn, from + along * column * (k + wide / 2.0) + Vector3.UP * story * 0.845 + out * 0.02)
			name_sign.visibility_range_end = 60.0
			add_child(name_sign)
		cloth = Color.from_hsv(rng.randf(), 0.65, 0.36)
		k += wide


## The iron stairs down the front of old apartment houses.
func _add_fire_escape(kit: MeshKit, wall: Array, floors: int, story: float) -> void:
	var from: Vector3 = wall[0]
	var along: Vector3 = wall[1]
	var out: Vector3 = wall[2]
	var turn: Basis = wall[3]
	var columns: int = wall[4]
	var column: float = wall[5]
	var iron := Color(0.09, 0.09, 0.10)
	var span := minf(2.0, columns) * column - 0.3
	var start := from + along * (column * maxi(0, (columns - 2) / 2) + 0.15 + span / 2.0)
	for level in range(1, floors):
		var deck := start + out * 0.55 + Vector3.UP * (story * level + 0.55)
		for i in 7:
			kit.box("painted_metal", deck + out * (i * 0.15 - 0.45), Vector3(span, 0.03, 0.05), iron, turn)
		for y: float in [0.45, 0.9]:
			kit.box("painted_metal", deck + out * 0.48 + Vector3.UP * y, Vector3(span, 0.03, 0.03), iron, turn)
			for side: float in [-1.0, 1.0]:
				kit.box("painted_metal", deck + along * side * span / 2.0 + Vector3.UP * y, Vector3(0.03, 0.03, 0.98), iron, turn)
		var posts := maxi(4, floori(span / 0.28))
		for i in posts + 1:
			kit.box("painted_metal", deck + out * 0.48 + along * (float(i) / posts - 0.5) * span + Vector3.UP * 0.45, Vector3(0.018, 0.9, 0.018), iron, turn)
		if level < floors - 1:
			# A steep ladder-stair up to the next deck, on alternating sides.
			var side := 1.0 if level % 2 else -1.0
			var foot := deck + along * side * (span / 2.0 - 0.35) + out * 0.18
			var top := deck - along * side * (span / 2.0 - 0.75) + out * 0.18 + Vector3.UP * story
			for rail: float in [-0.22, 0.22]:
				kit.bar("painted_metal", foot + out * rail, top + out * rail, 0.022, 0.022, 4, iron, false)
			for i in 11:
				kit.box("painted_metal", foot.lerp(top, (i + 0.5) / 11.0), Vector3(0.18, 0.02, 0.42), iron, turn)


func _wall_material(texture: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/facade.gdshader")
	Surfaces.set_textures(material, texture)
	material.set_shader_parameter("meters", 3.2 if texture == "stone" else 1.8)
	return material


# ---------- Landmarks ----------

func _build_arch() -> void:
	var kit := MeshKit.new()
	var solid := PackedVector3Array()
	var points: Array = city.arch
	for i in range(0, points.size(), 9):
		var a := Vector3(points[i], points[i + 1], points[i + 2])
		var b := Vector3(points[i + 3], points[i + 4], points[i + 5])
		var c := Vector3(points[i + 6], points[i + 7], points[i + 8])
		var normal := (c - a).cross(b - a).normalized()
		for vertex: Vector3 in [a, b, c]:
			kit.add_vertex("stone", vertex, normal, Color(0.97, 0.95, 0.90))
			solid.append(vertex)
	add_child(kit.make_node("WashingtonArch"))
	add_child(MeshKit.solid_body("WashingtonArchBody", solid))


func _build_fountain() -> void:
	var fountain := Fountain.new()
	fountain.name = "Fountain"
	fountain.setup(city.fountain)
	add_child(fountain)


# ---------- Things repeated many times ----------

func _build_trees() -> void:
	const VARIANTS := 3
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://assets/textures/bark_color.png")
	bark.normal_enabled = true
	bark.normal_texture = load("res://assets/textures/bark_normal.png")
	bark.roughness = 0.95
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://shaders/leaves.gdshader")
	leaves.set_shader_parameter("leaf_map", load("res://assets/textures/leaves.png"))
	var meshes: Array[ArrayMesh] = []
	for variant in VARIANTS:
		var mesh := StreetProps.tree(variant)
		mesh.surface_set_material(0, bark)
		mesh.surface_set_material(1, leaves)
		meshes.append(mesh)

	var groups := {}
	var body := StaticBody3D.new()
	body.name = "TreeTrunksBody"
	add_child(body)

	# Which houses are near each square of the map, so a tree only checks those.
	_houses_in.clear()
	for building: Dictionary in city.buildings:
		var points: Array = building.rings[0].points
		var area := Rect2(points[0], points[1], 0.0, 0.0)
		for i in range(0, points.size(), 2):
			area = area.expand(Vector2(points[i], points[i + 1]))
		area = area.grow(CROWN_RADIUS * 1.9)
		for x in range(floori(area.position.x / HOUSE_SQUARE), floori(area.end.x / HOUSE_SQUARE) + 1):
			for z in range(floori(area.position.y / HOUSE_SQUARE), floori(area.end.y / HOUSE_SQUARE) + 1):
				var square := Vector2i(x, z)
				if not _houses_in.has(square):
					_houses_in[square] = []
				_houses_in[square].append(building)

	# A fixed seed: every player must see the same trees.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1892
	var trees: Array = city.trees
	for i in range(0, trees.size(), 3):
		var wall := _find_wall(Vector2(trees[i], trees[i + 1]))
		if wall.z < TRUNK_ROOM:
			# Too close to a house. Written back, so everything else knows it too.
			trees[i] += wall.x * (TRUNK_ROOM - wall.z)
			trees[i + 1] += wall.y * (TRUNK_ROOM - wall.z)
			wall.z = TRUNK_ROOM
		var base := Vector3(trees[i], CURB_HEIGHT, trees[i + 1])
		var trunk_radius: float = trees[i + 2] / 200.0 # From centimeters across.
		var tall := clampf(5.0 + trunk_radius * 28.0, 5.5, 17.0) * rng.randf_range(0.9, 1.1)
		var scale_up := tall / 10.0
		var wide := scale_up * rng.randf_range(0.9, 1.1)
		var turn := rng.randf() * TAU
		# Next to a house, a tree leans toward the light and its crown stays slim.
		var too_wide := maxf(0.0, CROWN_RADIUS * wide - wall.z)
		var lean := minf(too_wide / (CROWN_BOTTOM * scale_up), 0.22)
		wide = minf(wide, (wall.z + lean * CROWN_BOTTOM * scale_up) / CROWN_RADIUS)
		# In a corner or a narrow gap, leaning can bring the top close to another house.
		var top := Vector2(trees[i] + wall.x * lean * tall, trees[i + 1] + wall.y * lean * tall)
		wide = maxf(minf(wide, _find_wall(top).z / CROWN_RADIUS), 0.3 * scale_up)
		var basis := Basis(Vector3.UP, turn).scaled(Vector3(wide, scale_up, wide))
		basis.y += Vector3(wall.x, 0.0, wall.y) * lean * scale_up

		var key := Vector3i(floori(base.x / CHUNK_SIZE), floori(base.z / CHUNK_SIZE), rng.randi() % VARIANTS)
		if not groups.has(key):
			groups[key] = [[] as Array[Transform3D], PackedColorArray()]
		groups[key][0].append(Transform3D(basis, base))
		tree_places.append([Transform3D(basis, base), key.z])
		var warm := rng.randf()
		groups[key][1].append(Color(0.92 + 0.28 * warm, 1.0, 0.85 + 0.15 * rng.randf()))

		var shape := CylinderShape3D.new()
		shape.radius = maxf(0.2 * wide, 0.1)
		shape.height = 3.0
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = base + Vector3.UP * 1.5
		body.add_child(collision)
	for key: Vector3i in groups:
		_add_many("Trees_%d_%d_%d" % [key.x, key.y, key.z], meshes[key.z], groups[key][0], groups[key][1])


## The closest house to a tree: x and y point away from its wall, and z says how many
## meters it is. Only looks as far as the crown of a big tree can reach.
func _find_wall(spot: Vector2) -> Vector3:
	var best := Vector3(0.0, 0.0, CROWN_RADIUS * 1.9)
	for building: Dictionary in _houses_in.get(Vector2i((spot / HOUSE_SQUARE).floor()), []):
		for ring: Dictionary in building.rings:
			var points: Array = ring.points
			for i in range(0, points.size() - 2, 2):
				var on_wall := Geometry2D.get_closest_point_to_segment(spot, Vector2(points[i], points[i + 1]), Vector2(points[i + 2], points[i + 3]))
				var away := spot - on_wall
				if away.length() < best.z and away.length() > 0.001:
					best = Vector3(away.x / away.length(), away.y / away.length(), away.length())
	return best


func _build_water_towers() -> void:
	var kit := MeshKit.new()
	var iron := Color(0.16, 0.16, 0.17)
	kit.bar("wood", Vector3(0, 2.4, 0), Vector3(0, 5.6, 0), 1.6, 1.5, 18, Color(0.75, 0.70, 0.66))
	for y: float in [2.7, 3.4, 4.2, 5.1]:
		kit.bar("painted_metal", Vector3(0, y, 0), Vector3(0, y + 0.05, 0), 1.62, 1.61, 18, iron, false)
	kit.bar("wood", Vector3(0, 5.6, 0), Vector3(0, 6.8, 0), 1.8, 0.02, 18, Color(0.45, 0.42, 0.40))
	kit.block("painted_metal", Vector3(0, 2.25, 0), Vector3(3.0, 0.15, 3.0), iron)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			kit.block("painted_metal", Vector3(x, 0, z), Vector3(0.16, 2.3, 0.16), iron)
		kit.bar("painted_metal", Vector3(x, 0.1, -1), Vector3(x, 2.2, 1), 0.03, 0.03, 4, iron)
		kit.bar("painted_metal", Vector3(-1, 0.1, x), Vector3(1, 2.2, x), 0.03, 0.03, 4, iron)
	var places: Array[Transform3D] = []
	var towers: Array = city.water_towers
	for i in range(0, towers.size(), 3):
		places.append(Transform3D(Basis.IDENTITY, Vector3(towers[i], towers[i + 2], towers[i + 1])))
	_add_many("WaterTowers", kit.make_mesh(), places)


func _build_street_things() -> void:
	_scatter("Lamps", StreetProps.lamp(), city.lamps, CURB_HEIGHT, Vector3(0.2, 3.0, 0.2), 200.0)
	_scatter("ParkLamps", StreetProps.park_lamp(), _find_lamp_spots(), CURB_HEIGHT, Vector3(0.2, 3.0, 0.2), 160.0)
	_scatter("Hydrants", StreetProps.hydrant(), city.hydrants, CURB_HEIGHT, Vector3(0.3, 0.9, 0.3), 70.0)
	_scatter("Bins", StreetProps.bin(), city.bins, CURB_HEIGHT, Vector3(0.6, 0.9, 0.6), 80.0)
	_scatter("Benches", StreetProps.bench(), city.benches, CURB_HEIGHT, Vector3(1.8, 0.9, 0.5), 90.0)

	_scatter("BikeRacks", BikeStands.make_rack(), city.bike_racks, CURB_HEIGHT, Vector3.ZERO, 80.0)
	_build_cars()
	if not Engine.is_editor_hint():
		add_child(BikeStands.new(city.motorcycles, city.bike_racks))


## Every parked car can be borrowed, so ParkedCars remembers which is which.
func _build_cars() -> void:
	var parked := ParkedCars.new()
	parked.name = "ParkedCars"
	var groups := {}
	for i in range(0, city.cars.size(), 4):
		var spot := ParkedCars.Spot.new()
		spot.place = Transform3D(Basis(Vector3.UP, city.cars[i + 2]), Vector3(city.cars[i], 0.0, city.cars[i + 1]))
		var pick := int(city.cars[i + 3])
		spot.is_taxi = pick % 7 == 0
		spot.paint = TAXI_YELLOW if spot.is_taxi else CAR_COLORS[pick % CAR_COLORS.size()]
		spot.type = "sedan" if spot.is_taxi else CAR_TYPES[pick / 8 % CAR_TYPES.size()]
		parked.spots.append(spot)
		var key := [floori(spot.place.origin.x / SMALL_CHUNK), floori(spot.place.origin.z / SMALL_CHUNK), spot.type, spot.is_taxi]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(spot)
	var meshes := {}
	for key: Array in groups:
		var places: Array[Transform3D] = []
		var colors := PackedColorArray()
		for spot: ParkedCars.Spot in groups[key]:
			places.append(spot.place)
			colors.append(spot.paint)
		for is_close: bool in [true, false]:
			var kind := [key[2], key[3], is_close]
			if not meshes.has(kind):
				meshes[kind] = StreetProps.car(key[2], key[3], is_close)
			var many := _add_many("Cars_%d_%d_%s_%s_%s" % [key[0], key[1], key[2], key[3], is_close], meshes[kind], places, colors)
			many.visibility_range_begin = 0.0 if is_close else CLOSE_CARS
			many.visibility_range_end = CLOSE_CARS if is_close else 240.0
			for i in groups[key].size():
				groups[key][i].drawn_by.append(many.multimesh)
				groups[key][i].number = i
	parked.make_solid()
	add_child(parked)


## Places one mesh at every [x, z, direction] in a list, with a solid box around it.
func _scatter(node_name: String, mesh: Mesh, spots: Array, height: float, size: Vector3, visible_to: float) -> void:
	var groups := {}
	var shapes: Array[Transform3D] = []
	for i in range(0, spots.size(), 3):
		var place := Transform3D(Basis(Vector3.UP, spots[i + 2]), Vector3(spots[i], height, spots[i + 1]))
		_put_in_group(groups, place, Color.WHITE)
		shapes.append(place.translated_local(Vector3.UP * size.y / 2.0))
	for key: Vector2i in groups:
		_add_many("%s_%d_%d" % [node_name, key.x, key.y], mesh, groups[key][0]).visibility_range_end = visible_to
	if size != Vector3.ZERO:
		_add_boxes(node_name + "Body", size, shapes)


func _put_in_group(groups: Dictionary, place: Transform3D, color: Color) -> void:
	var key := Vector2i(floori(place.origin.x / SMALL_CHUNK), floori(place.origin.z / SMALL_CHUNK))
	if not groups.has(key):
		groups[key] = [[] as Array[Transform3D], PackedColorArray()]
	groups[key][0].append(place)
	groups[key][1].append(color)


func _build_signs() -> void:
	var kit := MeshKit.new()
	var green := Color(0.02, 0.30, 0.18)
	for sign_data: Dictionary in city.signs:
		var base := Vector3(sign_data.x, CURB_HEIGHT, sign_data.z)
		kit.bar("painted_metal", base, base + Vector3.UP * 2.7, 0.05, 0.04, 8, Color(0.3, 0.32, 0.32))
		var level := 0
		for street: Dictionary in sign_data.names:
			# Each plate points along its own street.
			var turn := Basis(Vector3.UP, street.angle)
			var middle := base + Vector3.UP * (2.85 + level * 0.32)
			var text: String = street.text
			kit.box("painted_metal", middle, Vector3(0.35 + text.length() * 0.105, 0.28, 0.03), green, turn)
			for side in 2:
				var label := Label3D.new()
				label.text = text
				label.font_size = 64
				label.outline_size = 0
				label.pixel_size = 0.0032
				label.double_sided = false
				var face := turn * Basis(Vector3.UP, PI * side)
				label.transform = Transform3D(face, middle + face.z * 0.02)
				label.visibility_range_end = 70.0
				add_child(label)
			level += 1
	add_child(kit.make_node("Signs"))


## Invisible walls, so nobody walks off the map.
func _build_map_edge() -> void:
	var body := StaticBody3D.new()
	body.name = "MapEdge"
	body.collision_layer = LAYER_MAP_EDGE
	add_child(body)
	var edge: float = city.half_size - 1.0
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var shape := WorldBoundaryShape3D.new()
		shape.plane = Plane(-side, -edge) # Faces the middle of the map.
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)


# ---------- Small helpers ----------

func _add_mesh(node_name: String, mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	add_child(instance)
	return instance


func _add_shape(node_name: String, shape: Shape3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var body := StaticBody3D.new()
	body.name = node_name
	body.add_child(collision)
	add_child(body)


## One body with many boxes of the same size.
func _add_boxes(node_name: String, size: Vector3, places: Array[Transform3D]) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var body := StaticBody3D.new()
	body.name = node_name
	for place in places:
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = place
		body.add_child(collision)
	add_child(body)


## Draws one mesh in many places at once, which is far faster than many nodes.
func _add_many(node_name: String, mesh: Mesh, places: Array[Transform3D], colors := PackedColorArray()) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = not colors.is_empty()
	many.mesh = mesh
	many.instance_count = places.size()
	# Put the node in the middle of its things, so "visible up to 75 m" is
	# measured from there and not from the middle of the map.
	var middle := Vector3.ZERO
	for place in places:
		middle += place.origin / places.size()
	for i in places.size():
		var place := places[i]
		place.origin -= middle
		many.set_instance_transform(i, place)
		if many.use_colors:
			many.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = many
	instance.position = middle
	add_child(instance)
	return instance


## The map has no park lamps, but the real park does. So every few benches get one.
func _find_lamp_spots() -> Array:
	var spots := []
	for i in range(0, city.benches.size(), 3):
		var place := Transform3D(Basis(Vector3.UP, city.benches[i + 2]), Vector3(city.benches[i], CURB_HEIGHT, city.benches[i + 1]))
		var spot := place * Vector3(1.35, 0.0, -0.25)
		if park_lamps.any(func(lamp: Transform3D) -> bool: return lamp.origin.distance_to(spot) < 15.0):
			continue
		park_lamps.append(Transform3D(place.basis, spot))
		spots.append_array([spot.x, spot.z, city.benches[i + 2]])
	return spots
