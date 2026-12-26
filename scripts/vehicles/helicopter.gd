class_name Helicopter
extends Vehicle
## A small helicopter that is easy to fly.
##
## The mouse decides where you look, and W, A, S and D fly that way. Space goes up
## and Shift goes down. Let go of everything and it hovers.

@export var top_speed := 26.0
@export var climb_speed := 8.0
@export var highest := 230.0         ## Meters. Above every roof on the map.

const ROTOR_HEIGHT := 2.72
const SPIN_UP_TIME := 3.0            ## Seconds until the rotor can lift it.
const FULL_SPIN := 34.0              ## Radians per second.

## Where the pilot wants to go, in meters per second. A computer pilot sets these too.
var wish := Vector3.ZERO
var wish_facing := 0.0
var engine_on := false

var _spin := 0.0                     ## 0 stands still, 1 is full speed.
var _rotor: Node3D
var _tail_rotor: Node3D
var _blur: MeshInstance3D
var _dust: GPUParticles3D
var _beacons: Node3D
var _wash_wait := 0.0


func _ready() -> void:
	super()
	label = "helicopter"
	mass = 700.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.7, 0.0)
	camera_distance = 12.0
	camera_height = 2.4
	eye_height = 1.25
	camera_swings = false
	gallons = 30.0
	endurance = 480.0
	eyes = Vector3(0.0, 1.20, 0.15)
	seat = Vector3(0.36, 0.36, 0.72)
	grips = {
		right_hand = Vector3(0.22, 1.20, 1.18), left_hand = Vector3(0.66, 0.98, 0.98),
		left_foot = Vector3(0.46, 0.58, 1.52), right_foot = Vector3(0.26, 0.58, 1.52),
	}
	_add_box(Vector3(0.0, 1.25, 0.35), Vector3(1.5, 1.45, 2.9))
	_add_box(Vector3(0.0, 1.65, -3.2), Vector3(0.35, 0.5, 4.4))
	for x: float in [0.95, -0.95]:
		_add_box(Vector3(x, 0.05, 0.3), Vector3(0.12, 0.10, 3.2))
	add_child(HelicopterParts.make_body())
	HelicopterParts.make_name(self)
	_beacons = HelicopterParts.make_beacons()
	add_child(_beacons)
	_rotor = HelicopterParts.make_rotor()
	_rotor.position = Vector3(0.0, ROTOR_HEIGHT, 0.0)
	add_child(_rotor)
	_blur = HelicopterParts.make_blur()
	_blur.position = _rotor.position
	add_child(_blur)
	_tail_rotor = HelicopterParts.make_tail_rotor()
	add_child(_tail_rotor)
	_dust = HelicopterParts.make_dust()
	add_child(_dust)
	_loop = _add_loop("helicopter", 260.0)
	_loop.unit_size = 14.0
	wish_facing = global_rotation.y


## For a computer pilot who arrives by air.
func start_in_the_air() -> void:
	engine_on = true
	_spin = 1.0
	can_sleep = false


func is_flying() -> bool:
	return get_height() > 0.35


## Meters between the skids and whatever is below.
func get_height() -> float:
	var hit := _look_down()
	return global_position.y - hit.position.y if hit else 99.0


func can_leave() -> bool:
	return _moving == Moving.NOT and not is_flying() and linear_velocity.length() < 1.5


func _physics_process(delta: float) -> void:
	super(delta)
	if is_driven():
		_read_keys()
		burn(clampf(wish.length() / top_speed, 0.2, 1.0), delta)
	if not can_run() and engine_on:
		# Without an engine the falling air keeps the rotor turning, just enough to land.
		wish = Vector3(wish.x * 0.4, -climb_speed, wish.z * 0.4)
		if not is_flying():
			engine_on = false
	_spin = move_toward(_spin, 1.0 if engine_on else 0.0, delta / SPIN_UP_TIME)
	var is_grounded := not is_flying()
	# Lifting off needs a fast rotor and a wish to go up.
	if _spin > 0.9 and (not is_grounded or wish.y > 0.1):
		_fly(delta, is_grounded)
	else:
		gravity_scale = 1.0 if is_grounded or _spin < 0.5 else 0.3
		linear_damp = 1.5
		angular_damp = 3.0
	_blow(delta)


func _read_keys() -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var view := driver.get_view_direction()
	wish_facing = atan2(view.x, view.z)
	wish = (Vector3(-view.z, 0.0, view.x) * input.x - view * input.y) * top_speed
	wish.y = (Input.get_action_strength("jump") - Input.get_action_strength("run")) * climb_speed


func _fly(delta: float, is_grounded: bool) -> void:
	gravity_scale = 0.0
	linear_damp = 0.0
	angular_damp = 0.0
	can_sleep = false
	var target := wish
	if is_grounded:
		target.x = 0.0 # Straight up first, or it would scrape along the ground.
		target.z = 0.0
	if global_position.y > highest:
		target.y = minf(target.y, 0.0)
	# Come down gently near the ground.
	if target.y < 0.0:
		target.y = maxf(target.y, -maxf(get_height() * 0.8, 0.7))
	var before := linear_velocity
	var flat := Vector3(before.x, 0.0, before.z).move_toward(Vector3(target.x, 0.0, target.z), 9.0 * delta)
	linear_velocity = Vector3(flat.x, move_toward(before.y, target.y, 7.0 * delta), flat.z)

	# It leans into the direction it speeds up, like a real one, and bobs a little.
	var push := (linear_velocity - before) / delta * 0.022 + flat * 0.009
	var time := Time.get_ticks_msec() / 1000.0
	push += Vector3(sin(time * 1.3), 0.0, cos(time * 0.9)) * 0.012
	var up := (Vector3.UP + push.limit_length(0.42)).normalized()
	var facing := Basis(Vector3.UP, wish_facing)
	var right := up.cross(facing.z).normalized()
	var goal := Basis(right, up, right.cross(up))
	var turn := Quaternion(goal.orthonormalized()) * Quaternion(global_basis.orthonormalized()).inverse()
	if turn.w < 0.0:
		turn = -turn
	var axis := turn.get_axis()
	if axis.is_finite() and turn.get_angle() > 0.0005:
		var spin := axis * turn.get_angle() * 3.0
		angular_velocity = angular_velocity.lerp(spin.limit_length(1.6), 1.0 - exp(-6.0 * delta))
	else:
		angular_velocity = Vector3.ZERO


## The wind from the rotor: dust on the ground, and light things roll away.
func _blow(delta: float) -> void:
	var hit := _look_down()
	var strength := 0.0
	if hit:
		strength = clampf(1.0 - (global_position.y - hit.position.y) / 12.0, 0.0, 1.0) * _spin
		_dust.global_position = hit.position + Vector3.UP * 0.1
		_dust.global_basis = Basis.IDENTITY
	_dust.emitting = strength > 0.25
	_wash_wait -= delta
	if strength < 0.2 or _wash_wait > 0.0:
		return
	_wash_wait = 0.1
	for thing: RigidBody3D in get_tree().get_nodes_in_group(LooseThing.GROUP):
		var away := thing.global_position - global_position
		away.y = 0.0
		if away.length() < 9.0:
			thing.apply_central_impulse(away.normalized() * strength * minf(thing.mass, 2.0) * 0.45)


func _process(delta: float) -> void:
	_rotor.rotate_y(_spin * FULL_SPIN * delta)
	_tail_rotor.rotate_x(_spin * FULL_SPIN * 1.7 * delta)
	_blur.visible = _spin > 0.6
	# Two short flashes every second, never both lamps at once.
	var beat := fmod(Time.get_ticks_msec() / 1000.0, 1.1)
	_beacons.get_child(0).visible = _spin > 0.05 and beat < 0.16
	_beacons.get_child(1).visible = _spin > 0.05 and (absf(beat - 0.55) < 0.04 or absf(beat - 0.70) < 0.04)
	_rotor.visible = _spin < 0.97
	if _spin > 0.02 and not _loop.playing:
		_loop.play()
	elif _spin <= 0.02:
		_loop.stop()
	_loop.pitch_scale = maxf(0.35 + _spin * 0.65 + clampf(linear_velocity.length() / top_speed, 0.0, 1.0) * 0.08, 0.1)
	_loop.volume_db = linear_to_db(maxf(_spin * _spin, 0.001)) - 3.0


func _on_enter() -> void:
	Sounds.play("car_door", self, global_position + Vector3.UP, -7.0, 25.0)
	engine_on = can_run()


func _on_empty() -> void:
	var hud := Hud.find(self)
	if hud:
		hud.announce("Out of fuel! It will come down by itself. Look for an open spot.")


func _on_leave() -> void:
	Sounds.play("car_door", self, global_position + Vector3.UP, -5.0, 25.0)
	engine_on = false
	wish = Vector3.ZERO


func _look_down() -> Dictionary:
	var from := global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0, CityBuilder.LAYER_WORLD, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)
