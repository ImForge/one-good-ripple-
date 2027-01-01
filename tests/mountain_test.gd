extends Node
## Visits Ripple Pass by itself: looks at the land, drives, breaks the bridge, rides the train.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/mountain_test.tscn
## "-- land", "-- drive", "-- bridge", "-- train" or "-- trip" runs only that part, so
## several terminals can share the work. Add "--phone" to test the phone version.

const MOUNTAIN := preload("res://scenes/mountain.tscn")
const PARTS: Array[String] = ["land", "drive", "bridge", "train", "trip"]

var _failures := 0
var _mountain: Mountain
var _player: Player


func _ready() -> void:
	var asked := PARTS.filter(func(part: String) -> bool: return part in OS.get_cmdline_user_args())
	for part: String in asked if not asked.is_empty() else PARTS:
		if part != "trip":
			_mountain = MOUNTAIN.instantiate()
			add_child(_mountain)
			_player = _mountain.get_node("Player")
			await _wait(0.5)
		await call("_test_" + part)
		_release_all()
		if part != "trip":
			_mountain.free()
			await _wait(0.1)
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_land() -> void:
	var map := _mountain.map
	_check("there are 9,000 pines", _mountain.pines.count == 9000, _mountain.pines.count)
	var lowest := INF
	var highest := -INF
	for height in map.heights:
		lowest = minf(lowest, height)
		highest = maxf(highest, height)
	_check("the land is pushed up into mountains", highest - lowest > 150.0, highest - lowest)

	var on_road := 0
	for i in range(0, map.pines.size(), 4):
		var spot := Vector3(map.pines[i], 0.0, map.pines[i + 1])
		if i % 40 == 0 and _get_gap(map.road, spot) < 4.5 or i % 40 == 20 and _get_gap(map.rail, spot) < 2.5:
			on_road += 1
	_check("no pine stands on the road or the railway", on_road == 0, on_road)

	# What you drive on must be what you see.
	var space := _mountain.get_world_3d().direct_space_state
	var worst := 0.0
	for i in range(0, map.road.size(), 9):
		var spot := map.road[i]
		if MountainBridge.is_over_gorge(spot):
			continue
		var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 6.0, spot + Vector3.DOWN * 6.0, CityBuilder.LAYER_WORLD)
		var hit := space.intersect_ray(ray)
		worst = maxf(worst, absf(hit.position.y - spot.y) if hit else 99.0)
	_check("the road lies on solid ground everywhere", worst < 0.15, worst)

	_check("the cars are built with hundreds of bolts", _mountain.cars[0].bolt_count > 200, _mountain.cars[0].bolt_count)
	_check("so is the bridge", _mountain.bridge.bolt_count > 1000, _mountain.bridge.bolt_count)
	_check("so is the train", _mountain.train.bolt_count > 200, _mountain.train.bolt_count)

	var weather: MountainWeather = _mountain.get_node("Weather")
	var storm: GPUParticles3D = weather.get_node("Storm")
	_check("no flakes fly when it is clear", not storm.emitting)
	weather.set_kind("blizzard")
	await _wait(20.0)
	_check("the blizzard throws snow", storm.emitting and weather.falling > 0.9, weather.falling)
	_check("and it stays lying", weather.fresh > 0.6, weather.fresh)
	_check("cars slip more in it", weather.wet > 0.9, weather.wet)
	var day: DayTime = _mountain.get_node("DayTime")
	var sun: DirectionalLight3D = _mountain.get_node("Sun")
	day.set_hour(12.0)
	var noon := sun.light_color
	day.set_hour(18.4)
	_check("evening light is redder than noon", sun.light_color.b / sun.light_color.r < noon.b / noon.r - 0.1, sun.light_color)
	_check("the sun casts shadows", sun.shadow_enabled)


func _test_drive() -> void:
	var car := _mountain.cars[2] # The first in the row, with nothing in front of it.
	await _get_in(car)
	_check("the driver sits in the mountain car", _player.vehicle == car and car.is_driven())
	for wheel: VehicleWheel3D in car._wheels:
		if not wheel.is_in_contact():
			_check("all wheels stand on the snow", false, wheel.name)
	var start := LandMap.find_nearest(_mountain.map.road, car.global_position)
	var off := await _drive_along(car, 45.0, 13.0)
	var end := LandMap.find_nearest(_mountain.map.road, car.global_position)
	var way := posmod(end - start, _mountain.map.road.size())
	_check("it drives down the mountain road", car.global_position.distance_to(_mountain.map.road[start]) > 150.0, "%s, %d" % [car.global_position, way])
	_check("and stays on it", off < 4.5, off)
	_check("the wheels throw up snow", car._spray.any(func(s: GPUParticles3D) -> bool: return s.emitting))
	_release_all()
	Input.action_press("jump")
	await _wait(4.0)
	Input.action_release("jump")
	_check("it can stop", absf(car.get_forward_speed()) < 0.6, car.get_forward_speed())
	_check("you can get out", car.leave())
	await _wait(2.0)
	_check("and stand in the snow", _player.vehicle == null and _player.is_on_floor(), _player.global_position)


func _test_bridge() -> void:
	var bridge := _mountain.bridge
	var car := _mountain.cars[1]
	# Start 70 m before the bridge, on the right side of the road.
	_put_on_road(car, Vector3(-95.0, 0.0, 40.0), Vector3.RIGHT)
	await _get_in(car)
	var fell := [false]
	bridge.fell.connect(func() -> void: fell[0] = true)
	await _drive_along(car, 30.0, 17.0, func() -> bool: return car.global_position.x > 62.0)
	_check("the bridge broke behind the car", bridge.state != MountainBridge.State.WHOLE, bridge.state)
	_check("the car made it across", car.global_position.x > 40.0 and car.global_position.y > 55.0, car.global_position)
	_release_all()
	Input.action_press("jump")
	await _wait(7.0)
	Input.action_release("jump")
	_check("all of it fell", fell[0] and bridge.state == MountainBridge.State.GONE)
	var deep := 0
	for body in bridge.rubble:
		deep += int(body.global_position.y < 45.0)
	_check("the pieces lie in the gorge", bridge.rubble.size() > 60 and deep > bridge.rubble.size() * 0.8, "%d of %d" % [deep, bridge.rubble.size()])
	_check("barriers close the road", bridge._barriers[0].visible and bridge._barriers[1].visible)

	# Somebody who drives in anyway gets pulled out.
	car.linear_velocity = Vector3.ZERO
	car.global_position = Vector3(0.0, 40.0, 40.0)
	car.reset_physics_interpolation()
	await _wait(9.0)
	_check("the rescue brings you back up", car.global_position.y > 50.0 and car.global_basis.y.y > 0.9, car.global_position)

	bridge.rebuild()
	await _wait(0.5)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(3, 64, 40), Vector3(3, 50, 40), CityBuilder.LAYER_WORLD)
	var hit := _mountain.get_world_3d().direct_space_state.intersect_ray(ray)
	_check("the crew puts it back up", bridge.state == MountainBridge.State.WHOLE and hit and absf(hit.position.y - 60.0) < 0.1, hit)
	_check("and takes the rubble away", bridge.rubble.is_empty())

	_put_on_road(car, Vector3(150.0, 0.0, 40.0), Vector3.RIGHT)
	await _wait(0.5)
	car.leave()
	await _wait(2.0)
	_player.global_position = _mountain.places.get_node("Plunger").global_position + Vector3(0.6, 0.1, 0.8)
	_player.reset_physics_interpolation()
	await _wait(0.5)
	var plunger: UseSpot = _mountain.places.get_node("Plunger").get_children().filter(func(n: Node) -> bool: return n is UseSpot)[0]
	_check("the plunger can be pushed", plunger.can_use(_player))
	plunger.use(_player)
	await _wait(3.0)
	_check("and breaks the bridge too", bridge.state == MountainBridge.State.FALLING, bridge.state)
	_check("only once", not plunger.can_use(_player))


func _test_train() -> void:
	var train := _mountain.train
	var seat := train.seats[0]
	_check("the train waits at the halt", train.is_waiting)
	_player.global_position = train.get_platform_spot(seat.global_position) + Vector3.UP * 0.1
	_player.reset_physics_interpolation()
	await _wait(0.5)
	_check("you can stand on the platform", _player.is_on_floor(), _player.global_position)
	_check("there is a free seat", seat.can_use(_player))
	seat.use(_player)
	await _wait(18.0)
	_check("the train leaves", not train.is_waiting and train.speed > 0.5, train.speed)
	var start := _player.global_position
	await _wait(12.0)
	_check("you come along", _player.global_position.distance_to(seat.global_position) < 1.5 and _player.global_position.distance_to(start) > 30.0, _player.global_position)
	seat.stand_up()
	await _wait(0.3)
	_check("nobody gets off a moving train", seat.player == _player)
	var waited := 0.0
	while not train.is_waiting and waited < 140.0:
		await _wait(1.0)
		waited += 1.0
	_check("it comes around and stops again", train.is_waiting, waited)
	seat.stand_up()
	await _wait(2.5)
	_check("you step out onto the platform", _player.station == null and _player.is_on_floor() and _player.global_position.y > 68.0, _player.global_position)


## From the city to the mountain and back, with the real scene changes.
func _test_trip() -> void:
	# This node must live outside the scene that is about to be replaced.
	get_parent().remove_child.call_deferred(self)
	await tree_exited
	(Engine.get_main_loop() as SceneTree).root.add_child(self)
	var tree := get_tree()
	tree.change_scene_to_file(Trip.CITY)
	await _wait(1.5)
	var city := tree.current_scene
	var player: Player = city.get_node("Player")
	var stop: MountainStop = city.get_node("MountainStop")
	_check("a signpost stands in the park", stop.global_position.distance_to(player.global_position) < 12.0)
	player.wallet.cash = 123.0
	player.fighter.health = 71.0
	(city.get_node("DayTime") as DayTime).set_hour(15.0)
	(city.get_node("StreetLife") as StreetLife).ripples = 4
	player.global_position = stop.global_transform * Vector3(0.0, 0.1, 1.3)
	player.reset_physics_interpolation()
	(player.get_node("CameraRig") as CameraRig).yaw = stop.global_rotation.y
	await _wait(0.5)
	var spot: Interactable = (player.get_node("Interactor") as Interactor).target
	_check("the screen offers the trip", spot is UseSpot, spot)
	Trip.go(player, Trip.PASS)
	Trip.go(player, Trip.PASS) # Pressing E twice must not matter.
	await _wait(1.5)
	_check("you arrive on the mountain", tree.current_scene is Mountain, tree.current_scene)
	player = tree.current_scene.get_node("Player")
	_check("with your money and your bruises", player.wallet.cash == 123.0 and player.fighter.health < 97.0, [player.wallet.cash, player.fighter.health])
	_check("at the same time of day", absf((tree.current_scene.get_node("DayTime") as DayTime).hour - 15.0) < 0.5)
	_check("on solid ground", player.is_on_floor(), player.global_position)
	player.wallet.cash = 99.0
	Trip.go(player, Trip.CITY)
	await _wait(1.5)
	_check("you get back to the city", tree.current_scene.name == &"City", tree.current_scene.name)
	player = tree.current_scene.get_node("Player")
	_check("with what you have left", player.wallet.cash == 99.0, player.wallet.cash)
	_check("and your ripples", (tree.current_scene.get_node("StreetLife") as StreetLife).ripples == 4)
	_check("next to the signpost", player.global_position.distance_to(tree.current_scene.get_node("MountainStop").global_position) < 4.0, player.global_position)


# ---------- Help ----------

func _get_in(car: MountainCar) -> void:
	_player.global_position = car.global_transform * Vector3(1.7, 0.1, 0.0)
	_player.reset_physics_interpolation()
	await _wait(0.3)
	car.enter(_player)
	await _wait(2.0)


func _put_on_road(car: MountainCar, near: Vector3, way: Vector3) -> void:
	var road := _mountain.map.road
	var i := LandMap.find_nearest(road, near)
	var along := (road[(i + 1) % road.size()] - road[i - 1]).normalized()
	if along.dot(way) < 0.0:
		along = -along
	var basis := Basis.looking_at(-along, Vector3.UP)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(basis, road[i] - basis.x * 1.95 + Vector3.UP * 0.3)
	car.reset_physics_interpolation()


## Holds the same keys a person would. Returns how far it strayed from the middle.
func _drive_along(car: MountainCar, seconds: float, speed: float, is_done := Callable()) -> float:
	var road := _mountain.map.road
	var here := LandMap.find_nearest(road, car.global_position)
	var step := 1 if (road[(here + 3) % road.size()] - road[here]).dot(car.get_front()) > 0.0 else -1
	var strayed := 0.0
	for tick in int(seconds * 60.0):
		await get_tree().physics_frame
		if is_done.is_valid() and is_done.call():
			break
		here = LandMap.find_nearest(road, car.global_position)
		strayed = maxf(strayed, _get_gap(road, car.global_position))
		var ahead := 4 + int(car.get_forward_speed() * 0.35)
		var aim := road[posmod(here + step * ahead, road.size())]
		var next := road[posmod(here + step * (ahead + 1), road.size())]
		var right := (next - aim).cross(Vector3.UP).normalized()
		var to := car.global_transform.affine_inverse() * (aim + right * 1.9)
		var turn := atan2(to.x, to.z)
		_hold("move_left", turn > 0.035)
		_hold("move_right", turn < -0.035)
		_hold("move_forward", car.get_forward_speed() < speed)
		_hold("move_back", car.get_forward_speed() > speed + 3.0)
	return strayed


func _get_gap(loop: PackedVector3Array, spot: Vector3) -> float:
	var at := loop[LandMap.find_nearest(loop, spot)]
	return Vector2(at.x - spot.x, at.z - spot.z).length()


func _hold(key: String, is_down: bool) -> void:
	if is_down:
		Input.action_press(key)
	else:
		Input.action_release(key)


func _release_all() -> void:
	for key: String in ["move_forward", "move_back", "move_left", "move_right", "jump"]:
		Input.action_release(key)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, got: Variant = "") -> void:
	print("%s  %s" % ["ok  " if passed else "FAIL", what + ("" if passed else "   (got %s)" % [got])])
	if not passed:
		_failures += 1
