class_name Bike
extends Vehicle
## A motorcycle or a bicycle.
##
## Balancing on two wheels is very hard for a computer. So underneath there are four
## small invisible wheels that never fall over, and the bike you see leans on top of
## them, exactly as far as physics says it should in that corner.

const TYPES := {
	motorcycle = {power = 1900.0, top_speed = 28.0, brake = 14.0, mass = 210.0, wheel = 0.31, axle = 0.70, seat = Vector3(0, 0.235, -0.22), bend = 0.30},
	bicycle = {power = 420.0, top_speed = 9.5, brake = 4.5, mass = 85.0, wheel = 0.34, axle = 0.53, seat = Vector3(0, 0.42, -0.24), bend = 0.42},
}
const STEER_SLOW := deg_to_rad(32.0)
const STEER_FAST := deg_to_rad(4.5)
const LONGEST_LEAN := deg_to_rad(42.0)
const STAND_LEAN := deg_to_rad(9.0)

var type := "motorcycle"
var paint := Color.WHITE

var _settings: Dictionary
var _wheels: Array[VehicleWheel3D] = []
var _look: Node3D           ## Everything you see. This is what leans.
var _parts: Dictionary
var _lean := -STAND_LEAN
var _revs := 0.0
var _foot_is_down := false

## Lying on its side after a crash. Press E to pick it up.
var is_fallen := false
var _standing_shape: Array = []  ## [its solid box, where the box is], for standing up again.
var _rests_for := 0.0


## Call this before adding the bike to the scene.
func setup(bike_type: String, color: Color) -> void:
	type = bike_type
	paint = color
	label = bike_type


func _ready() -> void:
	super()
	_settings = TYPES[type]
	mass = _settings.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.12, 0.0)
	angular_damp = 1.0
	seat = _settings.seat
	steps_in = [0.35, 0.75, 0.8]
	has_tank = type == "motorcycle"
	gallons = 4.5
	endurance = 360.0
	eyes = Vector3(0.0, 1.30, 0.20)
	camera_distance = 4.6
	camera_height = 1.75
	eye_height = 1.45
	_add_box(Vector3(0.0, 0.62, 0.0), Vector3(0.40, 0.55, 1.75))
	for z: float in [_settings.axle, -_settings.axle]:
		for x: float in [0.24, -0.24]:
			_add_wheel(Vector3(x, 0.45, z), z > 0.0)

	_look = Node3D.new()
	add_child(_look)
	_parts = BikeParts.make(type, paint)
	_look.add_child(_parts.frame)
	_look.rotation.z = _lean
	grips = {
		left_hand = [_parts.left_grip, Vector3.ZERO], right_hand = [_parts.right_grip, Vector3.ZERO],
		left_foot = [_parts.left_pedal, Vector3(0, 0.10, -0.07)], right_foot = [_parts.right_pedal, Vector3(0, 0.10, -0.07)],
	}
	if type == "motorcycle":
		_loop = _add_loop("engine", 80.0)
	# Parked bikes cost nothing until someone gets on.
	freeze = true


func _add_wheel(place: Vector3, is_front: bool) -> void:
	var wheel := VehicleWheel3D.new()
	wheel.position = place
	wheel.use_as_steering = is_front
	wheel.use_as_traction = not is_front
	wheel.wheel_radius = _settings.wheel
	wheel.wheel_rest_length = 0.12
	wheel.suspension_travel = 0.12
	wheel.suspension_stiffness = 48.0
	wheel.suspension_max_force = 6000.0
	wheel.damping_compression = 3.4
	wheel.damping_relaxation = 5.0
	wheel.wheel_friction_slip = 2.4
	wheel.wheel_roll_influence = 0.0
	add_child(wheel)
	_wheels.append(wheel)


func get_seat_place() -> Transform3D:
	return _look.global_transform * Transform3D(Basis(Vector3.UP, PI), seat)


func _physics_process(delta: float) -> void:
	if is_fallen:
		_lie_there(delta)
		return
	if freeze:
		if driver == null:
			return
		freeze = false
	var gas := 0.0
	var turn := 0.0
	var handbrake := driver == null
	if is_driven():
		gas = Input.get_axis("move_back", "move_forward")
		turn = Input.get_axis("move_right", "move_left")
		handbrake = Input.is_action_pressed("jump")
		burn(gas, delta)
		if not can_run():
			gas = minf(gas, 0.0) if get_forward_speed() > 0.8 else gas * 0.1 # Push it with your feet.
	elif driver:
		handbrake = true
	_drive(gas, turn, handbrake, delta)
	_lean_into_corner(delta)
	_turn_parts(gas, delta)
	if _parts.has("stand"):
		_parts.stand.visible = driver == null # Folded away while you ride.
	super(delta)
	if driver == null and linear_velocity.length() < 0.25 and absf(_lean + STAND_LEAN) < 0.01:
		freeze = true
		if _loop:
			_loop.stop()


func _on_empty() -> void:
	_loop.stop()
	var hud := Hud.find(self)
	if hud:
		hud.announce("Out of gas. You can still push it with your feet.")


func _drive(gas: float, turn: float, handbrake: bool, delta: float) -> void:
	var speed := get_forward_speed()
	var slowing := gas * speed < 0.0 and absf(speed) > 0.8
	var limit: float = _settings.top_speed if gas > 0.0 else 1.8 # Backing up is done with your feet.
	engine_force = 0.0 if slowing or handbrake else gas * _settings.power * clampf(1.0 - absf(speed) / limit, 0.0, 1.0)
	var stop: float = _settings.brake if slowing or handbrake else 0.25 if gas == 0.0 else 0.0
	for wheel in _wheels:
		wheel.brake = stop
	var most := lerpf(STEER_SLOW, STEER_FAST, clampf(absf(speed) / 13.0, 0.0, 1.0))
	steering = move_toward(steering, turn * most, delta * (1.1 if turn != 0.0 else 1.8))
	_parts.brake_light.visible = slowing or (handbrake and driver != null)


## In a corner you are pushed outward, so you lean inward until both cancel out:
## the slope of the lean is speed times turning speed, divided by gravity.
func _lean_into_corner(delta: float) -> void:
	var goal := -STAND_LEAN
	if driver:
		goal = clampf(-atan(get_forward_speed() * angular_velocity.y / 9.8), -LONGEST_LEAN, LONGEST_LEAN)
		if _foot_is_down:
			goal = -deg_to_rad(5.0)
	_lean = lerpf(_lean, goal, 1.0 - exp(-7.0 * delta))
	_look.rotation.z = _lean


func _turn_parts(gas: float, delta: float) -> void:
	var speed := get_forward_speed()
	var roll: float = speed * delta / _settings.wheel
	_parts.front_wheel.rotate_x(roll)
	_parts.back_wheel.rotate_x(roll)
	_parts.steering.rotation.y = steering
	if type == "bicycle":
		# You only pedal when you want to go faster. Otherwise it just rolls.
		if gas > 0.0:
			_parts.crank.rotate_x(roll * 0.42)
			for pedal: Node3D in [_parts.left_pedal, _parts.right_pedal]:
				pedal.global_basis = _look.global_basis # Pedals stay flat.
	else:
		var wanted := clampf(fmod(absf(speed), 9.0) / 9.0 * 0.7 + absf(gas) * 0.3, 0.0, 1.0)
		_revs = lerpf(_revs, wanted, 1.0 - exp(-6.0 * delta))
		_loop.pitch_scale = 1.15 + _revs * 1.15
		_loop.volume_db = lerpf(-13.0, -5.0, _revs)
	# Standing still? Then one foot goes on the ground.
	var foot_down := is_driven() and absf(speed) < 0.7 and gas == 0.0
	if driver and foot_down != _foot_is_down:
		if foot_down:
			driver.hold("left_foot", self, Vector3(0.34, 0.09, seat.z + 0.16))
		else:
			driver.hold("left_foot", grips.left_foot[0], grips.left_foot[1])
	_foot_is_down = foot_down


func _unhandled_input(event: InputEvent) -> void:
	if not is_driven() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_H:
		Sounds.play("horn" if type == "motorcycle" else "bike_bell", self, global_position + Vector3.UP, -6.0, 60.0)
		get_tree().call_group("crowd", "hear_horn", global_position)
	elif event.physical_keycode == KEY_L:
		_parts.light.visible = not _parts.light.visible


func _on_enter() -> void:
	_foot_is_down = false
	driver.bend_forward(_settings.bend)
	if type == "motorcycle" and can_run():
		Sounds.play("engine_start", self, global_position + Vector3.UP, -8.0, 40.0)
		_loop.play()


func _on_leave() -> void:
	_foot_is_down = false


# ---------- Falling over ----------

## Somebody hit the bike, or it hit something too hard. From now on nothing holds it up: the
## four helping wheels let go, and it tumbles like any other loose thing.
func fall(velocity: Vector3, touch: Vector3) -> void:
	if is_fallen:
		linear_velocity = velocity
		return
	is_fallen = true
	_rests_for = 0.0
	if _loop:
		_loop.stop()
	engine_force = 0.0
	for wheel in _wheels:
		wheel.suspension_stiffness = 0.0
		wheel.suspension_max_force = 0.0
		wheel.damping_compression = 0.0
		wheel.damping_relaxation = 0.0
		wheel.wheel_friction_slip = 0.0
		wheel.brake = 0.0
	# The thin frame, and the handlebars that keep it from lying perfectly flat.
	for shape: Node in get_children():
		if shape is CollisionShape3D:
			_standing_shape = [(shape as CollisionShape3D).shape, (shape as CollisionShape3D).position]
			shape.free()
			break
	_add_box(Vector3(0.0, 0.50, 0.0), Vector3(0.18, 0.92, 1.80))
	_add_box(Vector3(0.0, 1.0, 0.42), Vector3(0.58, 0.10, 0.12))
	center_of_mass = Vector3(0.0, 0.45, 0.0)
	collision_layer = CityBuilder.LAYER_LOOSE
	angular_damp = 1.6
	freeze = false
	sleeping = false
	if _parts.has("stand"):
		_parts.stand.visible = false
	linear_velocity = velocity + Vector3.UP * minf(velocity.length() * 0.14, 1.8)
	# Pushed below its middle, it rolls toward whoever pushed. And it spins if hit at one end.
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var lever := touch - global_position
	var side := signf(flat.dot(global_basis.x))
	angular_velocity = global_basis.z * -(side if side else 1.0) * clampf(flat.length() * 0.45, 1.6, 5.0)
	angular_velocity += Vector3.UP * clampf(lever.cross(flat).y * 0.30, -5.0, 5.0)


func _lie_there(delta: float) -> void:
	_crash.update(delta)
	_look.rotation.z = lerpf(_look.rotation.z, 0.0, 1.0 - exp(-9.0 * delta))
	var spin := linear_velocity.length() * 0.6 + 0.4
	if not freeze:
		_parts.front_wheel.rotate_x(spin * delta / _settings.wheel) # The wheel keeps turning for a while.
	_parts.brake_light.visible = false
	var is_still := linear_velocity.length() < 0.15 and angular_velocity.length() < 0.25
	_rests_for = _rests_for + delta if is_still else 0.0
	if _rests_for > 0.8 and not freeze:
		freeze = true


## Puts it back on its wheels. What is bent stays bent.
func pick_up() -> void:
	if not is_fallen:
		return
	freeze = true
	var facing := global_basis.z if absf(global_basis.z.y) < 0.8 else global_basis.y
	var goal := _find_room(Basis(Vector3.UP, atan2(facing.x, facing.z)))
	is_taken = true # Nobody can get on while it is being lifted.
	Sounds.play("weights", self, global_position, -10.0, 15.0, 1.2)
	var from := global_transform
	var tween := create_tween()
	tween.tween_method(func(part: float) -> void: global_transform = from.interpolate_with(goal, part), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_stand_again)


## The nearest spot where a standing bike fits: not inside the car that hit it.
func _find_room(turn: Basis) -> Transform3D:
	var space := get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.8, 1.9)
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = box
	room.collision_mask = CityBuilder.LAYER_WORLD | CityBuilder.LAYER_MAP_EDGE
	room.exclude = [get_rid()]
	var first := Transform3D(turn, global_position)
	for far: float in [0.0, 0.6, 1.2, 1.9]:
		for i in (8 if far > 0.0 else 1):
			var spot := global_position + Vector3(far, 0.0, 0.0).rotated(Vector3.UP, TAU * i / 8.0)
			var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot + Vector3.DOWN * 3.0, CityBuilder.LAYER_WORLD, [get_rid()])
			var ground := space.intersect_ray(ray)
			if ground.is_empty() or ground.normal.y < 0.8:
				continue
			var place := Transform3D(turn, ground.position + Vector3.UP * 0.05)
			if far == 0.0:
				first = place
			room.transform = place.translated_local(Vector3.UP * 0.62)
			if space.intersect_shape(room, 1).is_empty():
				return place
	return first


func _stand_again() -> void:
	for shape: Node in get_children():
		if shape is CollisionShape3D:
			shape.queue_free()
	_add_box(_standing_shape[1], (_standing_shape[0] as BoxShape3D).size)
	for wheel in _wheels:
		remove_child(wheel)
		wheel.queue_free()
	_wheels.clear()
	for z: float in [_settings.axle, -_settings.axle]:
		for x: float in [0.24, -0.24]:
			_add_wheel(Vector3(x, 0.45, z), z > 0.0)
	center_of_mass = Vector3(0.0, 0.12, 0.0)
	collision_layer = CityBuilder.LAYER_WORLD
	angular_damp = 1.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if _parts.has("stand"):
		_parts.stand.visible = true
	_lean = 0.0
	is_taken = false
	is_fallen = false
	freeze = true


## Hitting something hard with a bike is not like in a car: nothing holds you.
func feel_crash(force: float, where: Vector3, _inward: Vector3) -> void:
	if is_fallen or force < (5.0 if type == "motorcycle" else 3.6):
		return
	var flying := _crash.get_speed_before()
	throw_driver(flying * 0.55 + Vector3.UP * 2.6)
	fall(linear_velocity + flying * 0.15, where)
