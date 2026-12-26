extends Node
## Plays every street scene, talks to everyone in it, and lands the helicopter.
##
##   godot --headless --fixed-fps 60 res://tests/life_test.tscn
## "-- scenes", "-- helicopter" or "-- city" runs only a part.

const CITY := preload("res://scenes/city.tscn")
## An open spot on the plaza.
const PLAZA := Vector3(3.3, 0.12, 10.8)

var _failures := 0
var _city: Node3D
var _player: Player
var _life: StreetLife
var _crowd: Crowd


func _ready() -> void:
	_city = CITY.instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_life = _city.get_node("StreetLife")
	_crowd = _city.get_node("Crowd")
	await _wait(1.0)
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "city" in only:
		await _test_city()
	if only.is_empty() or "scenes" in only:
		await _test_scenes()
	if only.is_empty() or "corner" in only:
		await _test_corner()
	if only.is_empty() or "helicopter" in only:
		await _test_helicopter()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## Left alone, the streets should fill with different scenes by themselves.
func _test_city() -> void:
	_life.first_visit = INF
	_life._next_visit = INF
	var seen := {}
	var most := 0
	for i in 45:
		await _wait(1.0)
		most = maxi(most, _life.acts.size())
		for act in _life.acts:
			seen[act.get_meta("act")] = true
	var wanted: int = _life.amounts[(_city.get_node("Graphics") as Graphics).level]
	_check("scenes appear by themselves", most == wanted, most)
	_check("they are all different", seen.size() >= wanted, seen.keys())
	var lost := _crowd.people.filter(func(p: Person) -> bool: return absf(p.position.y) > 1.0)
	_check("nobody floats or sinks", lost.is_empty(), lost.size())
	# Far away, everything is cleaned up, and new scenes start there.
	var before := _life.acts.duplicate()
	_player.global_position = Vector3(180.0, 0.3, 180.0)
	await _wait(12.0)
	var left := before.filter(func(act: Variant) -> bool:
		return is_instance_valid(act) and (act as Act).get_player_distance() > StreetLife.GONE)
	_check("scenes far away are cleaned up", left.is_empty(), left.size())
	_check("life goes on in the new place", _life.acts.size() >= 3, _life.acts.size())


func _test_scenes() -> void:
	_life.amounts = [0, 0, 0] as Array[int]
	_life._next_visit = INF
	for act in _life.acts.duplicate():
		_life.finish(act)
	_player.global_position = PLAZA + Vector3(0.0, 0.1, 6.0)
	var ripples := _life.ripples
	var names := StreetLife.ALL.keys()
	# "-- scenes 0 6" plays only the first six, so several terminals can share the work.
	var numbers := Array(OS.get_cmdline_user_args()).filter(func(word: String) -> bool: return word.is_valid_int())
	if numbers.size() == 2:
		names = names.slice(int(numbers[0]), int(numbers[1]))
	for act_name: String in names:
		var act := _life.start(act_name, PLAZA)
		await _wait(6.0)
		_check(act_name + " has people", act.actors.size() > 0 and act.actors.all(func(p: Variant) -> bool: return is_instance_valid(p)))
		var spoke := false
		for person in act.actors:
			if act.get_prompt(person) and person.can_talk():
				act.use(person, _player)
				await _wait(1.0)
				spoke = true
		if not spoke:
			act.actors[0].talk()
		for i in 14:
			await _wait(1.0)
			_player.global_position = PLAZA + Vector3(0.0, 0.1, 6.0)
		_life.finish(act)
		await _wait(0.3)
		_check(act_name + " ends cleanly", not is_instance_valid(act))
	if numbers.is_empty():
		_check("kindness makes ripples", _life.ripples - ripples >= 5, _life.ripples - ripples)
	var actors := _crowd.people.filter(func(p: Person) -> bool: return p.act != null)
	_check("nobody is stuck in a finished scene", actors.is_empty(), actors.size())


## Lunch from a cart, a fight you can stop, and one you lose.
func _test_corner() -> void:
	_life.amounts = [0, 0, 0] as Array[int]
	_life._next_visit = INF
	for act in _life.acts.duplicate():
		_life.finish(act)
	# Lunch from the cart.
	_player.global_position = PLAZA + Vector3(0.0, 0.1, 3.0)
	var cart := _life.start("food_cart", PLAZA)
	await _wait(1.0)
	_player.wallet.cash = 10.0
	cart._sell("hotdog", _player, Hud.find(_player))
	_check("the cart sells hot dogs", _player.wallet.has("hotdog") and is_equal_approx(_player.wallet.cash, 6.0), _player.wallet.cash)
	cart._sell("falafel", _player, Hud.find(_player))
	_check("but not for free", not _player.wallet.has("falafel"))
	Hud.find(_player).panel.close()
	_life.finish(cart)
	await _wait(0.5)
	# Nobody steps in, so they fight.
	_player.global_position = PLAZA + Vector3(0.0, 0.1, 8.0)
	var fight := _life.start("street_fight", PLAZA)
	var they_fight := false
	for i in 100:
		await _wait(0.2)
		they_fight = they_fight or (is_instance_valid(fight) and fight.actors[0].state == Person.State.TROUBLE)
	_check("an argument turns into a fight", they_fight)
	_life.finish(fight)
	await _wait(0.5)
	# This time you do.
	fight = _life.start("street_fight", PLAZA)
	_player.global_position = fight.get_middle() + Vector3(0.0, 0.1, 1.6)
	await _wait(1.5)
	var ripples := _life.ripples
	_check("you can step in", fight._peace.can_use(_player))
	fight._peace.use(_player)
	await _wait(9.0)
	_check("you calmed them down", _life.ripples == ripples + 1 and fight.actors.all(func(p: Person) -> bool: return p.state != Person.State.TROUBLE), _life.ripples - ripples)
	_life.finish(fight)
	# Getting knocked out costs a little.
	_player.wallet.cash = 100.0
	_player.fighter.take_hit(500.0, Vector3.ZERO, null)
	_check("a knockout costs some cash", is_equal_approx(_player.wallet.cash, 85.0), _player.wallet.cash)
	await _wait(7.0)
	_check("and you get up again", not _player.is_down)


func _test_helicopter() -> void:
	_life.amounts = [0, 0, 0] as Array[int]
	_life._next_visit = 0.0
	var visit: Act = null
	for i in 60:
		await _wait(0.5)
		for act in _life.acts:
			if act.get_meta("act") == "helicopter_visit":
				visit = act
		if visit:
			break
	_check("a helicopter finds a place to land", visit != null)
	if visit == null:
		return
	var helicopter: Helicopter = visit.helicopter
	_check("you can't take it yet", not helicopter.get_handle().can_use(_player))
	for i in 90:
		await _wait(0.5)
		if visit.pilot:
			break
	_check("it lands", visit.pilot != null, helicopter.global_position)
	if visit.pilot == null:
		return
	var off := helicopter.global_position.distance_to(visit.global_position)
	_check("on its spot, and upright", off < 4.0 and helicopter.global_basis.y.y > 0.98, off)
	_player.global_position = visit.pilot.global_position + Vector3(1.0, 0.1, 1.0)
	await _wait(3.0)
	_check("the pilot lets you fly", helicopter.get_handle().can_use(_player))
	helicopter.enter(_player)
	await _wait(1.6)
	Input.action_press("jump")
	await _wait(9.0)
	Input.action_release("jump")
	_check("and you take off", helicopter.global_position.y > 15.0, helicopter.global_position.y)


func _check(what: String, is_good: bool, details: Variant = null) -> void:
	print(("ok    " if is_good else "FAIL  ") + what + ("" if details == null else "  (%s)" % [details]))
	if not is_good:
		_failures += 1


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
