class_name Walkways
extends NavigationRegion3D
## Knows where people can walk, and finds the way from one place to another.
##
## The shape comes from city/build_city.py: sidewalks, park paths and crossings,
## without the trees, benches and lamp posts. Godot's navigation does the rest.

## Corners closer together than this count as the same corner, in meters.
const PRECISION := 0.05
const CHUNK := 120.0           ## The map is cut into squares this wide...
const SWITCH_ON := 200.0       ## ...and only the ones this close to you are used.
const SWITCH_OFF := 240.0

var _triangles: Array[PackedVector3Array] = []
## How big each triangle is. Big ones are picked more often, so every spot is as likely.
var _sizes := PackedFloat32Array()
var _nearby := Nearby.new()
var _chunks := {}              ## Square of the map: its NavigationRegion3D.
var _player: Node3D
var _wait := 0.0
var _new_corner := Vector3.ZERO
var _is_ready := false


func _ready() -> void:
	var points: Array = ((load(CityBuilder.CITY_FILE) as JSON).data as Dictionary).walkways
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, PRECISION)
	NavigationServer3D.map_set_cell_height(map, PRECISION)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(map, 0.1)

	var chunks := {}           ## Square of the map: the numbers of the triangles in it.
	for i in range(0, points.size(), 6):
		var triangle := PackedVector3Array()
		for k in range(0, 6, 2):
			triangle.append(Vector3(points[i + k], CityBuilder.CURB_HEIGHT, points[i + k + 1]))
		var middle := (triangle[0] + triangle[1] + triangle[2]) / 3.0
		var key := Vector2i(floori(middle.x / CHUNK), floori(middle.z / CHUNK))
		if not chunks.has(key):
			chunks[key] = PackedInt32Array()
		chunks[key].append(_triangles.size())
		var area := Rect2(triangle[0].x, triangle[0].z, 0.0, 0.0)
		area = area.expand(Vector2(triangle[1].x, triangle[1].z)).expand(Vector2(triangle[2].x, triangle[2].z))
		_nearby.add_area(_triangles.size(), area)
		_triangles.append(triangle)
		_sizes.append((triangle[1] - triangle[0]).cross(triangle[2] - triangle[0]).length() / 2.0)
	for key: Vector2i in chunks:
		_add_chunk(key, chunks[key])
	_player = get_parent().get_node_or_null("Player")
	# The first time we wait for it, while the game is loading anyway. Later squares
	# are worked out on another core.
	NavigationServer3D.map_set_use_async_iterations(map, false)
	_choose_chunks()
	NavigationServer3D.map_force_update(map)
	NavigationServer3D.map_set_use_async_iterations(map, true)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		_choose_chunks()


## One square of the map as its own region. Corners of neighbors are exactly the same,
## so Godot joins the squares by itself.
func _add_chunk(key: Vector2i, triangles: PackedInt32Array) -> void:
	var mesh := NavigationMesh.new()
	mesh.cell_size = PRECISION
	mesh.cell_height = PRECISION
	var corners := PackedVector3Array()
	var numbers := {} # Which number each corner has, so neighbors share it.
	for index in triangles:
		for corner in _triangles[index]:
			if not numbers.has(corner):
				numbers[corner] = corners.size()
				corners.append(corner)
	mesh.vertices = corners
	for index in triangles:
		var triangle := _triangles[index]
		mesh.add_polygon(PackedInt32Array([numbers[triangle[0]], numbers[triangle[1]], numbers[triangle[2]]]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	_chunks[key] = region


## Finding a way gets slower the bigger the map is. So only the squares around the
## player count. Nobody walks anywhere else anyway.
func _choose_chunks() -> void:
	var here := _player.global_position if _player else Vector3.ZERO
	for key: Vector2i in _chunks:
		var square := Rect2(Vector2(key) * CHUNK, Vector2.ONE * CHUNK)
		var nearest := Vector2(here.x, here.z).clamp(square.position, square.end)
		var distance := nearest.distance_to(Vector2(here.x, here.z))
		var region: NavigationRegion3D = _chunks[key]
		# A little farther to switch off than on, so it doesn't flicker at the border.
		var wanted := distance < (SWITCH_OFF if region.is_inside_tree() else SWITCH_ON)
		if wanted != region.is_inside_tree():
			if not wanted:
				remove_child(region)
			else:
				add_child(region)
				_new_corner = region.navigation_mesh.vertices[0]
				_is_ready = false


## Navigation needs a moment after the start, or after a jump to somewhere far away,
## before it can answer.
func is_ready() -> bool:
	if not _is_ready and NavigationServer3D.map_get_iteration_id(get_navigation_map()) > 0:
		# Before the newest square has arrived, the answer is some other place.
		_is_ready = get_nearest(_new_corner).distance_to(_new_corner) < 0.5
	return _is_ready


func _exit_tree() -> void:
	for region: NavigationRegion3D in _chunks.values():
		if not region.is_inside_tree():
			region.queue_free() # These are not in the scene, so nobody else would.


func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_navigation_map(), from, to, true)


func get_nearest(point: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(get_navigation_map(), point)


## A random spot between two distances from a point, or Vector3.INF if unlucky.
func find_spot(near: Vector3, closest: float, farthest: float) -> Vector3:
	var area := survey(near, farthest)
	for attempt in 60:
		var spot := area.pick()
		var distance := Vector2(spot.x - near.x, spot.z - near.z).length()
		if distance > closest and distance < farthest:
			return spot
	return Vector3.INF


## Everywhere people can walk around a point. Making this takes a moment, and picking
## spots from it is quick. So keep it if you need many.
func survey(middle: Vector3, distance: float) -> Area:
	var area := Area.new()
	area.middle = middle
	area.triangles = _triangles
	area.choices = _nearby.find(middle, distance)
	for index in area.choices:
		area.total += _sizes[index]
		area.totals.append(area.total)
	return area


class Area:
	var middle: Vector3
	var triangles: Array[PackedVector3Array]
	var choices: PackedInt32Array
	var totals := PackedFloat32Array()
	var total := 0.0

	## Any spot is as likely as any other. Vector3.INF if there is nowhere to walk.
	func pick() -> Vector3:
		if choices.is_empty():
			return Vector3.INF
		var triangle := triangles[choices[mini(totals.bsearch(randf() * total), choices.size() - 1)]]
		var a := randf()
		var b := randf()
		if a + b > 1.0:
			a = 1.0 - a
			b = 1.0 - b
		return triangle[0] + (triangle[1] - triangle[0]) * a + (triangle[2] - triangle[0]) * b
