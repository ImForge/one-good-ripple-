class_name Car
extends Vehicle
## A car with real suspension: every wheel has its own spring and its own grip.
##
## W gas, S brake and reverse, A and D steer, Space handbrake, H horn, L lights.

@export var power := 5200.0        ## How hard the engine pushes, in newtons.
@export var top_speed := 24.0      ## Meters per second. 24 is about 54 miles an hour.
@export var reverse_speed := 7.0
@export var brake_power := 55.0
## The wheels turn less at speed, or the car would spin around.
@export var steer_slow := deg_to_rad(34.0)
@export var steer_fast := deg_to_rad(7.0)

## Roughly how fast the car goes when each gear is at its limit.
const GEARS: Array[float] = [7.0, 13.0, 19.0, 27.0]

var paint := Color.WHITE
var type := "sedan"

var _wheels: Array[VehicleWheel3D] = []
var _steering_wheel: Node3D
var _brake_lights: MeshInstance3D
var _headlights: Node3D
var _skid: AudioStreamPlayer3D
var _revs := 0.2
var _still_for := 0.0


## Call this before adding the car to the scene.
func setup(color: Color, car_type := "sedan", is_taxi := false) -> void:
	paint = color
	type = car_type
	label = "taxi" if is_taxi else "car"


func _ready() -> void:
	super()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.38, 0.05)
	angular_damp = 0.6
	var shape: Dictionary = CarShape.TYPES[type]
	var lift: float = shape.seat_lift
	var up := Vector3.UP * lift
	seat = Vector3(0.38, -0.14, -0.12) + up
	mass = 1250.0 + lift * 2500.0
	grips = {
		left_hand = Vector3(0.56, 0.87, 0.36) + up, right_hand = Vector3(0.20, 0.87, 0.36) + up,
		left_foot = Vector3(0.48, 0.34, 0.72) + up, right_foot = Vector3(0.28, 0.34, 0.74) + up,
	}
	eye_height = 1.2
	var long: float = shape.top[-1][0] - shape.top[0][0]
	var middle: float = (shape.top[-1][0] + shape.top[0][0]) / 2.0
	var tall: float = shape.roof[3][1]
	_add_box(Vector3(0.0, 0.62 + lift, middle), Vector3(1.78, 0.60, long - 0.05))
	_add_box(Vector3(0.0, tall - 0.27, shape.roof[2][0] * 0.4), Vector3(1.3, 0.55, 1.7))

	# The car's shapes are drawn with their front toward +X, and vehicles go toward +Z.
	var look := Node3D.new()
	look.rotation.y = -PI / 2.0
	add_child(look)
	look.add_child(CarParts.make_body(type, paint, label == "taxi"))
	_brake_lights = CarParts.make_brake_lights(type)
	look.add_child(_brake_lights)
	_headlights = CarParts.make_headlights(type)
	_headlights.visible = false
	add_child(_headlights)
	_steering_wheel = CarParts.make_steering_wheel()
	_steering_wheel.position += up
	add_child(_steering_wheel)

	for z: float in [shape.axle, -shape.axle]:
		for x: float in [0.80, -0.80]:
			_add_wheel(Vector3(x, shape.wheel + 0.17, z), z > 0.0, shape.wheel)
	_loop = _add_loop("engine", 70.0)
	_skid = _add_loop("skid", 60.0)


func _add_wheel(place: Vector3, is_front: bool, radius: float) -> void:
	var wheel := VehicleWheel3D.new()
	wheel.position = place
	wheel.use_as_steering = is_front
	wheel.use_as_traction = true
	wheel.wheel_radius = radius
	wheel.wheel_rest_length = 0.20
	wheel.suspension_travel = 0.20
	wheel.suspension_stiffness = 42.0
	wheel.suspension_max_force = 14000.0
	wheel.damping_compression = 3.2
	wheel.damping_relaxation = 4.6
	wheel.wheel_friction_slip = 2.6 if is_front else 2.4
	wheel.wheel_roll_influence = 0.12
	wheel.add_child(CarParts.make_wheel(-signf(place.x), radius))
	add_child(wheel)
	_wheels.append(wheel)


func _physics_process(delta: float) -> void:
	super(delta)
	var gas := 0.0
	var turn := 0.0
	var handbrake := driver == null
	if driver:
		gas = Input.get_axis("move_back", "move_forward")
		turn = Input.get_axis("move_right", "move_left")
		handbrake = Input.is_action_pressed("jump")
	_drive(gas, turn, handbrake, delta)
	_update_sound(gas, handbrake, delta)
	# The parking brake. Without it, a car with one wheel on the curb creeps away.
	if driver == null and not freeze and linear_velocity.length() < 0.3:
		_still_for += delta
		if _still_for > 0.6:
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			freeze = true
	else:
		_still_for = 0.0
	if driver == null and _loop.playing and linear_velocity.length() < 0.1:
		_loop.stop()


func _drive(gas: float, turn: float, handbrake: bool, delta: float) -> void:
	var speed := get_forward_speed()
	var slowing := gas * speed < 0.0 and absf(speed) > 1.0
	var limit := top_speed if gas > 0.0 else reverse_speed
	# Pushes less and less as it gets close to its top speed.
	var push := gas * power * clampf(1.0 - absf(speed) / limit, 0.0, 1.0)
	engine_force = 0.0 if slowing or handbrake else push
	var stop := brake_power * absf(gas) if slowing else 6.0 if gas == 0.0 else 0.0
	for wheel in _wheels:
		wheel.brake = maxf(stop, 90.0) if handbrake and (not wheel.use_as_steering or driver == null) else stop
		if not wheel.use_as_steering:
			wheel.wheel_friction_slip = 1.3 if handbrake and driver else 2.4

	var steer_limit := lerpf(steer_slow, steer_fast, clampf(absf(speed) / 20.0, 0.0, 1.0))
	steering = move_toward(steering, turn * steer_limit, delta * (1.4 if turn != 0.0 else 2.2))
	_steering_wheel.get_child(0).rotation.z = -steering * 4.0
	_brake_lights.visible = driver != null and (slowing or handbrake)


func _update_sound(gas: float, handbrake: bool, delta: float) -> void:
	var speed := absf(get_forward_speed())
	var gear := 0
	while gear < GEARS.size() - 1 and speed > GEARS[gear]:
		gear += 1
	var from := GEARS[gear - 1] * 0.55 if gear > 0 else 0.0
	var wanted := clampf(inverse_lerp(from, GEARS[gear], speed), 0.0, 1.0)
	if speed < 1.0:
		wanted = absf(gas) * 0.3
	_revs = lerpf(_revs, wanted, 1.0 - exp(-7.0 * delta))
	_loop.pitch_scale = 0.72 + _revs * 0.95
	_loop.volume_db = lerpf(-15.0, -6.0, clampf(_revs * 0.6 + absf(gas) * 0.4, 0.0, 1.0))

	var slip := 0.0
	for wheel in _wheels:
		if wheel.is_in_contact():
			slip = maxf(slip, 1.0 - wheel.get_skidinfo())
	var sideways := absf(linear_velocity.dot(global_basis.x))
	var is_skidding := speed + sideways > 4.0 and (slip > 0.5 or sideways > 3.0 or (handbrake and speed > 4.0))
	if is_skidding and not _skid.playing:
		_skid.play()
	_skid.volume_db = move_toward(_skid.volume_db, -11.0 if is_skidding else -60.0, delta * 160.0)
	if _skid.volume_db < -55.0:
		_skid.stop()


func _unhandled_input(event: InputEvent) -> void:
	if driver == null or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_H:
		honk()
	elif event.physical_keycode == KEY_L:
		_headlights.visible = not _headlights.visible


func honk() -> void:
	Sounds.play("horn", self, global_position + get_front() * 2.0 + Vector3.UP, -4.0, 80.0)
	get_tree().call_group("crowd", "hear_horn", global_position)


func _on_enter() -> void:
	freeze = false
	_headlights.visible = DayTime.get_night(self) > 0.4
	Sounds.play("car_door", self, get_driver_door(), -5.0, 25.0)
	Sounds.play("engine_start", self, global_position + Vector3.UP, -7.0, 40.0)
	_revs = 0.2
	_loop.play()


func _on_leave() -> void:
	Sounds.play("car_door", self, get_driver_door(), -3.0, 25.0)


func get_driver_door() -> Vector3:
	return global_transform * Vector3(0.95, 0.9, -0.1)


## Drivers sit on the left. The front is +Z, so their left is +X.
func can_leave() -> bool:
	return linear_velocity.length() < 3.0
