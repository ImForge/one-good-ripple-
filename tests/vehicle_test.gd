extends Node
## Drives a car and flies the helicopter by itself.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/vehicle_test.tscn

const CITY := preload("res://scenes/city.tscn")
const KEYS: Array[String] = ["move_forward", "move_back", "move_left", "move_right", "run", "jump"]

var _failures := 0
var _city: Node3D
var _player: Player
var _rig: CameraRig


func _ready() -> void:
	_city = CITY.instantiate()
	for busy: String in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]:
		_city.get_node(busy).free()
	add_child(_city)
	_player = _city.get_node("Player")
	_rig = _player.get_node("CameraRig")
	await _wait(0.5)

	# "-- drive" or "-- fly" runs only a part, so two terminals can share the work.
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "borrow" in only:
		await _test_borrow()
	if only.is_empty() or "trunk" in only:
		await _test_trunk()
	if only.is_empty() or "drive" in only:
		await _test_drive()
	if only.is_empty() or "ride" in only:
		await _test_bike("motorcycle", 9.0, 26.0)
		await _test_bike("bicycle", 3.5, 9.5)
	if only.is_empty() or "fly" in only:
		await _test_helicopter()

	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## Walks up to parked cars all over the map, gets in, and gets out again.
func _test_borrow() -> void:
	var parked: ParkedCars = _city.get_node("Neighborhood/ParkedCars")
	var before := parked.spots.size()
	var stuck: Array[Vector3] = []
	for i in 12:
		var spot := parked.spots[i * parked.spots.size() / 12]
		var car := parked.take(spot)
		car.enter(_player)
		await _wait(1.8)
		if car.global_basis.y.y < 0.98 or absf(car.global_position.y) > 0.25 or not car.leave():
			stuck.append(car.global_position)
			_player.vehicle = null
			continue
		await _wait(1.5)
		if not _player.is_on_floor():
			stuck.append(_player.global_position)
	_check("cars stand still and let you out", stuck.is_empty(), stuck)
	_check("a borrowed car is no longer parked", parked.spots.size() == before - 12, parked.spots.size())


## Opens the trunk of parked cars of every kind, and takes what is in there.
func _test_trunk() -> void:
	var parked: ParkedCars = _city.get_node("Neighborhood/ParkedCars")
	var handle: TrunkHandle = parked.find_children("*", "TrunkHandle", false, false)[0]
	var missing: Array[String] = []
	var closed: Array[String] = []
	var found := 0
	var taken := 0
	for type: String in CarShape.get_type_names():
		var spot: ParkedCars.Spot
		for other in parked.spots:
			if other.type == type:
				spot = other
				break
		if spot == null:
			missing.append(type)
			continue
		_player.global_position = spot.place * (TrunkHandle.get_place(type) * Vector3(1.12, 0.0, 1.0))
		_player.reset_physics_interpolation()
		await _wait(0.5)
		if handle._spot != spot or not handle.can_use(_player):
			closed.append(type + " (not offered)")
			continue
		var before := get_tree().get_nodes_in_group(Vehicle.GROUP)
		handle.use(_player)
		await _wait(0.9)
		var car: Car
		for other in get_tree().get_nodes_in_group(Vehicle.GROUP):
			if other is Car and other not in before:
				car = other
		if car == null or not car.is_trunk_open() or absf(car._trunk.rotation.z) < 0.5:
			closed.append(type)
			continue
		found += car.trunk.items.size()
		if not car.trunk.items.is_empty():
			var item: String = car.trunk.items[0].item
			var owned: int = int(_player.wallet.items.get(item, 0))
			car.trunk.take(0, _player)
			taken += int(_player.wallet.items.get(item, 0)) - owned
		car.open_trunk(false)
		await _wait(0.9)
		if absf(car._trunk.rotation.z) > 0.01 or car.trunk.visible:
			closed.append(type + " (stays open)")
	_check("every kind of car is parked somewhere", missing.is_empty(), missing)
	_check("every trunk opens and closes", closed.is_empty(), closed)
	_check("there is something useful in some of them", found >= 4 and taken >= 4, [found, taken])


func _test_drive() -> void:
	var car := Car.new()
	car.setup(Color.RED)
	var road := _find_long_road()
	car.transform = road.translated_local(Vector3.UP * 0.1)
	_city.add_child(car)
	await _wait(0.5)
	_player.global_position = car.global_transform * Vector3(1.6, 0.0, 0.0)
	_rig.yaw = atan2(car.global_basis.x.x, car.global_basis.x.z)
	_player.reset_physics_interpolation()
	await _wait(0.3)
	var interactor: Interactor = _player.get_node("Interactor")
	_check("the screen offers the car", interactor.target == car.get_handle(), interactor.target)
	car.get_handle().use(_player)
	await _wait(0.4)
	_check("the door opens", absf((car._doors[-1.0] as Node3D).rotation.y) > 0.4, (car._doors[-1.0] as Node3D).rotation.y)
	await _wait(1.3)
	_check("and closes", absf((car._doors[-1.0] as Node3D).rotation.y) < 0.01)
	_check("the driver sits inside", _player.global_position.distance_to(car.global_position) < 0.8, _player.global_position)

	var start := car.global_position
	Input.action_press("move_forward")
	await _wait(3.0)
	var speed := car.get_forward_speed()
	_check("the car speeds up", speed > 8.0 and speed < 20.0, speed)
	_check("it goes straight", absf(car.global_basis.z.angle_to(road.basis.z)) < 0.12, car.global_basis.z.angle_to(road.basis.z))
	_check("it moved along the road", car.global_position.distance_to(start) > 12.0, car.global_position.distance_to(start))
	_check("the driver came along", _player.global_position.distance_to(car.global_position) < 0.9, _player.global_position.distance_to(car.global_position))
	Input.action_release("move_forward")
	Input.action_press("move_back")
	var brake_time := 0.0
	while car.get_forward_speed() > 0.5 and brake_time < 5.0:
		await _wait(0.1)
		brake_time += 0.1
	_check("it brakes from %.0f m/s" % speed, brake_time < 2.6, brake_time)
	await _wait(1.5)
	_check("then it reverses", car.get_forward_speed() < -1.5, car.get_forward_speed())
	Input.action_release("move_back")
	Input.action_press("jump")
	await _wait(1.2)
	Input.action_release("jump")

	var heading := car.global_basis.z
	Input.action_press("move_forward")
	Input.action_press("move_left")
	await _wait(1.6)
	var turned := heading.signed_angle_to(car.global_basis.z, Vector3.UP)
	_check("A turns left", turned > 0.25, turned)
	_check("it stays on its wheels", car.global_basis.y.y > 0.9, car.global_basis.y.y)
	_release_all()
	Input.action_press("jump")
	await _wait(2.5)
	_release_all()
	_check("driving used some gas", car.fuel < 0.995 and car.fuel > 0.9, car.fuel)
	_check("E gets you out", car.can_leave() and car.leave(), car.linear_velocity)
	await _wait(1.6)
	_check("you left the car", _player.vehicle == null and car.driver == null)
	_check("back on your feet", _player.is_on_floor(), _player.global_position)
	await _wait(1.0)
	car.fuel = 0.0
	car.global_transform = _find_long_road().translated_local(Vector3.UP * 0.05)
	car.reset_physics_interpolation()
	_player.global_position = car.global_transform * Vector3(1.7, 0.1, 0.0)
	await _wait(0.4)
	car.enter(_player)
	await _wait(1.8)
	var spot := car.global_position
	Input.action_press("move_forward")
	await _wait(2.0)
	_release_all()
	_check("no gas, no driving", car.global_position.distance_to(spot) < 0.3, car.global_position.distance_to(spot))
	_player.wallet.add("gas_can")
	_check("a gas can helps", _player.pockets.use_item("gas_can") and car.fuel > 0.25, car.fuel)
	Input.action_press("move_forward")
	await _wait(1.0)
	_release_all()
	_check("it drives again", car.global_position.distance_to(spot) > 0.5, car.global_position.distance_to(spot))
	Input.action_press("jump")
	await _wait(1.5)
	_release_all()
	car.leave()
	await _wait(2.5)
	_check("the car stays put", car.linear_velocity.length() < 0.1, car.linear_velocity)


func _test_bike(type: String, slowest: float, fastest: float) -> void:
	var bike := Bike.new()
	bike.setup(type, Color.RED)
	var road := _find_long_road()
	bike.transform = road.translated_local(Vector3.UP * 0.05)
	_city.add_child(bike)
	await _wait(0.3)
	bike.enter(_player)
	await _wait(1.3)
	Input.action_press("move_forward")
	var lowest_up := 1.0
	for i in 30:
		await _wait(0.1)
		lowest_up = minf(lowest_up, bike.global_basis.y.y)
	var speed := bike.get_forward_speed()
	_check("the %s speeds up" % type, speed > slowest and speed < fastest, speed)
	_check("it stays upright", lowest_up > 0.97, lowest_up)
	_check("it goes straight", bike.global_basis.z.angle_to(road.basis.z) < 0.12, bike.global_basis.z.angle_to(road.basis.z))
	_check("the rider stays on", _player.global_position.distance_to(bike.global_position) < 0.7, _player.global_position.distance_to(bike.global_position))
	Input.action_release("move_forward")
	Input.action_press("move_back")
	var time := 0.0
	while bike.get_forward_speed() > maxf(speed * 0.4, 3.0) and time < 6.0:
		await _wait(0.1)
		time += 0.1
	_check("it slows down", time < 3.5, time)
	Input.action_release("move_back")
	Input.action_press("move_forward")
	Input.action_press("move_left")
	var heading := bike.global_basis.z
	var lean := 0.0
	for i in 8:
		await _wait(0.1)
		lean = minf(lean, bike._look.rotation.z)
	var turned := heading.signed_angle_to(bike.global_basis.z, Vector3.UP)
	_check("A turns left", turned > 0.15, turned)
	_check("it leans into the corner", lean < -0.08, lean)
	# Back along the street, or the houses are in the way.
	_release_all()
	Input.action_press("move_right")
	await _wait(0.8)
	_release_all()
	Input.action_press("jump")
	await _wait(3.5)
	_release_all()
	_check("you can get off", bike.can_leave() and bike.leave(), bike.linear_velocity)
	await _wait(2.5)
	_check("it stands on its stand", bike.freeze and bike.global_basis.y.y > 0.95, [bike.freeze, bike.global_basis.y.y, bike.linear_velocity])


func _test_helicopter() -> void:
	var fountain: Dictionary = (_city.get_node("Neighborhood") as CityBuilder).city.fountain
	var helicopter := Helicopter.new()
	helicopter.position = Vector3(fountain.x + 18.0, 0.3, fountain.z + 14.0)
	_city.add_child(helicopter)
	await _wait(1.0)
	helicopter.enter(_player)
	await _wait(1.6)
	_rig.yaw = 0.0
	Input.action_press("jump")
	await _wait(2.0)
	_check("the rotor needs a moment", not helicopter.is_flying(), helicopter.get_height())
	await _wait(5.0)
	_check("Space flies up", helicopter.global_position.y > 15.0, helicopter.global_position.y)
	_check("you can't step out in the air", not helicopter.can_leave(), true)
	await _wait(9.0)
	Input.action_release("jump")
	await _wait(1.5)
	var here := helicopter.global_position
	await _wait(2.0)
	_check("it hovers", helicopter.global_position.distance_to(here) < 1.0, helicopter.global_position.distance_to(here))
	Input.action_press("move_forward")
	await _wait(3.0)
	_check("W flies where you look", helicopter.global_position.z < here.z - 20.0, helicopter.global_position - here)
	_check("the nose leans down", helicopter.global_basis.z.y < -0.05, helicopter.global_basis.z.y)
	Input.action_release("move_forward")
	await _wait(3.5)
	Input.action_press("run")
	var time := 0.0
	while helicopter.get_height() > 0.2 and time < 40.0:
		await _wait(0.5)
		time += 0.5
	await _wait(1.0)
	Input.action_release("run")
	_check("Shift lands it", not helicopter.is_flying() and helicopter.global_basis.y.y > 0.95, [helicopter.global_position, helicopter.global_basis.y.y])
	await _wait(1.0)
	_check("you can step out", helicopter.can_leave() and helicopter.leave(), helicopter.linear_velocity)
	await _wait(5.0)
	_check("the rotor stops", not helicopter.is_flying() and helicopter.linear_velocity.length() < 0.1, helicopter.linear_velocity)


## A straight stretch of open road at least 45 m long, found by feeling ahead.
func _find_long_road() -> Transform3D:
	var space := _player.get_world_3d().direct_space_state
	var parked: ParkedCars = _city.get_node("Neighborhood/ParkedCars")
	var ground: Array = (_city.get_node("Neighborhood") as CityBuilder).city.ground.road
	var road: Array[PackedVector2Array] = []
	for i in range(0, ground.size(), 6):
		road.append(PackedVector2Array([Vector2(ground[i], ground[i + 1]), Vector2(ground[i + 2], ground[i + 3]), Vector2(ground[i + 4], ground[i + 5])]))
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 0.8, 75.0)
	var best := Transform3D.IDENTITY
	var best_room := 0
	for spot in parked.spots:
		for side: float in [3.4, -3.4, 4.6, -4.6]:
			for back: float in [0.0, PI]:
				var place := spot.place * Transform3D(Basis(Vector3.UP, PI / 2.0 + back), Vector3(0, 0, side))
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = box
				query.collision_mask = 3
				query.transform = place.translated_local(Vector3(0, 0.6, 34.0))
				if not space.intersect_shape(query, 1).is_empty():
					continue
				# Turning left needs flat road on the left (+X), all along the way.
				var room := 0
				for x: float in [1.5, 3.0, 4.5, 6.0]:
					for z: float in [10.0, 18.0, 26.0, 34.0, 42.0]:
						var point := place * Vector3(x, 0, z)
						if road.any(func(t: PackedVector2Array) -> bool: return Geometry2D.point_is_inside_triangle(Vector2(point.x, point.z), t[0], t[1], t[2])):
							room += 1
				if room > best_room:
					best_room = room
					best = place
				if room >= 18:
					return best
	return best


func _release_all() -> void:
	for key in KEYS:
		Input.action_release(key)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, got: Variant = "") -> void:
	print("%s  %s" % ["ok  " if passed else "FAIL", what + ("" if passed else "   (got %s)" % [got])])
	if not passed:
		_failures += 1
