class_name Lawns
extends RefCounted
## Lawns that are not flat: displacement.
##
## The city's ground is flat triangles. Over every lawn close to you lies a net of small
## squares, and shaders/surface.gdshader really moves the corners of that net up and down.
## In summer that makes soft bumps. In winter the net rises into drifts up to 30 cm deep,
## and everyone who walks there leaves a trench. Those tracks are a small picture of the
## ground around you, in which every step is a dark dot that pushes the snow down.

const SQUARE := 24.0
const SEEN := 62.0
const CELL := 0.8              ## Meters between two corners.
const CELL_ON_PHONE := 1.2
const EDGE := 2.4              ## The snow gets lower this far from the edge of a lawn.
const DOTS := 256              ## The picture of the tracks is this many dots wide,
const WIDE := 64.0             ## and this many meters.
const REFILLS_IN := 240.0      ## Seconds until wind has filled a track.

static var _here: Lawns

var _grass: GroundMap
var _points: Array
var _keys := {}
var _look: ShaderMaterial
var _picture: Image
var _texture: ImageTexture
var _corner := Vector2.INF     ## The corner of the picture on the map.
var _is_changed := false
var _filled := 0.0
var _cell := CELL


func _init(points: Array) -> void:
	_points = points
	_look = Surfaces.make_lawn()
	_cell = CELL_ON_PHONE if MountainLook.is_phone() or MountainLook.is_simple() else CELL
	_picture = Image.create_empty(DOTS, DOTS, false, Image.FORMAT_R8)
	_texture = ImageTexture.create_from_image(_picture)
	_look.set_shader_parameter("prints", _texture)
	_here = self


## Runs on another processor core.
func plan() -> void:
	_grass = GroundMap.new(_points)
	for i in range(0, _points.size(), 6):
		var a := Vector2(_points[i], _points[i + 1])
		var b := Vector2(_points[i + 2], _points[i + 3])
		var c := Vector2(_points[i + 4], _points[i + 5])
		var low := (a.min(b).min(c) / SQUARE).floor()
		var high := (a.max(b).max(c) / SQUARE).floor()
		for x in range(int(low.x), int(high.x) + 1):
			for z in range(int(low.y), int(high.y) + 1):
				_keys[Vector2i(x, z)] = true


func add_to(stream: DetailStream) -> void:
	stream.add_layer(SQUARE, SEEN, _keys.keys(), make_square)


## The net over one square of the map. Also runs on another core.
func make_square(key: Vector2i) -> Dictionary:
	var corner := Vector3(key.x, 0.0, key.y) * SQUARE
	var steps := roundi(SQUARE / _cell)
	var rim := ceili(EDGE / _cell)
	var wide := steps + 1 + rim * 2
	# How far is every corner from the edge? First mark the lawn, then let the edge grow in.
	var depth := PackedByteArray()
	depth.resize(wide * wide)
	for z in wide:
		for x in wide:
			var spot := corner + Vector3(x - rim, 0.0, z - rim) * _cell
			depth[z * wide + x] = rim if _grass.has(spot) else 0
	for round in rim - 1:
		for z in range(1, wide - 1):
			for x in range(1, wide - 1):
				var i := z * wide + x
				if depth[i] > round + 1 and mini(mini(depth[i - 1], depth[i + 1]), mini(depth[i - wide], depth[i + wide])) <= round:
					depth[i] = round + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var names := {}
	for z in steps:
		for x in steps:
			var i := (z + rim) * wide + x + rim
			var four := [i, i + 1, i + wide + 1, i + wide]
			if four.any(func(at: int) -> bool: return depth[at] == 0):
				continue
			for at: int in four:
				if not names.has(at):
					names[at] = vertices.size()
					vertices.append(Vector3(at % wide - rim, 0.0, at / wide - rim) * _cell - Vector3(SQUARE, 0.0, SQUARE) / 2.0)
					normals.append(Vector3.UP)
					var room := (depth[at] - 1) / float(maxi(rim - 1, 1))
					colors.append(Color(room, 0.0, 0.0))
			for k: int in [0, 1, 2, 0, 2, 3]:
				order.append(names[four[k]])
	if order.is_empty():
		return {nodes = []}
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _look)
	mesh.custom_aabb = AABB(Vector3(-SQUARE / 2.0, -0.1, -SQUARE / 2.0), Vector3(SQUARE, 0.6, SQUARE))
	var node := MeshInstance3D.new()
	node.name = "Lawn_%d_%d" % [key.x, key.y]
	node.mesh = mesh
	node.position = corner + Vector3(SQUARE / 2.0, CityBuilder.CURB_HEIGHT, SQUARE / 2.0)
	node.set_meta("visible_to", SEEN)
	node.set_meta("has_shadow", false)
	return {nodes = [node] as Array[GeometryInstance3D]}


# ---------- Tracks in the snow ----------

## Pushes the snow down here. False if this is not a lawn near you.
static func press(where: Vector3, radius: float, how_deep: float) -> bool:
	return _here._press(where, radius, how_deep) if _here else false


static func get_pressed(where: Vector3) -> float:
	if _here == null or not _here._corner.is_finite():
		return 0.0
	var dot := Vector2i(((Vector2(where.x, where.z) - _here._corner) / WIDE * DOTS).floor())
	return _here._picture.get_pixelv(dot).r if Rect2i(0, 0, DOTS, DOTS).has_point(dot) else 0.0


func _press(where: Vector3, radius: float, how_deep: float) -> bool:
	if _grass == null or not _corner.is_finite() or where.y > 0.6 or not _grass.has(where):
		return false
	var middle := (Vector2(where.x, where.z) - _corner) / WIDE * DOTS
	var wide := radius / WIDE * DOTS + 0.5
	for y in range(floori(middle.y - wide), ceili(middle.y + wide) + 1):
		for x in range(floori(middle.x - wide), ceili(middle.x + wide) + 1):
			if x < 1 or y < 1 or x > DOTS - 2 or y > DOTS - 2:
				continue
			var far := Vector2(x + 0.5, y + 0.5).distance_to(middle) / wide
			var deep := how_deep * smoothstep(1.15, 0.5, far)
			if deep > _picture.get_pixel(x, y).r:
				_picture.set_pixel(x, y, Color(deep, 0, 0))
	_is_changed = true
	return true


## craft.gd calls this every frame. The picture follows you in steps of 16 meters.
func follow(where: Vector3, delta: float) -> void:
	var wanted := (Vector2(where.x, where.z) / 16.0).round() * 16.0 - Vector2.ONE * WIDE / 2.0
	if wanted != _corner:
		var fresh := Image.create_empty(DOTS, DOTS, false, Image.FORMAT_R8)
		if _corner.is_finite():
			var move := Vector2i((_corner - wanted) / WIDE * DOTS)
			fresh.blit_rect(_picture, Rect2i(0, 0, DOTS, DOTS), move)
		_picture = fresh
		_corner = wanted
		_look.set_shader_parameter("prints_at", Vector3(_corner.x, _corner.y, WIDE))
		_is_changed = true
	_filled += delta
	if _filled > REFILLS_IN / 20.0:
		_filled = 0.0
		_picture.adjust_bcs(0.93, 1.0, 1.0)
		_is_changed = true
	if _is_changed:
		_is_changed = false
		_texture.update(_picture)
