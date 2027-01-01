class_name Pines
extends Node3D
## The 9,000 pines, planted with GPU instancing: one tree is sent to the graphics card
## once, together with a list of places, and the card draws all of them in one go.
##
## The forest is cut into squares. In a square near you every tree has branches, and far
## away it is a simple cone, which nobody can tell apart at that distance.

const SQUARE := 64.0
const CLOSE := 85.0            ## Meters. Nearer than this, a tree has real branches.
const SOLID := 26.0            ## Trunks are only solid this close to you.
const TRUNKS := 14

var count := 0
var _spots := {}               ## Square: the trees in it, as Vector3(x, height, z).
var _trunks: Array[CollisionShape3D] = []
var _body: StaticBody3D
var _material: ShaderMaterial
var _wait := 0.0


func build(map: LandMap) -> void:
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/mountain/pine.gdshader")
	_material.set_shader_parameter("lift", 1.9 if MountainLook.is_simple() else 1.0)
	MountainLook.follow(_material)
	var lists := {}
	for i in range(0, map.pines.size(), 4):
		var x := map.pines[i]
		var z := map.pines[i + 1]
		var root := Vector3(x, map.get_height(x, z) - 0.25, z)
		var square := Vector2i(floori(x / SQUARE), floori(z / SQUARE))
		if not lists.has(square):
			lists[square] = []
			_spots[square] = PackedVector3Array()
		lists[square].append(Transform3D(Basis(Vector3.UP, map.pines[i + 3]).scaled(Vector3.ONE * map.pines[i + 2]), root))
		_spots[square].append(root)
		count += 1
	var near_tree := make_tree(7, 9)
	var far_tree := make_tree(3, 5)
	var close := CLOSE * (0.72 if MountainLook.is_phone() else 1.0)
	for square: Vector2i in lists:
		_plant(square, lists[square], near_tree, 0.0, close)
		_plant(square, lists[square], far_tree, close, 0.0)
	_make_trunks()


func _exit_tree() -> void:
	MountainLook.forget(_material)


func _plant(square: Vector2i, trees: Array, mesh: Mesh, begin: float, end: float) -> void:
	# Places are counted from the middle of the square, so distances are right.
	var middle := Vector3((square.x + 0.5) * SQUARE, (trees[0] as Transform3D).origin.y, (square.y + 0.5) * SQUARE)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = trees.size()
	for i in trees.size():
		many.set_instance_transform(i, (trees[i] as Transform3D).translated(-middle))
	var forest := MultiMeshInstance3D.new()
	forest.name = "Pines_%d_%d_%s" % [square.x, square.y, "near" if begin == 0.0 else "far"]
	forest.multimesh = many
	forest.material_override = _material
	forest.position = middle
	forest.visibility_range_begin = begin
	forest.visibility_range_end = end
	forest.set_meta("is_nearer", true)
	if begin > 0.0:
		forest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(forest)


## A trunk and rings of hanging branches. COLOR.a says how far out a point is.
static func make_tree(rings: int, sides: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = rings
	kit.bar("plain", Vector3.ZERO, Vector3(0.0, 3.0, 0.0), 0.19, 0.11, 5, Color(0.26, 0.19, 0.14, 1.0), false)
	var green := Color(0.13, 0.25, 0.17)
	for ring in rings:
		var part := ring / float(rings)
		var wide := lerpf(1.75, 0.42, pow(part, 0.85))
		var low := lerpf(1.1, 7.2, part)
		var tall := lerpf(2.4, 1.5, part) * 7.0 / rings * (0.72 if rings < 5 else 1.0)
		var top := Vector3(0.0, low + tall, 0.0)
		for i in sides * 2:
			# Every second point reaches out, like the tip of a branch.
			var a := _branch(i, sides, wide, low, dice.seed + ring)
			var b := _branch(i + 1, sides, wide, low, dice.seed + ring)
			var normal := ((b - top).cross(a - top)).normalized()
			if normal.y < 0.0:
				normal = -normal
			var shade := green.lightened(0.05 * part)
			kit.add_vertex("plain", top, normal, Color(shade.r * 0.55, shade.g * 0.55, shade.b * 0.55, 0.08))
			kit.add_vertex("plain", a, normal, Color(shade.r, shade.g, shade.b, 1.0 if i % 2 == 0 else 0.45))
			kit.add_vertex("plain", b, normal, Color(shade.r, shade.g, shade.b, 1.0 if (i + 1) % 2 == 0 else 0.45))
	return kit.make_mesh()


static func _branch(i: int, sides: int, wide: float, low: float, seed_of: int) -> Vector3:
	i %= sides * 2
	var is_tip := i % 2 == 0
	var luck := fposmod(sin(i * 91.7 + seed_of * 37.3) * 4375.5, 1.0)
	var angle := TAU * i / (sides * 2) + seed_of * 1.7
	var far := wide * (lerpf(0.85, 1.15, luck) if is_tip else 0.66)
	return Vector3(cos(angle) * far, low - (0.38 if is_tip else 0.0) * wide * 0.6, sin(angle) * far)


## 9,000 solid trunks would be slow, so a few follow you around.
func _make_trunks() -> void:
	_body = StaticBody3D.new()
	_body.name = "Trunks"
	_body.collision_layer = CityBuilder.LAYER_WORLD
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.22
	trunk.height = 5.0
	for i in TRUNKS:
		var collision := CollisionShape3D.new()
		collision.shape = trunk
		collision.position = Vector3(0.0, -500.0 - i * 10.0, 0.0)
		_body.add_child(collision)
		_trunks.append(collision)
	add_child(_body)


## Called by mountain.gd with the spot where you are going to be.
func stand_near(spot: Vector3, delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.15
	var near: Array[Vector3] = []
	var home := Vector2i(floori(spot.x / SQUARE), floori(spot.z / SQUARE))
	for z in range(-1, 2):
		for x in range(-1, 2):
			for tree: Vector3 in _spots.get(home + Vector2i(x, z), PackedVector3Array()):
				if absf(tree.x - spot.x) < SOLID and absf(tree.z - spot.z) < SOLID:
					near.append(tree)
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(spot) < b.distance_squared_to(spot))
	for i in TRUNKS:
		_trunks[i].position = near[i] + Vector3.UP * 2.5 if i < near.size() else Vector3(0.0, -500.0 - i * 10.0, 0.0)
