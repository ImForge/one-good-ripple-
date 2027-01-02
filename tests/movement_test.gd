extends Node
## Plays milestone 1 by itself and checks the numbers in the design doc.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/movement_test.tscn

const LEVEL := preload("res://scenes/test_level.tscn")
const ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right", "run", "jump",
]

var _failures := 0
var _player: Player
var _rig: CameraRig


func _ready() -> void:
	var level := LEVEL.instantiate()
	add_child(level)
	_player = level.get_node("Player")
	_rig = _player.get_node("CameraRig")
	await _wait(0.5)

	await _test_speeds()
	await _test_jump()
	await _test_jump_forgiveness()
	await _test_boxes()
	await _test_steps()
	await _test_bench()
	await _test_wedged()
	await _test_ramp()
	await _test_camera_relative()
	await _test_mouse_look()
	await _test_respawn()
	await _test_camera_never_in_wall()
	await _test_camera_while_running()

	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_speeds() -> void:
	await _place(Vector3(0, 0, 4))
	Input.action_press("move_forward")
	await _wait(1.0)
	_check("walk speed is 1.8 m/s", absf(_player.get_ground_speed() - 1.8) < 0.05, _player.get_ground_speed())
	Input.action_press("run")
	await _wait(1.0)
	_check("run speed is 6 m/s", absf(_player.get_ground_speed() - 6.0) < 0.05, _player.get_ground_speed())
	Input.action_press("move_right")
	await _wait(0.5)
	_check("diagonal is not faster", _player.get_ground_speed() < 6.05, _player.get_ground_speed())
	_release_all()
	await _wait(0.3)
	_check("stops when keys are released", _player.get_ground_speed() < 0.01, _player.get_ground_speed())


func _test_jump() -> void:
	await _place(Vector3(0, 0, 4))
	Input.action_press("jump")
	var peak := 0.0
	var landings := 0
	var was_on_floor := true
	for i in 120:
		await get_tree().physics_frame
		peak = maxf(peak, _player.global_position.y)
		if _player.is_on_floor() and not was_on_floor:
			landings += 1
		was_on_floor = _player.is_on_floor()
	_release_all()
	_check("jump is about 1 m high", absf(peak - 1.0) < 0.1, peak)
	_check("holding Space gives one jump", landings == 1, landings)


func _test_jump_forgiveness() -> void:
	# Walk off the edge of the 1.5 m box, then press jump slightly late.
	await _place(Vector3(-5, 1.5, -10))
	Input.action_press("move_left")
	while _player.is_on_floor():
		await get_tree().physics_frame
	await _wait(0.05)
	Input.action_press("jump")
	await _wait(0.06)
	_check("a slightly late jump still works", _player.velocity.y > 0.0, _player.velocity.y)
	_release_all()


func _test_boxes() -> void:
	_check("0.9 m box can be jumped on", await _jump_forward_from(Vector3(-5, 0, -4.9)) > 0.85, "")
	_check("1.5 m box cannot", await _jump_forward_from(Vector3(-5, 0, -8.5)) < 0.1, "")
	await _place(Vector3(-5, 0, -1.5))
	Input.action_press("move_forward")
	await _wait(3.0)
	_check("a box blocks walking", _player.global_position.z > -2.8, _player.global_position.z)
	_release_all()


## Runs forward at a box, jumps, and returns the height we end up at.
func _jump_forward_from(start: Vector3) -> float:
	await _place(start)
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _wait(0.85)
	_release_all()
	await _wait(0.6)
	return _player.global_position.y


## Curbs and stairs are climbed by walking. Anything higher still needs a jump.
func _test_steps() -> void:
	for height: float in [0.12, 0.20, 0.34, 0.45]:
		var step := _add_box(Vector3(6.0, height, 2.0), Vector3(0, height / 2.0, 1.0))
		await _place(Vector3(0, 0, 4))
		Input.action_press("move_forward")
		await _wait(1.6)
		_release_all()
		var climbed := _player.global_position.y > height - 0.06
		_check("a step of %.2f m %s" % [height, "is climbed" if height < 0.4 else "is too high"], climbed == (height < 0.4), _player.global_position.y)
		step.free()
	var stairs: Array[Node] = []
	for i in 6:
		stairs.append(_add_box(Vector3(3.0, 0.18 * (i + 1), 0.28), Vector3(0, 0.09 * (i + 1), 2.0 - i * 0.28)))
	await _place(Vector3(0, 0, 4))
	Input.action_press("move_forward")
	var highest := 0.0
	for i in 110:
		await get_tree().physics_frame
		highest = maxf(highest, _player.global_position.y)
	_release_all()
	_check("stairs are climbed", highest > 1.0, highest)
	for stair in stairs:
		stair.free()


## Straight into a bench, and you step around it. Straight into a wall, and you stop.
func _test_bench() -> void:
	var bench := _add_box(Vector3(1.8, 0.9, 0.5), Vector3(0, 0.45, 2.0))
	for speed: String in ["move_forward", "run"]:
		await _place(Vector3(0, 0, 4))
		Input.action_press("move_forward")
		Input.action_press(speed)
		await _wait(3.0)
		_release_all()
		_check("a bench is walked around (%s)" % speed, _player.global_position.z < 1.4, _player.global_position)
	bench.free()
	var wall := _add_box(Vector3(8.0, 2.0, 0.5), Vector3(0, 1.0, 2.0))
	await _place(Vector3(0, 0, 4))
	Input.action_press("move_forward")
	await _wait(3.0)
	_release_all()
	_check("a wall is not", _player.global_position.z > 2.4 and absf(_player.global_position.x) < 0.2, _player.global_position)
	wall.free()


## Boxes on all sides, too close to move. Nobody has to restart the game for that.
func _test_wedged() -> void:
	var boxes: Array[Node] = []
	for i in 4:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 4.0)
		boxes.append(_add_box(Vector3(0.9, 0.9, 0.9), Vector3(0, 0.45, 4.0) + way * 0.78))
	await _place(Vector3(0, 0, 4))
	Input.action_press("move_forward")
	await _wait(1.5)
	_release_all()
	_check("wedged between things, you get out", _player.global_position.distance_to(Vector3(0, 0, 4)) > 1.0, _player.global_position)
	for box in boxes:
		box.free()


func _add_box(size: Vector3, where: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.position = where
	add_child(body)
	return body


func _test_ramp() -> void:
	await _place(Vector3(5, 0, -5))
	Input.action_press("move_forward")
	Input.action_press("run")
	await _wait(1.9)
	_release_all()
	await _wait(0.5)
	_check("the ramp leads onto the platform", _player.global_position.y > 2.6, _player.global_position)


func _test_camera_relative() -> void:
	await _place(Vector3(0, 0, 4))
	_rig.yaw = PI / 2.0
	Input.action_press("move_forward")
	await _wait(1.0)
	_check("forward follows the camera", _player.velocity.x < -1.7 and absf(_player.velocity.z) < 0.1, _player.velocity)
	_release_all()
	_rig.yaw = 0.0


func _test_mouse_look() -> void:
	# There is no real mouse in a headless run, so call the handler directly.
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		print("skip  mouse look (this display cannot capture a mouse)")
		return
	_rig.yaw = 0.0
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100, 5000)
	_rig._unhandled_input(motion)
	_check("moving the mouse right turns right", _rig.yaw < -0.2, _rig.yaw)
	_check("looking down stops at the limit", is_equal_approx(_rig.pitch, deg_to_rad(-70)), rad_to_deg(_rig.pitch))
	_rig.yaw = 0.0
	_rig.pitch = deg_to_rad(-15)


func _test_respawn() -> void:
	await _place(Vector3(0, -9, 80))
	await _wait(1.0)
	_check("falling off returns you to the start", _player.global_position.distance_to(Vector3(0, 0, 4)) < 0.2, _player.global_position)


## Stands in awkward places and spins the camera through every angle.
func _test_camera_never_in_wall() -> void:
	var places: Array[Vector3] = [
		Vector3(13.2, 0, 0), Vector3(12.55, 0, -5.6), Vector3(13.85, 0, -5.6),
		Vector3(-14, 0, 6), Vector3(-16.35, 0, 3.5), Vector3(-11.65, 0, 8.5),
		Vector3(-14, 0, 9), Vector3(-5, 0, -8.6), Vector3(5, 0, -5.8), Vector3(5, 2.74, -16),
	]
	var checked := 0
	var bad := 0
	for place in places:
		await _place(place)
		for pitch_degrees: float in [-70.0, -35.0, 0.0, 30.0, 50.0]:
			for step in 24:
				_rig.pitch = deg_to_rad(pitch_degrees)
				_rig.yaw = TAU * step / 24.0
				await get_tree().process_frame
				await get_tree().process_frame
				checked += 1
				if _camera_is_blocked():
					bad += 1
	_check("camera is never in or behind a wall", bad == 0, "%d bad of %d views" % [bad, checked])


## Runs into the alley and room walls while the camera keeps turning.
func _test_camera_while_running() -> void:
	var checked := 0
	var bad := 0
	for place: Vector3 in [Vector3(13.2, 0, 5), Vector3(-14, 0, 7)]:
		await _place(place)
		Input.action_press("move_forward")
		Input.action_press("run")
		for i in 360:
			_rig.yaw += 0.05
			_rig.pitch = sin(i * 0.03) * 0.8
			await get_tree().process_frame
			if i % 45 == 0:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			checked += 1
			if _camera_is_blocked():
				bad += 1
		_release_all()
	_check("camera stays clear while running and jumping", bad == 0, "%d bad of %d frames" % [bad, checked])


func _camera_is_blocked() -> bool:
	var space := _player.get_world_3d().direct_space_state
	var camera_position := (_rig.get_node("Camera3D") as Camera3D).global_position

	var ball := SphereShape3D.new()
	ball.radius = 0.1
	var overlap := PhysicsShapeQueryParameters3D.new()
	overlap.shape = ball
	overlap.transform.origin = camera_position
	overlap.exclude = [_player.get_rid()]
	if not space.intersect_shape(overlap, 1).is_empty():
		return true

	var ray := PhysicsRayQueryParameters3D.create(_rig.global_position, camera_position)
	ray.exclude = [_player.get_rid()]
	return not space.intersect_ray(ray).is_empty()


func _place(where: Vector3) -> void:
	_release_all()
	_player.global_position = where
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_rig.yaw = 0.0
	_rig.pitch = deg_to_rad(-15)
	await _wait(0.3)


func _release_all() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, measured: Variant) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, measured])
	if not passed:
		_failures += 1
