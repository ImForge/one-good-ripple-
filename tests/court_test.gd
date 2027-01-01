extends Node
## Watches a game of basketball, joins it, shoots, passes and leaves again.
##
##   godot --headless --fixed-fps 60 res://tests/court_test.tscn

var _failures := 0
var _baskets := 0
var _city: Node
var _player: Player


func _ready() -> void:
	_city = (load("res://scenes/city.tscn") as PackedScene).instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	(_city.get_node("StreetLife") as StreetLife).amounts = [0, 0, 0] as Array[int]
	(_city.get_node("Crowd") as Crowd).amounts = [2, 2, 2] as Array[int]
	(_city.get_node("Weather") as Weather).stays = Vector2(1e6, 1e6)
	(_city.get_node("Weather") as Weather).turn_to("sunny", 0.0)
	await _wait(1.0)
	var courts := (_city.get_node("Neighborhood") as CityBuilder).courts
	_check("there are six courts", courts.size() == 6)
	for court in courts:
		await _watch(court)
	# One court can have two unlucky minutes. All of them together can't.
	_check("they score", _baskets >= courts.size() * 2, "%d baskets on %d courts" % [_baskets, courts.size()])
	await _play(courts[0])
	await _come_and_go(courts[1])
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _watch(court: Court) -> void:
	_player.global_position = court.to_global(Vector3(0.0, 0.2, court.depth / 2.0 + 1.5))
	await _wait(2.0)
	var game := court.game
	_check("six people play", game != null and game.ballers.size() == 6)
	var seen := {}
	var holders := {}
	var outside := 0
	var crowded := 0
	var total := [0]
	game.scored.connect(func(_team: int) -> void: total[0] += 1)
	var moved := 0.0
	var before := game.ball.global_position
	for i in 1200:
		await _wait(0.1)
		seen[game.ball.state] = seen.get(game.ball.state, 0) + 1
		holders[game._holder] = true
		moved += before.distance_to(game.ball.global_position)
		before = game.ball.global_position
		var spot := court.to_local(game.ball.global_position)
		if absf(spot.x) > court.width / 2.0 or absf(spot.z) > court.depth / 2.0 or spot.y < 0.0 or not spot.is_finite():
			outside += 1
		for a in game.ballers:
			for b in game.ballers:
				if a != b and a.get_spot().distance_to(b.get_spot()) < 0.4:
					crowded += 1
	_check("the ball is held, passed, shot and loose", seen.size() == 4, seen)
	_check("everyone gets the ball", holders.size() >= 7, holders.size())
	_baskets += total[0]
	_check("they don't score all the time", total[0] <= 30, "%d in two minutes, %s" % [total[0], game.score])
	_check("the ball stays on the court", outside == 0, outside)
	_check("nobody runs through anybody", crowded < 200, crowded)
	_check("the ball never rests for long", moved > 200.0, moved)


func _play(court: Court) -> void:
	_player.global_position = court.to_global(Vector3(0.0, 0.1, 3.0))
	await _wait(1.0)
	_check("the screen asks you to join", court.can_use(_player) and court.get_prompt() == "Join the game")
	court.use(_player)
	var game := court.game
	_check("you take somebody's place", game.you != null and game.ballers.size() == 6 and is_instance_valid(game._bench))
	await _wait(3.0)
	game._pause = 0.0
	# Somebody passes when you call for it.
	game._take(game.ballers.filter(func(baller: Baller) -> bool: return baller.team == game.you.team and baller != game.you)[0])
	var got_it := false
	for i in 3: # A pass can be stolen, like in any game.
		game._must_clear = false
		game._holder.next_idea = 9.0
		await _wait(0.2)
		_press("block")
		for k in 20:
			await _wait(0.1)
			got_it = got_it or game._holder == game.you
		if got_it:
			break
		game._pause = 0.0
		game._take(game.ballers.filter(func(baller: Baller) -> bool: return baller.team == game.you.team and baller != game.you)[0])
	_check("a friend passes to you", got_it)
	var scored := 0
	var before := 0
	for i in 12:
		game._pause = 0.0
		game._take(game.you)
		_player.global_position = court.to_global(Vector3(0.0, 0.05, 0.5))
		before = game.score[game.you.team]
		await _wait(0.3)
		game._holder = game.you
		_press("punch")
		await _wait(0.67)
		_release("punch")
		await _wait(4.6)
		scored += int(game.score[game.you.team] != before)
	_check("good timing scores", scored >= 6, "%d of 12" % scored)
	_check("no punches during a game", not _player.fighter._can_act())
	court.use(_player)
	await _wait(0.5)
	_check("you can leave", game.you == null and _player.game == null and game.ballers.size() == 6 and _player.fighter._can_act())


func _come_and_go(court: Court) -> void:
	_player.global_position = court.to_global(Vector3(0.0, 0.2, 150.0))
	await _wait(1.5)
	_check("far away, nobody plays", court.game == null or court.game.is_queued_for_deletion())
	(_city.get_node("Weather") as Weather).turn_to("storm", 0.0)
	_player.global_position = court.to_global(Vector3(0.0, 0.1, 2.0))
	await _wait(1.5)
	_check("in the rain the court is empty", court.game != null and court.game.ballers.is_empty())
	court.use(_player)
	await _wait(4.0)
	court.game._take(court.game.you)
	_press("punch")
	await _wait(0.67)
	_release("punch")
	await _wait(3.0)
	_check("but you can shoot alone", court.game.you != null and court.game.score == [0, 0])
	_player.global_position += Vector3(0.0, 0.0, 60.0)
	await _wait(1.5)
	_check("walking off ends it", _player.game == null)


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)


func _release(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, value: Variant = "") -> void:
	print("%s  %s  (%s)" % ["ok   " if passed else "FAIL ", what, value])
	if not passed:
		_failures += 1
