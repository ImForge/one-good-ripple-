class_name LooseThings
extends Node3D
## Things you can push, kick and knock over: trash bags and boxes next to the
## bins, and balls in the park. Real physics moves them.

const BALL_COUNT := 3
const SHOW := 80.0             ## Bags and boxes only exist this close to you.
const HIDE := 120.0

var _bag := _make_bag()
var _box := _make_box()
var _spots: Array[Dictionary] = [] ## {is_bag, where, turn, body}. The body can be null.
var _nearby := Nearby.new()
var _shown: Array[Dictionary] = []
var _player: Node3D
var _wait := 0.0


func _ready() -> void:
	var city: Dictionary = (get_parent().get_node("Neighborhood") as CityBuilder).city
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ball := _make_ball()

	var bins: Array = city.bins
	for i in range(0, bins.size(), 3):
		var turn := Basis(Vector3.UP, bins[i + 2])
		var bin := Vector3(bins[i], CityBuilder.CURB_HEIGHT, bins[i + 1])
		for k in rng.randi_range(0, 3):
			var side := turn.x * (0.75 + 0.55 * k) * (1.0 if i % 2 else -1.0)
			var is_bag := rng.randf() < 0.55
			var where := bin + side + Vector3.UP * (0.30 if is_bag else 0.23)
			_nearby.add(_spots.size(), where)
			_spots.append({is_bag = is_bag, where = where, turn = rng.randf() * TAU, body = null})
	_player = get_parent().get_node("Player")

	for i in BALL_COUNT:
		var angle := rng.randf() * TAU
		var fountain: Dictionary = city.fountain
		var reach: float = fountain.radius + rng.randf_range(3.0, 14.0)
		var spot := Vector3(fountain.x + cos(angle) * reach, 0.35, fountain.z + sin(angle) * reach)
		var body := _add("hit_ball", ball, _ball_shape(), 0.45, spot, 0.0)
		body.physics_material_override = PhysicsMaterial.new()
		body.physics_material_override.bounce = 0.65
		body.angular_damp = 0.6
		body.linear_damp = 0.15


## A few bins at a time. What you moved is back in its place when you return.
func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.2
	var here := _player.global_position
	for spot: Dictionary in _shown.duplicate():
		# Untyped, because somebody may have thrown it away.
		var body: Variant = spot.body
		if not is_instance_valid(body):
			_shown.erase(spot)
		elif body.global_position.distance_to(here) > HIDE and spot.where.distance_to(here) > HIDE:
			body.queue_free()
			spot.body = null
			_shown.erase(spot)
	for number in _nearby.find(here, SHOW):
		var spot := _spots[number]
		if spot.body == null and spot.where.distance_to(here) < SHOW:
			spot.body = _add("hit_box", _bag, _bag_shape(), 4.0, spot.where, spot.turn) if spot.is_bag \
				else _add("hit_box", _box, _box_shape(), 2.5, spot.where, spot.turn)
			_shown.append(spot)


func _add(sound: String, mesh: Mesh, shape: Shape3D, mass: float, where: Vector3, turn: float) -> LooseThing:
	var body := LooseThing.new()
	body.sound = sound
	body.mass = mass
	body.collision_layer = CityBuilder.LAYER_LOOSE
	body.collision_mask = CityBuilder.LAYER_WORLD | CityBuilder.LAYER_MAP_EDGE | CityBuilder.LAYER_PEOPLE | CityBuilder.LAYER_LOOSE
	body.position = where
	body.rotation.y = turn
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.visibility_range_end = 70.0
	body.add_child(look)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return body


func _bag_shape() -> Shape3D:
	var shape := SphereShape3D.new()
	shape.radius = 0.27
	return shape


func _box_shape() -> Shape3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 0.42, 0.4)
	return shape


func _ball_shape() -> Shape3D:
	var shape := SphereShape3D.new()
	shape.radius = 0.12
	return shape


func _make_bag() -> Mesh:
	var kit := MeshKit.new()
	var black := Color(0.13, 0.13, 0.14)
	# A squashed, slightly lumpy ball with a knot on top.
	var rings := 7
	var sides := 12
	var point := func(ring: int, side: int) -> Vector3:
		var up := PI * ring / rings
		var around := TAU * (side % sides) / sides
		var lump := 0.27 * (1.0 + 0.09 * sin(around * 3.0 + up * 4.0))
		return Vector3(sin(up) * cos(around) * lump, -cos(up) * 0.26, sin(up) * sin(around) * lump)
	for ring in rings:
		for side in sides:
			kit.corners("painted_metal", point.call(ring, side), point.call(ring + 1, side), point.call(ring + 1, side + 1), point.call(ring, side + 1), black)
	kit.bar("painted_metal", Vector3(0, 0.23, 0), Vector3(0, 0.36, 0), 0.03, 0.07, 7, black)
	return kit.make_mesh()


func _make_box() -> Mesh:
	var kit := MeshKit.new()
	kit.box("cloth", Vector3.ZERO, Vector3(0.5, 0.42, 0.4), Color(0.72, 0.56, 0.38))
	kit.box("plain", Vector3.ZERO, Vector3(0.502, 0.422, 0.06), Color(0.82, 0.72, 0.54))
	return kit.make_mesh()


func _make_ball() -> Mesh:
	return Basketball.make_mesh()
