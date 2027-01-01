extends Node
## Visits every building you can enter: opens the front door, looks into each
## apartment, climbs all the stairs to the roof, and walks back out. In the towers it
## climbs to the roof too.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/interior_test.tscn
## Without more, it visits the first 20 and every eleventh after that.
## Add "-- 0 130" at the end for all of them, or "-- 0 5" for only the first five.

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _player: Player
var _rig: CameraRig
var _interactor: Interactor
var _home: EnterableBuilding
var _space: PhysicsDirectSpaceState3D


func _ready() -> void:
	var scene := CITY.instantiate()
	for busy: String in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]: # Not needed here, and much faster without.
		scene.get_node(busy).free()
	add_child(scene)
	_player = scene.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_interactor = _player.get_node("Interactor")
	_space = _player.get_world_3d().direct_space_state
	var homes := (scene.get_node("Neighborhood") as CityBuilder).enterable
	var first := 0
	var last := homes.size()
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() == 2:
		first = int(arguments[0])
		last = mini(int(arguments[1]), last)
	var is_sample := arguments.size() != 2
	await _wait(0.3)
	for i in range(first, last):
		if is_sample and i >= 20 and i % 11:
			continue
		_home = homes[i]
		var problem := ""
		if _home is TowerBuilding:
			problem = await _visit_tower()
		else:
			problem = await _visit()
		_check("building %d, number %d, %d floors" % [i, _home.house_number, _home.floors], problem.is_empty(), problem if problem else "roof and back")
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## Returns what went wrong, or nothing if all is well.
func _visit() -> String:
	var door_x := -_home.width / 2.0 + 1.5
	var hall_x := (_home.left + _home.strip_right) / 2.0
	var hall_z := _home.stair_front + 1.3
	var up_x := _home.left + 0.6
	var down_x := _home.strip_right - 0.6
	var landing_z := _home.stair_back + 0.55

	_player.global_position = _home.global_transform * Vector3(door_x, 0.2, _home.depth / 2.0 + 1.3)
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	await _wait(1.0)
	if not _home.is_loaded:
		return "the inside did not load"
	if await _go_to(Vector2(door_x, _home.front - 1.0)):
		return "walked through the closed front door"
	if not await _open("front door", Vector2(door_x, 0)):
		return "no prompt at the front door"
	if not await _go_to(Vector2(door_x, _home.front - 1.0)):
		return "stuck at the front door"

	for level in _home.floors:
		if not await _go_to(Vector2(hall_x, hall_z)):
			return "stuck in the hall on floor %d" % (level + 1)
		if absf(_player.position.y - _home.floor_y(level)) > 0.03:
			return "floor %d is at the wrong height: %.2f" % [level + 1, _player.position.y]
		var problem := await _visit_apartment(level, hall_x, hall_z)
		if problem:
			return "%s, floor %d" % [problem, level + 1]
		# Up one flight, across the landing, and up the other.
		for step: Vector2 in [Vector2(up_x, hall_z - 0.6), Vector2(up_x, landing_z), Vector2(down_x, landing_z), Vector2(down_x, hall_z - 0.6)]:
			if not await _go_to(step):
				return "stuck on the stairs above floor %d at %s" % [level + 1, _local()]

	if not await _open("roof door", Vector2(down_x, _home.front)):
		return "no prompt at the roof door"
	if not await _go_to(Vector2(_home.strip_right - 0.75, _home.stair_front + 2.4)):
		return "stuck at the roof door"
	if absf(_player.position.y - _home.height) > 0.03:
		return "the roof is at the wrong height"

	# And all the way down again, running.
	if not await _go_to(Vector2(down_x, hall_z - 0.6)):
		return "could not get back in from the roof"
	for level in range(_home.floors - 1, -1, -1):
		for step: Vector2 in [Vector2(down_x, landing_z), Vector2(up_x, landing_z), Vector2(up_x, hall_z - 0.6), Vector2(down_x, hall_z - 0.6)]:
			if not await _go_to(step, true):
				return "stuck going down to floor %d at %s" % [level + 1, _local()]
	if not await _go_to(Vector2(door_x, _home.front - 0.8)) or not await _go_to(Vector2(door_x, _home.depth / 2.0 + 1.3)):
		return "could not get out"

	# Far away, the inside must be thrown away again.
	_player.global_position = Vector3(0, 0.2, 0) # The park is far from all of them.
	await _wait(0.6)
	return "the inside was not removed" if _home.is_loaded else ""


## Through the double doors, up all the stairs of a tower, and out on the roof.
func _visit_tower() -> String:
	var tower := _home as TowerBuilding
	var up_x := tower.stair_left + 0.6
	var down_x := tower.strip_right - 0.6
	var landing_z := tower.stair_back + 0.55
	var hall_z := tower.stair_front + 0.75
	_player.global_position = tower.global_transform * Vector3(-0.5, 0.2, tower.depth / 2.0 + 1.5)
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	await _wait(1.0)
	if await _go_to(Vector2(-0.5, tower.front - 1.0)):
		return "walked through the closed front door"
	if not await _open("front door", Vector2(-0.5, 0)):
		return "no prompt at the front door"
	if not tower.front_door.partner.is_open:
		return "only half of the front door opened"
	for step: Vector2 in [Vector2(-0.5, tower.front - 1.2), Vector2(tower.lift_middles[0], (tower.front + tower.stair_front) / 2.0), Vector2(tower.lift_middles[0], hall_z + 0.3), Vector2(down_x, hall_z)]:
		if not await _go_to(step):
			return "stuck in the lobby at %s" % _local()
	for level in tower.floors:
		if absf(_player.position.y - tower.floor_y(level)) > 0.03:
			return "floor %d is at the wrong height: %.2f" % [level + 1, _player.position.y]
		if tower.toilet_left < INF and level < 2:
			var door_x := tower.toilet_left + 0.75
			if not await _go_to(Vector2(door_x, hall_z)) or not await _open("restroom door", Vector2(door_x, tower.back)) \
					or not await _go_to(Vector2(door_x, tower.stair_front - 0.8)) or not await _go_to(Vector2(door_x, hall_z)) or not await _go_to(Vector2(down_x, hall_z)):
				return "stuck at the restroom on floor %d at %s" % [level + 1, _local()]
		for step: Vector2 in [Vector2(up_x, hall_z), Vector2(up_x, landing_z), Vector2(down_x, landing_z), Vector2(down_x, hall_z)]:
			if not await _go_to(step, step.y < hall_z - 0.1):
				return "stuck on the stairs above floor %d at %s" % [level + 1, _local()]
	if not await _open("roof door", Vector2(down_x, tower.front)):
		return "no prompt at the roof door"
	if not await _go_to(Vector2(down_x, tower.stair_front + 2.6)):
		return "stuck at the roof door"
	if absf(_player.position.y - tower.height) > 0.03:
		return "the roof is at the wrong height"
	_player.global_position = Vector3(0, 0.2, 0)
	await _wait(0.6)
	return "the inside was not removed" if tower.is_loaded else ""


func _visit_apartment(level: int, hall_x: float, hall_z: float) -> String:
	var is_gym := _home.has_gym and level == 0
	if not await _open("gym door" if is_gym else "apartment door", Vector2(_home.right, hall_z)):
		return "no prompt at the apartment door"
	var inside_x := _home.strip_right + 0.75
	if not await _go_to(Vector2(inside_x, hall_z)):
		return "stuck at the apartment door"
	if _home.floor_y(level) + 0.05 < _player.position.y:
		return "the apartment floor is uneven"
	# Through every doorway to the back room.
	var walls := _home.get_room_walls(level)
	for i in range(walls.size() - 1, -1, -1):
		if not await _go_to(Vector2(inside_x, walls[i] + 0.6)) or not await _go_to(Vector2(inside_x, walls[i] - 0.7)):
			return "stuck in the doorway of room %d at %s" % [i, _local()]
	var bad := await _look_around(level)
	if bad:
		return bad
	# The bathroom, on the way back.
	var bath_z := _home.stair_back - 1.3
	if not await _go_to(Vector2(inside_x, bath_z)):
		return "stuck on the way to the bathroom at %s" % _local()
	if not await _open("bathroom door", Vector2(_home.left, bath_z)):
		return "no prompt at the bathroom door"
	if not await _go_to(Vector2(_home.strip_right - 0.6, bath_z)):
		return "stuck at the bathroom door at %s" % _local()
	bad = await _look_around(level)
	if bad:
		return bad
	if not await _go_to(Vector2(inside_x, bath_z)) or not await _go_to(Vector2(inside_x, hall_z)) or not await _go_to(Vector2(hall_x, hall_z)):
		return "could not get back to the hall from %s" % _local()
	return ""


## The camera must stay inside the room when you turn.
func _look_around(level: int) -> String:
	for i in 12:
		_rig.yaw = TAU * i / 12.0
		_rig.pitch = 0.5 if i % 2 else -0.7
		await _wait(0.04)
		await get_tree().process_frame
		var camera: Vector3 = (_rig.get_node("Camera3D") as Camera3D).global_position
		var query := PhysicsRayQueryParameters3D.create(_rig.global_position, camera, CityBuilder.LAYER_WORLD, [_player.get_rid()])
		if not _space.intersect_ray(query).is_empty():
			return "the camera looked through a wall"
		var y := (_home.global_transform.affine_inverse() * camera).y
		if y < _home.floor_y(level) or y > _home.floor_y(level + 1) - EnterableBuilding.SLAB:
			return "the camera left the room"
	_rig.pitch = 0.0
	return ""


## Looks toward a spot in the building and presses E, if the right prompt shows.
func _open(what: String, toward: Vector2) -> bool:
	_turn_to(toward)
	await _wait(0.1)
	if _interactor.target == null or _interactor.target.get_prompt() != "Open " + what:
		return false
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	Input.parse_input_event(press)
	await _wait(0.7)
	return (_interactor.target as Door).is_open if _interactor.target is Door else true


## Walks to a spot, given in the building's own directions. False if stuck.
func _go_to(goal: Vector2, run := false) -> bool:
	Input.action_press("move_forward")
	if run:
		Input.action_press("run")
	var arrived := false
	var limit := 60.0 * maxf(6.0, goal.distance_to(_local()) * 0.8) # Long houses take longer.
	for frame in int(limit):
		if goal.distance_to(_local()) < 0.22:
			arrived = true
			break
		_turn_to(goal)
		await get_tree().physics_frame
	if not arrived and _player.get_slide_collision_count() > 0:
		var hit := _player.get_slide_collision(_player.get_slide_collision_count() - 1)
		print("      blocked by %s of %s at %s" % [hit.get_collider().name, hit.get_collider().get_parent().name, _home.global_transform.affine_inverse() * hit.get_position()])
	Input.action_release("move_forward")
	Input.action_release("run")
	return arrived


func _turn_to(goal: Vector2) -> void:
	var here := _local()
	var direction := _home.global_basis * Vector3(goal.x - here.x, 0.0, goal.y - here.y)
	_rig.yaw = atan2(-direction.x, -direction.z)


func _local() -> Vector2:
	var local := _home.global_transform.affine_inverse() * _player.global_position
	return Vector2(local.x, local.z)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, measured: Variant) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, measured])
	if not passed:
		_failures += 1
