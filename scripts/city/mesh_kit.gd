class_name MeshKit
extends RefCounted
## Builds one mesh out of many simple shapes.
##
## Drawing 500 boxes as 500 nodes is slow. This gathers them into a single mesh,
## sorted by material, which is hundreds of times easier on the graphics card.
##
##     var kit := MeshKit.new()
##     kit.box("wood", Vector3(0, 0.4, 0), Vector3(1, 0.05, 1), Color.WHITE)
##     add_child(kit.make_node("Table"))

## Everything added is moved and turned by this. Handy for placing furniture.
var place := Transform3D.IDENTITY
## When true, shapes are also added to "solid", so they can be made collidable.
var collide := false
var solid := PackedVector3Array()

var _parts := {}


class Part:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()


## A box, given its middle and size.
func box(material: String, center: Vector3, size: Vector3, color := Color.WHITE, turn := Basis.IDENTITY) -> void:
	var x := turn.x * size.x / 2.0
	var y := turn.y * size.y / 2.0
	var z := turn.z * size.z / 2.0
	quad(material, center + z, x, y, color)
	quad(material, center - z, -x, y, color)
	quad(material, center + x, -z, y, color)
	quad(material, center - x, z, y, color)
	quad(material, center + y, x, -z, color)
	quad(material, center - y, x, z, color)


## A box standing on "base", which is the middle of its bottom.
func block(material: String, base: Vector3, size: Vector3, color := Color.WHITE) -> void:
	box(material, base + Vector3.UP * size.y / 2.0, size, color)


## A flat rectangle. "right" and "up" reach from its middle to its edges, as you
## see it from the front.
func quad(material: String, center: Vector3, right: Vector3, up: Vector3, color := Color.WHITE) -> void:
	corners(material, center - right - up, center - right + up, center + right + up, center + right - up, color)


## Any four corners, clockwise as seen from the front.
func corners(material: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE) -> void:
	var normal := (d - a).cross(b - a)
	if normal.length_squared() < 1e-10:
		normal = (d - c).cross(b - c) * -1.0
	normal = normal.normalized()
	for vertex: Vector3 in [a, b, c, a, c, d]:
		add_vertex(material, vertex, normal, color)


## A round bar from one point to another. Different radii make a cone.
func bar(material: String, from: Vector3, to: Vector3, radius_from: float, radius_to: float, sides := 8, color := Color.WHITE, caps := true) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.FORWARD).normalized()
	var other := along.cross(side)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var out_a := side * cos(a) + other * sin(a)
		var out_b := side * cos(b) + other * sin(b)
		var points: Array[Vector3] = [
			from + out_a * radius_from, to + out_a * radius_to,
			to + out_b * radius_to, from + out_b * radius_from,
		]
		var normals: Array[Vector3] = [out_a, out_a, out_b, out_b]
		for k: int in [0, 1, 2, 0, 2, 3]:
			add_vertex(material, points[k], normals[k], color)
		if caps:
			for vertex: Vector3 in [to, to + out_b * radius_to, to + out_a * radius_to]:
				add_vertex(material, vertex, along, color)
			for vertex: Vector3 in [from, from + out_a * radius_from, from + out_b * radius_from]:
				add_vertex(material, vertex, -along, color)


## A smooth sheet through a grid of points, like pressed metal. For every square,
## "pick" returns [material, color], or nothing at all to leave a hole.
func sheet(rows: Array[PackedVector3Array], pick: Callable) -> void:
	var normals: Array[PackedVector3Array] = []
	for i in rows.size():
		var row := PackedVector3Array()
		var before := rows[maxi(i - 1, 0)]
		var after := rows[mini(i + 1, rows.size() - 1)]
		for k in rows[i].size():
			var along := after[k] - before[k]
			var across := rows[i][mini(k + 1, rows[i].size() - 1)] - rows[i][maxi(k - 1, 0)]
			row.append(across.cross(along).normalized())
		normals.append(row)
	for i in rows.size() - 1:
		for k in rows[i].size() - 1:
			var look: Array = pick.call(i, k)
			if look.is_empty():
				continue
			for corner: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
				add_vertex(look[0], rows[corner.x][corner.y], normals[corner.x][corner.y], look[1])


## A smooth, rounded skin over a row of ovals. Each ring is [middle, half width,
## half height], and the row runs along Z. Good for helicopters and bottles.
func skin(material: String, rings: Array, sides := 16, color := Color.WHITE) -> void:
	var points: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var row := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides
			row.append(ring[0] + Vector3(cos(a) * ring[1], sin(a) * ring[2], 0.0))
		points.append(row)
	for i in rings.size() - 1:
		for k in sides:
			for corner: Vector2i in [Vector2i(i, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1), Vector2i(i, k), Vector2i(i + 1, k + 1), Vector2i(i + 1, k)]:
				var at := points[corner.x][corner.y % sides]
				var before := points[maxi(corner.x - 1, 0)]
				var after := points[mini(corner.x + 1, rings.size() - 1)]
				var along := after[corner.y % sides] - before[corner.y % sides]
				var around := points[corner.x][(corner.y + 1) % sides] - points[corner.x][(corner.y - 1 + sides) % sides]
				if around.length() < 0.001: # The tip, where the whole ring is one point.
					around = Vector3.FORWARD.cross(at - (rings[corner.x][0] as Vector3) + Vector3.UP * 0.001)
				add_vertex(material, at, around.cross(along).normalized(), color)


func is_empty() -> bool:
	return _parts.is_empty()


## Gives everything of one material another color.
func repaint(material: String, color: Color) -> void:
	if _parts.has(material):
		(_parts[material] as Part).colors.fill(color)


func make_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for material: String in _parts:
		var part: Part = _parts[material]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part.vertices
		arrays[Mesh.ARRAY_NORMAL] = part.normals
		arrays[Mesh.ARRAY_COLOR] = part.colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Surfaces.find(material))
	return mesh


func make_node(node_name: String) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = make_mesh()
	return instance


## A body that blocks the player, made of everything added while "collide" was on.
func make_body(node_name: String) -> StaticBody3D:
	return solid_body(node_name, solid)


static func solid_body(node_name: String, faces: PackedVector3Array) -> StaticBody3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var body := StaticBody3D.new()
	body.name = node_name
	body.add_child(collision)
	return body


func add_vertex(material: String, vertex: Vector3, normal: Vector3, color: Color) -> void:
	var part: Part = _parts.get(material)
	if part == null:
		part = Part.new()
		_parts[material] = part
	var moved := place * vertex
	part.vertices.append(moved)
	part.normals.append(place.basis * normal)
	part.colors.append(color)
	if collide:
		solid.append(moved)
