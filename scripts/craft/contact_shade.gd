class_name ContactShade
extends Node3D
## The soft dark patch where something touches the ground. Without it, people and cars seem
## to float a hand's width above the street.
##
## The sun's own shadow does that only in sunshine, and on phones only near you, because
## shadow maps are expensive. This patch costs almost nothing: every one of them, for
## people, cars, benches and lamps, is drawn in a single job.

const MOST := 160
const SEEN := 55.0
const SEEN_STILL := 30.0       ## For things that don't move.

var _shades: MultiMeshInstance3D
var _still: Array[Transform3D] = []
var _movers: Array = []
var _wait := 0.0


func _ready() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/craft/contact_shade.gdshader")
	look.render_priority = -2
	sheet.material = look
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = sheet
	many.instance_count = MOST
	many.visible_instance_count = 0
	many.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	_shades = MultiMeshInstance3D.new()
	_shades.name = "Shades"
	_shades.multimesh = many
	_shades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shades.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_shades)


func count() -> int:
	return _shades.multimesh.visible_instance_count


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		_look_around(camera.global_position)
	var many := _shades.multimesh
	var number := 0
	for mover: Variant in _movers:
		# Untyped, because people leave the city while we hold on to them.
		if number < MOST and is_instance_valid(mover) and mover.is_visible_in_tree():
			many.set_instance_transform(number, _get_shade(mover))
			number += 1
	for place in _still:
		if number >= MOST:
			break
		many.set_instance_transform(number, place)
		number += 1
	many.visible_instance_count = number


func _look_around(eye: Vector3) -> void:
	_movers.clear()
	_still.clear()
	var tree := get_tree()
	var player := tree.get_first_node_in_group("player") as Player
	if player and not player.vehicle:
		_movers.append(player)
	for vehicle: Node3D in tree.get_nodes_in_group(Vehicle.GROUP):
		if vehicle.global_position.distance_to(eye) < SEEN:
			_movers.append(vehicle)
	var traffic := tree.get_first_node_in_group("traffic")
	if traffic:
		for car: Node3D in traffic.get_children():
			if (car is PhysicsBody3D) and not car is Vehicle and car.global_position.distance_to(eye) < SEEN:
				_movers.append(car)
	var crowd := tree.get_first_node_in_group("crowd") as Crowd
	if crowd:
		for person in crowd.people:
			if person.global_position.distance_to(eye) < SEEN * 0.7:
				_movers.append(person)
	var breakables := Breakables.find(self)
	if breakables:
		for thing in breakables.get_near(eye, SEEN_STILL):
			if thing.kind != "glass":
				_still.append(_lay(thing.place, maxf(thing.size.x, 0.35) * 1.45, maxf(thing.size.z, 0.35) * 1.6))
	var builder := tree.get_first_node_in_group("city_builder")
	var parked := builder.get_node_or_null("ParkedCars") as ParkedCars if builder else null
	if parked:
		for spot in parked.get_near(eye, SEEN_STILL + 10.0):
			_still.append(_lay(spot.place, 5.3, 2.6))


func _get_shade(mover: Node3D) -> Transform3D:
	var place := mover.global_transform.orthonormalized()
	if mover is Player or mover is Person:
		var high := 0.0
		if mover is CharacterBody3D and not mover.is_on_floor():
			high = clampf(mover.velocity.y * 0.1 + 0.3, 0.0, 1.0)
		return _lay(place, 0.95 - high * 0.9, 0.95 - high * 0.9)
	var flat := Basis(Vector3.UP, atan2(place.basis.z.x, place.basis.z.z))
	var width := 2.55
	var length := 5.2
	if mover is Vehicle and mover.mass < 500.0: # A bike.
		width = 0.8
		length = 2.3
	# A helicopter in the air has no such patch.
	var lift := clampf(1.0 - (place.origin.y - 0.6) * 0.5, 0.0, 1.0) if mover.get("label") == "helicopter" else 1.0
	return _lay(Transform3D(flat, Vector3(place.origin.x, maxf(place.origin.y, 0.0) if place.origin.y > 0.7 else 0.0, place.origin.z)), width * lift, length * lift)


## A little above the ground, and sunk nowhere. The height says which street or floor.
func _lay(place: Transform3D, width: float, length: float) -> Transform3D:
	return Transform3D(place.basis.orthonormalized() * Basis.from_scale(Vector3(maxf(width, 0.001), 1.0, maxf(length, 0.001))), place.origin + Vector3.UP * 0.016)
