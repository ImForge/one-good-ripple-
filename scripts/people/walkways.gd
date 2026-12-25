class_name Walkways
extends NavigationRegion3D
## Knows where people can walk, and finds the way from one place to another.
##
## The shape comes from city/build_city.py: sidewalks, park paths and crossings,
## without the trees, benches and lamp posts. Godot's navigation does the rest.

## Corners closer together than this count as the same corner, in meters.
const PRECISION := 0.05

var _triangles: Array[PackedVector3Array] = []
## Adding up the sizes of the triangles lets us pick a fair random spot.
var _sizes := PackedFloat32Array()


func _ready() -> void:
	var points: Array = ((load(CityBuilder.CITY_FILE) as JSON).data as Dictionary).walkways
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, PRECISION)
	NavigationServer3D.map_set_cell_height(map, PRECISION)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(map, 0.1)

	var mesh := NavigationMesh.new()
	mesh.cell_size = PRECISION
	mesh.cell_height = PRECISION
	var corners := PackedVector3Array()
	var numbers := {} # Which number each corner has, so neighbors share it.
	var polygons: Array[PackedInt32Array] = []
	var total := 0.0
	for i in range(0, points.size(), 6):
		var polygon := PackedInt32Array()
		var triangle := PackedVector3Array()
		for k in range(0, 6, 2):
			var corner := Vector3(points[i + k], CityBuilder.CURB_HEIGHT, points[i + k + 1])
			if not numbers.has(corner):
				numbers[corner] = corners.size()
				corners.append(corner)
			polygon.append(numbers[corner])
			triangle.append(corner)
		polygons.append(polygon)
		_triangles.append(triangle)
		total += (triangle[1] - triangle[0]).cross(triangle[2] - triangle[0]).length() / 2.0
		_sizes.append(total)
	mesh.vertices = corners
	for polygon in polygons:
		mesh.add_polygon(polygon)
	navigation_mesh = mesh


## Navigation needs a moment after the start before it can answer.
func is_ready() -> bool:
	if NavigationServer3D.map_get_iteration_id(get_navigation_map()) == 0:
		return false
	# Before the shape has arrived, every answer is just (0, 0, 0).
	var corner := _triangles[0][0]
	return get_nearest(corner).distance_to(corner) < 0.5


func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_navigation_map(), from, to, true)


func get_nearest(point: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(get_navigation_map(), point)


## A random spot between two distances from a point, or Vector3.INF if unlucky.
func find_spot(near: Vector3, closest: float, farthest: float) -> Vector3:
	for attempt in 60:
		var index := _sizes.bsearch(randf() * _sizes[-1])
		var triangle := _triangles[mini(index, _triangles.size() - 1)]
		var a := randf()
		var b := randf()
		if a + b > 1.0:
			a = 1.0 - a
			b = 1.0 - b
		var spot := triangle[0] + (triangle[1] - triangle[0]) * a + (triangle[2] - triangle[0]) * b
		var distance := Vector2(spot.x - near.x, spot.z - near.z).length()
		if distance > closest and distance < farthest:
			return spot
	return Vector3.INF
