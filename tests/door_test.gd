extends Node
## Plays the first minutes like somebody who knows nothing: follows the signs on the
## screen from the start to a yellow door, into the lift, and up. Then it knocks on a
## door that is only painted, and asks for the way.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/door_test.tscn

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _scene: Node
var _city: CityBuilder
var _player: Player
var _rig: CameraRig
var _interactor: Interactor
var _finder: WayFinder
var _hud: Hud


func _ready() -> void:
	_scene = CITY.instantiate()
	for busy: String in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]: # Not needed here, and much faster without.
		_scene.get_node(busy).free()
	add_child(_scene)
	_city = _scene.get_node("Neighborhood")
	_player = _scene.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_interactor = _player.get_node("Interactor")
	_finder = _scene.get_node("WayFinder")
	_hud = _scene.get_node("Hud")
	await _wait(0.3)
	await _test_first_ride()
	await _test_list()
	await _test_knocking()
	_test_entrances()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_first_ride() -> void:
	var goal := _finder.get_goal()
	_check("a sign shows the way from the start", not goal.is_empty(), goal)
	_check("the first lift is close", goal.spot.distance_to(_player.global_position) < 90.0, "%d m" % goal.spot.distance_to(_player.global_position))
	var home := _finder.target
	var seconds := await _follow(60.0, func() -> bool: return _finder.get_goal().is_empty())
	_check("following it leads to the door", seconds >= 0.0, "%.1f s" % seconds)
	_check("E opens that door", _interactor.target == home.front_door or _interactor.target == home.front_door.partner, _interactor.target.get_prompt() if _interactor.target else "no prompt")
	await _press("interact")
	await _wait(0.6)
	# Straight on through the doorway.
	var inside := home.global_transform * Vector3(home.to_local(WayFinder.get_door_spot(home)).x, 0.0, home.front - 0.9)
	await _walk_to(inside, 0.3, 4.0)
	await _wait(0.3)
	goal = _finder.get_goal()
	_check("inside, it points to the lift", goal.get("text", "") == "Lift", goal)
	seconds = await _follow(15.0, func() -> bool: return _interactor.target is LiftLanding)
	_check("following it leads to the call button", seconds >= 0.0, "%.1f s" % seconds)
	await _press("interact")
	var lift := _finder._find_lift()
	await _wait(1.2)
	await _walk_to(lift.to_global(Vector3(0.0, 0.0, 0.5)), 0.2, 4.0)
	await _walk_to(lift.to_global(Vector3(0.0, 0.0, -0.9)), 0.2, 4.0)
	_check("you can step in", lift.is_aboard(_player) and _interactor.target is LiftPanel, _interactor.target.get_prompt() if _interactor.target else "no prompt")
	await _press("interact")
	_check("E shows a list of floors", _hud.panel.visible)
	await _key(KEY_3)
	_check("3 chooses floor 3", lift.wanted.has(2), lift.wanted)
	for i in 60:
		await _wait(0.5)
		if lift.is_open_at(2):
			break
	await _wait(0.2)
	_check("the lift takes you there", absf(home.to_local(_player.global_position).y - home.floor_y(2)) < 0.1, home.to_local(_player.global_position).y)
	_check("and then the sign is gone", _finder.target == null)


func _test_list() -> void:
	await _key(KEY_N)
	_check("N asks where you want to go", _hud.panel.visible and _hud.panel._lines.size() >= 4, _hud.panel._lines)
	await _key(KEY_2)
	_check("2 shows the way to a tower", _finder.target is TowerBuilding and not _hud.panel.visible)
	await _key(KEY_N)
	_check("and now you can stop it", _hud.panel._lines[-1][0] == -1)
	await _key((KEY_0 + _hud.panel._lines.size()) as Key)
	_check("which removes the sign", _finder.target == null)


func _test_knocking() -> void:
	var painted: PaintedDoors = _finder.get_node("PaintedDoors")
	var all := painted.get_all()
	_check("there are painted doors", all.size() > 200, all.size())
	var nearest: Vector3 = all[0]
	for spot: Vector3 in all:
		if spot.length() < nearest.length():
			nearest = spot
	# The sidewalk is on the side where the wall can be seen from.
	var space := _player.get_world_3d().direct_space_state
	for i in 16:
		var out := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)
		var eye := nearest + Vector3.UP + out * 1.2
		var query := PhysicsRayQueryParameters3D.create(eye, nearest + Vector3.UP - out * 0.3, CityBuilder.LAYER_WORLD)
		query.hit_back_faces = false
		var hit := space.intersect_ray(query)
		if hit and hit.normal.dot(out) > 0.95:
			_player.global_position = nearest + out * 1.1 + Vector3.UP * 0.05
			_player.velocity = Vector3.ZERO
			_look_at(nearest)
			break
	await _wait(0.5)
	_check("you can knock on a painted door", _interactor.target == painted, _interactor.target.get_prompt() if _interactor.target else "no prompt at %s" % nearest)
	await _press("interact")
	await _wait(1.3)
	_check("and then see where one opens", _finder.target != null and not _finder.get_goal().is_empty(), _hud._news.text)


## The pieces cut out of the big buildings around the park.
func _test_entrances() -> void:
	var near := 0
	var wrong: Array[String] = []
	for home in _city.enterable:
		var door := WayFinder.get_door_spot(home)
		if door.length() < 220.0:
			near += 1
		# Nothing solid may stand between the sidewalk and the door.
		var out := home.global_basis.z
		for side: float in [-0.35, 0.35]:
			var from := door + out * 1.8 + home.global_basis.x * side + Vector3.UP
			var hit := _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - out * 1.6, CityBuilder.LAYER_WORLD))
			if hit:
				wrong.append("%s by %s" % [home.name, hit.collider.name])
	_check("many doors open around the park", near >= 30, near)
	_check("nothing blocks any of the %d doors" % _city.enterable.size(), wrong.is_empty(), wrong)
	for building: Dictionary in _city.city.buildings:
		if building.roof.is_empty():
			_check("every building has a roof", false, building.bin)


# ---------- Helpers ----------

## Runs toward whatever the sign on the screen points to. Steps aside when stuck, as
## anyone would. Returns the seconds it took, or -1.
func _follow(most: float, until: Callable) -> float:
	var seconds := 0.0
	var last := _player.global_position
	var aside := 0.0
	Input.action_press("move_forward")
	Input.action_press("run")
	while seconds < most and not until.call():
		var goal := _finder.get_goal()
		if goal.is_empty():
			break
		var offset: Vector3 = goal.spot - _player.global_position
		_rig.yaw = atan2(-offset.x, -offset.z) + aside
		await _wait(0.1)
		seconds += 0.1
		if fmod(seconds, 0.5) < 0.1:
			if last.distance_to(_player.global_position) < 0.8:
				aside = -1.2 if aside > 0.0 else 1.2
			else:
				aside = move_toward(aside, 0.0, 0.6)
			last = _player.global_position
	Input.action_release("move_forward")
	Input.action_release("run")
	await _wait(0.2)
	return seconds if until.call() else -1.0


func _walk_to(spot: Vector3, close: float, most: float) -> void:
	Input.action_press("move_forward")
	for i in roundi(most * 60.0):
		var offset := spot - _player.global_position
		offset.y = 0.0
		if offset.length() < close:
			break
		_look_at(spot)
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await _wait(0.15)


func _look_at(spot: Vector3) -> void:
	var offset := spot - _player.global_position
	_rig.yaw = atan2(-offset.x, -offset.z)
	_rig.pitch = 0.0


func _press(action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await _wait(0.1)


func _key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var press := InputEventKey.new()
		press.physical_keycode = key
		press.pressed = is_down
		Input.parse_input_event(press)
		await _wait(0.1)


func _wait(seconds: float) -> void:
	for frame in maxi(1, roundi(seconds * 60.0)):
		await get_tree().physics_frame


func _check(what: String, passed: bool, result: Variant = "") -> void:
	if not passed:
		_failures += 1
	print("%s  %s: %s" % ["ok  " if passed else "FAIL", what, result])
