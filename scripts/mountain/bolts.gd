class_name Bolts
extends RefCounted
## Collects the place of every bolt and rivet on something, and then draws them all at
## once with GPU instancing. That is what makes "bolt by bolt" affordable: 400 bolts
## cost about as much as one.

var _places: Array[Transform3D] = []
static var _meshes := {}


## A bolt at "where", with its head pointing along "way".
func add(where: Vector3, way: Vector3, size := 0.012) -> void:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	# Nobody tightens every bolt to the same angle.
	var turn := Basis(way, _places.size() * 1.7)
	_places.append(Transform3D(turn * Basis(side, way, side.cross(way)).scaled(Vector3.ONE * size), where))


## Several bolts in a row, from one end to the other.
func row(from: Vector3, to: Vector3, way: Vector3, how_many: int, size := 0.012) -> void:
	for i in how_many:
		add(from.lerp(to, i / maxf(how_many - 1.0, 1.0)), way, size)


## Bolts around a circle.
func ring(middle: Vector3, way: Vector3, radius: float, how_many: int, size := 0.012) -> void:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in how_many:
		add(middle + side.rotated(way, TAU * i / how_many) * radius, way, size)


func size() -> int:
	return _places.size()


## "is_round" makes rivets instead of hexagonal bolts.
func make_node(material: String, seen_from: float, is_round := false) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _get_mesh(is_round)
	many.instance_count = _places.size()
	for i in _places.size():
		many.set_instance_transform(i, _places[i])
	var bolts := MultiMeshInstance3D.new()
	bolts.name = "Bolts"
	bolts.multimesh = many
	bolts.material_override = Surfaces.find(material)
	bolts.visibility_range_end = seen_from
	bolts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return bolts


## One bolt, 1 meter wide, standing on the ground: a washer and a head.
static func _get_mesh(is_round: bool) -> ArrayMesh:
	if _meshes.has(is_round):
		return _meshes[is_round]
	var kit := MeshKit.new()
	if is_round:
		kit.bar("plain", Vector3.ZERO, Vector3(0.0, 0.45, 0.0), 1.0, 0.82, 7, Color(0.62, 0.62, 0.64), false)
		kit.bar("plain", Vector3(0.0, 0.45, 0.0), Vector3(0.0, 0.75, 0.0), 0.82, 0.0, 7, Color(0.62, 0.62, 0.64), false)
	else:
		kit.bar("plain", Vector3.ZERO, Vector3(0.0, 0.22, 0.0), 1.35, 1.30, 9, Color(0.50, 0.50, 0.52), false)
		kit.bar("plain", Vector3(0.0, 0.22, 0.0), Vector3(0.0, 0.2201, 0.0), 1.30, 0.5, 9, Color(0.50, 0.50, 0.52), false)
		kit.bar("plain", Vector3(0.0, 0.2, 0.0), Vector3(0.0, 1.05, 0.0), 1.0, 1.0, 6, Color(0.66, 0.66, 0.68), false)
		kit.bar("plain", Vector3(0.0, 1.05, 0.0), Vector3(0.0, 1.18, 0.0), 1.0, 0.0, 6, Color(0.70, 0.70, 0.72), false)
	_meshes[is_round] = kit.make_mesh()
	return _meshes[is_round]
