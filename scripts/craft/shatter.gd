class_name Shatter
extends RefCounted
## Breaks any shape in the city into pieces that nobody drew: procedural destruction.
##
## It works like scripts/mountain/fracture.gd, but for real 3D shapes instead of flat slabs.
## It puts a few random points inside the thing. Every point then owns the part of space
## that is closer to it than to any other point (a Voronoi cell). Each triangle of the
## shape is cut along the borders between those cells, and whatever lands in the same cell
## becomes one piece.
##
## Cutting takes a tenth of a second, so it happens once for every kind of thing, on
## another processor core, while you play.

## One broken-off piece. The mesh is drawn around "middle".
class Piece:
	var mesh: ArrayMesh
	var middle: Vector3
	var size: Vector3


## Has to run on the main core: everything that "cut" needs to know about a mesh.
static func read(mesh: Mesh) -> Array:
	var parts := []
	for i in mesh.get_surface_count():
		parts.append([mesh.surface_get_material(i), mesh.surface_get_arrays(i)])
	return parts


## Cuts what "read" returned into at most this many pieces.
static func cut(parts: Array, pieces: int, dice: RandomNumberGenerator) -> Array[Piece]:
	var box := AABB()
	var is_first := true
	for part: Array in parts:
		for vertex: Vector3 in part[1][Mesh.ARRAY_VERTEX]:
			box = AABB(vertex, Vector3.ZERO) if is_first else box.expand(vertex)
			is_first = false
	# Long things need their points along them, so spread them evenly and then shake them.
	var points: Array[Vector3] = []
	for i in pieces:
		var along := (i + dice.randf_range(0.2, 0.8)) / pieces
		var spot := Vector3(dice.randf(), dice.randf(), dice.randf())
		spot[box.get_longest_axis_index()] = along
		points.append(box.position + spot * box.size)
	var made: Array[Piece] = []
	for own in points:
		var piece := _cut_one(parts, own, points)
		if piece:
			made.append(piece)
	return made


static func _cut_one(parts: Array, own: Vector3, points: Array[Vector3]) -> Piece:
	var borders: Array[Plane] = []
	for other in points:
		if other != own:
			borders.append(Plane((other - own).normalized(), (own + other) / 2.0))
	var surfaces := []
	var box := AABB()
	var is_first := true
	for part: Array in parts:
		var arrays: Array = part[1]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vertices.size()))
		var new_vertices := PackedVector3Array()
		var new_normals := PackedVector3Array()
		var new_colors := PackedColorArray()
		var new_uvs := PackedVector2Array()
		for i in range(0, order.size(), 3):
			var corners := [order[i], order[i + 1], order[i + 2]]
			var a := vertices[corners[0]]
			var b := vertices[corners[1]]
			var c := vertices[corners[2]]
			var shape := PackedVector3Array([a, b, c])
			for border in borders:
				shape = _clip(shape, border)
				if shape.size() < 3:
					break
			for k in range(1, shape.size() - 1):
				for point: Vector3 in [shape[0], shape[k], shape[k + 1]]:
					# How much this point belongs to each of the three old corners.
					var share := Geometry3D.get_triangle_barycentric_coords(point, a, b, c)
					if not share.is_finite():
						share = Vector3(1, 0, 0)
					new_vertices.append(point)
					new_normals.append((normals[corners[0]] * share.x + normals[corners[1]] * share.y + normals[corners[2]] * share.z).normalized())
					if not colors.is_empty():
						new_colors.append(colors[corners[0]] * share.x + colors[corners[1]] * share.y + colors[corners[2]] * share.z)
					if not uvs.is_empty():
						new_uvs.append(uvs[corners[0]] * share.x + uvs[corners[1]] * share.y + uvs[corners[2]] * share.z)
					box = AABB(point, Vector3.ZERO) if is_first else box.expand(point)
					is_first = false
		if not new_vertices.is_empty():
			surfaces.append([part[0], new_vertices, new_normals, new_colors, new_uvs])
	if surfaces.is_empty():
		return null
	var piece := Piece.new()
	piece.middle = box.get_center()
	piece.size = box.size
	piece.mesh = ArrayMesh.new()
	for surface: Array in surfaces:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, -piece.middle) * (surface[1] as PackedVector3Array)
		arrays[Mesh.ARRAY_NORMAL] = surface[2]
		if not surface[3].is_empty():
			arrays[Mesh.ARRAY_COLOR] = surface[3]
		if not surface[4].is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = surface[4]
		piece.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		piece.mesh.surface_set_material(piece.mesh.get_surface_count() - 1, surface[0])
	return piece


## Keeps only what lies behind a border.
static func _clip(shape: PackedVector3Array, border: Plane) -> PackedVector3Array:
	var left := PackedVector3Array()
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var far_a := border.distance_to(a)
		var far_b := border.distance_to(b)
		if far_a <= 0.0:
			left.append(a)
		if (far_a < 0.0 and far_b > 0.0) or (far_a > 0.0 and far_b < 0.0):
			left.append(a.lerp(b, far_a / (far_a - far_b)))
	return left
