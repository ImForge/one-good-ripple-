extends Node
## Walks across the neighborhood by itself and checks that the map is solid.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/city_test.tscn

const CITY := preload("res://scenes/city.tscn")

## Down Fifth Avenue, through the Arch, around the fountain, and out to the south.
const NORTH_TO_SOUTH: Array[Vector2] = [
	Vector2(132, -247), Vector2(120, -228), Vector2(80, -162), Vector2(28, -69),
	Vector2(17, -48.7), Vector2(9, -30), Vector2(7, 12), Vector2(8, 28), Vector2(13, 50),
	Vector2(2, 80), Vector2(-2, 95), Vector2(-49, 164), Vector2(-100, 246),
]
## Along Waverly Place and Washington Square North.
const WEST_TO_EAST: Array[Vector2] = [
	Vector2(-247, -245), Vector2(-233, -237), Vector2(-111, -157), Vector2(28, -69),
	Vector2(147, 8), Vector2(209, 49), Vector2(247, 74),
]

var _failures := 0
var _player: Player
var _rig: CameraRig
var _city: Dictionary
var _space: PhysicsDirectSpaceState3D


func _ready() -> void:
	var scene := CITY.instantiate()
	# This test is about the map. People and loose boxes would stand in the way.
	for busy in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]:
		scene.get_node(busy).free()
	add_child(scene)
	_player = scene.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_city = (scene.get_node("Neighborhood") as CityBuilder).city
	_space = _player.get_world_3d().direct_space_state
	await _wait(0.5)
	_check("starts standing on the park path", _player.is_on_floor() and absf(_player.global_position.y - 0.12) < 0.02, _player.global_position)

	_test_ground()
	_test_buildings()
	await _test_curb()
	await _test_walk("north to south, through the Arch", NORTH_TO_SOUTH)
	await _test_walk("west to east", WEST_TO_EAST)
	await _test_edges()
	await _test_camera()

	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## Drops 5,000 rays from the sky. Every one must land on solid ground.
func _test_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var holes := 0
	for i in 5000:
		var x := rng.randf_range(-249.9, 249.9)
		var z := rng.randf_range(-249.9, 249.9)
		var hit := _ray(Vector3(x, 200, z), Vector3(x, -5, z))
		if hit.is_empty() or hit.position.y < -0.06:
			holes += 1
	_check("there is nowhere to fall through", holes == 0, "%d holes in 5000 places" % holes)


## Every roof must be solid at the height New York recorded, and every
## outside wall must stop you.
func _test_buildings() -> void:
	var wrong_roofs := 0
	var open_walls := 0
	var walls := 0
	for building: Dictionary in _city.buildings:
		if building.entrance:
			continue # tests/interior_test.gd walks through these.
		var roof: Array = building.roof
		var middle := Vector3((roof[0] + roof[2] + roof[4]) / 3.0, 0, (roof[1] + roof[3] + roof[5]) / 3.0)
		var hit := _ray(middle + Vector3.UP * (building.height + 0.5), middle)
		if hit.is_empty() or absf(hit.position.y - building.height) > 0.02:
			wrong_roofs += 1
		for ring: Dictionary in building.rings:
			for i in ring.walls.size():
				var a := Vector3(ring.points[i * 2], 1.5, ring.points[i * 2 + 1])
				var b := Vector3(ring.points[i * 2 + 2], 1.5, ring.points[i * 2 + 3])
				if a.distance_to(b) < 0.3:
					continue
				var direction := (b - a).normalized()
				var outward := Vector3(-direction.z, 0, direction.x)
				var center := (a + b) / 2.0
				walls += 1
				if _ray(center + outward * 0.15, center - outward * 0.15).is_empty():
					open_walls += 1
	_check("all roofs are at the right height", wrong_roofs == 0, "%d wrong" % wrong_roofs)
	_check("all %d walls are solid" % walls, open_walls == 0, "%d open" % open_walls)


## Walks slowly from the road up onto the sidewalk.
func _test_curb() -> void:
	await _place(Vector2(28, -69))
	var lowest := _player.global_position.y
	await _go_to(Vector2(20, -55), false)
	_check("you can walk up a curb", lowest < 0.02 and _player.global_position.y > 0.1, "from %.2f to %.2f m" % [lowest, _player.global_position.y])


func _test_walk(what: String, route: Array[Vector2]) -> void:
	await _place(route[0])
	var frames := 0
	var lowest := 0.0
	for i in range(1, route.size()):
		var result := await _go_to(route[i], true)
		frames += result
		lowest = minf(lowest, _player.global_position.y)
		if result < 0:
			_check("run " + what, false, "stuck at %s on the way to %s" % [_player.global_position, route[i]])
			return
	_check("run " + what, lowest > -0.05, "%.0f seconds" % (frames / 60.0))


## Runs straight at each edge of the map for a while.
func _test_edges() -> void:
	var furthest := 0.0
	for place: Vector2 in [Vector2(132, -245), Vector2(-100, 244), Vector2(-245, -244), Vector2(245, 73)]:
		await _place(place)
		Input.action_press("move_forward")
		Input.action_press("run")
		for angle: float in [0.0, 90.0, 180.0, 270.0]:
			_rig.yaw = deg_to_rad(angle)
			await _wait(1.5)
		_release()
		furthest = maxf(furthest, maxf(absf(_player.global_position.x), absf(_player.global_position.z)))
	_check("you cannot leave the map", furthest < 249.5 and _player.global_position.y > -0.05, "%.1f m from the center" % furthest)


## Looks around from random places on the ground.
func _test_camera() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var bad := 0
	var checked := 0
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.8
	while checked < 2000:
		var spot := Vector3(rng.randf_range(-240, 240), 0.12, rng.randf_range(-240, 240))
		var hit := _ray(spot + Vector3.UP * 200, spot)
		if not hit.is_empty() and hit.position.y > 0.2:
			continue # There is a roof or a tree here.
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = body
		room.transform.origin = spot + Vector3.UP * 0.95
		if not _space.intersect_shape(room, 1).is_empty():
			continue # Too tight to stand in.
		await _place(Vector2(spot.x, spot.z), 0.05)
		for i in 10:
			_rig.yaw = rng.randf() * TAU
			_rig.pitch = rng.randf_range(-1.1, 0.8)
			await get_tree().process_frame
			await get_tree().process_frame
			checked += 1
			var camera: Vector3 = (_rig.get_node("Camera3D") as Camera3D).global_position
			if not _ray(_rig.global_position, camera).is_empty():
				bad += 1
	_check("camera never looks through a wall", bad == 0, "%d bad of %d views" % [bad, checked])


## Steers toward a point. Returns how many frames it took, or -1 if stuck.
func _go_to(goal: Vector2, run: bool) -> int:
	Input.action_press("move_forward")
	if run:
		Input.action_press("run")
	var start := _here()
	var limit := int(start.distance_to(goal) / (6.0 if run else 2.0) * 60.0 * 2.0) + 120
	for frame in limit:
		var offset := goal - _here()
		if offset.length() < 1.0:
			_release()
			return frame
		_rig.yaw = atan2(-offset.x, -offset.y)
		await get_tree().physics_frame
	_release()
	return -1


func _here() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _place(where: Vector2, settle := 0.4) -> void:
	_release()
	_player.global_position = Vector3(where.x, 0.2, where.y)
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	await _wait(settle)


func _release() -> void:
	Input.action_release("move_forward")
	Input.action_release("run")


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, CityBuilder.LAYER_WORLD)
	query.exclude = [_player.get_rid()]
	return _space.intersect_ray(query)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, measured: Variant) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, measured])
	if not passed:
		_failures += 1
