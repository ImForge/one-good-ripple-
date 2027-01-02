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

## Getting in: walk to the door, sit down, close it. Getting out goes the other way.
enum Moving { NOT, IN, OUT }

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
## The driver's eyes, measured from the seat.
var eyes := Vector3(0.0, 1.20, 0.06)
## The camera follows behind by itself. Off when the mouse does the steering.
var camera_swings := true

## How full the tank is, from 0 to 1. A bicycle has none, so it never runs out.
var fuel := 1.0
var has_tank := true
var gallons := 14.0            ## What the tank holds.
## How many seconds of full gas a full tank lasts.
var endurance := 420.0

## How long getting in takes, in seconds: at the door, on the seat, door closed.
var steps_in: Array[float] = [0.45, 1.05, 1.45]

var _moving := Moving.NOT
var _move_time := 0.0
var _move_from: Transform3D
var _move_side := 1.0
var _is_settled := false
var _crash := CrashSense.new(self)
var _loop: AudioStreamPlayer3D
var _handle: VehicleHandle
var _look_for_people := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = CityBuilder.LAYER_WORLD
	collision_mask = CityBuilder.LAYER_WORLD | CityBuilder.LAYER_MAP_EDGE | CityBuilder.LAYER_LOOSE
	contact_monitor = true
	max_contacts_reported = 8
	_handle = VehicleHandle.new()
	_handle.vehicle = self
	add_child(_handle)


func _physics_process(delta: float) -> void:
	_crash.update(delta)
	if _moving != Moving.NOT:
		_move_driver(delta)
	elif driver:
		driver.sit_at(get_seat_place(), linear_velocity)
	_look_for_people -= delta
	if _look_for_people <= 0.0 and (driver or linear_velocity.length() > 3.0):
		_look_for_people = 0.08
		_meet_people()


func get_crash_sense() -> CrashSense:
	return _crash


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


## Someone sits at the wheel, ready to go.
func is_driven() -> bool:
	return driver != null and _moving == Moving.NOT


## Is there gas in the tank?
func can_run() -> bool:
	return not has_tank or fuel > 0.0


## Uses some gas. "effort" goes from 0 (standing still) to 1 (full gas).
func burn(effort: float, delta: float) -> void:
	if not has_tank or fuel <= 0.0:
		return
	fuel = maxf(fuel - (0.12 + 0.88 * absf(effort)) / endurance * delta, 0.0)
	if fuel == 0.0:
		_on_empty()


func enter(player: Player) -> void:
	driver = player
	can_sleep = false
	_move_from = player.get_body_place()
	_move_side = signf((global_transform.affine_inverse() * player.global_position).x)
	if _move_side == 0.0:
		_move_side = 1.0
	_moving = Moving.IN
	_move_time = 0.0
	_is_settled = false
	player.board(self)


## Returns false when there is no room to step out.
func leave() -> bool:
	if _moving != Moving.NOT:
		return false
	var spot := _find_exit()
	if not spot.is_finite():
		return false
	_moving = Moving.OUT
	_move_time = 0.0
	_move_from = Transform3D(Basis(Vector3.UP, atan2(-get_front().x, -get_front().z)), spot)
	_move_side = signf((global_transform.affine_inverse() * spot).x)
	_on_leave()
	return true


func _move_driver(delta: float) -> void:
	_move_time += delta
	if _moving == Moving.IN:
		_show_moving(_move_time)
		if _move_time >= steps_in[1] and not _is_settled:
			_is_settled = true
			driver.settle(self)
		if _move_time >= steps_in[2]:
			_moving = Moving.NOT
			_move_door(_move_side, 0.0)
			_on_enter()
		return
	var left := steps_in[1] - _move_time
	if left < steps_in[1] - 0.35 and _is_settled:
		_is_settled = false
		driver.unsettle()
	_show_moving(left if _move_time > 0.35 else INF)
	_move_door(_move_side, clampf(_move_time / 0.35, 0.0, 1.0))
	if left > 0.0:
		return
	_moving = Moving.NOT
	var player := driver
	driver = null
	can_sleep = true
	player.step_out(_move_from.origin, _move_from.basis.get_euler().y)
	_close_door_behind(_move_side)


## Where the body is at this moment of getting in.
func _show_moving(time: float) -> void:
	var end := get_seat_place()
	var ground := _move_from.origin.y
	var door := global_transform * Vector3(_move_side * (absf(seat.x) + 0.72), 0.0, seat.z + 0.10)
	door.y = ground
	var at_door := Transform3D(end.basis.orthonormalized(), door)
	if time < steps_in[0]:
		var part := smoothstep(0.0, steps_in[0], time)
		driver.sit_at(_move_from.interpolate_with(at_door, part), Vector3.ZERO)
	else:
		var part := smoothstep(steps_in[0], steps_in[1], time)
		driver.sit_at(at_door.interpolate_with(end, part), linear_velocity)
		if _moving == Moving.IN and time - steps_in[0] < 0.05:
			driver.start_sitting()
	if _moving == Moving.IN:
		var opening := smoothstep(0.1, steps_in[0], time) - smoothstep(steps_in[1], steps_in[2], time)
		_move_door(_move_side, opening)


## Cars open a door here. "open" goes from 0 to 1.
func _move_door(_side: float, _open: float) -> void:
	pass


func _close_door_behind(_side: float) -> void:
	pass


## crowd.gd makes people jump aside. Whoever is too late falls, and everyone sees it.
func _meet_people() -> void:
	var speed := linear_velocity.length()
	var crowd := get_tree().get_first_node_in_group("crowd") as Crowd
	if crowd == null or speed < 1.5 or global_position.y > 3.0:
		return
	var way := linear_velocity / speed
	for person: Person in crowd.people:
		var offset := person.global_position - global_position
		if offset.length_squared() > 220.0 or person.state == Person.State.TROUBLE:
			continue
		var spot := global_transform.affine_inverse() * person.global_position
		if absf(spot.x) < 1.15 and absf(spot.z) < 2.75 and absf(spot.y) < 1.2:
			if speed > 4.0:
				person.hit(speed * 3.0, way * maxf(speed * 0.5, 5.8), driver if driver else self)
				if speed > 7.5: # Off their feet, over the hood.
					person.fling(way * speed * 0.55 + Vector3.UP * minf(speed * 0.28, 4.5), driver if driver else self)
				Sounds.play("hit_body", self, person.global_position + Vector3.UP, 0.0, 40.0)
				_crash.hit_person(person, speed)
				var life := get_tree().get_first_node_in_group("street_life") as StreetLife
				if driver and life:
					life.lose_ripple("You hit someone. Slow down out there.")
			else:
				person.jump_aside(global_basis.x * (signf(spot.x) if spot.x else 1.0), 1.6 - absf(spot.x))


func can_leave() -> bool:
	return _moving == Moving.NOT and linear_velocity.length() < 2.0


## Gas from a pump or a can. "amount" is a part of the whole tank.
func refuel(amount: float) -> void:
	var was_empty := fuel <= 0.0
	fuel = clampf(fuel + amount, 0.0, 1.0)
	if was_empty and fuel > 0.0 and is_driven():
		_on_refueled()


## The engine starts again. Each kind of vehicle has its own sounds.
func _on_refueled() -> void:
	pass


# These are for car.gd, bike.gd and helicopter.gd to fill in.
func _on_empty() -> void:
	pass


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


## crash_sense.gd calls this after every bang. bike.gd throws its rider off here.
func feel_crash(_force: float, _where: Vector3, _inward: Vector3) -> void:
	pass


## The driver doesn't get out. They fly out.
func throw_driver(push: Vector3) -> void:
	if driver == null:
		return
	var player := driver
	var place := get_seat_place().origin + Vector3.UP * 0.2
	_moving = Moving.NOT
	_is_settled = false
	driver = null
	can_sleep = true
	_on_leave()
	player.step_out(place, atan2(-get_front().x, -get_front().z))
	player.fighter.fall_off(push)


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
