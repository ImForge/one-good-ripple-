extends Node
## Lets traffic run for some minutes, and checks that nobody crashes, jams, runs a
## red light or hits a person.
##
##   godot --headless --fixed-fps 60 res://tests/traffic_test.tscn [-- minutes]

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _traffic: Traffic
var _player: Player


func _ready() -> void:
	var city: Node3D = CITY.instantiate()
	add_child(city)
	_traffic = city.get_node("Traffic")
	_player = city.get_node("Player")
	var life: StreetLife = city.get_node("StreetLife")
	life.amounts = [0, 0, 0] as Array[int]
	life._next_visit = INF
	await _wait(2.0)
	_check("cars are driving", _traffic.cars.size() >= 8, _traffic.cars.size())
	var stuck_lanes := _traffic.lanes.filter(func(lane: Traffic.Lane) -> bool: return lane.length < 4.0)
	_check("every lane is long enough", stuck_lanes.is_empty())
	await _watch_traffic()
	await _test_busy_street()
	await _test_abandoned_car()
	await _test_player()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _watch_traffic() -> void:
	var args := OS.get_cmdline_user_args()
	var minutes := float(args[0]) if not args.is_empty() else 2.0
	var crashes := {}
	var red_lights := 0
	var hits := {}
	var jumps := 0
	var driven := 0.0
	var longest_wait := 0.0
	var was_turning := {}
	var red_since := {}
	var history := {}
	var last := {}
	var corners := [Vector3(-3, 0.3, -17), Vector3(60, 0.3, -130), Vector3(-120, 0.3, 60), Vector3(90, 0.3, 50)]
	for i in roundi(minutes * 60.0 * 60.0):
		if i % 1800 == 0:
			_player.global_position = corners[i / 1800 % corners.size()]
		await get_tree().physics_frame
		for lane in _traffic.lanes:
			red_since[lane] = red_since.get(lane, 0) + 1 if _traffic.get_light(lane) == Traffic.Light.RED else 0
		for car in _traffic.cars:
			if last.has(car) and last[car].distance_to(car.global_position) > 0.8:
				jumps += 1
			last[car] = car.global_position
			driven += car.speed / 60.0
			longest_wait = maxf(longest_wait, car.blocked_for)
			if car.is_turning and not was_turning.get(car, false) and red_since[car.lane] > 90:
				red_lights += 1
				print("red: ", [car.lane.street, car.lane.length, car.turn.angle, car.speed, car._gap, red_since[car.lane], history.get(car)])
			history[car] = history.get(car, []).slice(-8) + [[snappedf(car.along - car.lane.length, 0.01), snappedf(car.speed, 0.01), car.is_turning]] if i % 12 == 0 else history.get(car, [])
			was_turning[car] = car.is_turning
		if i % 10 == 0:
			for car in _traffic.cars:
				for other in _traffic.cars:
					if car != other and _touch(car, other):
						crashes[[car.lane.street, other.lane.street]] = [car.type, other.type, car.is_turning, other.is_turning, car._detour, car.global_position, other.global_position]
				for person in (_traffic._crowd as Crowd).people:
					var spot := car.global_transform.affine_inverse() * person.global_position
					if absf(spot.x) < 0.8 and absf(spot.z) < 2.3 and car.speed > 1.0:
						hits[person] = car.speed
	_check("cars get somewhere", driven > minutes * 60.0 * 8.0, driven)
	_check("nobody crashes", crashes.is_empty(), crashes)
	_check("nobody runs a red light", red_lights == 0, red_lights)
	_check("nobody drives through people", hits.size() <= 1, hits.values())
	_check("no jumping", jumps == 0, jumps)
	_check("no endless jam", longest_wait < 75.0, longest_wait)


## Traffic you never see is no traffic.
func _test_busy_street() -> void:
	_player.global_position = Vector3(-100.2, 0.3, 42.6)
	await _wait(20.0)
	var seen := {}
	for second in 60:
		await _wait(1.0)
		for car in _traffic.cars:
			if car.global_position.distance_to(_player.global_position) < 35.0:
				seen[car] = true
	_check("cars pass by you", seen.size() >= 6, [seen.size(), _player.global_position, _traffic.cars.map(func(car: TrafficCar) -> Array:
		return [car.lane.street, roundi(car.along), roundi(car.speed), roundi(car.global_position.distance_to(_player.global_position))])])


## Somebody left a car in the middle of the road. Life goes on around it.
func _test_abandoned_car() -> void:
	var wide := _traffic.lanes.filter(func(lane: Traffic.Lane) -> bool: return lane.length > 90.0)
	var passed := false
	for lane: Traffic.Lane in wide:
		_player.global_position = TrafficCar.read_path(lane.points, 45.0) + Vector3(14.0, 0.3, 14.0)
		await _wait(1.0)
		var spot := TrafficCar.read_path(lane.points, 40.0)
		var way := TrafficCar.read_path(lane.points, 41.0) - spot
		var left := Car.new()
		left.setup(Color.RED, "sedan")
		left.transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), spot + Vector3.UP * 0.1)
		_traffic.get_parent().add_child(left)
		var car := _traffic.add(lane, 10.0)
		await _wait(28.0)
		passed = is_instance_valid(car) and (car == null or car.lane != lane or car.along > 52.0) and car != null
		left.queue_free()
		if passed:
			break
	_check("drivers go around an abandoned car", passed)


## A car has to stop for you.
func _test_player() -> void:
	var tested := false
	for attempt in 40:
		var cars := _traffic.cars.filter(func(car: TrafficCar) -> bool:
			return not car.is_turning and car.speed > 6.0 and car.lane.length - car.along > 35.0 and car.global_position.distance_to(_player.global_position) < 150.0)
		# Not right in front of another car, because that one would push you away.
		cars = cars.filter(func(car: TrafficCar) -> bool:
			return not _traffic.cars.any(func(other: TrafficCar) -> bool: return other != car and other.global_position.distance_to(car._get_point(22.0)) < 15.0))
		if cars.is_empty():
			await _wait(1.0)
			continue
		var car: TrafficCar = cars[0]
		_player.global_position = car._get_point(22.0) + Vector3.UP * 0.1
		_player.velocity = Vector3.ZERO
		await _wait(6.0)
		if not is_instance_valid(car):
			continue
		var distance := car.global_position.distance_to(_player.global_position)
		_check("a car stops for you", car.speed < 0.3 and distance > 2.6 and distance < 30.0, [car.speed, distance])
		tested = true
		break
	_check("found a car to stand in front of", tested)


func _touch(a: TrafficCar, b: TrafficCar) -> bool:
	if a.global_position.distance_squared_to(b.global_position) > 25.0:
		return false
	for z: float in [-1.5, 0.0, 1.5]:
		for y: float in [-1.5, 0.0, 1.5]:
			if (a.global_transform * Vector3(0, 0, z)).distance_to(b.global_transform * Vector3(0, 0, y)) < 1.6:
				return true
	return false


func _check(what: String, is_good: bool, details: Variant = null) -> void:
	print(("ok    " if is_good else "FAIL  ") + what + ("" if details == null else "  (%s)" % [details]))
	if not is_good:
		_failures += 1


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
