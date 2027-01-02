extends Node
## Checks the small things on the streets and houses: that they are there, that they don't
## stand in anybody's way, and that no tree grows into a house.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/detail_test.tscn

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _builder: CityBuilder
var _details: StreetDetails


func _ready() -> void:
	var scene := CITY.instantiate()
	for busy in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]:
		scene.get_node(busy).free()
	add_child(scene)
	_builder = scene.get_node("Neighborhood")
	_details = _builder.get_node("StreetDetails")
	await _settle("the small things appear")
	_test_street(_details)
	_test_trees()
	await _test_quality(scene.get_node("Graphics"))
	await _test_moving(scene.get_node("Player"))
	_test_buildings(_details.houses)
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _settle(what: String) -> void:
	var start := Time.get_ticks_msec()
	while not _details.stream.is_settled() and Time.get_ticks_msec() - start < 60000:
		await get_tree().process_frame
	_check(what, _details.stream.is_settled(), "%.1f seconds" % ((Time.get_ticks_msec() - start) / 1000.0))


## Counts the squares that exist right now.
func _count_squares() -> int:
	return _details.stream.get_children().filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()).size()


## Far away from the start, other squares are made and the old ones are thrown away.
func _test_moving(player: Player) -> void:
	var before := _count_squares()
	var old: Node = _details.stream._layers[2].ready.values()[0] # One of the small squares close by.
	player.global_position = Vector3(-200, 0.3, -215)
	await get_tree().create_timer(1.0).timeout
	await _settle("they also appear where you go")
	_check("and the old ones are gone", not is_instance_valid(old) and _count_squares() < before * 3, "%d squares, then %d" % [before, _count_squares()])


func _test_street(details: StreetDetails) -> void:
	var road := GroundMap.new(_builder.city.ground.road)
	var walkways := GroundMap.new(_builder.city.walkways)
	for thing in StreetDetails.CURB_THINGS:
		var kind: String = thing[0]
		var places: Array = details.placed.get(kind, [])
		_check("there are %s" % kind, places.size() >= 5, places.size())
		var wrong := places.filter(func(place: Vector3) -> bool: return road.has(place) or walkways.has(place))
		_check("no %s stands on the road or where people walk" % kind, wrong.is_empty(), "%d wrong" % wrong.size())
	var blocked := 0
	for i in range(0, _builder.city.hydrants.size(), 3):
		var hydrant := Vector3(_builder.city.hydrants[i], CityBuilder.CURB_HEIGHT, _builder.city.hydrants[i + 1])
		for thing in StreetDetails.CURB_THINGS:
			for place: Vector3 in details.placed.get(thing[0], []):
				blocked += int(place.distance_to(hydrant) < 1.5)
	_check("nothing blocks a hydrant", blocked == 0, "%d blocked" % blocked)
	_test_doors(details)
	var dry: Array = details.placed.manhole.filter(func(place: Vector3) -> bool: return not road.has(place))
	_check("every manhole is on the road", dry.is_empty(), "%d are not" % dry.size())


func _test_buildings(houses: HouseDetails) -> void:
	for key: Vector2i in houses._blocks: # All of the city, not only what is close.
		for node: Node in houses.make_block(key).nodes:
			node.free()
	for kind: String in ["air_conditioner", "standpipe", "drainpipe", "wall_flag", "roof_house", "roof_cooler"]:
		_check("buildings have a %s" % kind, houses.counts.get(kind, 0) > 20, houses.counts.get(kind, 0))


## Looks at every leaf near a house. Leaves may touch a wall, but not hang in a room.
func _test_trees() -> void:
	var leaves_inside := 0
	var trees_inside := {}
	var trees := 0
	var shapes: Array[PackedVector3Array] = []
	for variant in 3:
		var mesh := StreetProps.tree(variant)
		shapes.append(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] + mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX])
	for tree: Array in _builder.tree_places:
		trees += 1
		var place: Transform3D = tree[0]
		var around := Rect2(place.origin.x, place.origin.z, 0, 0).grow(8.0)
		for building: Dictionary in _builder.city.buildings:
			var outline := PackedVector2Array()
			var area := Rect2(building.rings[0].points[0], building.rings[0].points[1], 0, 0)
			for k in range(0, building.rings[0].points.size(), 2):
				outline.append(Vector2(building.rings[0].points[k], building.rings[0].points[k + 1]))
				area = area.expand(outline[-1])
			if not area.intersects(around):
				continue
			for shrunk in Geometry2D.offset_polygon(outline, -0.35):
				for point in place * shapes[tree[1]]:
					if point.y < building.height and Geometry2D.is_point_in_polygon(Vector2(point.x, point.z), shrunk):
						leaves_inside += 1
						trees_inside[place.origin.round()] = trees_inside.get(place.origin.round(), 0) + 1
	_check("none of the %d trees grows into a house" % trees, trees_inside.is_empty(), "%d corners of leaves, at %s" % [leaves_inside, trees_inside])


## On low, which phones use, there is no grass and small things are only drawn close by.
func _test_quality(graphics: Graphics) -> void:
	var before := graphics.level
	var seen := []
	for level in 3:
		graphics.set_level(level)
		await _settle("graphics level %d is ready" % level)
		var grass := _details.get_children().filter(func(node: Node) -> bool: return node.name.begins_with("Grass_") and node.visible)
		seen.append([grass.size(), _count_squares()])
	graphics.set_level(before)
	_check("low graphics have no grass and fewer squares", seen[0][0] == 0 and seen[1][0] > 0 and seen[0][1] < seen[1][1] and seen[1][1] < seen[2][1], seen)


## You must be able to walk straight out of every door, up to 2.4 meters, without a mailbox
## or a newsstand in the way.
func _test_doors(details: StreetDetails) -> void:
	var blocked: Array[String] = []
	for home in _builder.enterable:
		var door := 0.0 if home is TowerBuilding else 1.5 - home.width / 2.0
		for thing in StreetDetails.CURB_THINGS:
			if thing[3] == Vector3.ZERO:
				continue
			for place: Vector3 in details.placed.get(thing[0], []):
				var local := home.global_transform.affine_inverse() * place
				var out := local.z - home.depth / 2.0
				if absf(local.x - door) < 0.8 and out > -0.5 and out < 2.4:
					blocked.append("%s at number %d" % [thing[0], home.house_number])
	_check("nothing stands in front of the %d doors" % _builder.enterable.size(), blocked.is_empty() and _builder.enterable.size() > 100, "%d blocked: %s" % [blocked.size(), blocked])


func _check(what: String, passed: bool, measured: Variant) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, measured])
	if not passed:
		_failures += 1
