extends Node3D
## Measures how every car and bike drives, on an empty flat field without the city.
## Use it after changing car.gd or bike.gd: it prints what a driver would feel.
##
##   godot --headless --fixed-fps 60 res://tests/drive_test.tscn
##   godot --headless --fixed-fps 60 res://tests/drive_test.tscn -- supercar motorcycle

const MPH := 2.237

var _failures := 0
var _player: Player
var _vehicle: Vehicle


func _ready() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	add_child(_player)
	await _wait(0.3)
	var wanted := Array(OS.get_cmdline_user_args())
	for type: String in CarShape.get_type_names() + ["motorcycle", "bicycle"]:
		if wanted.is_empty() or type in wanted:
			await _measure(type)
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _measure(type: String) -> void:
	var is_bike := Bike.TYPES.has(type)
	if is_bike:
		var bike := Bike.new()
		bike.setup(type, Color.RED)
		_vehicle = bike
	else:
		var car := Car.new()
		car.setup(Color.RED, type)
		_vehicle = car
	_vehicle.position.y = 0.1
	add_child(_vehicle)
	await _wait(0.5)
	_vehicle.enter(_player)
	await _wait(2.0)
	var limit: float = Bike.TYPES[type].top_speed if is_bike else (_vehicle as Car).top_speed
	var cruise := minf(limit * 0.75, 20.0)

	# Straight ahead, with full gas.
	Input.action_press("move_forward")
	var time := 0.0
	var until_cruise := -1.0
	var until_60 := -1.0
	while time < 24.0:
		await get_tree().physics_frame
		time += 1.0 / 60.0
		if _vehicle.position.z > 800.0: # Even an endless floor ends somewhere.
			_vehicle.position.z -= 800.0
		if OS.has_environment("SHOW") and roundi(time * 60.0) % 60 == 0:
			var car := _vehicle as Car
			print("   %4.1f s %5.1f m/s, %.2f m high, %d wheels down, tilt %s yaw %.3f" % [time, _speed(), _vehicle.position.y, car._count_wheels_down() if car else 4, _vehicle.global_rotation_degrees, _vehicle.angular_velocity.y])
		if until_cruise < 0.0 and _speed() > cruise:
			until_cruise = time
		if until_60 < 0.0 and _speed() * MPH > 60.0:
			until_60 = time
	var fastest := _speed()
	var drift := rad_to_deg(Vector3.BACK.angle_to(_vehicle.get_front()))
	Input.action_release("move_forward")

	# Brake from cruising speed.
	await _reach(cruise)
	var from := _vehicle.global_position
	Input.action_press("move_back")
	time = 0.0
	while _speed() > 0.5 and time < 8.0:
		await get_tree().physics_frame
		time += 1.0 / 60.0
	Input.action_release("move_back")
	var brake_way := _vehicle.global_position.distance_to(from)

	# A sharp corner at cruising speed: how quickly does it answer, and does it let go again?
	await _reach(cruise)
	Input.action_press("move_left")
	Input.action_press("move_forward")
	var answer := -1.0
	var upright := 1.0
	var most_side := 0.0
	var spins: Array[float] = []
	time = 0.0
	while time < 2.5:
		await get_tree().physics_frame
		time += 1.0 / 60.0
		spins.append(_vehicle.angular_velocity.y * _speed()) # The pull to the side.
		upright = minf(upright, _vehicle.global_basis.y.y)
		most_side = maxf(most_side, rad_to_deg(absf(atan2(_vehicle.linear_velocity.dot(_vehicle.global_basis.x), _speed()))))
	var steady := 0.0
	for i in 60:
		steady += spins[-1 - i] / 60.0
	var peak: float = spins.max()
	for i in spins.size():
		if spins[i] > steady * 0.8:
			answer = i / 60.0
			break
	var pull := steady / 9.8
	var corner := _speed()
	Input.action_release("move_left")
	Input.action_release("move_forward")
	var settle := 0.0
	while absf(_vehicle.angular_velocity.y) > 0.05 and settle < 3.0:
		await get_tree().physics_frame
		settle += 1.0 / 60.0

	# A slow corner, like at a crossing.
	await _reach(5.0)
	Input.action_press("move_left")
	await _wait(1.2)
	var circle := _speed() / maxf(_vehicle.angular_velocity.y, 0.001)
	Input.action_release("move_left")

	# The handbrake in a corner.
	await _reach(cruise)
	Input.action_press("move_left")
	await _wait(0.3)
	Input.action_press("jump")
	var facing := _vehicle.get_front()
	var slide := 0.0
	for i in 72:
		await get_tree().physics_frame
		if _vehicle.linear_velocity.length() > 2.0:
			slide = maxf(slide, rad_to_deg(absf(atan2(_vehicle.linear_velocity.dot(_vehicle.global_basis.x), _speed()))))
		upright = minf(upright, _vehicle.global_basis.y.y)
	var turned := rad_to_deg(facing.angle_to(_vehicle.get_front()))
	Input.action_release("move_left")
	await _wait(1.5)
	Input.action_release("jump")

	print("%-10s  top %3.0f mph  0-60 %4.1f s  brake from %2.0f m/s in %4.1f m | corner %2.0f m/s: answers in %.2f s, overshoot %.2f, %.2f g, drifts %4.1f deg, settles %.2f s | slow circle %4.1f m | handbrake turns %3.0f, slides %2.0f | upright %.2f" % [
		type, fastest * MPH, until_60, cruise, brake_way, corner, answer, peak / maxf(steady, 0.01), pull, most_side, settle, circle, turned, slide, upright])
	_check(type + " reaches its speed", fastest > limit * 0.85 and fastest < limit * 1.1, fastest)
	_check(type + " speeds up in a sane time", until_cruise > 1.2 and until_cruise < 9.5, until_cruise)
	_check(type + " goes straight", drift < 1.0, drift)
	_check(type + " stops in time", brake_way > cruise * cruise / 30.0 and brake_way < cruise * cruise / 9.0, brake_way)
	_check(type + " answers the wheel", answer > 0.05 and answer < 0.5, answer)
	_check(type + " doesn't swing past", peak < steady * 1.45, peak / steady)
	_check(type + " lets go of the corner", settle < 0.9, settle)
	_check(type + " doesn't drift by itself", most_side < 12.0, most_side)
	_check(type + " turns at a crossing", circle > 2.0 and circle < 8.5, circle)
	_check(type + " stays upright", upright > 0.94, upright)
	_vehicle.driver = null
	_player.vehicle = null
	_vehicle.free()


## Brings it to a speed, pointing straight ahead, as if it had driven there.
func _reach(speed: float) -> void:
	_vehicle.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, _vehicle.global_position.y, 0))
	_vehicle.angular_velocity = Vector3.ZERO
	_vehicle.linear_velocity = Vector3.BACK * speed
	Input.action_press("move_forward", 0.3)
	await _wait(0.6)
	_vehicle.linear_velocity = _vehicle.get_front() * speed
	Input.action_release("move_forward")


func _speed() -> float:
	return _vehicle.get_forward_speed()


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, is_good: bool, value: Variant = "") -> void:
	if not is_good:
		_failures += 1
		print("  FAILED  %s: %s" % [what, value])
