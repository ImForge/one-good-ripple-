class_name Car
extends Vehicle
## A car with real suspension: every wheel has its own spring and its own grip.
##
## W gas, S brake and reverse, A and D steer, Space handbrake, H horn, L lights,
## Z and X turn signals, R radio.

@export var power := 5200.0        ## How hard the engine pushes, in newtons.
@export var top_speed := 24.0      ## Meters per second. 24 is about 54 miles an hour.
@export var reverse_speed := 7.0
@export var brake_power := 55.0
## The wheels turn less at speed, or the car would spin around.
@export var steer_slow := deg_to_rad(43.0)
@export var steer_fast := deg_to_rad(7.0)

## Roughly how fast the car goes when each gear is at its limit.
const GEARS: Array[float] = [7.0, 13.0, 19.0, 27.0]

var paint := Color.WHITE
var type := "sedan"

var _grip := 1.0               ## Less on a wet road.
var _wheels: Array[VehicleWheel3D] = []
var _steering_wheel: Node3D
var _doors := {}               ## -1 for the driver's side, and 1 for the other.
var _needles: Array[Node3D] = []
var _screen: Label3D
var _mirrors: CarMirrors
var _signals: Array[Node3D] = [] ## Left and right.
var _signal := 0               ## 1 is left, -1 is right.
var _signal_turned := false
var _blink := 0.0
var _radio: AudioStreamPlayer3D
var _coughs := 0.0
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
	gallons = 12.0 + lift * 30.0
	_steering_wheel = CarParts.make_steering_wheel()
	_steering_wheel.position += up
	add_child(_steering_wheel)
	# The hands go along with the wheel for a part of the way.
	var hands := Node3D.new()
	hands.name = "Hands"
	_steering_wheel.add_child(hands)
	grips = {
		left_hand = [hands, Vector3(0.175, 0.02, -0.02)], right_hand = [hands, Vector3(-0.175, 0.02, -0.02)],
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
	look.add_child(_make_body())
	for side: float in [-1.0, 1.0]:
		_doors[side] = _make_door(side)
		look.add_child(_doors[side])
	_add_dashboard(look, up)
	_signals = _make_signals()
	for lamp in _signals:
		add_child(lamp)
	_mirrors = CarMirrors.new()
	add_child(_mirrors)
	_mirrors.setup(CarShape.new(null, type, paint))
	_brake_lights = _make_brake_lights()
	look.add_child(_brake_lights)
	_headlights = _make_headlights()
	_headlights.visible = false
	add_child(_headlights)

	for z: float in [shape.axle, -shape.axle]:
		for x: float in [0.80, -0.80]:
			_add_wheel(Vector3(x, _get_wheel_size() + 0.17, z), z > 0.0, _get_wheel_size())
	_loop = _add_loop("engine", 70.0)
	_skid = _add_loop("skid", 60.0)


# What the car looks like. mountain_car.gd has its own version of each of these.

func _make_body() -> Node3D:
	return CarParts.make_body(type, paint, label == "taxi", true)


func _make_door(side: float) -> Node3D:
	return CarParts.make_door(type, paint, side)


func _make_signals() -> Array[Node3D]:
	return CarParts.make_signals(type)


func _make_brake_lights() -> MeshInstance3D:
	return CarParts.make_brake_lights(type)


func _make_headlights() -> Node3D:
	return CarParts.make_headlights(type)


func _make_wheel(side: float, radius: float) -> Node3D:
	return CarParts.make_wheel(side, radius)


func _get_wheel_size() -> float:
	return CarShape.TYPES[type].wheel


## The needles and the little screen in the middle, which really work.
func _add_dashboard(look: Node3D, up: Vector3) -> void:
	for spot: Vector3 in [CarParts.DIALS[0], CarParts.DIALS[1], CarParts.FUEL_DIAL]:
		var needle := CarParts.make_needle(0.024 if spot == CarParts.FUEL_DIAL else 0.045)
		needle.position = spot + up
		look.add_child(needle)
		_needles.append(needle)
	_screen = Label3D.new()
	_screen.font_size = 40
	_screen.outline_size = 0
	_screen.pixel_size = 0.00062
	_screen.shaded = false
	_screen.modulate = Color(0.75, 0.93, 1.0)
	_screen.position = Vector3(0.5465, 0.90, 0.0) + up
	_screen.rotation.y = -PI / 2.0
	_screen.visibility_range_end = 6.0
	look.add_child(_screen)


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
	wheel.add_child(_make_wheel(-signf(place.x), radius))
	add_child(wheel)
	_wheels.append(wheel)


func _physics_process(delta: float) -> void:
	super(delta)
	var gas := 0.0
	var turn := 0.0
	var handbrake := driver == null
	if is_driven():
		gas = Input.get_axis("move_back", "move_forward")
		turn = Input.get_axis("move_right", "move_left")
		handbrake = Input.is_action_pressed("jump")
		burn(gas, delta)
		if not can_run():
			gas = _sputter(gas, delta)
		_show_dashboard()
	elif driver:
		handbrake = true
	_update_signals(turn, delta)
	_feel_road()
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


## An empty tank: the brakes still work, but the engine only coughs.
func _sputter(gas: float, delta: float) -> float:
	_coughs -= delta
	if gas > 0.0 and _coughs <= 0.0:
		_coughs = 2.2
		Sounds.play("engine_start", self, global_position + Vector3.UP, -12.0, 30.0, 0.8)
		var hud := Hud.find(self)
		if hud:
			hud.announce("Out of gas. A gas can from the station would help.")
	return gas if gas * get_forward_speed() < -0.5 else 0.0


func _on_empty() -> void:
	_loop.stop()


func _on_refueled() -> void:
	_loop.play()


func _show_dashboard() -> void:
	var speed := absf(get_forward_speed())
	var parts := [speed / 45.0, _revs * 0.75 + 0.08 if can_run() else 0.0]
	for i in 2:
		_needles[i].rotation.x = deg_to_rad(-220.0 + 260.0 * clampf(parts[i], 0.0, 1.0))
	_needles[2].rotation.x = deg_to_rad(-160.0 + 140.0 * fuel)
	if Engine.get_physics_frames() % 12 == 0:
		_screen.text = "%d mph\n%s\nGas %d%%%s" % [
			roundi(speed * 2.237), DayTime.get_clock(self), roundi(fuel * 100.0), "\n~ radio ~" if _radio and _radio.playing else ""]


## The signal goes off by itself when the corner is over, like in a real car.
func _update_signals(turn: float, delta: float) -> void:
	if _signal == 0:
		return
	_blink = fmod(_blink + delta, 0.75)
	var is_lit := _blink < 0.38
	var lamp := _signals[0 if _signal > 0 else 1]
	if lamp.visible != is_lit:
		lamp.visible = is_lit
		if driver:
			Sounds.play("click", self, global_transform * (seat + Vector3(0, 0.8, 0.5)), -16.0, 5.0, 1.0 if is_lit else 0.8)
	if turn * _signal > 0.0 and absf(steering) > 0.12:
		_signal_turned = true
	elif _signal_turned and absf(steering) < 0.04:
		signal_turn(0)


## 1 is left, -1 is right, 0 is off.
func signal_turn(way: int) -> void:
	_signal = way
	_signal_turned = false
	_blink = 0.0
	for lamp in _signals:
		lamp.visible = false


func _move_door(side: float, open: float) -> void:
	# The driver's side is +X here, and -Z on the car's own drawing.
	var door: Node3D = _doors[-side]
	var before := door.rotation.y
	door.rotation.y = -side * deg_to_rad(62.0) * open
	if before == 0.0 and door.rotation.y != 0.0:
		Sounds.play("click", self, get_driver_door(), -4.0, 15.0, 0.6)
	elif before != 0.0 and door.rotation.y == 0.0:
		Sounds.play("car_door", self, get_driver_door(), -4.0, 25.0)


func _close_door_behind(side: float) -> void:
	var tween := create_tween()
	tween.tween_method(func(open: float) -> void: _move_door(side, open), 1.0, 0.0, 0.4).set_delay(0.15)


## Wet and snowy roads are slippery, and need more room to stop.
func _feel_road() -> void:
	if Engine.get_physics_frames() % 30 == 0:
		_grip = 1.0 - maxf(0.24 * Weather.get_wet(self), 0.36 * Seasons.get_cover(self))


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
			wheel.wheel_friction_slip = (1.3 if handbrake and driver else 2.4) * _grip
		else:
			wheel.wheel_friction_slip = 2.6 * _grip

	var steer_limit := lerpf(steer_slow, steer_fast, clampf(absf(speed) / 20.0, 0.0, 1.0))
	steering = move_toward(steering, turn * steer_limit, delta * (1.4 if turn != 0.0 else 2.2))
	_steering_wheel.get_child(0).rotation.z = -steering * 4.0
	_steering_wheel.get_node("Hands").rotation.z = clampf(-steering * 4.0, -0.95, 0.95)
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
	if not is_driven() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_H:
		honk()
	elif event.physical_keycode == KEY_L:
		_headlights.visible = not _headlights.visible
	elif event.physical_keycode == KEY_Z:
		signal_turn(0 if _signal == 1 else 1)
	elif event.physical_keycode == KEY_X:
		signal_turn(0 if _signal == -1 else -1)
	elif event.physical_keycode == KEY_R:
		toggle_radio()


func toggle_radio() -> void:
	if _radio == null:
		_radio = _add_loop("shop_radio", 18.0)
		_radio.position = seat + Vector3(-0.4, 0.9, 0.7)
		_radio.volume_db = -12.0
	if _radio.playing:
		_radio.stop()
	else:
		_radio.play()


func honk() -> void:
	Sounds.play("horn", self, global_position + get_front() * 2.0 + Vector3.UP, -4.0, 80.0)
	get_tree().call_group("crowd", "hear_horn", global_position)


func _on_enter() -> void:
	freeze = false
	_headlights.visible = DayTime.is_dim(self)
	_mirrors.is_on = true
	_revs = 0.2
	if not can_run():
		return
	Sounds.play("engine_start", self, global_position + Vector3.UP, -7.0, 40.0)
	_loop.play()


func _on_leave() -> void:
	_mirrors.is_on = false
	signal_turn(0)
	if _radio:
		_radio.stop()


func get_driver_door() -> Vector3:
	return global_transform * Vector3(0.95, 0.9, -0.1)


## Drivers sit on the left. The front is +Z, so their left is +X.
func can_leave() -> bool:
	return _moving == Moving.NOT and linear_velocity.length() < 3.0
