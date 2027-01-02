class_name Player
extends CharacterBody3D
## Moves the player: walking, running, jumping and falling.
##
## This script only decides where the body goes. The camera lives in
## camera_rig.gd and the animations live in character_model.gd.

## All @export values can be changed in the Inspector while the game runs.
@export_group("Speed")
@export var walk_speed := 1.8          ## Meters per second.
@export var run_speed := 6.0           ## Meters per second, while Shift is held.
@export var ground_acceleration := 15.0 ## How quickly we get going. A body has weight.
@export var braking := 24.0             ## How quickly we stop or turn around.
@export var air_acceleration := 8.0    ## Lower, so you can only steer a little in the air.
@export var turn_speed := 10.0         ## How quickly the body turns to face its direction.

@export_range(0.0, 1.0) var water_speed := 0.6 ## Wading is slower than walking.
@export var push_strength := 1.2       ## How hard you shove loose things.

@export_group("Jump")
@export var jump_height := 1.0         ## Meters.
@export var rise_gravity := 20.0       ## Gravity while going up.
@export var fall_gravity := 28.0       ## Stronger going down, so jumps don't feel floaty.
## You can still jump this many seconds after walking off an edge.
@export var coyote_time := 0.1
## Pressing jump this many seconds before landing still counts.
@export var jump_buffer_time := 0.1

@export_group("Start")
## Which way to face at the start, in degrees: 0 is north, 90 is east.
@export_range(0, 360) var start_direction := 0.0

## Fall below this height and you go back to the start.
const FALL_LIMIT := -10.0

## Set by the fountain and by interiors.gd. They change how your steps sound.
var in_water := false
var is_indoors := false
## The car or helicopter you are in, or null when you are on foot.
var vehicle: Vehicle

## The machine or seat you are using, or null.
var station: Station
## The basketball game you play in, or null.
var game: HoopGame

## After getting out of something, we are moved first and made solid a moment later.
## The other way around, our body would sweep through the vehicle and kick it away.
var _frames_to_solid := 0

## Down on the ground, or getting back up. You can't do anything then.
var is_down := false
var is_crouching := false
## Set while you carry someone or something heavy. 1 is no burden at all.
var burden := 1.0

## Money and pockets.
var wallet := Wallet.new()
## The clothes you own, and your suitcase.
var wardrobe := Wardrobe.new()
## Seconds of extra speed left from coffee or chocolate.
var energy := 0.0

## Curbs, doorsteps and stairs up to this high are climbed by walking, in meters.
const STEP_HEIGHT := 0.36
## How far in front of the body we look for a step.
const STEP_AHEAD := 0.09

## Something narrower than this to each side is walked around, like a bench or a tree.
const DETOURS: Array[float] = [0.35, 0.7, 1.0, 1.25]
const DETOUR_AFTER := 0.2      ## Seconds of pushing against it before we go around.

var _stuck_for := 0.0
var _pushing_for := 0.0
var _detour := Vector3.ZERO    ## The way around something, or zero.
var _detour_left := 0.0
var _model_drop := 0.0         ## The model is still this far below after a step.
var _lean := Vector2.ZERO
var _velocity_before := Vector3.ZERO
var _performing := ""          ## A movement like dancing, until you walk away.
var _perform_left := 0.0

var _time_since_ground := 0.0
var _time_since_jump_press := INF
var _start_transform: Transform3D

@onready var _camera_rig: CameraRig = $CameraRig
@onready var _model: CharacterModel = $Model
@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var fighter: Fighter = $Fighter
@onready var pockets: Pockets = $Pockets


func _ready() -> void:
	add_to_group("player")
	_start_transform = global_transform
	# Godot counts angles the other way around from a compass.
	_camera_rig.yaw = -deg_to_rad(start_direction)
	_model.rotation.y = _camera_rig.yaw
	_model.stepped.connect(_play_step)
	add_child(wardrobe)


## Runs 60 times a second. "delta" is the time since the last run, in seconds.
func _physics_process(delta: float) -> void:
	# A scene in the street can end and take its chair along while you sit on it.
	if _shape.disabled and not is_instance_valid(station) and vehicle == null and _frames_to_solid == 0:
		leave_station(global_position + Vector3.UP * 0.05, _model.rotation.y)
	if vehicle or station:
		return # The vehicle or the machine moves us.
	if _frames_to_solid > 0:
		_frames_to_solid -= 1
		if _frames_to_solid > 0:
			return
		_shape.disabled = false
	_update_jump_timers(delta)
	_apply_gravity(delta)
	if not is_down:
		_try_jump()
		_update_crouch()
	_apply_walking(delta)
	_lean_into_it(delta)

	# Moves the body by "velocity" and slides along anything it hits.
	var was_in_air := not is_on_floor()
	var fall_speed := -velocity.y
	var speed_before := get_ground_speed()
	_climb_step(delta)
	var place_before := global_position
	move_and_slide()
	_get_unstuck(global_position - place_before, delta)
	_find_detour(global_position - place_before, delta)
	_push_things(speed_before)
	if was_in_air and is_on_floor() and fall_speed > 2.0:
		_play_step(2.0)
		_camera_rig.shake(clampf(fall_speed * 0.004, 0.0, 0.08))

	_perform_left -= delta
	if _perform_left > 0.0 and is_on_floor() and get_ground_speed() < 0.3:
		_model.show_move(_performing)
	elif not is_down:
		_perform_left = 0.0
		_model.is_sneaking = is_crouching
		if fighter.is_guarding() and is_on_floor():
			var way := velocity.rotated(Vector3.UP, -_camera_rig.yaw)
			_model.animate_guard(Vector2(way.x, way.z), delta)
		else:
			_model.drop_guard(delta)
			_model.animate(get_ground_speed(), is_on_floor(), delta)

	if global_position.y < FALL_LIMIT:
		respawn()


## The round bottom of our body only rolls over very low edges. So when something low is
## in the way, we look how high it is, and if there is room we stand on top of it.
func _climb_step(delta: float) -> void:
	_model_drop *= exp(-14.0 * delta)
	_model.position.y = -_model_drop
	var way := Vector3(velocity.x, 0.0, velocity.z)
	if not is_on_floor() or is_down or velocity.y > 0.01 or way.length() < 0.3:
		return
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, way * delta + way.normalized() * 0.02, hit):
		return
	var into := -hit.get_normal()
	if into.y < -cos(floor_max_angle):
		return # A slope. We can simply walk up.
	into.y = 0.0
	into = into.normalized()
	if into.dot(way.normalized()) < 0.3:
		return # We only brush along it.
	var from := global_position + into * ((_shape.shape as CapsuleShape3D).radius + 0.06) + Vector3.UP * (STEP_HEIGHT + 0.02)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * STEP_HEIGHT, CityBuilder.LAYER_WORLD, [get_rid()])
	var top := get_world_3d().direct_space_state.intersect_ray(query)
	if top.is_empty() or top.normal.y < 0.8:
		return
	var rise: float = top.position.y - global_position.y + 0.02
	var ahead := into * maxf(way.length() * delta, STEP_AHEAD)
	if test_move(global_transform, Vector3.UP * rise) or test_move(global_transform.translated(Vector3.UP * rise), ahead):
		return
	global_position += Vector3.UP * rise + ahead
	_model_drop = minf(_model_drop + rise, STEP_HEIGHT)
	_model.position.y = -_model_drop
	_camera_rig.soften(rise)


## Walk straight into a bench, and a real person would step around it without thinking.
## So do we, when there is room to pass it. In front of a wall there is none.
func _find_detour(moved: Vector3, delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var way := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _camera_rig.yaw)
	if _detour != Vector3.ZERO:
		_detour_left -= delta
		_pushing_for = 0.0
		# Done as soon as the way is clear again.
		if _detour_left <= 0.0 or input.length() < 0.5 or not test_move(global_transform, way.normalized() * 0.5):
			_detour = Vector3.ZERO
		return
	if input.length() < 0.5 or is_down or fighter.is_guarding() or fighter.is_striking() or not is_on_floor() \
			or moved.dot(way.normalized()) > walk_speed * 0.35 * delta:
		_pushing_for = 0.0
		return
	_pushing_for += delta
	if _pushing_for < DETOUR_AFTER:
		return
	way = way.normalized()
	var side := way.cross(Vector3.UP)
	for distance in DETOURS:
		for turn: float in [1.0, -1.0]:
			var step := side * turn * distance
			if not test_move(global_transform, step) and not test_move(global_transform.translated(step), way * 0.8):
				_detour = (step.normalized() + way * 0.15).normalized()
				_detour_left = distance / walk_speed + 0.3
				return
	_pushing_for = -0.3 # A wall. Look again in a moment.


## A safety net. If you want to go somewhere, but every way is blocked at once, you are
## wedged in between things, and we put you on the nearest free spot.
func _get_unstuck(moved: Vector3, delta: float) -> void:
	var wants := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.5
	if not wants or moved.length() > 0.2 * delta or is_down or fighter.is_striking():
		_stuck_for = 0.0
		return
	_stuck_for += delta
	if _stuck_for < 0.5:
		return
	_stuck_for = 0.0
	for i in 8:
		if not test_move(global_transform, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 0.25):
			return # Just a wall. You can walk away from it yourself.
	var spot := find_free_spot(2.5)
	if spot.is_finite():
		global_position = spot
		velocity = Vector3.ZERO
		reset_physics_interpolation()


## The nearest place where our whole body fits, standing on something.
func find_free_spot(reach: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = _shape.shape
	room.collision_mask = collision_mask & ~CityBuilder.LAYER_MAP_EDGE
	room.exclude = [get_rid()]
	var distance := 0.3
	while distance <= reach:
		for i in 12:
			var spot := global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * distance
			var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.0, spot + Vector3.DOWN * 0.8, CityBuilder.LAYER_WORLD, [get_rid()])
			var ground := space.intersect_ray(ray)
			if ground.is_empty() or ground.normal.y < 0.7:
				continue
			spot.y = ground.position.y + 0.03
			room.transform = Transform3D(Basis.IDENTITY, spot + _shape.position)
			if not space.intersect_shape(room, 1).is_empty():
				continue
			# Not through a wall.
			var sight := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, spot + Vector3.UP * 1.5, CityBuilder.LAYER_WORLD, [get_rid()])
			if space.intersect_ray(sight).is_empty():
				return spot
		distance += 0.3
	return Vector3.INF


## A body leans forward when it speeds up, back when it brakes, and into every turn.
func _lean_into_it(delta: float) -> void:
	var change := (velocity - _velocity_before) / delta
	_velocity_before = velocity
	var goal := Vector2.ZERO
	if is_on_floor() and not is_down and not _model.is_doing():
		change = change.limit_length(24.0).rotated(Vector3.UP, -_model.rotation.y)
		goal = Vector2(-change.z * 0.006, change.x * 0.010)
		goal.x += clampf((get_ground_speed() - 3.0) * 0.02, 0.0, 0.07)
	_lean = _lean.lerp(goal, 1.0 - exp(-8.0 * delta))
	_model.lean = _lean


## C makes you small. You only stand up again where there is room for your head.
func _update_crouch() -> void:
	var wants := Input.is_action_pressed("crouch") and burden == 1.0
	if wants == is_crouching:
		return
	if not wants and test_move(global_transform, Vector3.UP * 0.6):
		return
	is_crouching = wants
	var body := _shape.shape as CapsuleShape3D
	body.height = 1.2 if wants else 1.8
	_shape.position.y = body.height / 2.0
	_camera_rig.lower(0.45 if wants else 0.0)


## Dances, waves or claps, facing this way, until it is over or you walk away.
func perform(move: String, seconds: float, look_at := Vector3.INF) -> void:
	_performing = move
	_perform_left = seconds
	if look_at.is_finite():
		var offset := look_at - global_position
		_model.rotation.y = atan2(-offset.x, -offset.z)


func get_model() -> CharacterModel:
	return _model


## Muscles swell while you train, and slowly go back to normal over ten minutes.
func gain_pump(amount: float) -> void:
	_model.pump += amount


func _process(delta: float) -> void:
	energy = maxf(energy - delta, 0.0)
	if _model.pump > 0.0 and station == null:
		_model.pump -= delta / 600.0


## Horizontal speed only, so jumping and falling don't count.
func get_ground_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## The direction you are looking, without the up or down part.
func get_view_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _camera_rig.yaw)


## Boxes, bags and balls roll or slide away when you walk into them. We need the
## speed from before the hit, because the hit itself just stopped us.
func _push_things(speed: float) -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var thing := hit.get_collider() as RigidBody3D
		if thing == null:
			continue
		var direction := -hit.get_normal()
		direction.y = maxf(direction.y, 0.0)
		# Only push until it moves as fast as we do, or it would shoot away.
		var missing := speed * push_strength - thing.linear_velocity.dot(direction)
		if missing > 0.0:
			var where := hit.get_position() - thing.global_position
			thing.apply_impulse(direction * missing * minf(thing.mass, 12.0) * 0.8, where)


## Running is louder than walking.
func _play_step(extra := 0.0) -> void:
	var surface := "step_water" if in_water else "step_wood" if is_indoors else "step_snow" if Seasons.get_cover(self) > 0.4 else "step_pavement"
	var loudness := lerpf(-17.0, -10.0, clampf(get_ground_speed() / run_speed, 0.0, 1.0))
	Sounds.play(surface, self, global_position, loudness + extra, 20.0)


## Starts training or sits down. The station poses us until leave_station().
func use_station(new_station: Station) -> void:
	station = new_station
	velocity = Vector3.ZERO
	_shape.disabled = true
	_frames_to_solid = 0


func leave_station(where: Vector3, facing: float) -> void:
	station = null
	_frames_to_solid = 3
	global_position = where
	velocity = Vector3.ZERO
	_model.transform = Transform3D(Basis(Vector3.UP, facing), Vector3.ZERO)
	_model.show_move("idle")
	reset_physics_interpolation()


## Where your body is and which way it faces.
func get_body_place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _model.global_rotation.y), global_position)


## Starts getting in. The vehicle moves us from now on.
func board(new_vehicle: Vehicle) -> void:
	if fighter.carried:
		fighter.put_down()
	_model.stop_doing()
	_model.position = Vector3.ZERO
	_model_drop = 0.0
	is_crouching = false
	(_shape.shape as CapsuleShape3D).height = 1.8
	_shape.position.y = 0.9
	_camera_rig.lower(0.0)
	_model.lean = Vector2.ZERO
	vehicle = new_vehicle
	collision_layer = 0
	_shape.disabled = true
	_frames_to_solid = 0
	_model.rotation.y = 0.0
	_model.show_move("walk_busy", 0.8)
	_camera_rig.follow_vehicle(vehicle)


func start_sitting() -> void:
	_model.show_move("sit")


## In the seat, with our hands on the wheel.
func settle(_vehicle: Vehicle) -> void:
	_model.show_move("sit")
	for limb: String in vehicle.grips:
		var grip: Variant = vehicle.grips[limb]
		if grip is Array:
			hold(limb, grip[0], grip[1])
		else:
			hold(limb, vehicle, grip)


## Lets go of the wheel and stands up.
func unsettle() -> void:
	_model.hands.let_go()
	_model.hands.bend = 0.0
	_model.show_move("idle")


## Puts a hand or foot on something.
func hold(limb: String, thing: Node3D, where: Vector3) -> void:
	_model.hands.hold(limb, thing, where)


func bend_forward(angle: float) -> void:
	_model.hands.bend = angle


func step_out(where: Vector3, facing: float) -> void:
	vehicle = null
	collision_layer = 1
	_frames_to_solid = 3
	global_transform = Transform3D(Basis.IDENTITY, where)
	velocity = Vector3.ZERO
	_model.rotation.y = facing
	_model.hands.let_go()
	_model.hands.bend = 0.0
	_model.show_move("idle")
	_camera_rig.follow_vehicle(null)
	reset_physics_interpolation()


## Called by the vehicle, 60 times a second, to take us along.
func sit_at(place: Transform3D, speed: Vector3) -> void:
	global_transform = place
	velocity = speed


func respawn() -> void:
	global_transform = _start_transform
	velocity = Vector3.ZERO
	# Without this the body would visibly slide from the old place to the new one.
	reset_physics_interpolation()


func _update_jump_timers(delta: float) -> void:
	_time_since_ground = 0.0 if is_on_floor() else _time_since_ground + delta
	if Input.is_action_just_pressed("jump"):
		_time_since_jump_press = 0.0
	else:
		_time_since_jump_press += delta


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		var gravity := rise_gravity if velocity.y > 0.0 else fall_gravity
		velocity.y -= gravity * delta


func _try_jump() -> void:
	var wants_jump := _time_since_jump_press <= jump_buffer_time
	var can_jump := _time_since_ground <= coyote_time and burden == 1.0 and not fighter.is_striking()
	if wants_jump and can_jump:
		# School physics: v² = 2gh gives the launch speed for a chosen height.
		velocity.y = sqrt(2.0 * rise_gravity * jump_height)
		_model.jump(get_ground_speed())
		# Use both timers up, so one press gives exactly one jump.
		_time_since_jump_press = INF
		_time_since_ground = INF


func _apply_walking(delta: float) -> void:
	# x is left/right, y is forward/back. Diagonals are kept at length 1,
	# so walking diagonally is not faster.
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if is_down or fighter.is_striking():
		input = Vector2.ZERO

	# Turn the input by the camera's angle, so "forward" means "away from the camera".
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _camera_rig.yaw)

	if _detour != Vector3.ZERO and direction.length() > 0.1:
		direction = _detour * direction.length()

	var top_speed := run_speed if Input.is_action_pressed("run") else walk_speed
	if is_crouching:
		top_speed = 1.3
	elif fighter.is_guarding():
		top_speed = 1.4
	elif energy > 0.0 and top_speed == run_speed:
		top_speed *= 1.18
	top_speed *= burden
	if in_water:
		top_speed *= water_speed
	var target := direction * top_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var slows := target.length() < horizontal.length() - 0.1 or target.dot(horizontal) < 0.0
	var acceleration := air_acceleration if not is_on_floor() else braking if slows else ground_acceleration
	horizontal = horizontal.move_toward(target, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if direction.length() > 0.1 and not fighter.is_guarding():
		# In Godot, "forward" is -Z, which is why both values are negated.
		var target_angle := atan2(-direction.x, -direction.z)
		var blend := 1.0 - exp(-turn_speed * delta)
		_model.rotation.y = lerp_angle(_model.rotation.y, target_angle, blend)
