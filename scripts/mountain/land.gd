class_name Land
extends Node3D
## The ground of Ripple Pass: a flat sheet that the graphics card pushes up into
## mountains, the same shape again as something solid, the road, and the frozen river.

const CHUNK := 128.0           ## The land is cut into squares this wide.
## How many quads along a square, and from how far away it is used.
const DETAIL: Array[int] = [64, 32, 16]
const ENDS: Array[float] = [190.0, 400.0, 0.0]

var map: LandMap

static var _road_look: ShaderMaterial

var _materials: Array[ShaderMaterial] = []


func build(new_map: LandMap) -> void:
	map = new_map
	_build_ground()
	_build_solid()
	_build_road()
	_build_ice()
	_build_edge()


func _exit_tree() -> void:
	for material in _materials:
		MountainLook.forget(material)


func _build_ground() -> void:
	var heights := Image.create_from_data(LandMap.SIDE, LandMap.SIDE, false, Image.FORMAT_RF, map.heights.to_byte_array())
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/mountain/land.gdshader")
	material.set_shader_parameter("height_map", ImageTexture.create_from_image(heights))
	material.set_shader_parameter("look_map", ImageTexture.create_from_image(map.look))
	material.set_shader_parameter("stone_color", preload("res://assets/textures/rock_color.png"))
	material.set_shader_parameter("stone_normal", preload("res://assets/textures/rock_normal.png"))
	material.set_shader_parameter("is_simple", MountainLook.is_simple())
	_follow(material)
	var sheets: Array[ArrayMesh] = []
	for quads in DETAIL:
		sheets.append(_make_sheet(quads))
	var nearer := 0.6 if MountainLook.is_phone() else 1.0
	for k in 8:
		for j in 8:
			var middle := Vector3((j + 0.5) * CHUNK - LandMap.HALF, 0.0, (k + 0.5) * CHUNK - LandMap.HALF)
			var span := _find_span(j, k)
			for level in DETAIL.size():
				var piece := MeshInstance3D.new()
				piece.name = "Land_%d_%d_%d" % [j, k, level]
				piece.mesh = sheets[level]
				piece.material_override = material
				piece.position = middle
				# The mesh is flat, so the engine must be told how tall it becomes.
				piece.custom_aabb = AABB(Vector3(-CHUNK / 2.0, span.x - 9.0, -CHUNK / 2.0), Vector3(CHUNK, span.y - span.x + 9.0, CHUNK))
				piece.visibility_range_begin = ENDS[level - 1] * nearer if level > 0 else 0.0
				piece.visibility_range_end = ENDS[level] * nearer
				piece.set_meta("is_nearer", true) # Already done here, so light_load.gd leaves it alone.
				if level > 0 or MountainLook.is_phone():
					piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(piece)


## Lowest and highest ground in one square.
func _find_span(j: int, k: int) -> Vector2:
	var span := Vector2(INF, -INF)
	for v in range(k * 64, k * 64 + 65, 2):
		for u in range(j * 64, j * 64 + 65, 2):
			var high := map.heights[v * LandMap.SIDE + u]
			span = Vector2(minf(span.x, high), maxf(span.y, high))
	return Vector2(span.x - 4.0, span.y + 4.0)


## A completely flat grid. Its outermost ring is marked in UV.y, to hang down as a skirt.
func _make_sheet(quads: int) -> ArrayMesh:
	var spots := PackedVector3Array()
	var marks := PackedVector2Array()
	var order := PackedInt32Array()
	var side := quads + 3
	for v in side:
		for u in side:
			var x := clampf(u - 1.0, 0.0, quads) / quads - 0.5
			var z := clampf(v - 1.0, 0.0, quads) / quads - 0.5
			spots.append(Vector3(x, 0.0, z) * CHUNK)
			marks.append(Vector2(0.0, 1.0 if u == 0 or v == 0 or u == side - 1 or v == side - 1 else 0.0))
	for v in side - 1:
		for u in side - 1:
			var a := v * side + u
			order.append_array([a, a + 1, a + side + 1, a, a + side + 1, a + side])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = marks
	arrays[Mesh.ARRAY_INDEX] = order
	var normals := PackedVector3Array()
	normals.resize(spots.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return sheet


## The same heights again, for feet and wheels. Samples are 1 meter apart in a height
## map shape, so it is made half as tall and then scaled by two.
func _build_solid() -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = LandMap.SIDE
	shape.map_depth = LandMap.SIDE
	var low := map.heights.duplicate()
	for i in low.size():
		low[i] /= LandMap.STEP
	shape.map_data = low
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.scale = Vector3.ONE * LandMap.STEP
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = CityBuilder.LAYER_WORLD
	body.add_child(collision)
	add_child(body)


static func get_road_material() -> ShaderMaterial:
	if _road_look == null:
		_road_look = ShaderMaterial.new()
		_road_look.shader = preload("res://shaders/mountain/road.gdshader")
		_road_look.set_shader_parameter("asphalt_color", preload("res://assets/textures/asphalt_color.png"))
		_road_look.set_shader_parameter("asphalt_normal", preload("res://assets/textures/asphalt_normal.png"))
		MountainLook.follow(_road_look)
	return _road_look


## A ribbon that follows the ground, a few centimeters above it. In pieces, so what is
## behind you is not drawn.
func _build_road() -> void:
	var material := get_road_material()
	var count := map.road.size()
	const PIECE := 40
	const ACROSS: Array[float] = [-4.0, -2.0, 0.0, 2.0, 4.0]
	for start in range(0, count, PIECE):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 0
		for i in range(start, mini(start + PIECE, count) + 1):
			var place := LandMap.get_place(map.road, i)
			for x in ACROSS:
				var spot := place * Vector3(x, 0.0, 0.0)
				if not MountainBridge.is_over_gorge(spot):
					spot.y = maxf(map.get_height(spot.x, spot.z), spot.y - 0.12)
				spot.y += 0.045
				tool.set_normal(Vector3.UP)
				tool.set_tangent(Plane(place.basis.x, 1.0))
				tool.set_uv(Vector2(x / 8.0 + 0.5, i * 2.0))
				tool.add_vertex(spot)
			rows += 1
		for row in rows - 1:
			# The bridge brings its own road.
			if MountainBridge.is_over_gorge(map.road[(start + row) % count]) and MountainBridge.is_over_gorge(map.road[(start + row + 1) % count]):
				continue
			for k in ACROSS.size() - 1:
				var a := row * ACROSS.size() + k
				var b := a + ACROSS.size()
				for index: int in [a, b, b + 1, a, b + 1, a + 1]:
					tool.add_index(index)
		tool.generate_normals()
		var piece := MeshInstance3D.new()
		piece.name = "Road_%d" % start
		piece.mesh = tool.commit()
		piece.material_override = material
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)


func _build_ice() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 103:
		var z := 512.0 - i * 8.0
		for side: float in [-11.0, 11.0]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(LandMap.get_gorge_x(z) + side, LandMap.ICE - 0.5, z))
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.42, 0.58, 0.68)
	ice.roughness = 0.12
	ice.metallic_specular = 0.7
	ice.normal_enabled = true
	ice.normal_texture = preload("res://assets/textures/rock_normal.png")
	ice.normal_scale = 0.35
	ice.uv1_triplanar = true
	ice.uv1_scale = Vector3.ONE * 0.12
	ice.cull_mode = BaseMaterial3D.CULL_DISABLED
	var river := MeshInstance3D.new()
	river.name = "Ice"
	river.mesh = tool.commit()
	river.material_override = ice
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)


## Invisible walls, far up on the mountains, where the map ends.
func _build_edge() -> void:
	var body := StaticBody3D.new()
	body.name = "Edge"
	body.collision_layer = CityBuilder.LAYER_MAP_EDGE
	for i in 4:
		var wall := WorldBoundaryShape3D.new()
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * PI / 2.0)
		wall.plane = Plane(-way, -LandMap.HALF + 14.0)
		var collision := CollisionShape3D.new()
		collision.shape = wall
		body.add_child(collision)
	add_child(body)


func _follow(material: ShaderMaterial) -> void:
	_materials.append(material)
	MountainLook.follow(material)
