class_name Car
extends Vehicle
## A car with real suspension: every wheel has its own spring and its own grip.
##
## W gas, S brake and reverse, A and D steer, Space handbrake, H horn, L lights,
## Z and X turn signals, R radio.

@export var power := 7400.0        ## How hard the engine pushes at low speed, in newtons.
@export var top_speed := 31.0      ## Meters per second. 31 is about 70 miles an hour.
@export var reverse_speed := 8.0
@export var brake_power := 9.0     ## Meters per second that it loses every second.
## How well the tires hold, compared with an ordinary car. car_shape.gd has every type.
@export var grip := 1.0
## The most the front wheels turn while you park.
@export var steer_slow := deg_to_rad(38.0)

## The top of each gear, as a part of the top speed.
const GEARS: Array[float] = [0.17, 0.31, 0.47, 0.66, 1.0]
## Even the widest tires can't turn a car harder than this, or it would fall over.
const MOST_HOLD := 1.30
const SHIFT_TIME := 0.16           ## The engine takes a breath while it changes gears.
## Up to this part of its top speed the engine pushes with all it has. After that it pulls
## less and less, until the air pushes back just as hard.
const STRONG_UNTIL := 0.33

## What the screen calls them. Everything else is just a car.
const CAR_NAMES := {pickup = "pickup", muscle = "muscle car", gt = "GT", supercar = "supercar", hypercar = "hypercar"}

var paint := Color.WHITE
var type := "sedan"

## What is left of the engine after crashes, from 0 to 1.
var engine_health := 1.0
var trunk: CarTrunk            ## What is in the trunk. Made when it is first opened.

var _road_grip := 1.0          ## Less on a wet road.
var _gear := 0
var _shift_left := 0.0
var _driven := 0               ## How many wheels the engine turns.
var _axles := 2.8              ## Meters between the front and the back wheels.
var _trunk: Node3D             ## The lid, at its hinge.
var _look: Node3D
var _wheels: Array[VehicleWheel3D] = []
var _steering_wheel: Node3D
var _doors := {}               ## -1 for the driver's side, and 1 for the other.
var _screen: CarScreen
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
	label = "taxi" if is_taxi else CAR_NAMES.get(type, "car")


func _ready() -> void:
	super()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.30, 0.0)
	angular_damp = 0.6
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE # Our own air does that, see _drive().
	linear_damp = 0.0
	var shape: Dictionary = CarShape.TYPES[type]
	var lift: float = shape.seat_lift
	var up := Vector3.UP * lift
	seat = Vector3(0.38, -0.14, -0.12) + up
	mass = 1250.0 + maxf(lift, 0.0) * 2500.0
	gallons = 12.0 + maxf(lift, 0.0) * 30.0
	power = CarShape.read_type(type, "power")
	top_speed = CarShape.read_type(type, "top_speed")
	grip = CarShape.read_type(type, "grip")
	_axles = shape.axle * 2.0
	_steering_wheel = CarParts.make_steering_wheel(type)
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
	eye_height = 1.2 + lift
	camera_height = 1.55 + lift * 0.9
	camera_distance = 6.0
	var half: float = CarShape.read_type(type, "half")
	var long: float = shape.top[-1][0] - shape.top[0][0]
	var middle: float = (shape.top[-1][0] + shape.top[0][0]) / 2.0
	var tall: float = shape.roof[3][1]
	_add_box(Vector3(0.0, 0.62 + lift, middle), Vector3(half * 1.94, 0.60, long - 0.05))
	_add_box(Vector3(0.0, tall - 0.27, shape.roof[2][0] * 0.4), Vector3(1.3, 0.55, 1.7))

	# The car's shapes are drawn with their front toward +X, and vehicles go toward +Z.
	var look := Node3D.new()
	look.rotation.y = -PI / 2.0
	add_child(look)
	_look = look
	look.add_child(_make_body())
	_trunk = _make_lid()
	if _trunk:
		look.add_child(_trunk)
		var handle := TrunkHandle.new()
		handle.car = self
		add_child(handle)
	for side: float in [-1.0, 1.0]:
		_doors[side] = _make_door(side)
		look.add_child(_doors[side])
	_screen = CarScreen.new(self)
	add_child(_screen)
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
		var track: float = CarShape.read_type(type, "track")
		for x: float in [track, -track]:
			_add_wheel(Vector3(x, _get_wheel_size() + 0.17, z), z > 0.0, _get_wheel_size())
	_loop = _add_loop("engine", 70.0)
	_skid = _add_loop("skid", 60.0)


# What the car looks like. mountain_car.gd has its own version of each of these.

func _make_body() -> Node3D:
	return CarParts.make_body(type, paint, label == "taxi", true)


## Null for cars without a trunk.
func _make_lid() -> Node3D:
	return CarParts.make_lid(type, paint)


func _make_door(side: float) -> Node3D:
	return CarParts.make_door(type, paint, side)


func _make_signals() -> Array[Node3D]:
	return CarParts.make_signals(type)


func _make_brake_lights() -> MeshInstance3D:
	return CarParts.make_brake_lights(type)


func _make_headlights() -> Node3D:
	return CarParts.make_headlights(type)


func _make_wheel(side: float, radius: float) -> Node3D:
	return CarParts.make_wheel(side, radius, type)


func _get_wheel_size() -> float:
	return CarShape.TYPES[type].wheel


func _add_wheel(place: Vector3, is_front: bool, radius: float) -> void:
	var wheel := VehicleWheel3D.new()
	wheel.position = place
	wheel.use_as_steering = is_front
	var drive: String = CarShape.read_type(type, "drive")
	wheel.use_as_traction = drive == "all" or (drive == "front") == is_front
	_driven += int(wheel.use_as_traction)
	wheel.wheel_radius = radius
	wheel.wheel_rest_length = 0.20
	wheel.suspension_travel = 0.20
	# Fast cars sit hard on their springs. The others lean and nod a little.
	var is_low: bool = CarShape.read_type(type, "low") > 0.0
	wheel.suspension_stiffness = 52.0 if is_low else 34.0
	wheel.suspension_max_force = 16000.0
	wheel.damping_compression = 4.2 if is_low else 2.9
	wheel.damping_relaxation = 5.6 if is_low else 4.2
	wheel.wheel_friction_slip = 2.6
	wheel.wheel_roll_influence = 0.06 if is_low else 0.11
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
	if CarShape.read_type(type, "doors_up"): # Up like a pair of scissors, and a little outward.
		door.rotation = Vector3(side * deg_to_rad(9.0), -side * deg_to_rad(14.0), -deg_to_rad(66.0)) * open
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
		_road_grip = 1.0 - maxf(0.24 * Weather.get_wet(self), 0.36 * Seasons.get_cover(self))


func _drive(gas: float, turn: float, handbrake: bool, delta: float) -> void:
	var speed := get_forward_speed()
	var fast := absf(speed)
	var hold := grip * _road_grip  # Everything below depends on how well the tires hold.
	var is_sliding := handbrake and driver != null and fast > 3.0
	var slowing := gas * speed < 0.0 and fast > 1.0
	_change_gears(fast, delta)

	# The engine is strong at first. Then the air pushes back more and more.
	var push := 0.0
	if gas > 0.0:
		push = gas * power * engine_health * minf(1.0, STRONG_UNTIL * top_speed / maxf(fast, 0.1))
		if _shift_left > 0.0:
			push *= 0.35
		push = minf(push, mass * 9.0 * minf(hold, 1.35)) # More would only burn rubber.
	elif gas < 0.0:
		push = gas * power * engine_health * 0.7 * clampf(1.0 - fast / reverse_speed, 0.0, 1.0)
	if slowing or handbrake:
		push = 0.0
	var air := STRONG_UNTIL * power / (top_speed * top_speed * 1.06)
	if _count_wheels_down() > 0:
		apply_central_force(-linear_velocity * linear_velocity.length() * air)
		# Wings press fast cars onto the road.
		apply_central_force(-global_basis.y * fast * fast * 0.9 * maxf(grip - 0.9, 0.0) * mass / 1000.0)

	# Letting go of the gas slows you down a little too, because the engine holds back.
	var stop := brake_power * absf(gas) * minf(hold, 1.25) if slowing else 0.55 if gas == 0.0 else 0.0
	# A wheel's brake is a push per physics step, so this turns meters per second into that.
	var each := mass / float(_wheels.size()) / Engine.physics_ticks_per_second
	for wheel in _wheels:
		var is_front := wheel.use_as_steering
		wheel.engine_force = push / _driven if wheel.use_as_traction else 0.0
		wheel.brake = each * (maxf(stop, 11.0 if driver else 24.0) if handbrake and (not is_front or driver == null) else stop)
		wheel.wheel_friction_slip = 2.7 * minf(hold, MOST_HOLD) * (1.0 if is_front else 0.50 if is_sliding else 1.04)

	_steer(turn, fast, minf(hold, MOST_HOLD), is_sliding, delta)
	_stay_flat()
	_steering_wheel.get_child(0).rotation.z = -steering * 4.0
	_steering_wheel.get_node("Hands").rotation.z = clampf(-steering * 4.0, -0.95, 0.95)
	_brake_lights.visible = driver != null and (slowing or handbrake)


## At every speed the wheels turn about as far as the tires can take, and no further.
## Steering moves quickly in town and calmly on a fast road, and always comes back.
func _steer(turn: float, fast: float, hold: float, is_sliding: bool, delta: float) -> void:
	var most := minf(steer_slow, atan(_axles * 9.0 * hold / maxf(fast * fast, 1.0)) * 1.12)
	if is_sliding:
		most = maxf(most, deg_to_rad(18.0))
	var goal := turn * most
	var quick := lerpf(8.5, 4.2, clampf(fast / 36.0, 0.0, 1.0)) * (1.35 if absf(goal) < absf(steering) else 1.0)
	steering = lerpf(steering, goal, 1.0 - exp(-quick * delta))
	# Real cars brake single wheels to keep you from spinning. We turn the car by hand: toward
	# where the front wheels point. With the handbrake on it lets go, so you can slide.
	if driver == null or fast < 2.0 or _count_wheels_down() < 3:
		return
	var wanted := get_forward_speed() * tan(steering) / _axles
	wanted = clampf(wanted, -10.5 * hold / fast, 10.5 * hold / fast)
	if is_sliding:
		wanted = clampf(wanted, -1.5, 1.5)
	var now := angular_velocity.dot(global_basis.y)
	apply_torque(global_basis.y * (wanted - now) * mass * (4.0 if is_sliding else 7.0))


## The bar between the left and the right wheels that keeps a car from rolling over. It
## still leans in a corner and nods when you brake, but only as far as its springs want.
func _stay_flat() -> void:
	if _count_wheels_down() < 2:
		return
	var normal := Vector3.ZERO
	for wheel in _wheels:
		if wheel.is_in_contact():
			normal += wheel.get_contact_normal()
	var tip := global_basis.y.cross(normal.normalized())
	var roll := global_basis.z
	apply_torque(roll * (tip.dot(roll) * 26.0 - angular_velocity.dot(roll) * 3.0) * mass)


func _count_wheels_down() -> int:
	var count := 0
	for wheel in _wheels:
		count += int(wheel.is_in_contact())
	return count


func _change_gears(fast: float, delta: float) -> void:
	_shift_left -= delta
	var part := fast / top_speed
	if _gear < GEARS.size() - 1 and part > GEARS[_gear] * 0.97:
		_gear += 1
		_shift_left = SHIFT_TIME
	elif _gear > 0 and part < GEARS[_gear - 1] * 0.72:
		_gear -= 1


## How fast the engine turns, from 0 to 1.
func get_revs() -> float:
	return _revs


func get_gear_name() -> String:
	if driver == null or absf(get_forward_speed()) < 0.3:
		return "P"
	return "R" if get_forward_speed() < -0.3 else str(_gear + 1)


## 1 is the left signal and -1 the right one.
func is_signal_lit(way: int) -> bool:
	return _signal == way and _signals[0 if way > 0 else 1].visible


func is_radio_on() -> bool:
	return _radio != null and _radio.playing


func _update_sound(gas: float, handbrake: bool, delta: float) -> void:
	var speed := absf(get_forward_speed())
	var from := GEARS[_gear - 1] * 0.62 if _gear > 0 else 0.0
	var wanted := clampf(lerpf(0.12 if _gear == 0 else 0.34, 1.0, inverse_lerp(from, GEARS[_gear], speed / top_speed)), 0.0, 1.0)
	if speed < 1.0:
		wanted = absf(gas) * 0.3
	if _shift_left > 0.0:
		wanted *= 0.8
	_revs = lerpf(_revs, wanted, 1.0 - exp(-9.0 * delta))
	_loop.pitch_scale = (0.72 + _revs * 1.05) * float(CarShape.read_type(type, "voice"))
	_loop.volume_db = lerpf(-15.0, -5.0, clampf(_revs * 0.5 + absf(gas) * 0.5, 0.0, 1.0))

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


# ---------- The trunk ----------

func has_trunk() -> bool:
	return _trunk != null


func is_trunk_open() -> bool:
	return trunk != null and trunk.is_open


func open_trunk(open: bool) -> void:
	if _trunk == null:
		return
	if trunk == null:
		trunk = CarTrunk.new(self, _trunk)
		_look.add_child(trunk)
	trunk.swing(open)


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
	if is_trunk_open():
		open_trunk(false)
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
