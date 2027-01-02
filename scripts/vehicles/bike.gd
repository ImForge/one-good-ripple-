class_name Bike
extends Vehicle
## A motorcycle or a bicycle.
##
## Balancing on two wheels is very hard for a computer. So underneath there are four
## small invisible wheels that never fall over, and the bike you see leans on top of them.
##
## Like on a real bike, the lean comes first and the turn follows from it. You ask for a
## lean, the rider needs a moment to tip the bike over, and how far it leans decides how
## tight the corner gets. That is why it feels heavy in a good way, and never twitchy.

const TYPES := {
	motorcycle = {power = 1500.0, top_speed = 38.0, brake = 9.0, mass = 210.0, wheel = 0.31, axle = 0.70, seat = Vector3(0, 0.235, -0.22), bend = 0.30, lean = 43.0, tip = 9.0},
	bicycle = {power = 210.0, top_speed = 9.5, brake = 5.5, mass = 85.0, wheel = 0.34, axle = 0.53, seat = Vector3(0, 0.42, -0.24), bend = 0.42, lean = 27.0, tip = 9.0},
}
const STEER_SLOW := deg_to_rad(32.0)
## Below this speed you keep your balance with the handlebar, above it by leaning.
const LEANS_FROM := 3.2
const STAND_LEAN := deg_to_rad(9.0)

var type := "motorcycle"
var paint := Color.WHITE

var _settings: Dictionary
var _wheels: Array[VehicleWheel3D] = []
var _look: Node3D           ## Everything you see. This is what leans.
var _parts: Dictionary
## What is left of the engine after crashes, from 0 to 1.
var engine_health := 1.0
var _road_grip := 1.0       ## Less on a wet road.
var _corner := 0.0          ## How far the rider leans into the corner, in radians. Left is plus.
var _corner_speed := 0.0
var _nod := 0.0
var _last_speed := 0.0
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
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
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
	if Engine.get_physics_frames() % 30 == 0:
		_road_grip = 1.0 - maxf(0.24 * Weather.get_wet(self), 0.36 * Seasons.get_cover(self))
	var speed := get_forward_speed()
	var fast := absf(speed)
	var slowing := gas * speed < 0.0 and fast > 0.8
	var top: float = _settings.top_speed
	var push: float = gas * _settings.power * engine_health
	if gas > 0.0: # Strong at first. Then the air pushes back more and more.
		push *= minf(1.0, 0.4 * top / maxf(fast, 0.1))
	else: # Backing up is done with your feet.
		push *= 0.6 * clampf(1.0 - fast / 1.8, 0.0, 1.0)
	if slowing or handbrake:
		push = 0.0
	var air: float = 0.4 * _settings.power / (top * top * 1.06)
	apply_central_force(-linear_velocity * linear_velocity.length() * air)
	var stop: float = _settings.brake * _road_grip if slowing or handbrake else 0.35 if gas == 0.0 else 0.0
	if handbrake and driver == null:
		stop = 20.0
	for wheel in _wheels:
		wheel.engine_force = 0.0 if wheel.use_as_steering else push / 2.0
		wheel.brake = stop * mass / 4.0 / Engine.physics_ticks_per_second
	_steer(turn, fast, delta)
	_stay_up()
	_parts.brake_light.visible = slowing or (handbrake and driver != null)


## First the lean, then the corner: how much you turn is speed, lean and gravity.
func _steer(turn: float, fast: float, delta: float) -> void:
	var axles: float = _settings.axle * 2.0
	# Nobody leans further than the corner needs when the handlebar is turned all the way.
	var most := minf(deg_to_rad(_settings.lean) * lerpf(0.6, 1.0, _road_grip), atan(fast * fast * tan(STEER_SLOW) / axles / 9.8))
	var goal := turn * most if driver else 0.0
	# A spring that never swings past its goal. Coming back up is a bit quicker.
	var quick: float = _settings.tip * (1.25 if absf(goal) < absf(_corner) else 1.0)
	_corner_speed += ((goal - _corner) * quick * quick - _corner_speed * 2.0 * quick) * delta
	_corner += _corner_speed * delta
	var by_hand := turn * STEER_SLOW
	var by_lean := atan(axles * 9.8 * tan(_corner) / maxf(fast * fast, 1.0))
	var aim := lerpf(by_hand, by_lean, smoothstep(LEANS_FROM * 0.5, LEANS_FROM, fast))
	steering = lerpf(steering, clampf(aim, -STEER_SLOW, STEER_SLOW), 1.0 - exp(-14.0 * delta))
	if fast > 1.0:
		var wanted := get_forward_speed() * tan(steering) / axles
		apply_torque(global_basis.y * (wanted - angular_velocity.dot(global_basis.y)) * mass * 1.6)


## The invisible wheels are close together. This keeps them flat on the ground.
func _stay_up() -> void:
	var normal := Vector3.ZERO
	for wheel in _wheels:
		if wheel.is_in_contact():
			normal += wheel.get_contact_normal()
	if normal == Vector3.ZERO:
		normal = Vector3.UP # In the air you keep it level yourself.
	var tip := global_basis.y.cross(normal.normalized())
	var spin := angular_velocity - global_basis.y * angular_velocity.dot(global_basis.y)
	apply_torque((tip * 30.0 - spin * 4.0) * mass * 0.5)


func _lean_into_corner(delta: float) -> void:
	var goal := -STAND_LEAN
	if driver:
		goal = -_corner
		if _foot_is_down:
			goal = -deg_to_rad(5.0)
	_lean = lerpf(_lean, goal, 1.0 - exp(-(16.0 if driver and not _foot_is_down else 7.0) * delta))
	# The fork dives when you brake, and the front gets light when you speed up.
	var speed := get_forward_speed()
	var pull := clampf((speed - _last_speed) / delta, -10.0, 8.0)
	_last_speed = speed
	_nod = lerpf(_nod, -pull * 0.006, 1.0 - exp(-6.0 * delta))
	_look.rotation = Vector3(_nod if driver else 0.0, 0.0, _lean)


func _turn_parts(gas: float, delta: float) -> void:
	var speed := get_forward_speed()
	var roll: float = speed * delta / _settings.wheel
	_parts.front_wheel.rotate_x(roll)
	_parts.back_wheel.rotate_x(roll)
	# To tip a bike over, you first push the handlebar the other way for a moment.
	_parts.steering.rotation.y = steering - clampf(_corner_speed * 0.035, -0.06, 0.06)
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
	_corner = 0.0
	_corner_speed = 0.0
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
		wheel.engine_force = 0.0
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
	linear_damp = 0.1 # So it stops sliding in the end. On its wheels the air does that, see _drive().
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
	_look.rotation = _look.rotation.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * delta))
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
	linear_damp = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if _parts.has("stand"):
		_parts.stand.visible = true
	_lean = 0.0
	_corner = 0.0
	_corner_speed = 0.0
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
