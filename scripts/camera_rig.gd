class_name CameraRig
extends Node3D
## A third-person camera that follows the player and never goes through walls.
##
## The rig sits at the player's head. Every frame it pushes an invisible ball
## backwards from the head. Where the ball hits something, the camera stops.

@export var target: CharacterBody3D
@export var distance := 3.1            ## Meters behind the player, when there is room.
@export var head_height := 1.55        ## Meters above the player's feet.
@export var mouse_sensitivity := 0.0025 ## Radians turned per pixel of mouse movement.
@export var return_speed := 6.0        ## How quickly it moves back out after a wall.
@export_range(-89, 0) var lowest_angle := -70.0 ## Looking down, in degrees.
@export_range(0, 89) var highest_angle := 50.0  ## Looking up, in degrees.

## Size of the invisible ball. It must be larger than the camera's near plane,
## or the corners of the screen could peek through a wall.
const BALL_RADIUS := 0.2
## Closer than this, the player's own body would fill the screen, so hide it.
const HIDE_BODY_DISTANCE := 0.7
## At this speed, in meters per second, the view is at its widest and furthest back.
const FAST := 45.0
const WIDER := 15.0            ## Degrees.

## Seeing through the player's own eyes. Handy in small rooms.
var first_person := false

var yaw := 0.0                 ## Left/right angle, in radians.
var pitch := deg_to_rad(-15.0) ## Up/down angle, in radians.

var _current_distance := 0.0
var _shake := 0.0
var _lower := 0.0              ## Meters, while you crouch.
var _lower_goal := 0.0
var _step := 0.0               ## Meters the view still has to go up after a step.
var _vehicle: Vehicle
var _since_mouse := INF
var _vehicle_facing := 0.0
var _rush := 0.0               ## 0 standing still, 1 very fast. Changes smoothly.
var _pull := 0.0               ## How much you are pressed into the seat now.
var _vehicle_speed := 0.0
var _head_is_hidden := false
var _body_is_hidden := false
var _query := PhysicsShapeQueryParameters3D.new()

@onready var _camera: Camera3D = $Camera3D
@onready var _usual_fov := _camera.fov
@onready var _body_model: Node3D = target.get_node("Model")


func _ready() -> void:
	# The rig positions itself, so it ignores its parent's movement.
	top_level = true
	_current_distance = distance

	var ball := SphereShape3D.new()
	ball.radius = BALL_RADIUS
	_query.shape = ball
	_camera.cull_mask &= ~Mirror.ONLY_MIRRORS
	_query.exclude = [target.get_rid()]
	# Layer 1 is the solid world. Layer 2, the map's invisible edge, is left out.
	_query.collision_mask = 1

	if not Handheld.is_on():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative * mouse_sensitivity)
	elif event.is_action_pressed("toggle_view"):
		first_person = not first_person
	elif event.is_action_pressed("ui_cancel"):
		# Esc gives the mouse pointer back.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not Handheld.is_on():
		# Clicking the window takes it again.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Turns the view. The mouse and a finger both end up here. In radians.
func look(turn: Vector2) -> void:
	_since_mouse = 0.0
	yaw = wrapf(yaw - turn.x, -PI, PI)
	pitch = clampf(pitch - turn.y, deg_to_rad(lowest_angle), deg_to_rad(highest_angle))


## Moves back to see the whole car, and swings around behind it by itself.
func follow_vehicle(vehicle: Vehicle) -> void:
	_vehicle = vehicle
	_query.exclude = [target.get_rid(), vehicle.get_rid()] if vehicle else [target.get_rid()]
	if vehicle:
		_vehicle_facing = vehicle.global_rotation.y
		if first_person:
			yaw = atan2(-vehicle.get_front().x, -vehicle.get_front().z)
			pitch = deg_to_rad(-6.0)


## Something hit hard, close by. "strength" is about how far the view jumps, in meters.
func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func lower(meters: float) -> void:
	_lower_goal = meters


## The player was lifted onto a step. The view follows gently instead of jumping.
func soften(meters: float) -> void:
	_step = clampf(_step + meters, 0.0, 0.5)


func _swing_behind(delta: float) -> void:
	_since_mouse += delta
	var speed := _vehicle.get_forward_speed()
	if _since_mouse < 0.9 or absf(speed) < 1.5 or not _vehicle.camera_swings:
		return
	var front := _vehicle.get_front() * signf(speed + 3.0) # Look back only when really reversing.
	var blend := 1.0 - exp(-lerpf(2.6, 5.5, clampf(absf(speed) / 20.0, 0.0, 1.0)) * delta)
	# Drivers look into the corner, not straight over the hood.
	var ahead := clampf(_vehicle.angular_velocity.y * 0.16, -0.20, 0.20) if speed > 3.0 else 0.0
	yaw = lerp_angle(yaw, atan2(-front.x, -front.z) + ahead, blend)
	pitch = lerpf(pitch, deg_to_rad(-6.0 if first_person else -12.0), blend * 0.5)


## Speed you can feel: a wider view, a bit more distance, and the car runs ahead of the
## camera for a moment when you step on the gas.
func _feel_speed(delta: float) -> void:
	var speed := 0.0
	if _vehicle and _vehicle.is_driven():
		speed = absf(_vehicle.get_forward_speed())
	var change := (speed - _vehicle_speed) / maxf(delta, 0.001)
	_vehicle_speed = speed
	_pull = lerpf(_pull, clampf(change / 10.0, -1.0, 1.0), 1.0 - exp(-3.0 * delta))
	_rush = lerpf(_rush, clampf(speed / FAST, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	if _vehicle == null and _rush < 0.005:
		_rush = 0.0
	_camera.fov = _usual_fov + WIDER * _rush * (0.5 if first_person else 1.0)


## Through the driver's eyes. The view turns and tilts together with the vehicle.
func _look_from_seat(delta: float) -> void:
	var place := _vehicle.get_global_transform_interpolated()
	var facing := place.basis.get_euler().y
	yaw = wrapf(yaw + angle_difference(_vehicle_facing, facing), -PI, PI)
	_vehicle_facing = facing
	_swing_behind(delta)
	var seat := _vehicle.get_seat_place()
	# The smoothed vehicle, and where the eyes are inside it.
	var eye := _vehicle.global_transform.affine_inverse() * (seat * Vector3(_vehicle.eyes.x, _vehicle.eyes.y, -_vehicle.eyes.z))
	global_position = place * eye
	var tilt := Quaternion(Vector3.UP, place.basis.y.normalized())
	global_basis = Basis(tilt) * Basis.from_euler(Vector3(pitch, yaw, 0.0))
	_camera.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake
	_shake = move_toward(_shake, 0.0, delta * 0.35)
	_current_distance = 0.0


## You see your own arms and legs, but not the inside of your own head.
func _hide_head(hidden: bool) -> void:
	if hidden != _head_is_hidden:
		_head_is_hidden = hidden
		(_body_model as CharacterModel).hands.hide_head = hidden


## Runs once per drawn frame, so turning feels as smooth as your screen allows.
func _process(delta: float) -> void:
	# The "interpolated" position is the smoothed one that is drawn on screen.
	_feel_speed(delta)
	var is_driving := _vehicle != null and first_person and _vehicle.is_driven()
	_hide_head(is_driving)
	if is_driving:
		_look_from_seat(delta)
		_show_body(true)
		return
	var feet := target.get_global_transform_interpolated().origin
	_lower = lerpf(_lower, _lower_goal, 1.0 - exp(-10.0 * delta))
	var height := head_height - _lower
	if _vehicle:
		_swing_behind(delta)
		height = _vehicle.eye_height if first_person else _vehicle.camera_height
	_step *= exp(-12.0 * delta)
	global_position = feet + Vector3.UP * (height - _step)
	global_rotation = Vector3(pitch, yaw, 0.0)

	var free_distance := 0.0 if first_person else _find_free_distance()
	if free_distance < _current_distance:
		# A wall is in the way: move in at once, or we would see through it.
		_current_distance = free_distance
	else:
		# The way is clear: ease back out gently.
		var blend := 1.0 - exp(-return_speed * delta)
		_current_distance = lerpf(_current_distance, free_distance, blend)

	_shake = move_toward(_shake, 0.0, delta * 0.35)
	var wobble := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake
	_camera.position = Vector3(0.0, 0.0, _current_distance) + wobble
	_show_body(_current_distance > HIDE_BODY_DISTANCE)


func _show_body(shown: bool) -> void:
	if shown == _body_is_hidden:
		_body_is_hidden = not shown
		(_body_model as CharacterModel).show_only_in_mirrors(not shown)


## How far back the camera can go before the ball touches something.
func _find_free_distance() -> float:
	_query.transform = Transform3D(Basis.IDENTITY, global_position)
	var wanted := _vehicle.camera_distance + _rush * 0.9 + _pull * 0.5 if _vehicle else distance
	_query.motion = global_basis.z * wanted
	# Returns the safe part of the motion, from 0 (blocked) to 1 (all clear).
	var result := get_world_3d().direct_space_state.cast_motion(_query)
	return wanted * result[0]
