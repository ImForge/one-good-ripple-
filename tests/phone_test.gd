extends Node
## Plays the texts, the bench and the three quests from start to finish.
##
##   godot --headless --fixed-fps 60 res://tests/phone_test.tscn [-- phone|dog|ride|date]

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _city: Node3D
var _player: Player
var _life: StreetLife
var _phone: Phone
var _hud: Hud


func _ready() -> void:
	_city = CITY.instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_life = _city.get_node("StreetLife")
	_life.amounts = [0, 0, 0] as Array[int]
	_life._next_visit = INF
	_phone = _city.get_node("Phone")
	_phone._next_text = INF
	_hud = _city.get_node("Hud")
	await _wait(1.5)
	var only := OS.get_cmdline_user_args()
	for part: Array in [["phone", _test_phone], ["bench", _test_bench], ["dog", _test_dog], ["ride", _test_ride], ["date", _test_date]]:
		if only.is_empty() or part[0] in only:
			await (part[1] as Callable).call()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## Answers every conversation in every possible way.
func _test_phone() -> void:
	var count := 0
	var before := _life.ripples
	_phone.set_open(true)
	_check("an empty phone opens", _phone.is_open)
	var conversations: Array[Dictionary] = [Texts.FIRST]
	conversations.append_array(Texts.ANY)
	conversations.append_array(Texts.AFTER.values())
	for conversation in conversations:
		for path in _get_paths(conversation.replies):
			_phone.receive(conversation)
			_phone._show(_phone.chats[0])
			for number: int in path:
				await _finish_typing()
				_phone.answer(number)
			await _finish_typing()
			_check("%s %s ends" % [conversation.from, path], _phone.open_chat.replies.is_empty())
			count += 1
	_check("every answer works", count > 30, count)
	_check("kind answers make ripples", _life.ripples > before + 5, _life.ripples)
	_check("the way to the gym shows", not _hud._guide.is_empty())
	var gym: Vector3 = _hud._guide.spot
	_player.global_position = gym + Vector3.UP * 0.3
	await _wait(0.5)
	_check("and is gone when you are there", _hud._guide.is_empty() and _player.is_on_floor())
	_phone.set_open(false)
	_life._promised.clear()


func _get_paths(replies: Array) -> Array[Array]:
	var paths: Array[Array] = []
	for i in replies.size():
		if replies[i].has("replies"):
			for rest in _get_paths(replies[i].replies):
				paths.append([i] + rest)
		else:
			paths.append([i])
	return paths


func _finish_typing() -> void:
	while not _phone.open_chat.coming.is_empty():
		_phone.open_chat.wait = 0.0
		await get_tree().process_frame


func _test_bench() -> void:
	var crowd: Crowd = _city.get_node("Crowd")
	var bench := crowd.find_free_bench(_player.global_position, 1000.0)
	_player.global_position = bench * Vector3(0.0, 0.05, 0.8)
	await _wait(0.6)
	var seats: BenchSeats = _city.get_node("BenchSeats")
	_check("a bench offers a seat", seats.can_use(_player))
	seats.use(_player)
	await _wait(1.0)
	_check("you sit on the bench", _player.station == seats and _player.global_position.distance_to(bench.origin) < 0.1)
	Input.action_press("move_forward")
	await _wait(0.5)
	Input.action_release("move_forward")
	_check("walking stands you up", _player.station == null and _player.is_on_floor(), _player.global_position)


func _test_dog() -> void:
	var act: Act = await _start("lost_dog")
	var ripples := _life.ripples
	act.use(act.actors[0], _player)
	_check("the dog is out there", act.dog != null and act.must_stay)
	await _wait(1.0)
	_check("a goal shows", not act.get_goal().is_empty(), act.get_goal())
	_player.global_position = act.dog.global_position + Vector3(0.8, 0.2, 0.0)
	await _wait(1.0)
	_check("you can call him", act._call.can_use(_player))
	act._call.use(_player)
	await _walk_to(act.actors[0].global_position, 60.0)
	await _wait(3.0)
	var owner_spot: Vector3 = act.owner_of_dog.global_position
	_check("Biscuit is home", act.step == 3, [act.step, act.dog.global_position.distance_to(_player.global_position), _player.global_position.distance_to(owner_spot)])
	_check("that made a ripple", _life.ripples == ripples + 1)


func _test_ride() -> void:
	var act: Act = await _start("need_a_ride")
	var ripples := _life.ripples
	act.use(act.actors[0], _player)
	var cars: ParkedCars = _city.find_children("*", "ParkedCars", true, false)[0]
	var spot := cars.find_nearest(act.nurse.global_position)
	_player.global_position = cars._get_door(spot) + Vector3.UP * 0.2
	await _wait(0.5)
	cars.use(_player)
	await _wait(2.0)
	var car := _player.vehicle as Car
	_check("you are in a car", car != null)
	if car == null:
		return
	# Drive over, without the driving.
	_move_car(car, act.nurse.global_position + Vector3(1.0, 0.0, 0.0))
	await _wait(1.5)
	_check("the nurse gets in", act.step == 2, act.step)
	_check("and sits next to you", act.nurse.global_position.distance_to(_player.global_position) < 1.0, act.nurse.global_position.distance_to(_player.global_position))
	_move_car(car, act.goal + Vector3(3.0, 0.0, 0.0))
	await _wait(3.0)
	_check("the nurse arrives", act.step == 3, act.step)
	_check("on the sidewalk", _life.is_walkable(act.nurse.global_position) and act.nurse.global_basis.is_equal_approx(Basis.IDENTITY), act.nurse.global_position)
	_check("that made a ripple too", _life.ripples == ripples + 1)
	car.leave()
	await _wait(0.5)


func _move_car(car: Car, where: Vector3) -> void:
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(Basis.IDENTITY, where + Vector3.UP * 0.8)
	car.reset_physics_interpolation()


func _test_date() -> void:
	_life.promise("your_date")
	await _wait(6.0)
	var dates := _life.acts.filter(func(act: Act) -> bool: return act.get_meta("act") == "your_date")
	_check("Maya is waiting", dates.size() == 1)
	if dates.is_empty():
		return
	var act: Act = dates[0]
	_player.global_position = act._seat.global_transform * Vector3(0.8, 0.2, 0.3)
	await _wait(1.0)
	act._seat.use(_player)
	var ripples := _life.ripples
	for part in 3:
		for i in 300:
			if _hud.is_asking():
				break
			await _wait(0.1)
		_check("she asks something (%d)" % (part + 1), _hud.is_asking())
		_hud.choose(2 if part == 1 else 0)
		await _wait(0.2)
	await _wait(8.0)
	_check("a good date", act._is_done and _life.ripples == ripples + 1, act._score)
	act._seat.use(_player)
	await _wait(10.0)
	_check("she texts you afterwards", _phone.chats.any(func(chat: Phone.Chat) -> bool: return chat.who == "Maya"))


func _start(act_name: String) -> Act:
	var act: Act = null
	for i in 60:
		act = _life.start(act_name)
		if act:
			break
		await _wait(0.1)
	_check("%s starts" % act_name, act != null)
	_player.global_position = act.global_position + Vector3(0.0, 0.2, -1.2)
	await _wait(1.0)
	return act


## Moves along the sidewalks at running speed.
func _walk_to(goal: Vector3, seconds: float) -> void:
	var path := (_city.get_node("Walkways") as Walkways).find_path(_player.global_position, goal)
	var step := 4.5 / Engine.physics_ticks_per_second
	var left := seconds
	for point in path:
		while left > 0.0 and Vector2(point.x - _player.global_position.x, point.z - _player.global_position.z).length() > 0.3:
			_player.global_position = _player.global_position.move_toward(Vector3(point.x, _player.global_position.y, point.z), step)
			left -= 1.0 / Engine.physics_ticks_per_second
			await get_tree().physics_frame


func _check(what: String, is_good: bool, details: Variant = null) -> void:
	print(("ok    " if is_good else "FAIL  ") + what + ("" if details == null else "  (%s)" % [details]))
	if not is_good:
		_failures += 1


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
