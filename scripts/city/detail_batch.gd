class_name DetailBatch
extends RefCounted
## Collects thousands of small things and joins them into a few big meshes.
##
## The city has thousands of meters, flower boxes and air conditioners. Drawing each
## one by itself would be slow. This copies them into one mesh for every square of the
## map, so the graphics card gets one job instead of hundreds, and squares that are far
## away are not drawn at all. When one square has very many of the same thing, it stores
## the shape only once and a list of places instead (a MultiMesh), which saves memory.
##
##     var batch := DetailBatch.new(50.0, 80.0, true)
##     batch.add("mailbox", DetailShapes.mailbox, place)
##     batch.make_nodes(self, "Mailboxes")

## How much farther or closer things are drawn, for low, medium and high graphics.
const FARTHER: Array[float] = [0.55, 1.0, 1.2]

## How wide a square is, and from how far away it can be seen, in meters.
var chunk_size: float
var visible_to: float
var has_shadow: bool
var count := 0

## Worth one more job for the graphics card: this many corners less to remember.
const WORTH_IT := 2500

var _places := {}          ## Vector2i: {shape name: [where each one stands]}
var _chunks := {}          ## Vector2i: {material: [vertices, normals, colors, uvs]}
static var _meshes := {}   ## name: the mesh itself
static var _shapes := {}   ## name: [[material, vertices, normals, colors, uvs], ...]


func _init(new_chunk_size: float, new_visible_to: float, new_has_shadow: bool) -> void:
	chunk_size = new_chunk_size
	visible_to = new_visible_to
	has_shadow = new_has_shadow


## Puts one thing somewhere. "make" builds its mesh, and is only called the first time
## that a name is used.
func add(shape_name: String, make: Callable, place: Transform3D) -> void:
	if not _shapes.has(shape_name):
		_meshes[shape_name] = make.call()
		_shapes[shape_name] = _read(_meshes[shape_name])
	var key := _find_chunk(place.origin)
	if not _places.has(key):
		_places[key] = {}
	if not _places[key].has(shape_name):
		_places[key][shape_name] = [] as Array[Transform3D]
	_places[key][shape_name].append(place)
	count += 1


func _find_chunk(place: Vector3) -> Vector2i:
	return Vector2i(floori(place.x / chunk_size), floori(place.z / chunk_size))


## Adds everything in a kit, which already has its shapes at the right places in the city.
func add_kit(kit: MeshKit, near: Vector3) -> void:
	for material: String in kit._parts:
		var part: MeshKit.Part = kit._parts[material]
		_append(Surfaces.find(material), part.vertices, part.normals, part.colors, PackedVector2Array(), _find_chunk(near))


func _append(material: Material, vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, key: Vector2i) -> void:
	if not _chunks.has(key):
		_chunks[key] = {}
	var chunk: Dictionary = _chunks[key]
	if not chunk.has(material):
		chunk[material] = Part.new()
	var part: Part = chunk[material]
	part.vertices.append_array(vertices)
	part.normals.append_array(normals)
	part.colors.append_array(colors)
	part.uvs.append_array(uvs)


func make_nodes(parent: Node3D, node_name: String) -> Array[GeometryInstance3D]:
	var nodes: Array[GeometryInstance3D] = []
	for key: Vector2i in _places:
		for shape_name: String in _places[key]:
			var places: Array[Transform3D] = _places[key][shape_name]
			var parts: Array = _shapes[shape_name]
			var corners := 0
			for part: Array in parts:
				corners += part[1].size()
			if corners * (places.size() - 1) > WORTH_IT * parts.size():
				nodes.append(_repeat(shape_name, places, key))
				continue
			for place in places:
				var turn := Transform3D(place.basis.orthonormalized(), Vector3.ZERO)
				for part: Array in parts:
					_append(part[0], place * (part[1] as PackedVector3Array), turn * (part[2] as PackedVector3Array), part[3], part[4], key)
	for key: Vector2i in _chunks:
		# Each mesh is stored around its own middle, so "how far away" is measured from there.
		var middle := Vector3((key.x + 0.5) * chunk_size, 0.0, (key.y + 0.5) * chunk_size)
		var back := Transform3D(Basis.IDENTITY, -middle)
		var mesh := ArrayMesh.new()
		for material: Material in _chunks[key]:
			var part: Part = _chunks[key][material]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = back * part.vertices
			arrays[Mesh.ARRAY_NORMAL] = part.normals
			arrays[Mesh.ARRAY_COLOR] = part.colors
			if not part.uvs.is_empty():
				arrays[Mesh.ARRAY_TEX_UV] = part.uvs
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		var node := MeshInstance3D.new()
		node.name = "%s_%d_%d" % [node_name, key.x, key.y]
		node.mesh = mesh
		node.position = middle
		nodes.append(node)
	for node in nodes:
		if node is MultiMeshInstance3D:
			node.name = "%s_%s" % [node_name, node.name]
		parent.add_child(node)
	_places.clear()
	_chunks.clear()
	follow_graphics(parent, func(level: int) -> void:
		for node in nodes:
			node.visibility_range_end = visible_to * FARTHER[level]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if has_shadow and level > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	return nodes


## One shape in many places.
func _repeat(shape_name: String, places: Array[Transform3D], key: Vector2i) -> MultiMeshInstance3D:
	var middle := Vector3((key.x + 0.5) * chunk_size, 0.0, (key.y + 0.5) * chunk_size)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _meshes[shape_name]
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, Transform3D(places[i].basis, places[i].origin - middle))
	var node := MultiMeshInstance3D.new()
	node.name = "%s_%d_%d" % [shape_name, key.x, key.y]
	node.multimesh = many
	node.position = middle
	return node


## Calls "apply" with the graphics level (0 is low) now, and whenever F4 changes it.
static func follow_graphics(from: Node, apply: Callable) -> void:
	var graphics := from.get_tree().get_first_node_in_group("graphics") as Graphics
	if graphics:
		graphics.changed.connect(func(_level_name: String) -> void: apply.call(graphics.level))
	apply.call(graphics.level if graphics else 1)


static func _read(mesh: ArrayMesh) -> Array:
	var parts := []
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var uvs := PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			uvs = arrays[Mesh.ARRAY_TEX_UV]
		parts.append([mesh.surface_get_material(i), arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], uvs])
	return parts


class Part:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
