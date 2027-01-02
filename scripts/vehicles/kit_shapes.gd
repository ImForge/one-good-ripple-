class_name KitShapes
## Softer shapes than MeshKit's boxes and bars: cushions, bent tubes, curved sheets and
## letters. Car seats, dashboards and bodies are made of these.

static var _letters := {}


## A curved sheet through rows of points. It always faces "outward", so nobody has to
## think about the order of the corners.
static func grid(kit: MeshKit, material: String, rows: Array[PackedVector3Array], color: Color, outward: Vector3) -> void:
	var a := rows[rows.size() / 2]
	var b := rows[rows.size() / 2 - 1]
	var k := a.size() / 2
	if (a[k] - a[k - 1]).cross(a[k] - b[k]).dot(outward) < 0.0:
		for row in rows:
			row.reverse()
	var look := [material, color]
	kit.sheet(rows, func(_i: int, _k: int) -> Array: return look)


## The same, but "pick" chooses the material of every square, as in MeshKit.sheet.
static func grid_of(kit: MeshKit, rows: Array[PackedVector3Array], outward: Vector3, pick: Callable) -> void:
	var a := rows[rows.size() / 2]
	var b := rows[rows.size() / 2 - 1]
	var k := a.size() / 2
	var is_turned := (a[k] - a[k - 1]).cross(a[k] - b[k]).dot(outward) < 0.0
	if is_turned:
		for row in rows:
			row.reverse()
	var last := a.size() - 2
	kit.sheet(rows, func(i: int, n: int) -> Array: return pick.call(i, last - n if is_turned else n))


## A cushion: a box whose edges are round. "soft" goes from 0.1 (nearly a box) to 1 (an egg).
static func pad(kit: MeshKit, material: String, center: Vector3, size: Vector3, color: Color, soft := 0.35, turn := Basis.IDENTITY, steps := 12) -> void:
	var half := size / 2.0
	var rings := maxi(steps / 2, 4)
	var points: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for i in rings + 1:
		var up := -PI / 2.0 + PI * i / rings
		var row := PackedVector3Array()
		var out := PackedVector3Array()
		for k in steps + 1:
			var around := TAU * (k + 0.5) / steps
			var x := _bend(cos(up), soft) * _bend(cos(around), soft)
			var y := _bend(sin(up), soft)
			var z := _bend(cos(up), soft) * _bend(sin(around), soft)
			row.append(center + turn * (Vector3(x, y, z) * half))
			var rest := 2.0 - soft
			var way := Vector3(_bend(cos(up), rest) * _bend(cos(around), rest), _bend(sin(up), rest), _bend(cos(up), rest) * _bend(sin(around), rest))
			out.append((turn * (way / half)).normalized())
		points.append(row)
		normals.append(out)
	for i in rings:
		for k in steps:
			for corner: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1), Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1)]:
				kit.add_vertex(material, points[corner.x][corner.y], normals[corner.x][corner.y], color)


static func _bend(value: float, power: float) -> float:
	return signf(value) * pow(absf(value), power)


## A bent tube with smooth corners, for piping, trim and steering wheels.
static func tube(kit: MeshKit, material: String, points: PackedVector3Array, radius: float, color: Color, sides := 6, is_ring := false, flat := 1.0) -> void:
	var count := points.size()
	var rows: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	var side := Vector3.ZERO
	for i in (count + 1 if is_ring else count):
		var at := points[i % count]
		var before := points[(i - 1 + count) % count] if is_ring else points[maxi(i - 1, 0)]
		var after := points[(i + 1) % count] if is_ring else points[mini(i + 1, count - 1)]
		var along := (after - before).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			side = (side - along * side.dot(along)).normalized()
		var other := along.cross(side)
		var row := PackedVector3Array()
		var out := PackedVector3Array()
		for k in sides + 1:
			var a := TAU * k / sides
			var way := side * cos(a) + other * sin(a) * flat
			row.append(at + way * radius)
			out.append(way.normalized())
		rows.append(row)
		outs.append(out)
	for i in rows.size() - 1:
		for k in sides:
			for corner: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
				kit.add_vertex(material, rows[corner.x][corner.y], outs[corner.x][corner.y], color)


## Raised letters. They stand upright at "where", which looks along its +Z.
static func text(kit: MeshKit, material: String, words: String, where: Transform3D, height: float, color: Color, depth := 0.003) -> void:
	var key := "%s %s" % [words, depth / height]
	if not _letters.has(key):
		var letters := TextMesh.new()
		letters.text = words
		letters.font_size = 24
		letters.pixel_size = 1.0 / 24.0
		letters.curve_step = 6.0
		letters.depth = depth / height
		_letters[key] = letters.get_mesh_arrays() if letters.get_surface_count() > 0 else []
	var arrays: Array = _letters[key]
	if arrays.is_empty():
		return
	var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ways: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order: Variant = arrays[Mesh.ARRAY_INDEX]
	var count: int = order.size() if order else spots.size()
	for i in count:
		var n: int = order[i] if order else i
		kit.add_vertex(material, where * (spots[n] * height), where.basis * ways[n], color)
