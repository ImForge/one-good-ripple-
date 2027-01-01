extends Node
## Checks the small things on the streets and houses: that they are there, that they don't
## stand in anybody's way, and that no tree grows into a house.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/detail_test.tscn

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _builder: CityBuilder


func _ready() -> void:
	var scene := CITY.instantiate()
	for busy in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]:
		scene.get_node(busy).free()
	add_child(scene)
	_builder = scene.get_node("Neighborhood")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_test_street(_builder.get_node("StreetDetails"))
	_test_buildings(_builder.get_node("BuildingDetails"))
	_test_trees()
	_test_quality(scene.get_node("Graphics"))
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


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
	var dry: Array = details.placed.manhole.filter(func(place: Vector3) -> bool: return not road.has(place))
	_check("every manhole is on the road", dry.is_empty(), "%d are not" % dry.size())


func _test_buildings(details: BuildingDetails) -> void:
	for kind: String in ["air_conditioner", "standpipe", "drainpipe", "wall_flag", "roof_house", "roof_cooler"]:
		_check("buildings have a %s" % kind, details.counts.get(kind, 0) > 20, details.counts.get(kind, 0))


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
	var details := _builder.get_node("StreetDetails")
	var seen := []
	for level in 3:
		graphics.set_level(level)
		var grass := details.get_children().filter(func(node: Node) -> bool: return node.name.begins_with("Grass_") and node.visible)
		var close := details.get_children().filter(func(node: Node) -> bool: return node.name.begins_with("Small_"))
		seen.append([grass.size(), close[0].visibility_range_end])
	graphics.set_level(before)
	_check("low graphics draw less", seen[0][0] == 0 and seen[1][0] > 0 and seen[0][1] < seen[1][1] and seen[1][1] < seen[2][1], seen)


func _check(what: String, passed: bool, measured: Variant) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, measured])
	if not passed:
		_failures += 1
