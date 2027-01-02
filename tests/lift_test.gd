extends Node
## Rides the lift in every building: calls it, steps in, presses the buttons, gets out
## on the top floor and on the roof, and comes back down.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/lift_test.tscn
## Add "-- 0 5" at the end to visit only the first five buildings.

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _player: Player
var _rig: CameraRig
var _interactor: Interactor
var _home: EnterableBuilding


func _ready() -> void:
	var scene := CITY.instantiate()
	for busy: String in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]: # Not needed here, and much faster without.
		scene.get_node(busy).free()
	add_child(scene)
	_player = scene.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_interactor = _player.get_node("Interactor")
	var homes := (scene.get_node("Neighborhood") as CityBuilder).enterable
	var first := 0
	var last := homes.size()
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() == 2:
		first = int(arguments[0])
		last = mini(int(arguments[1]), last)
	await _wait(0.3)
	for i in range(first, last):
		_home = homes[i]
		if not _home.has_lift():
			print("skip  building %d has no lift" % i)
			continue
		for number in _home.get_lift_places().size():
			var problem := await _ride(number)
			_check("building %d, lift %d, %d floors" % [i, number + 1, _home.floors], problem.is_empty(), problem if problem else "up to the roof and back")
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## Returns what went wrong, or nothing if all is well.
func _ride(number: int) -> String:
	_stand_in_hall(number, 0)
	for i in 50:
		await _wait(0.1)
		if _home.is_loaded:
			break
	if not _home.is_loaded:
		return "the inside did not load"
	var lift := _home.lifts[number]
	if await _walk(lift, -1.0):
		return "walked through the closed lift doors"
	_stand_in_hall(number, 0)
	await _wait(0.2)
	# Call it, and get in.
	_look_at(lift.to_global(Vector3(lift.door_wide / 2.0 + 0.2, 1.2, 0)))
	await _wait(0.1)
	if not _interactor.target is LiftLanding:
		return "no prompt at the lift doors"
	await _press("interact")
	if not await _until_open(lift, 0, 5.0):
		return "the doors did not open"
	if not await _walk(lift, -0.9):
		return "could not step in"
	# E shows a list of floors, unless you look at one of the buttons.
	_look_at(lift.to_global(Vector3(0, 1.5, -3.0)))
	await _wait(0.1)
	if not _interactor.target is LiftPanel:
		return "no prompt inside the lift"
	await _press("interact")
	var list := Hud.find(self).panel
	if not list.visible or list._lines.size() < _home.floors + 1:
		return "E did not show the floors"
	list.close()
	var top := _home.floors - 1
	for stop: int in [1, top, _home.floors, 0]:
		if stop == lift.at:
			continue
		_look_at(lift.panel.to_global(Vector3(lift.panel._spots[stop].x, lift.panel._spots[stop].y, 0.0)))
		await _wait(0.1)
		if lift.panel.find_aimed() != stop:
			return "looked at button %s but found %d" % [lift.names[stop], lift.panel.find_aimed()]
		await _press("interact")
		if not lift.wanted.has(stop):
			return "button %s does nothing" % lift.names[stop]
		if not await _until_open(lift, stop, 40.0):
			return "never arrived at %s, %s" % [lift.names[stop], _player.global_position]
		if absf(_height() - _home.floor_y(stop)) > 0.05:
			return "floor %s is at %.2f, not %.2f" % [lift.names[stop], _height(), _home.floor_y(stop)]
		# Out into the hall, where the floor must be level, and back in.
		if not await _walk(lift, 0.75):
			return "could not get out at %s" % lift.names[stop]
		await _wait(0.1)
		if absf(_height() - _home.floor_y(stop)) > 0.05:
			return "fell to %.2f outside the lift at %s" % [_height(), lift.names[stop]]
		if stop > 0:
			await _wait(6.5) # Let the doors close, and call it back.
			if lift.is_open_at(stop):
				return "the doors stayed open"
			_look_at(lift.to_global(Vector3(lift.door_wide / 2.0 + 0.2, 0, 0)))
			await _wait(0.1)
			await _press("interact")
			if not await _until_open(lift, stop, 5.0) or not await _walk(lift, -0.9):
				return "could not get back in at %s" % lift.names[stop]
	# Typing a number works too.
	if not await _until_open(lift, 0, 1.0):
		lift.call_to(0)
		await _until_open(lift, 0, 5.0)
	if not await _walk(lift, -0.9):
		return "could not get in again"
	var key := InputEventKey.new()
	key.physical_keycode = KEY_2
	key.pressed = true
	Input.parse_input_event(key)
	await _wait(1.0)
	if not lift.wanted.has(1):
		return "typing 2 does nothing"
	if not await _until_open(lift, 1, 40.0) or not await _walk(lift, 0.75):
		return "typing 2 did not bring us to floor 2"
	return ""


func _stand_in_hall(number: int, level: int) -> void:
	var place := _home.get_lift_places()[number]
	_player.global_position = _home.global_transform * (place * Vector3(0, _home.floor_y(level) - _home.floor_y(0) + 0.05, 0.75))
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


## Walks straight in (negative) or out of the lift, in meters from its doorway.
func _walk(lift: Lift, to: float) -> bool:
	var arrived := false
	Input.action_press("move_forward")
	for frame in 60 * 3:
		var here := lift.to_local(_player.global_position)
		if absf(here.z - to) < 0.12:
			arrived = true
			break
		_look_at(lift.to_global(Vector3(0, here.y + 1.5, to)))
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await _wait(0.15)
	return arrived


func _until_open(lift: Lift, stop: int, seconds: float) -> bool:
	for i in roundi(seconds * 60.0):
		if lift.is_open_at(stop) and lift._open >= 1.0:
			return true
		await get_tree().physics_frame
	return false


func _look_at(point: Vector3) -> void:
	var eye := _player.global_position + Vector3.UP * _rig.head_height
	var offset := (point - eye).normalized()
	_rig.yaw = atan2(-offset.x, -offset.z)
	_rig.pitch = asin(offset.y)


func _press(action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await _wait(0.1)


func _height() -> float:
	return (_home.global_transform.affine_inverse() * _player.global_position).y


func _wait(seconds: float) -> void:
	for frame in maxi(1, roundi(seconds * 60.0)):
		await get_tree().physics_frame


func _check(what: String, passed: bool, result: Variant) -> void:
	if not passed:
		_failures += 1
	print("%s  %s: %s" % ["ok  " if passed else "FAIL", what, result])
