class_name DetailBatch
extends RefCounted
## Remembers where thousands of small things stand, and joins them into a few big meshes.
##
## The city has thousands of meters, flower boxes and air conditioners. Drawing each one by
## itself would be slow. This copies them into one mesh for every square of the map, so the
## graphics card gets one job instead of hundreds. When one square has very many of the same
## thing, it stores the shape only once and a list of places instead (a MultiMesh), which
## saves memory.
##
##     var batch := DetailBatch.new("Curbside", 50.0, 95.0, true)
##     batch.add("mailbox", place)          # A name from DetailShapes.get_all().
##     var nodes := batch.make(square)      # detail_stream.gd does this when you come close.

## detail_stream.gd listens to this. "work" is what has to be done before the square is remade.
signal changed(square: Vector2i, work: Callable)

## Worth one more job for the graphics card: this many corners less to remember.
const WORTH_IT := 2500

var name: String
## How wide a square is, and from how far away it can be seen, in meters.
var chunk_size: float
var visible_to: float
var has_shadow: bool

var _places := {}          ## Vector2i: {shape name: [where each one stands]}
var _kits := {}            ## Vector2i: [kits whose shapes are already in the right place]
static var _meshes := {}   ## name: the mesh itself
static var _shapes := {}   ## name: [[material, vertices, normals, colors, uvs], ...]


## Builds every shape once. Reading a mesh back has to happen while the game loads, and not
## on another processor core while you play.
static func prepare() -> void:
	if not _meshes.is_empty():
		return
	var all := DetailShapes.get_all()
	for shape_name: String in all:
		var mesh: ArrayMesh = (all[shape_name] as Callable).call()
		var parts := []
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			var uvs := PackedVector2Array()
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				uvs = arrays[Mesh.ARRAY_TEX_UV]
			parts.append([mesh.surface_get_material(i), arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], uvs])
		_shapes[shape_name] = parts
		_meshes[shape_name] = mesh


func _init(new_name: String, new_chunk_size: float, new_visible_to: float, new_has_shadow: bool) -> void:
	name = new_name
	chunk_size = new_chunk_size
	visible_to = new_visible_to
	has_shadow = new_has_shadow


func add(shape_name: String, place: Transform3D) -> void:
	var key := _find_square(place.origin)
	if not _places.has(key):
		_places[key] = {}
	if not _places[key].has(shape_name):
		_places[key][shape_name] = [] as Array[Transform3D]
	_places[key][shape_name].append(place)


## Takes one thing away again, or puts it back. The square it stands in is made anew.
func take_away(shape_name: String, place: Transform3D) -> void:
	var key := _find_square(place.origin)
	changed.emit(key, func() -> void: (_places[key][shape_name] as Array[Transform3D]).erase(place))


func put_back(shape_name: String, place: Transform3D) -> void:
	var key := _find_square(place.origin)
	changed.emit(key, func() -> void: (_places[key][shape_name] as Array[Transform3D]).append(place))


static func get_mesh(shape_name: String) -> Mesh:
	return _meshes.get(shape_name)


## Adds everything in a kit, which already has its shapes at the right places in the city.
func add_kit(kit: MeshKit, near: Vector3) -> void:
	var key := _find_square(near)
	if not _kits.has(key):
		_kits[key] = []
	_kits[key].append(kit)


func _find_square(place: Vector3) -> Vector2i:
	return Vector2i(floori(place.x / chunk_size), floori(place.z / chunk_size))


func get_squares() -> Array:
	var squares := _places.keys()
	for key: Vector2i in _kits:
		if not _places.has(key):
			squares.append(key)
	return squares


## The meshes for one square. They still have to be added to the scene.
func make(key: Vector2i) -> Array[GeometryInstance3D]:
	var nodes: Array[GeometryInstance3D] = []
	var joined := {} ## Material: everything made of it.
	var things: Dictionary = _places.get(key, {})
	for shape_name: String in things:
		var places: Array[Transform3D] = things[shape_name]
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
				_append(joined, part[0], place * (part[1] as PackedVector3Array), turn * (part[2] as PackedVector3Array), part[3], part[4])
	for kit: MeshKit in _kits.get(key, []):
		for material: String in kit._parts:
			var part: MeshKit.Part = kit._parts[material]
			_append(joined, Surfaces.find(material), part.vertices, part.normals, part.colors, PackedVector2Array())
	if not joined.is_empty():
		nodes.append(_join(joined, key))
	for node in nodes:
		# detail_stream.gd turns these into real settings, which depend on the graphics level.
		node.set_meta("visible_to", visible_to)
		node.set_meta("has_shadow", has_shadow)
	return nodes


## The middle of a square. Meshes are stored around it, so "how far away" is right.
func _get_middle(key: Vector2i) -> Vector3:
	return Vector3((key.x + 0.5) * chunk_size, 0.0, (key.y + 0.5) * chunk_size)


func _append(joined: Dictionary, material: Material, vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array) -> void:
	if not joined.has(material):
		joined[material] = Part.new()
	var part: Part = joined[material]
	part.vertices.append_array(vertices)
	part.normals.append_array(normals)
	part.colors.append_array(colors)
	part.uvs.append_array(uvs)


func _join(joined: Dictionary, key: Vector2i) -> MeshInstance3D:
	var middle := _get_middle(key)
	var back := Transform3D(Basis.IDENTITY, -middle)
	var mesh := ArrayMesh.new()
	for material: Material in joined:
		var part: Part = joined[material]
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
	node.name = "%s_%d_%d" % [name, key.x, key.y]
	node.mesh = mesh
	node.position = middle
	return node


## One shape in many places.
func _repeat(shape_name: String, places: Array[Transform3D], key: Vector2i) -> MultiMeshInstance3D:
	var middle := _get_middle(key)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _meshes[shape_name]
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, Transform3D(places[i].basis, places[i].origin - middle))
	var node := MultiMeshInstance3D.new()
	node.name = "%s_%s_%d_%d" % [name, shape_name, key.x, key.y]
	node.multimesh = many
	node.position = middle
	return node


class Part:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
