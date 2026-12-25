class_name Vehicle
extends VehicleBody3D
## Something you can get into and steer: a car or a helicopter.
##
## This script handles everything they share: getting in and out, carrying the
## driver along, and the sound of hitting things. car.gd and helicopter.gd only
## decide how they move. A vehicle's front is +Z.

const GROUP := "vehicles"
## People who step out appear at the first of these spots with enough room.
const EXITS: Array[Vector3] = [
	Vector3(1.5, 0.0, 0.0), Vector3(-1.5, 0.0, 0.0), Vector3(1.5, 0.0, -1.5), Vector3(-1.5, 0.0, -1.5),
	Vector3(1.5, 0.0, 1.8), Vector3(-1.5, 0.0, 1.8), Vector3(0.0, 0.0, -3.4), Vector3(0.0, 0.0, 3.4),
]

var driver: Player
## Where the driver sits: the spot under their hips, at the height of their feet.
var seat := Vector3.ZERO
## What the driver's hands and feet hold on to. Either a spot on the vehicle, or
## [a moving part, a spot on it].
var grips := {}
var label := "car"
## True while someone else is using it, so you can't just take it.
var is_taken := false
var camera_distance := 6.5
var camera_height := 1.7
var eye_height := 1.2
## The camera follows behind by itself. Off when the mouse does the steering.
var camera_swings := true

var _speed_before := Vector3.ZERO
var _quiet_for := 1.0
var _loop: AudioStreamPlayer3D
var _handle: VehicleHandle


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = CityBuilder.LAYER_WORLD
	collision_mask = CityBuilder.LAYER_WORLD | CityBuilder.LAYER_MAP_EDGE | CityBuilder.LAYER_LOOSE
	contact_monitor = true
	max_contacts_reported = 4
	_handle = VehicleHandle.new()
	_handle.vehicle = self
	add_child(_handle)


func _physics_process(delta: float) -> void:
	_quiet_for -= delta
	_listen_for_hits()
	_speed_before = linear_velocity
	if driver:
		driver.sit_at(get_seat_place(), linear_velocity)


func get_handle() -> VehicleHandle:
	return _handle


## Where the driver sits, in the world. People face -Z, so they are turned around.
func get_seat_place() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), seat)


func get_front() -> Vector3:
	return global_basis.z


## How fast it goes forward. Negative while reversing.
func get_forward_speed() -> float:
	return linear_velocity.dot(get_front())


func enter(player: Player) -> void:
	driver = player
	can_sleep = false
	player.board(self)
	_on_enter()


## Returns false when there is no room to step out.
func leave() -> bool:
	var spot := _find_exit()
	if not spot.is_finite():
		return false
	var player := driver
	driver = null
	can_sleep = true
	player.step_out(spot, atan2(-get_front().x, -get_front().z))
	_on_leave()
	return true


func can_leave() -> bool:
	return linear_velocity.length() < 2.0


# These are for car.gd and helicopter.gd to fill in.
func _on_enter() -> void:
	pass


func _on_leave() -> void:
	pass


## A free spot next to the vehicle, on solid ground.
func _find_exit() -> Vector3:
	var space := get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.7
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = body
	room.collision_mask = CityBuilder.LAYER_WORLD | CityBuilder.LAYER_MAP_EDGE
	var flat := Basis(Vector3.UP, atan2(get_front().x, get_front().z))
	var middle := global_transform * Vector3(0.0, 0.5, seat.z)
	for exit in EXITS:
		var place := middle + flat * exit
		var down := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 0.8, place + Vector3.DOWN * 2.0, CityBuilder.LAYER_WORLD, [get_rid()])
		var ground := space.intersect_ray(down)
		if ground.is_empty() or ground.normal.y < 0.8:
			continue
		var feet: Vector3 = ground.position + Vector3.UP * 0.05
		room.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 0.9)
		# The way there must be free too, so nobody steps through a wall.
		var way := PhysicsRayQueryParameters3D.create(middle + Vector3.UP * 0.4, feet + Vector3.UP * 0.9, CityBuilder.LAYER_WORLD, [get_rid()])
		if space.intersect_shape(room, 1).is_empty() and space.intersect_ray(way).is_empty():
			return feet
	return Vector3.INF


## How much our speed suddenly changed says how hard we hit something.
func _listen_for_hits() -> void:
	var force := (_speed_before - linear_velocity).length()
	if _quiet_for > 0.0 or force < 1.6 or get_contact_count() == 0:
		return
	_quiet_for = 0.35
	Sounds.play("crash", self, global_position, linear_to_db(clampf(force / 9.0, 0.1, 1.0)), 60.0)


func _add_loop(what: String, reach: float) -> AudioStreamPlayer3D:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = Sounds.get_loop(what)
	speaker.bus = &"Effects"
	speaker.unit_size = 6.0
	speaker.max_db = 0.0
	speaker.max_distance = reach
	add_child(speaker)
	return speaker


func _add_box(center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = center
	add_child(collision)
