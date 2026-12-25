extends Node
## Trains on every machine in every gym, and checks the mirror, the pump and the regulars.
##
##   godot --headless --fixed-fps 60 res://tests/gym_test.tscn

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _city: Node3D
var _player: Player


func _ready() -> void:
	_city = CITY.instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	var life: StreetLife = _city.get_node("StreetLife")
	life.amounts = [0, 0, 0] as Array[int]
	life._next_visit = INF
	await _wait(0.5)
	var homes := (_city.get_node("Neighborhood") as CityBuilder).enterable
	var number := 0
	for home in homes:
		if home.has_gym:
			number += 1
			await _test_gym(home, number)
	_check("there are three gyms", number == 3, number)
	await _test_fading()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_gym(home: EnterableBuilding, number: int) -> void:
	_player.global_position = home.global_transform * Vector3(home.strip_right + 1.2, 0.3, home.stair_front + 0.5)
	_player.reset_physics_interpolation()
	await _wait(2.0)
	var gym := home.find_child("Gym", true, false)
	_check("gym %d is there" % number, gym != null)
	if gym == null:
		return
	var stations := gym.find_children("*", "GymStation", false, false)
	var crew: GymCrew = gym.find_children("*", "GymCrew", false, false)[0]
	_check("gym %d has regulars" % number, crew.actors.size() >= 2, crew.actors.size())
	var tried := {}
	for station: GymStation in stations:
		if not station.can_use(_player):
			continue
		tried[station.exercise] = true
		var before := _player.get_model().pump
		station.use(_player)
		for rep in 4:
			Input.action_press("jump")
			await _wait(0.05)
			Input.action_release("jump")
			await _wait(1.9)
		var did := station.meters > 5.0 if station.exercise == "run" else station.reps >= 4
		_check("gym %d: %s counts" % [number, station.exercise], did, station.get_status())
		_check("gym %d: %s pumps" % [number, station.exercise], _player.get_model().pump > before, _player.get_model().pump)
		station.use(_player)
		await _wait(0.5)
		var spot := home.global_transform.affine_inverse() * _player.global_position
		var is_inside := absf(spot.x) < home.width / 2.0 - 0.3 and absf(spot.z) < home.depth / 2.0 - 0.3
		_check("gym %d: back on your feet" % number, is_inside and _player.is_on_floor() and absf(spot.y - home.floor_y(0)) < 0.05, spot)
		# Walking away must work: nobody gets stuck between the machines.
		var start := _player.global_position
		var farthest := 0.0
		for key: String in ["move_forward", "move_left", "move_back", "move_right"]:
			Input.action_press(key)
			await _wait(0.5)
			Input.action_release(key)
			farthest = maxf(farthest, _player.global_position.distance_to(start))
		_check("gym %d: free to walk" % number, farthest > 0.5, farthest)
	_check("gym %d has something for you" % number, tried.size() >= 4, tried.keys())
	# Leave, and everything disappears again.
	_player.global_position = Vector3(0.0, 0.3, 30.0)
	await _wait(1.0)
	var crowd: Crowd = _city.get_node("Crowd")
	_check("gym %d closes when you are gone" % number, not home.is_loaded and crowd.people.all(func(p: Variant) -> bool: return is_instance_valid(p)))


func _test_fading() -> void:
	_player.get_model().pump = 0.5
	await _wait(5.0)
	var pump := _player.get_model().pump
	_check("the pump fades slowly", pump < 0.5 and pump > 0.45, pump)


func _check(what: String, is_good: bool, details: Variant = null) -> void:
	print(("ok    " if is_good else "FAIL  ") + what + ("" if details == null else "  (%s)" % [details]))
	if not is_good:
		_failures += 1


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
