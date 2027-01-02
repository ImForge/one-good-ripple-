class_name StreetDetails
extends Node3D
## Everything small on the streets: lane lines, manholes with steam, drains, tree beds,
## mailboxes, newspaper boxes, parking signs, trash bags, litter and real grass.
##
## Nothing here is in the map data. It is placed by rules, like "a mailbox stands at the
## curb, not in front of a hydrant, and at least 95 meters from the next one". The random
## numbers always start the same way, so the street looks the same every time you play.
##
## Another processor core makes the plan while the game starts. detail_stream.gd then builds
## only what is close to you.

const CURB := CityBuilder.CURB_HEIGHT
## Meters between two places along the curb where something may stand.
const STEP := 1.5
## How far from the curb's edge things stand. People walk farther in than this.
const FROM_EDGE := 0.36
const PAD_LENGTH := 0.7

## What stands along the curb: [name, meters to the next one, space around it, size of the
## solid box]. A size of zero means you can walk through it.
const CURB_THINGS: Array[Array] = [
	["signal_box", 110.0, 0.6, Vector3(0.64, 1.3, 0.44)],
	["kiosk", 120.0, 0.7, Vector3(0.3, 2.9, 0.84)],
	["news_boxes", 75.0, 1.0, Vector3(1.45, 1.05, 0.4)],
	["mailbox", 95.0, 0.6, Vector3(0.54, 1.22, 0.5)],
	["fire_alarm", 120.0, 0.5, Vector3(0.32, 1.6, 0.26)],
	["parking_meter", 42.0, 0.5, Vector3(0.38, 1.7, 0.3)],
	["planter", 46.0, 0.7, Vector3(0.66, 0.6, 0.66)],
	["parking_sign", 21.0, 0.4, Vector3(0.08, 2.8, 0.08)],
	["trash_pile", 34.0, 1.3, Vector3.ZERO],
]
## The things above that come in three versions.
const VARIED: Array[String] = ["planter", "trash_pile", "parking_sign"]

const TUFTS_PER_METER := 5.0       ## Tufts of grass on every square meter.
const GRASS_CHUNK := 24.0
const GRASS_SEEN: Array[float] = [0.0, 20.0, 32.0] ## Meters, for low, medium and high graphics.

## Where each kind of thing ended up. For the tests.
var placed := {}

var stream := DetailStream.new()
var houses: HouseDetails
var lawns: Lawns

var _city: Dictionary
var _pavement: GroundMap
var _road: GroundMap
var _walkways: GroundMap
var _rng := RandomNumberGenerator.new()
var _spots: Array[CurbSpot] = []
var _spot_squares := {}      ## Vector2i: the curb spots in this square.
var _taken := {}             ## Vector2i: [[place, radius], ...]
var _batches: Array[DetailBatch] = []
var _solid := {}             ## Kind: where its solid boxes are.
var _standing := {}          ## Kind: [name of its shape, where it stands], in the same order.
var _curbside: DetailBatch
var _steam: Array[Vector3] = []
var _tufts := {}             ## Vector2i: the numbers for all grass in this square.
var _grass: Array[MultiMeshInstance3D] = []
var _grass_look: ShaderMaterial


## One place along the curb.
class CurbSpot:
	var edge: Vector3        ## On the line between sidewalk and road, at sidewalk height.
	var inward: Vector3      ## Away from the road.

	func stand(from_edge: float) -> Transform3D:
		var road := -inward
		return Transform3D(Basis(Vector3.UP.cross(road), Vector3.UP, road), edge + inward * from_edge)


func _init(city: Dictionary, shop_spots: Dictionary) -> void:
	name = "StreetDetails"
	_city = city
	houses = HouseDetails.new(city, shop_spots)
	lawns = Lawns.new(city.ground.grass)


func _ready() -> void:
	# Made here once, so that two processor cores never make the same one.
	DetailBatch.prepare()
	for material: String in ["road_paint", "yellow_paint", "trim_stone", "stone", "plain", "painted_metal", "iron", "enamel", "steel", "brick"]:
		Surfaces.find(material)
	stream.name = "Stream"
	add_child(stream)
	stream.begin_with(_make_plan, _use_plan)


func _make_plan() -> void:
	_rng.seed = 2027
	_pavement = GroundMap.new(_city.ground.pavement)
	_road = GroundMap.new(_city.ground.road)
	_walkways = GroundMap.new(_city.walkways)
	_remember_what_is_there()
	_find_curb_spots()
	var close := DetailBatch.new("Small", 25.0, 52.0, false)        # Flat and tiny things.
	var middle := DetailBatch.new("Curbside", 50.0, 95.0, true)     # As big as a mailbox.
	var paint := DetailBatch.new("RoadPaint", 100.0, 170.0, false)
	_batches = [paint, middle, close]
	_paint_lanes(paint)
	_add_manholes(close)
	_add_ground_pictures(close)
	_add_tree_beds(middle)
	_curbside = middle
	_add_curb_things(middle)
	_dress_lamps(middle)
	_add_litter(close)
	lawns.plan()
	# A phone has no memory to spare for a hundred thousand tufts.
	if not OS.has_feature("mobile"):
		_plan_grass()


func _use_plan() -> void:
	for batch in _batches:
		stream.add_batch(batch)
	houses.add_to(stream)
	lawns.add_to(stream)
	for thing in CURB_THINGS:
		if _solid.has(thing[0]):
			var body := DetailStream.make_boxes(thing[0] + "Body", thing[3], _solid[thing[0]])
			add_child(body)
			_let_it_break(thing[0], thing[3], body)
	var puff := _make_steam()
	for place in _steam:
		var steam := MeshInstance3D.new()
		steam.add_to_group("manhole_steam") # Close to you, city_smoke.gd puts real smoke there.
		steam.mesh = puff
		steam.position = place
		steam.visibility_range_end = 110.0
		steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(steam)
	if not _tufts.is_empty():
		_grow_grass()
		var graphics := get_tree().get_first_node_in_group("graphics") as Graphics
		if graphics:
			graphics.changed.connect(func(_level_name: String) -> void: _trim_grass(graphics.level))
		_trim_grass(stream.level)
	# The plan is made. None of this is needed again.
	_taken.clear()
	_solid.clear()
	_standing.clear()
	_tufts.clear()
	_spots.clear()
	_spot_squares.clear()
	_pavement = null
	_road = null
	_walkways = null


## Some of the things at the curb can be smashed. breakables.gd does that.
func _let_it_break(kind: String, size: Vector3, body: StaticBody3D) -> void:
	var breakables := Breakables.find(self)
	if breakables == null or not Breakables.KINDS.has(kind):
		return
	for i in _standing[kind].size():
		var shape_name: String = _standing[kind][i][0]
		var place: Transform3D = _standing[kind][i][1]
		var shape: CollisionShape3D = body.get_child(i)
		breakables.add(kind, DetailBatch.get_mesh(shape_name), place, size, func(is_broken: bool) -> void:
			shape.set_deferred("disabled", is_broken)
			if is_broken:
				_curbside.take_away(shape_name, place)
			else:
				_curbside.put_back(shape_name, place))


func _trim_grass(level: int) -> void:
	for patch in _grass:
		patch.visible = level > 0
		patch.visibility_range_end = GRASS_SEEN[level] + GRASS_CHUNK * 0.75
	_grass_look.set_shader_parameter("gone_at", maxf(GRASS_SEEN[level], 1.0))
	_grass_look.set_shader_parameter("grown_until", GRASS_SEEN[level] * 0.45)


# ---------- Where there is room ----------

func _remember_what_is_there() -> void:
	# Kind: [numbers per thing, free space around it]. Nobody may block a hydrant.
	var known := {lamps = [3, 0.35], hydrants = [3, 1.6], bins = [3, 0.5], benches = [3, 1.1], bike_racks = [3, 1.3], trees = [3, 0.9]}
	for kind: String in known:
		var things: Array = _city[kind]
		for i in range(0, things.size(), known[kind][0]):
			_take(Vector3(things[i], 0, things[i + 1]), known[kind][1])
	for sign_data: Dictionary in _city.signs:
		_take(Vector3(sign_data.x, 0, sign_data.z), 0.4)
	for lane: Dictionary in _city.lanes:
		if lane.pole:
			_take(Vector3(lane.pole[0], 0, lane.pole[1]), 0.6)
	for i in range(0, _city.crosswalks.size(), 6):
		var stripe: Array = _city.crosswalks.slice(i, i + 6)
		_take(Vector3((stripe[0] + stripe[2] + stripe[4]) / 3.0, 0, (stripe[1] + stripe[3] + stripe[5]) / 3.0), 2.1)
	for building: Dictionary in _city.buildings:
		if building.entrance:
			_take(Vector3(building.entrance.x, 0, building.entrance.z), 4.0)
			# And the sidewalk in front of its door. Homes have it on the left.
			var entrance: Dictionary = building.entrance
			var x: float = 0.0 if entrance.get("kind") == "tower" else -entrance.width / 2.0 + 1.5
			_take(Vector3(entrance.x, 0, entrance.z) + Vector3(x, 0, entrance.depth / 2.0 + 1.0).rotated(Vector3.UP, entrance.angle), 1.5)


func _square(place: Vector3) -> Vector2i:
	return Vector2i(floori(place.x / 6.0), floori(place.z / 6.0))


func _take(place: Vector3, radius: float) -> void:
	var key := _square(place)
	if not _taken.has(key):
		_taken[key] = []
	_taken[key].append([Vector2(place.x, place.z), radius])


func _is_free(place: Vector3, radius: float) -> bool:
	var middle := _square(place)
	var point := Vector2(place.x, place.z)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for other: Array in _taken.get(middle + Vector2i(x, z), []):
				if point.distance_to(other[0]) < radius + other[1]:
					return false
	return true


func _find_curb_spots() -> void:
	var curbs: Array = _city.curbs
	var carry := STEP / 2.0
	for i in range(0, curbs.size(), 4):
		var from := Vector3(curbs[i + 2], CURB, curbs[i + 3])
		var to := Vector3(curbs[i], CURB, curbs[i + 1])
		var length := from.distance_to(to)
		if length < 0.01:
			continue
		var along := (to - from) / length
		var inward := along.cross(Vector3.UP) * -1.0
		var at := carry
		while at < length:
			var spot := CurbSpot.new()
			spot.edge = from + along * at
			spot.inward = inward
			if _pavement.has(spot.edge + inward * 0.6) and not _is_driveway(spot.edge):
				_spots.append(spot)
				var key := _square(spot.edge)
				if not _spot_squares.has(key):
					_spot_squares[key] = []
				_spot_squares[key].append(spot)
			at += STEP
		carry = at - length


func _is_driveway(place: Vector3) -> bool:
	for station: Dictionary in _city.places:
		if station.kind == "gas" and Vector2(place.x - station.x, place.z - station.z).length() < station.width * 0.5 + 9.0:
			return true
	return false


func _find_nearest_spot(place: Vector3, within: float) -> CurbSpot:
	var best: CurbSpot = null
	var middle := _square(place)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for spot: CurbSpot in _spot_squares.get(middle + Vector2i(x, z), []):
				var distance := Vector2(spot.edge.x - place.x, spot.edge.z - place.z).length()
				if distance < within:
					within = distance
					best = spot
	return best


# ---------- The road ----------

## Dashed lines next to the lane that cars use, yellow ones between two directions, and
## a stop line and an arrow before every crossing.
func _paint_lanes(batch: DetailBatch) -> void:
	var high := Vector3.UP * 0.010
	for lane: Dictionary in _city.lanes:
		var curve := Curve3D.new()
		curve.bake_interval = 0.5
		for i in range(0, lane.points.size(), 2):
			curve.add_point(Vector3(lane.points[i], 0.0, lane.points[i + 1]))
		var length := curve.get_baked_length()
		if length < 12.0:
			continue
		var two_way: bool = _city.lanes.any(func(other: Dictionary) -> bool:
			return other.street == lane.street and other.from == lane.to and other.to == lane.from)
		var kit := MeshKit.new()
		var at := 1.0
		while at + 3.0 < length - 2.0:
			var place := _on_lane(curve, at + 1.5)
			var room := _measure_road(place)
			if room.x > 2.0 and room.y > 2.0:
				if two_way:
					if lane.from < lane.to: # The other direction would paint it again.
						for side: float in [-0.11, 0.11]:
							kit.quad("yellow_paint", place * Vector3((room.y - room.x) / 2.0 + side, 0, 0) + high, place.basis.x * 0.05, -place.basis.z * 2.0)
				elif maxf(room.x, room.y) > 4.0 and int(at / 4.0) % 2 == 0:
					var side := -1.8 if room.x > room.y else 1.8
					kit.quad("road_paint", place * Vector3(side, 0, 0) + high, place.basis.x * 0.06, -place.basis.z * 1.5, Color(0.9, 0.9, 0.88))
			at += 4.0
		if lane.to >= 0 and length > 18.0:
			var stop := _on_lane(curve, length)
			var room := _measure_road(stop)
			if room.x < 12.0 and room.y < 12.0:
				# Only over the lanes that come from here.
				var left := (room.x + room.y) / 2.0 - room.y + 0.3 if two_way else -room.x + 0.35
				var right := room.y - 0.35
				kit.quad("road_paint", stop * Vector3((left + right) / 2.0, 0, -0.7) + high, stop.basis.x * (right - left) / 2.0, -stop.basis.z * 0.2)
			if _city.crossings[lane.to].lights:
				batch.add("arrow", _on_lane(curve, length - 5.0).translated(high))
		if not kit.is_empty():
			batch.add_kit(kit, _on_lane(curve, length / 2.0).origin)


## A place on a lane. -Z is where its cars are going, and +X is on their right.
func _on_lane(curve: Curve3D, at: float) -> Transform3D:
	var here := curve.sample_baked(at)
	var ahead := (curve.sample_baked(at + 0.5) - curve.sample_baked(at - 0.5)).normalized()
	return Transform3D(Basis(ahead.cross(Vector3.UP), Vector3.UP, -ahead), here)


## How far the road goes on to the left (x) and to the right (y), up to 12 meters.
func _measure_road(place: Transform3D) -> Vector2:
	var room := Vector2(12, 12)
	for k in 2:
		for i in range(1, 24):
			if not _road.has(place * Vector3(i * 0.5 * (-1.0 if k == 0 else 1.0), 0, 0)):
				room[k] = i * 0.5
				break
	return room


func _add_manholes(batch: DetailBatch) -> void:
	for lane: Dictionary in _city.lanes:
		var points: Array = lane.points
		var wait := _rng.randf_range(6.0, 18.0)
		for i in range(0, points.size() - 2, 2):
			var from := Vector3(points[i], 0.0, points[i + 1])
			var to := Vector3(points[i + 2], 0.0, points[i + 3])
			wait -= from.distance_to(to)
			if wait > 0.0:
				continue
			wait = _rng.randf_range(17.0, 34.0)
			var side := (to - from).normalized().cross(Vector3.UP)
			var place := (from + to) / 2.0 + side * _rng.randf_range(-1.4, 1.4)
			if not _road.has(place) or not _is_free(place, 0.0):
				continue
			batch.add("manhole", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), place))
			_count("manhole", place)
			if _placed("manhole").size() % 7 == 3:
				_steam.append(place)


## One upright card. The shader turns it toward you and draws clouds on it.
func _make_steam() -> QuadMesh:
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/steam.gdshader")
	var card := QuadMesh.new()
	card.size = Vector2(1.8, 3.6)
	card.center_offset = Vector3(0, 1.8, 0)
	card.material = look
	card.custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 4, 6))
	return card


## Drains along the curb, bumpy yellow plates at crossings, and marks from workers.
func _add_ground_pictures(batch: DetailBatch) -> void:
	var stripes := {}
	for i in range(0, _city.crosswalks.size(), 6):
		var c: Array = _city.crosswalks.slice(i, i + 6)
		var middle := Vector3((c[0] + c[2] + c[4]) / 3.0, 0, (c[1] + c[3] + c[5]) / 3.0)
		var key := _square(middle)
		if not stripes.has(key):
			stripes[key] = PackedVector3Array()
		stripes[key].append(middle)
	var until_drain := 12
	for spot in _spots:
		var near := Vector3(spot.edge.x, 0, spot.edge.z) - spot.inward * 0.9
		var crosses := false
		var square := _square(near)
		for x in range(-1, 2):
			for z in range(-1, 2):
				for stripe: Vector3 in stripes.get(square + Vector2i(x, z), PackedVector3Array()):
					crosses = crosses or stripe.distance_to(near) < 1.25
		if crosses:
			batch.add("domes", spot.stand(0.20 + PAD_LENGTH / 2.0))
			_count("domes", spot.edge)
		until_drain -= 1
		if until_drain <= 0 and not crosses:
			until_drain = _rng.randi_range(18, 34)
			var place := spot.stand(-0.34)
			place.origin.y = 0.0
			batch.add("drain", place)
			_count("drain", place.origin)
		elif _rng.randf() < 0.012:
			var place := spot.stand(-_rng.randf_range(0.8, 2.0))
			place.origin.y = 0.0
			if _road.has(place.origin):
				batch.add("spray", place)


# ---------- The sidewalk ----------

func _add_tree_beds(batch: DetailBatch) -> void:
	for i in range(0, _city.trees.size(), 3):
		var base := Vector3(_city.trees[i], CURB, _city.trees[i + 1])
		var spot := _find_nearest_spot(base, 3.0)
		if spot == null or not _pavement.has(base):
			continue
		# The bed must not hang over the road.
		var place := spot.stand(0.0)
		place.origin = base + spot.inward * maxf(0.0, 0.85 - (base - spot.edge).dot(spot.inward))
		var variant := _rng.randi() % 3
		batch.add("tree_bed%d" % variant, place)
		_count("tree_bed", base)


func _add_curb_things(batch: DetailBatch) -> void:
	var order := range(_spots.size())
	for i in range(order.size() - 1, 0, -1): # Shuffled, but the same way every time.
		var k := _rng.randi() % (i + 1)
		var other: int = order[i]
		order[i] = order[k]
		order[k] = other
	for thing in CURB_THINGS:
		var kind: String = thing[0]
		var size: Vector3 = thing[3]
		var solid: Array[Transform3D] = []
		var from_edge := maxf(FROM_EDGE, size.z / 2.0 + 0.14)
		var apart: float = thing[1]
		var same := {} # Square as wide as "apart": where the same things already stand.
		for number: int in order:
			var spot := _spots[number]
			var place := spot.stand(from_edge)
			var square := Vector2i(floori(place.origin.x / apart), floori(place.origin.z / apart))
			if _has_closer(same, square, place.origin, apart):
				continue
			if not _is_free(place.origin, thing[2]) or _walkways.has(place.origin) or not _pavement.has(place.origin):
				continue
			_take(place.origin, thing[2])
			_count(kind, place.origin)
			if not same.has(square):
				same[square] = []
			same[square].append(place.origin)
			solid.append(place.translated_local(Vector3.UP * size.y / 2.0))
			if kind == "parking_sign":
				# Signs are read from along the street, not from across it.
				place.basis = place.basis * Basis(Vector3.UP, PI / 2.0 * (1.0 if _rng.randf() < 0.5 else -1.0))
			var shape_name := kind + str(_rng.randi() % 3) if kind in VARIED else kind
			batch.add(shape_name, place)
			if size != Vector3.ZERO:
				_standing.get_or_add(kind, []).append([shape_name, place])
		if size != Vector3.ZERO:
			_solid[kind] = solid


## True if one of these stands within "apart" meters. Only looks in the squares around it.
func _has_closer(places: Dictionary, square: Vector2i, place: Vector3, apart: float) -> bool:
	for x in range(-1, 2):
		for z in range(-1, 2):
			for other: Vector3 in places.get(square + Vector2i(x, z), []):
				if other.distance_to(place) <= apart:
					return true
	return false


func _dress_lamps(batch: DetailBatch) -> void:
	for i in range(0, _city.lamps.size(), 3):
		var place := Transform3D(Basis(Vector3.UP, _city.lamps[i + 2]), Vector3(_city.lamps[i], CURB, _city.lamps[i + 1]))
		var number := i / 3
		if number % 3 != 2:
			batch.add("lamp_basket%d" % (number % 4), place)
		if number % 2 == 0:
			batch.add("lamp_banner", place)


func _add_litter(batch: DetailBatch) -> void:
	for spot in _spots:
		for attempt in 2:
			var pick := _rng.randf()
			if pick > 0.34:
				continue
			# Wind and rain sweep most of it against the curb.
			var in_gutter := _rng.randf() < 0.45
			var place := spot.stand(_rng.randf_range(-0.45, -0.10) if in_gutter else _rng.randf_range(0.15, 1.0))
			place.origin += place.basis.x * _rng.randf_range(-0.7, 0.7)
			if in_gutter:
				place.origin.y = 0.0
			place.basis = Basis(Vector3.UP, _rng.randf() * TAU)
			if pick < 0.15:
				place.basis = place.basis.scaled(Vector3.ONE * _rng.randf_range(0.7, 1.3))
				batch.add("leaves", place)
			elif pick < 0.18:
				batch.add("paper", place)
			elif pick < 0.20:
				batch.add("cup", place)
			elif pick < 0.215:
				batch.add("can", place)
			else:
				var variant := _rng.randi() % 2
				place = spot.stand(0.17) # In the gap behind the curbstone.
				place.origin += place.basis.x * _rng.randf_range(-0.7, 0.7)
				batch.add("weeds%d" % variant, place.scaled_local(Vector3.ONE * 0.6))


# ---------- Grass ----------

## Real blades on all the lawns. They only exist close to you; farther away the picture
## on the ground is enough.
func _plan_grass() -> void:
	var points: Array = _city.ground.grass
	var owed := 0.0
	for i in range(0, points.size(), 6):
		var a := Vector2(points[i], points[i + 1])
		var b := Vector2(points[i + 2], points[i + 3]) - a
		var c := Vector2(points[i + 4], points[i + 5]) - a
		owed += absf(b.cross(c)) / 2.0 * TUFTS_PER_METER
		while owed >= 1.0:
			owed -= 1.0
			var u := _rng.randf()
			var v := _rng.randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var place := a + b * u + c * v
			var key := Vector2i(floori(place.x / GRASS_CHUNK), floori(place.y / GRASS_CHUNK))
			if not _tufts.has(key):
				_tufts[key] = PackedFloat32Array()
			var turn := _rng.randf() * TAU
			var size := _rng.randf_range(0.7, 1.35)
			var s := sin(turn) * size
			var t := cos(turn) * size
			var dry := _rng.randf()
			# Twelve numbers for where it stands and how it is turned, four for its color.
			_tufts[key].append_array(PackedFloat32Array([
				t, 0.0, s, place.x, 0.0, size, 0.0, CURB, -s, 0.0, t, place.y,
				lerpf(0.045, 0.115, dry), lerpf(0.105, 0.155, dry), lerpf(0.020, 0.035, dry), 1.0]))


func _grow_grass() -> void:
	_grass_look = ShaderMaterial.new()
	_grass_look.shader = load("res://shaders/grass_blades.gdshader")
	var tuft := _make_tuft()
	for key: Vector2i in _tufts:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = tuft
		many.instance_count = _tufts[key].size() / 16
		many.buffer = _tufts[key]
		var patch := MultiMeshInstance3D.new()
		patch.name = "Grass_%d_%d" % [key.x, key.y]
		patch.multimesh = many
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)
		_grass.append(patch)


func _make_tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := TAU * i / 10.0 + _rng.randf()
		var out := Vector3(cos(a), 0, sin(a))
		var root := out * _rng.randf_range(0.02, 0.28)
		var tip := root + out * _rng.randf_range(0.02, 0.09) + Vector3.UP * _rng.randf_range(0.09, 0.19)
		var side := Vector3(-out.z, 0, out.x) * 0.010
		tool.set_normal(out)
		for corner: Array in [[root - side, 0.0], [tip, 1.0], [root + side, 0.0]]:
			tool.set_uv(Vector2(0.0, corner[1]))
			tool.add_vertex(corner[0])
	tool.set_material(_grass_look)
	return tool.commit()


func _placed(kind: String) -> Array:
	return placed.get(kind, [])


func _count(kind: String, place: Vector3) -> void:
	if not placed.has(kind):
		placed[kind] = [] as Array[Vector3]
	placed[kind].append(place)
