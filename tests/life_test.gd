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
