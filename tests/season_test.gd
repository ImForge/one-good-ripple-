extends Node
## Goes through the whole year: leaves, snow, heaps in the corners, snowmen and the thaw.
##
##   godot --headless --fixed-fps 60 res://tests/season_test.tscn
## "-- year" or "-- people" runs only a part.

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _city: Node3D
var _player: Player
var _life: StreetLife
var _crowd: Crowd
var _weather: Weather
var _seasons: Seasons


func _ready() -> void:
	_city = CITY.instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_life = _city.get_node("StreetLife")
	_crowd = _city.get_node("Crowd")
	_weather = _city.get_node("Weather")
	_seasons = _city.get_node("Seasons")
	_weather.stays = Vector2(1e6, 1e6)
	_life.amounts = [0, 0, 0] as Array[int]
	_life._next_visit = INF
	await _wait(1.0)
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "year" in only:
		_test_year()
		await _test_snow()
		await _test_heaps()
		await _test_thaw()
	if only.is_empty() or "people" in only:
		_seasons.turn_to("winter", 0.0)
		await _test_snowman()
		await _test_snowballs()
		await _test_melting()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_year() -> void:
	_check("tests begin in summer, without snow", _seasons.season == "summer" and _seasons.cover == 0.0)
	_check("the date gives a real season", Seasons.get_season_outside() in Seasons.ALL)
	var seen: Array[String] = []
	for i in 4:
		seen.append(_seasons.season)
		_seasons.turn_to(_seasons.get_next(), 0.0)
	_check("four seasons, and then the first again", ", ".join(seen) == "summer, autumn, winter, spring" and _seasons.season == "summer", seen)
	var wrong := 0
	for season: String in Seasons.ALL:
		_seasons.turn_to(season, 0.0)
		var snows := 0
		for i in 200:
			_weather.kind = "cloudy"
			var kind := _weather._choose()
			snows += int(kind == "snow")
			wrong += int(kind == "storm" and season == "winter")
		wrong += int((snows > 0) != (season == "winter"))
	_check("it only snows in winter, and never storms then", wrong == 0, wrong)
	_seasons.turn_to("autumn", 0.0)
	_seasons._left = 0.0
	_seasons._process(0.01)
	_check("autumn turns into winter by itself", _seasons.season == "winter")


func _test_snow() -> void:
	_seasons.turn_to("summer", 0.0)
	_seasons.turn_to("winter", 6.0)
	_check("winter brings snow", _weather.kind == "snow")
	await _wait(20.0)
	_check("flakes fall", _weather.snow > 0.5 and _weather._flakes.emitting, _weather.snow)
	_check("the ground turns white", _seasons.cover > 0.8, _seasons.cover)
	_check("the trees are bare", _seasons.bare == 1.0)
	_check("no umbrellas for a little snow", not _crowd.people.any(func(p: Person) -> bool: return p._umbrella != null))
	var scarves := _crowd.people.filter(func(p: Person) -> bool: return p.has_meta("scarf")).size()
	_check("people wear scarves", scarves > _crowd.people.size() * 0.3, "%d of %d" % [scarves, _crowd.people.size()])
	var before := _seasons._tracks.stamped
	_player.global_position = Vector3(3.3, 0.3, 10.8)
	Input.action_press("move_forward")
	await _wait(3.0)
	Input.action_release("move_forward")
	_check("steps leave footprints", _seasons._tracks.stamped >= before + 4, _seasons._tracks.stamped - before)


func _test_heaps() -> void:
	var heaps := _seasons._heaps
	for i in 20:
		if not heaps.is_done:
			await _wait(1.0)
	_check("snow piles up in real corners", heaps.is_done and heaps.corner_spots.size() > 30, heaps.corner_spots.size())
	var total := 0
	var blocked := 0
	for spot in heaps.spots:
		total += 1
		for door in heaps._doors:
			blocked += int(Vector2(spot.x - door.x, spot.z - door.z).length() < 1.2 and spot.y < 0.3)
	_check("but never in front of a door", blocked == 0 and total > 1000, "%d heaps, %d in the way" % [total, blocked])


func _test_snowman() -> void:
	await get_tree().physics_frame
	var spot := Vector3.INF
	for i in 20:
		if not spot.is_finite():
			spot = _seasons.find_lawn(_player.global_position, 5.0, 150.0, 2.7)
	_check("there is room on the grass", spot.is_finite(), spot)
	_player.global_position = spot + Vector3(0.0, 0.2, -2.9)
	var act := _life.start("snowman", spot)
	var ripples := _life.ripples
	await _wait(3.0)
	_check("they roll the first ball", act.snowman.balls.size() == 1 and act.snowman.balls[0].scale.x > 0.2, act.snowman.balls[0].scale.x)
	_check("you can help", act._helper.can_use(_player))
	act._helper.use(_player)
	var snowman: Snowman = act.snowman
	for i in 60:
		if not snowman.is_complete() or _seasons.snowmen.is_empty():
			await _wait(1.0)
	_check("the snowman is done", snowman.is_complete() and snowman.balls.size() == 3 and snowman in _seasons.snowmen)
	_check("the balls are on top of each other", snowman.balls[2].position.is_equal_approx(Vector3.UP * Snowman.HEIGHTS[2]), snowman.balls[2].position)
	_check("helping makes a ripple", _life.ripples == ripples + 1, _life.ripples - ripples)
	_check("nobody keeps their hands in the snow", act.actors.all(func(p: Person) -> bool: return p.state == Person.State.STANDING and p.get_model().hands.bend == 0.0))
	_life.finish(act)
	await _wait(1.0)
	_check("it stays when they leave", is_instance_valid(snowman) and not is_instance_valid(act))
	# Interrupted in the middle, everybody gets their hands back.
	act = _life.start("snowman", spot + Vector3(0.0, 0.0, 0.0))
	await _wait(4.0)
	var people := act.actors.duplicate()
	_life.finish(act)
	await _wait(0.5)
	_check("stopping halfway is no problem", people.all(func(p: Variant) -> bool: return not is_instance_valid(p) or (p.state != Person.State.TRAINING and p.get_model().hands.bend == 0.0)))
	var started := false
	for i in 30:
		started = started or _life.start("snowman") != null
		await get_tree().physics_frame
	_check("they find a lawn by themselves", started)
	for other in _life.acts.duplicate():
		_life.finish(other)
	_seasons.cover = 0.1
	var tries := {}
	for i in 200:
		tries[_life._choose()] = true
	_check("no snowmen without snow", not tries.has("snowman") and not tries.has("snowball_fight"))
	_seasons.cover = 1.0


func _test_snowballs() -> void:
	var spot := Vector3(3.3, 0.12, 10.8)
	_player.global_position = spot + Vector3(0.0, 0.2, 4.6)
	var act := _life.start("snowball_fight", spot)
	await _wait(1.0)
	act.use(act.actors[0], _player)
	await _wait(14.0)
	_check("snowballs fly and hit", act._hits >= 3, act._hits)
	_check("nobody gets hurt", act.actors.all(func(p: Person) -> bool: return p.state != Person.State.TROUBLE))
	_life.finish(act)
	await _wait(0.5)
	_check("the fight ends cleanly", not is_instance_valid(act))


func _test_melting() -> void:
	_seasons.turn_to("spring", 0.0)
	await _wait(1.0)
	_check("the snowman melts", _seasons.snowmen.is_empty())


func _test_thaw() -> void:
	_seasons.turn_to("spring", 6.0)
	await _wait(4.0)
	_check("melting snow makes the streets wet", _weather.wet > 0.02, _weather.wet)
	await _wait(20.0)
	_check("the snow is gone in spring", _seasons.cover == 0.0 and not _seasons._heaps.visible, _seasons.cover)
	_check("the trees are in blossom", _seasons.blossom == 1.0 and _seasons._leaves.emitting)
	await _wait(12.0)
	var scarves := _crowd.people.filter(func(p: Person) -> bool: return p.has_meta("scarf")).size()
	_check("the scarves come off", scarves <= 4, scarves)


func _check(what: String, is_good: bool, details: Variant = null) -> void:
	print(("ok    " if is_good else "FAIL  ") + what + ("" if details == null else "  (%s)" % [details]))
	if not is_good:
		_failures += 1


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame
