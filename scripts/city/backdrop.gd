class_name Backdrop
extends Node3D
## The city past the edge of the map. These buildings are real ones too, but only
## plain boxes you can look at, so streets don't end in front of nothing.

const GROUP_SIZE := 300.0      ## Buildings this close together are drawn as one thing.
const NUMBERS := 7             ## x, z, width, depth, angle, height, seed.
const COLORS: Array[Color] = [
	Color(0.55, 0.27, 0.21), Color(0.62, 0.34, 0.26), Color(0.48, 0.25, 0.21), Color(0.70, 0.49, 0.37),
	Color(0.74, 0.66, 0.55), Color(0.58, 0.43, 0.34), Color(0.80, 0.76, 0.69),
]


static func make(boxes: Array, material: Material) -> Backdrop:
	var backdrop := Backdrop.new()
	backdrop.name = "Backdrop"
	var groups := {}
	for i in range(0, boxes.size(), NUMBERS):
		var key := Vector2i(floori(boxes[i] / GROUP_SIZE), floori(boxes[i + 1] / GROUP_SIZE))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	for key: Vector2i in groups:
		var walls := SurfaceTool.new()
		walls.begin(Mesh.PRIMITIVE_TRIANGLES)
		var roofs := MeshKit.new()
		for i: int in groups[key]:
			_add_building(walls, roofs, boxes.slice(i, i + NUMBERS))
		walls.set_material(material)
		for look: Mesh in [walls.commit(), roofs.make_mesh()]:
			var node := MeshInstance3D.new()
			node.mesh = look
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			backdrop.add_child(node)
	return backdrop


static func _add_building(walls: SurfaceTool, roofs: MeshKit, box: Array) -> void:
	var middle := Vector3(box[0], 0.0, box[1])
	var turn := Basis(Vector3.UP, box[4])
	var right: Vector3 = turn.x * box[2] / 2.0
	var front: Vector3 = turn.z * box[3] / 2.0
	var height: float = box[5]
	var number := int(box[6] * 255.0)
	var color := COLORS[number % COLORS.size()]
	color.a = (number + 0.25) / 255.0
	walls.set_color(color)
	var floors := maxi(1, roundi(height / CityBuilder.FLOOR_HEIGHT))
	# Around the building, with each wall going left to right as seen from outside.
	var corners: Array[Vector3] = [middle - right + front, middle + right + front, middle + right - front, middle - right - front]
	for i in 4:
		var from := corners[i]
		var to := corners[(i + 1) % 4]
		var length := from.distance_to(to)
		var columns := maxi(1, floori(length / CityBuilder.WINDOW_SPACING + 0.3))
		var along := (to - from) / length
		walls.set_normal(Vector3(-along.z, 0.0, along.x))
		walls.set_uv2(Vector2(length / columns, floors))
		var up := Vector3.UP * height
		var points: Array[Vector3] = [from, from + up, to + up, from, to + up, to]
		var uvs: Array[Vector2] = [
			Vector2.ZERO, Vector2(0, floors), Vector2(columns, floors), Vector2.ZERO, Vector2(columns, floors), Vector2(columns, 0),
		]
		for k in 6:
			walls.set_uv(uvs[k])
			walls.add_vertex(points[k])
	roofs.quad("roof", middle + Vector3.UP * height, right, -front)
