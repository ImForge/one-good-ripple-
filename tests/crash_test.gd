extends Node
## Drives into things, and checks that both sides show it.
##
## Run it from a terminal in the project folder, and with --phone for the phone version:
##   godot --headless --fixed-fps 60 res://tests/crash_test.tscn

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _city: Node3D
var _player: Player
var _parked: ParkedCars
var _traffic: Traffic
var _crowd: Crowd


func _ready() -> void:
	_city = CITY.instantiate()
	for busy: String in ["StreetLife", "Flocks"]:
		_city.get_node(busy).free()
	add_child(_city)
	_player = _city.get_node("Player")
	_parked = _city.get_node("Neighborhood/ParkedCars")
	_traffic = _city.get_node("Traffic")
	_crowd = _city.get_node("Crowd")
	_traffic.amounts = [0, 0, 0]
	await _wait(0.5)
	for car: TrafficCar in _traffic.cars.duplicate():
		_traffic.remove(car)

	var only := Array(OS.get_cmdline_user_args()).filter(func(word: String) -> bool: return not word.begins_with("--"))
	for part: String in ["dents", "wall", "parked", "bike", "traffic", "person", "ride", "cleanup"]:
		if only.is_empty() or part in only:
			print("- ", part)
			await call("_test_" + part)
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	# Closing the game while a car is being drawn must not hang.
	KnockedCar.prepare("suv", Color(0.11, 0.22, 0.33), false)
	get_tree().quit(0 if _failures == 0 else 1)


## The metal itself: corners move in, nothing tears, and the people inside keep their room.
func _test_dents() -> void:
	for type: String in CarShape.TYPES:
		var car := _make_car(type, Transform3D(Basis.IDENTITY, Vector3(0, 60, 0)))
		car.freeze = true
		var body := car.find_child("Body", true, false) as MeshInstance3D
		var before := body.mesh.get_aabb()
		var nose := CrashSense.get_half(car).y
		Damage.of(car).hit(car.global_transform * Vector3(0, 0.6, nose), -car.global_basis.z, 12.0)
		var start := Time.get_ticks_msec()
		await _settle(car)
		var after := body.mesh.get_aabb()
		_check("%s: the nose is pushed in" % type, before.end.x - after.end.x > 0.12, before.end.x - after.end.x)
		_check("%s: no corner flies away" % type, before.grow(0.3).encloses(after), after)
		_check("%s: scratches are drawn" % type, body.get_surface_override_material(0) != null and body.get_surface_override_material(0).next_pass != null)
		print("      (bending took %d ms)" % (Time.get_ticks_msec() - start))
		var fine := CarParts.make_body(type, Color.RED, false, true) as MeshInstance3D
		_check("%s: another car of this kind is still whole" % type, fine.mesh.get_aabb().is_equal_approx(before))
		fine.free()
		Damage.of(car).repair()
		_check("%s: it can be repaired" % type, body.mesh.get_aabb().is_equal_approx(before) and Damage.find(car) == null)
		car.queue_free()


func _test_wall() -> void:
	var road := _find_road()
	var wall := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 3, 1)
	var shape := CollisionShape3D.new()
	shape.shape = box
	wall.add_child(shape)
	_city.add_child(wall)
	wall.global_transform = road.translated_local(Vector3(0, 1.5, 22.0))
	await _wait(0.1)
	var car := _make_car("sedan", road)
	await _launch(car, road.basis.z * 14.0)
	await _wait(1.8)
	await _settle(car)
	var damage := Damage.find(car)
	_check("a wall at 14 m/s dents the car", damage != null and damage.total > 0.2, damage.total if damage else 0.0)
	_check("the mark is on the nose", damage != null and damage.marks.any(func(mark: Dictionary) -> bool: return mark.at.z > 1.6), damage.marks if damage else null)
	_check("the engine suffers", damage != null and damage.engine < 0.9, damage.engine if damage else 1.0)
	_check("the car stays on its wheels", car.global_basis.y.y > 0.9, car.global_basis.y.y)
	_check("the driver is still inside", car.driver == _player)
	await _get_out(car)
	car.free()
	# Along the wall: scratches, and hardly a dent. It starts beside it, or it could hit the end of the wall head on.
	box.size = Vector3(18, 3, 1)
	var second := _make_car("suv", road.translated_local(Vector3(-0.15, 0, -5.5)).rotated_local(Vector3.UP, 0.07))
	wall.global_transform = road.translated_local(Vector3(0.91 + 0.5, 1.5, 0.0)) * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	await _launch(second, second.global_basis.z * 10.0)
	await _wait(1.4)
	await _settle(second)
	damage = Damage.find(second)
	_check("rubbing along a wall scratches the side", damage != null and damage.marks.any(func(mark: Dictionary) -> bool: return mark.at.x > 0.7), damage.marks if damage else null)
	_check("but doesn't crush it", damage == null or damage.total < 0.25, damage.total if damage else 0.0)
	wall.free()
	await _get_out(second)
	second.free()


func _test_parked() -> void:
	var spot := _parked.spots[0]
	for other in _parked.spots:
		if _is_free(other.place * Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, 0, 5.5)), 4.0):
			spot = other
			break
	var place := spot.place
	var count := _parked.spots.size()
	var road := Transform3D(place.basis, place * Vector3(0.3, 0.1, 6.0)).rotated_local(Vector3.UP, PI)
	var car := _make_car("sedan", road)
	await _launch(car, road.basis.z * 9.0)
	await _wait(1.0)
	var real := _find_near(place.origin, car)
	_check("a parked car becomes real when you hit it", real != null and _parked.spots.size() == count - 1, _parked.spots.size() - count)
	if real:
		await _settle(real)
		_check("it is pushed away", real.global_position.distance_to(place.origin) > 0.15, real.global_position.distance_to(place.origin))
		_check("it has dents", Damage.find(real) != null and Damage.find(real).total > 0.05, Damage.find(real))
		_check("your car too", Damage.find(car) != null and Damage.find(car).total > 0.05)
		_check("its alarm goes off", real.has_node("CarAlarm"))
		_check("some of your paint sticks to it", Damage.find(real) != null and Damage.find(real).marks.any(func(mark: Dictionary) -> bool: return mark.paint.a > 0.0))
	await _get_out(car)
	car.free()


func _test_bike() -> void:
	for type: String in ["motorcycle", "bicycle"]:
		var road := _find_road()
		var bike := Bike.new()
		bike.setup(type, Color.RED)
		_city.add_child(bike)
		bike.global_transform = road.translated_local(Vector3(0.3, 0.0, 9.0)).rotated_local(Vector3.UP, 1.2)
		_go_to(road * Vector3(5, 0.2, 0))
		await _wait(0.4)
		var at := bike.global_position
		var car := _make_car("sedan", road)
		await _launch(car, road.basis.z * 11.0)
		await _wait(3.0)
		await _settle(bike)
		_check("the %s falls over" % type, bike.is_fallen and bike.global_basis.y.y < 0.6, bike.global_basis.y.y)
		_check("it is thrown away", bike.global_position.distance_to(at) > 1.0, bike.global_position.distance_to(at))
		_check("it lies on the ground", absf(bike.global_position.y - at.y) < 0.8, bike.global_position.y)
		var lowest := INF
		for look: MeshInstance3D in bike.find_children("*", "MeshInstance3D", true, false):
			for corner in look.mesh.get_faces():
				lowest = minf(lowest, (look.global_transform * corner).y)
		_check("it doesn't float", lowest - at.y < 0.08 and lowest - at.y > -0.15, [lowest - at.y, bike.global_basis.y, bike.freeze])
		_check("it is scratched", Damage.find(bike) != null and not Damage.find(bike).marks.is_empty())
		_check("and so is the car", Damage.find(car) != null and not Damage.find(car).marks.is_empty())
		_check("the car isn't stopped by it", car.global_position.distance_to(road.origin) > 9.0, car.global_position.distance_to(road.origin))
		await _get_out(car)
		_go_to(bike.global_position + Vector3.UP * 0.3)
		_check("you can pick it up", bike.get_handle().get_prompt().begins_with("Pick up"), bike.get_handle().get_prompt())
		bike.get_handle().use(_player)
		await _wait(1.2)
		_check("it stands again", not bike.is_fallen and bike.global_basis.y.y > 0.97, bike.global_basis.y.y)
		car.free()
		# Ride it where there is room.
		bike.global_transform = road
		bike.reset_physics_interpolation()
		bike.enter(_player)
		await _wait(1.2)
		Input.action_press("move_forward")
		await _wait(1.5)
		Input.action_release("move_forward")
		_check("and you can still ride it", bike.driver == _player and bike.get_forward_speed() > 2.0 and bike.global_basis.y.y > 0.95, [bike.get_forward_speed(), bike.global_basis.y.y])
		bike.linear_velocity = Vector3.ZERO
		await _get_out(bike)
		bike.free()


func _test_traffic() -> void:
	var lane: Traffic.Lane = null
	for other in _traffic.lanes:
		if other.length > 60.0 and (lane == null or other.points[0].length() < lane.points[0].length()):
			lane = other
	var people := _crowd.people.size()
	_go_to(TrafficCar.read_path(lane.points, 30.0) + Vector3(6, 0.3, 6))
	await _wait(0.3)
	var target: TrafficCar = null
	while target == null or target.is_bike():
		if target:
			_traffic.remove(target)
			await _wait(0.1)
		target = _traffic.add(lane, 30.0)
	target.limit = 0.0
	target.speed = 0.0
	var car := _make_car("suv", target.global_transform.translated_local(Vector3(0.2, 0.1, -9.0)))
	await _launch(car, car.global_basis.z * 10.0)
	await _wait(1.2)
	_check("a car in traffic becomes real when you hit it", target == null or not is_instance_valid(target))
	var real := _find_near(car.global_position, car)
	_check("it has dents", real != null and Damage.find(real) != null and Damage.find(real).total > 0.05)
	await _wait(1.5)
	_check("its driver gets out", _crowd.people.any(func(person: Person) -> bool: return person.global_position.distance_to(car.global_position) < 14.0 and person.is_speaking()), _crowd.people.size() - people)
	await _get_out(car)
	car.free()


func _test_person() -> void:
	var road := _find_road()
	var person := _crowd.make_known(Looks.ALL[0])
	_go_to(road * Vector3(8, 0.3, 0))
	person.start_standing(road * Vector3(0, 0, 8.0), 0.0, ["idle"])
	var car := _make_car("sedan", road)
	await _launch(car, road.basis.z * 12.0)
	person.start_standing(road * Vector3(0, 0, 8.0), 0.0, ["idle"])
	var highest := 0.0
	for i in 60:
		if highest == 0.0 and car.global_position.distance_to(road * Vector3(0, 0, 8.0)) > 3.4:
			person.start_standing(road * Vector3(0, 0, 8.0), 0.0, ["idle"]) # Or they jump aside in time.
		await get_tree().physics_frame
		highest = maxf(highest, person.global_position.y)
	_check("a person is thrown over", person.state == Person.State.TROUBLE and highest > 0.5, [person.state, highest])
	_check("the hood keeps a mark", Damage.find(car) != null and not Damage.find(car).marks.is_empty())
	await _wait(11.0)
	_check("and gets up again", person.state != Person.State.TROUBLE or person.trouble.mode != Trouble.Mode.DOWN, person.state)
	await _get_out(car)
	car.free()


func _test_ride() -> void:
	var road := _find_road()
	var wall := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 1.2, 1)
	var shape := CollisionShape3D.new()
	shape.shape = box
	wall.add_child(shape)
	_city.add_child(wall)
	wall.global_transform = road.translated_local(Vector3(0, 0.6, 18.0))
	var bike := Bike.new()
	bike.setup("motorcycle", Color.BLUE)
	_city.add_child(bike)
	bike.global_transform = road
	await _get_in(bike)
	bike.linear_velocity = road.basis.z * 14.0
	await _wait(1.6)
	_check("hitting a wall throws you off", _player.vehicle == null and bike.driver == null and _player.is_down, _player.vehicle)
	_check("the motorcycle falls", bike.is_fallen)
	await _wait(6.5)
	_check("you get up again", not _player.is_down and _player.is_on_floor() and _player.fighter.health > 0.0, [_player.is_down, _player.fighter.health])
	_check("the map didn't swallow you", _player.global_position.y > -0.5, _player.global_position.y)
	wall.free()
	bike.free()


func _test_cleanup() -> void:
	var spot := _parked.spots[5]
	var count := _parked.spots.size()
	_go_to(spot.place.origin + Vector3(0, 0.3, 4))
	await _wait(0.2)
	_parked.knock(spot)
	await _wait(1.5)
	_check("a wreck stays while you are near", _parked.spots.size() == count - 1)
	_go_to(spot.place.origin + Vector3(200, 0.3, 0))
	await _wait(2.5)
	_check("far away it is parked again", _parked.spots.size() == count and spot.shape != null, _parked.spots.size() - count)


# ---------- Helpers ----------

func _make_car(type: String, place: Transform3D) -> Car:
	var car := Car.new()
	car.setup(Color(0.10, 0.20, 0.55), type)
	_city.add_child(car)
	car.global_transform = place.translated_local(Vector3.UP * 0.08)
	car.reset_physics_interpolation()
	return car


func _get_in(vehicle: Vehicle) -> void:
	_go_to(vehicle.global_transform * Vector3(1.6, 0.1, 0.0))
	await _wait(0.1)
	vehicle.enter(_player)
	await _wait(1.7)


## Without a driver the parking brake is on, so the cars in these tests always have one.
func _launch(car: Vehicle, velocity: Vector3) -> void:
	await _get_in(car)
	car.linear_velocity = velocity


func _get_out(vehicle: Vehicle) -> void:
	vehicle.linear_velocity = Vector3.ZERO
	await _wait(0.3)
	vehicle.linear_velocity = Vector3.ZERO
	if not vehicle.leave():
		vehicle.throw_driver(Vector3.ZERO)
	await _wait(1.5)


func _settle(vehicle: Node3D) -> void:
	var start := Time.get_ticks_msec()
	while Damage.find(vehicle) and not Damage.find(vehicle).is_settled() and Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame


func _find_near(where: Vector3, but: Node3D) -> Vehicle:
	var best: Vehicle = null
	for vehicle: Vehicle in get_tree().get_nodes_in_group(Vehicle.GROUP):
		if vehicle != but and vehicle is Car and vehicle.global_position.distance_to(where) < 9.0:
			if best == null or vehicle.global_position.distance_to(where) < best.global_position.distance_to(where):
				best = vehicle
	return best


func _go_to(where: Vector3) -> void:
	_player.global_position = where
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _is_free(place: Transform3D, reach: float) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 0.9, reach)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 3
	query.transform = place.translated_local(Vector3(0, 0.75, 0))
	return _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## 40 m of free street, beside the parked cars.
func _find_road() -> Transform3D:
	for spot in _parked.spots:
		for side: float in [3.4, -3.4]:
			var place := spot.place * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0, side))
			if _is_free(place.translated_local(Vector3(0, 0, 16.0)), 42.0):
				return place
	return Transform3D.IDENTITY


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, got: Variant = "") -> void:
	print("%s  %s" % ["ok  " if passed else "FAIL", what + ("" if passed else "   (got %s)" % [got])])
	if not passed:
		_failures += 1
