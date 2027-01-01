class_name SnowHeaps
extends Node3D
## Snow that piles up: high in the corners between buildings, lower along the walls,
## in a shoveled row next to the road, around trees, and on top of bins and hydrants.
##
## The heaps are placed once, a few every frame, by feeling around with rays for real
## walls. So this also works for streets and buildings that are added later. How high
## they are is up to shaders/snow.gdshader.

const CHUNK := 25.0
## How far away you can see them, for low, medium and high graphics. Phones use low.
const VISIBLE_TO: Array[float] = [45.0, 70.0, 95.0]
const DOOR_ROOM := 2.5         ## Nobody wants to dig out their front door.
const PER_FRAME := 60

var is_done := false
var corner_spots := PackedVector3Array() ## The real corners that were found.
var spots := PackedVector3Array() ## Where the heaps are.

var _groups := {}              ## [chunk, shape]: all places for that shape.
var _work: Array[Callable] = []
var _doors: Array[Vector3] = []
var _crossings := {}           ## Squares of 2 meters that have a crosswalk.
var _piled := {}               ## Corners that have their heap already.
var _places: Array = []
var _rng := RandomNumberGenerator.new()
var _look := ShaderMaterial.new()


func _ready() -> void:
	_rng.seed = 24
	_look.shader = preload("res://shaders/snow.gdshader")
	_look.set_shader_parameter("grows", 1.0)
	_plan.call_deferred()


func _plan() -> void:
	var builder: CityBuilder = get_parent().get_parent().get_node("Neighborhood")
	var city := builder.city
	_places = city.places
	for home in builder.enterable:
		_doors.append(home.front_door.global_position)
	for shop in builder.shops:
		_doors.append(shop.get_door_spot())
	for i in range(0, city.crosswalks.size(), 2):
		_crossings[Vector2i(floori(city.crosswalks[i] / 2.0), floori(city.crosswalks[i + 1] / 2.0))] = true
	for building: Dictionary in city.buildings:
		for ring: Dictionary in building.rings:
			for i in ring.walls.size():
				if ring.walls[i] != 1:
					var from := Vector3(ring.points[i * 2], CityBuilder.CURB_HEIGHT, ring.points[i * 2 + 1])
					var to := Vector3(ring.points[i * 2 + 2], CityBuilder.CURB_HEIGHT, ring.points[i * 2 + 3])
					_work.append(_pile_at_wall.bind(from, to))
	for i in range(0, city.curbs.size(), 4):
		_work.append(_pile_at_curb.bind(Vector3(city.curbs[i + 2], CityBuilder.CURB_HEIGHT, city.curbs[i + 3]), Vector3(city.curbs[i], CityBuilder.CURB_HEIGHT, city.curbs[i + 1])))
	for i in range(0, city.trees.size(), 3):
		var wide: float = 1.1 + city.trees[i + 2] / 100.0
		var spot := Vector3(city.trees[i], CityBuilder.CURB_HEIGHT, city.trees[i + 1])
		if not _is_at_door(spot):
			_add("mound", spot, _rng.randf() * TAU, Vector3(wide, 0.13, wide * 0.9))
	for i in range(0, city.bins.size(), 3):
		_add("mound", Vector3(city.bins[i], CityBuilder.CURB_HEIGHT + 0.84, city.bins[i + 1]), 0.0, Vector3(0.36, 0.20, 0.36))
	for i in range(0, city.hydrants.size(), 3):
		_add("mound", Vector3(city.hydrants[i], CityBuilder.CURB_HEIGHT + 0.66, city.hydrants[i + 1]), 0.0, Vector3(0.21, 0.24, 0.21))


func _physics_process(_delta: float) -> void:
	if _work.is_empty():
		if not _groups.is_empty():
			_build()
		return
	for i in mini(PER_FRAME, _work.size()):
		(_work.pop_back() as Callable).call()


# ---------- Finding places ----------

func _pile_at_wall(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 1.2:
		return
	var along := (to - from) / length
	var out := Vector3(-along.z, 0.0, along.x)
	for is_start: bool in [true, false]:
		var end := from if is_start else to
		var way := along if is_start else -along # Away from the corner.
		# Is there another wall at this end? Then it is a real corner.
		var near := end + way * 0.5 + out * 0.45 + Vector3.UP * 0.9
		if not _hits(near, near - way * 0.9) or not _is_open(end + way * 0.5 + out * 0.5):
			continue
		if _is_at_door(end) or not _is_allowed(end + way * 0.5 + out * 0.5):
			continue
		if _is_piled(end):
			continue # The other wall of this corner was here first.
		corner_spots.append(end)
		var wide := _rng.randf_range(1.1, 1.7)
		_add_turned("corner", end, Basis(way * wide, Vector3.UP * _rng.randf_range(0.40, 0.70), out * _rng.randf_range(1.0, 1.5)))
	# The wind also leaves some along the wall.
	var x := _rng.randf_range(0.8, 3.0)
	while x < length - 0.8:
		var spot := from + along * x
		if _rng.randf() < 0.55 and _is_allowed(spot + out * 0.3) and _is_open(spot + out * 0.5):
			_add_turned("side", spot, Basis(along * minf(_rng.randf_range(0.9, 2.0), minf(x, length - x)), Vector3.UP * _rng.randf_range(0.10, 0.24), out * _rng.randf_range(0.35, 0.6)))
		x += _rng.randf_range(1.8, 3.6)


func _is_piled(corner: Vector3) -> bool:
	var square := Vector3i((corner / 0.8).round())
	if _piled.has(square):
		return true
	_piled[square] = true
	return false


## What the shovels and the plows left: a bumpy row between sidewalk and road.
func _pile_at_curb(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.6:
		return
	var along := (to - from) / length
	var inward := along.cross(Vector3.UP) * -1.0
	var x := _rng.randf_range(0.0, 1.2)
	while x < length:
		var spot := from + along * x + inward * 0.42
		if _rng.randf() < 0.7 and _is_allowed(spot):
			_add("mound", spot, atan2(-along.z, along.x), Vector3(_rng.randf_range(0.8, 1.6), _rng.randf_range(0.14, 0.34), _rng.randf_range(0.30, 0.42)))
		x += _rng.randf_range(1.1, 2.6)


func _is_allowed(spot: Vector3) -> bool:
	for x in range(-1, 2):
		for z in range(-1, 2):
			if _crossings.has(Vector2i(floori(spot.x / 2.0) + x, floori(spot.z / 2.0) + z)):
				return false
	if _is_at_door(spot):
		return false
	return not _places.any(func(place: Dictionary) -> bool: return Vector2(place.x - spot.x, place.z - spot.z).length() < maxf(place.width, place.depth) * 0.72)


func _is_at_door(spot: Vector3) -> bool:
	return _doors.any(func(door: Vector3) -> bool: return Vector2(door.x - spot.x, door.z - spot.z).length() < DOOR_ROOM)


## Under the open sky, and flat ground below.
func _is_open(spot: Vector3) -> bool:
	return _hits(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 0.1) and not _hits(spot + Vector3.UP * 0.5, spot + Vector3.UP * 60.0)


func _hits(from: Vector3, to: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, CityBuilder.LAYER_WORLD)).is_empty()


func _add(shape: String, spot: Vector3, angle: float, size: Vector3) -> void:
	_add_turned(shape, spot, Basis(Vector3.UP, angle).scaled_local(size))


func _add_turned(shape: String, spot: Vector3, basis_of: Basis) -> void:
	spots.append(spot)
	var key := [Vector2i(floori(spot.x / CHUNK), floori(spot.z / CHUNK)), shape]
	if not _groups.has(key):
		_groups[key] = [] as Array[Transform3D]
	_groups[key].append(Transform3D(basis_of, spot + Vector3.DOWN * 0.005))


# ---------- Drawing ----------

func _build() -> void:
	var graphics: Graphics = get_parent().get_parent().get_node("Graphics")
	graphics.changed.connect(func(_name: String) -> void:
		for node: MultiMeshInstance3D in get_children():
			node.visibility_range_end = VISIBLE_TO[graphics.level])
	var level := graphics.level
	# One unit wide and high. Every place stretches it into its own size.
	var meshes := {"mound": _make_heap(0.0, TAU, 10), "side": _make_heap(0.0, PI, 7), "corner": _make_heap(0.0, PI / 2.0, 6)}
	for key: Array in _groups:
		var places: Array[Transform3D] = _groups[key]
		var middle := Vector3((key[0].x + 0.5) * CHUNK, 0.0, (key[0].y + 0.5) * CHUNK)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = meshes[key[1]]
		many.instance_count = places.size()
		for i in places.size():
			many.set_instance_transform(i, places[i].translated(-middle))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.position = middle
		node.visibility_range_end = VISIBLE_TO[level]
		node.visibility_range_end_margin = 6.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # Too low to matter.
		add_child(node)
	_groups.clear()
	is_done = true


## A lumpy hill, or a slice of one that leans on a wall or fills a corner.
func _make_heap(from: float, to: float, sides: int) -> ArrayMesh:
	const RINGS := 4
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_look)
	tool.set_smooth_group(0)
	var points: Array[PackedVector3Array] = []
	for r in RINGS + 1:
		var row := PackedVector3Array()
		var far := float(r) / RINGS
		for k in sides + 1:
			var angle := lerpf(from, to, float(k) / sides)
			var bumpy := 1.0 + 0.10 * sin(angle * 3.0 + 1.0) + 0.06 * sin(angle * 7.0) if r > 0 else 1.0
			var high := 0.5 + 0.5 * cos(PI * minf(far, 1.0))
			high *= 1.0 + 0.10 * sin(angle * 4.0 + far * 5.0) * far
			row.append(Vector3(cos(angle) * far * bumpy, high, sin(angle) * far * bumpy))
		points.append(row)
	for r in RINGS:
		for k in sides:
			for corner: Vector2i in [Vector2i(r, k), Vector2i(r + 1, k), Vector2i(r + 1, k + 1), Vector2i(r, k), Vector2i(r + 1, k + 1), Vector2i(r, k + 1)]:
				tool.add_vertex(points[corner.x][corner.y])
	tool.index()
	tool.generate_normals()
	return tool.commit()
