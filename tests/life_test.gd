extends Node
## Plays every street scene, talks to everyone in it, and lands the helicopter.
##
##   godot --headless --fixed-fps 60 res://tests/life_test.tscn
## "-- scenes", "-- join", "-- helicopter" or "-- city" runs only a part.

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
	(_city.get_node("Weather") as Weather).stays = Vector2(1e6, 1e6) # Rain ends the games in the street.
	(_city.get_node("Weather") as Weather)._left = 1e6
	_crowd = _city.get_node("Crowd")
	await _wait(1.0)
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "city" in only:
		await _test_city()
	if only.is_empty() or "scenes" in only:
		await _test_scenes()
	if only.is_empty() or "corner" in only:
		await _test_corner()
	if only.is_empty() or "join" in only:
		await _test_joining()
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
	# A chair that disappears with its scene lets you stand, and not fall through the street.
	_player.global_position = PLAZA + Vector3(0.0, 0.1, 8.0)
	var chair := Seat.new()
	_city.add_child(chair)
	chair.global_position = PLAZA + Vector3(0.0, 0.0, 8.0)
	chair.use(_player)
	await _wait(0.5)
	chair.queue_free()
	await _wait(1.5)
	_check("you stand when your chair is gone", _player.is_on_floor() and absf(_player.global_position.y) < 0.5, _player.global_position)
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
	_check("you can step in", fight._peace.can_use(_player), fight.get_player_distance())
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


## Everything people do that you can take part in: games, sales, art and cleaning up.
func _test_joining() -> void:
	_life.amounts = [0, 0, 0] as Array[int]
	_life._next_visit = INF
	for act in _life.acts.duplicate():
		_life.finish(act)
	var hud := Hud.find(_player)
	var rig_camera: Camera3D = _player.get_node("CameraRig/Camera3D")
	(_city.get_node("Crowd") as Crowd).amounts = [0, 0, 0] as Array[int]
	for person in _crowd.people.duplicate():
		if person.act == null:
			_crowd.remove(person)

	# The cups: bet and win, then bet and lose.
	var act := await _begin("cup_game", 1.2)
	_player.wallet.cash = 50.0
	for should_win: bool in [true, false]:
		act.play(5.0)
		_check("a close look at the cups", await _until(func() -> bool: return get_viewport().get_camera_3d() is CloseLook))
		_check("he asks where the ball is", await _until(func() -> bool: return act.step == act.Step.GUESSING and hud.is_asking()))
		var right: int = act._cups.find(act._ball_cup)
		hud.choose(right if should_win else (right + 1) % 3)
		_check("the round ends", await _until(func() -> bool: return act.step == act.Step.WAITING))
		_check("you win" if should_win else "you lose", is_equal_approx(_player.wallet.cash, 55.0 if should_win else 50.0), _player.wallet.cash)
	await _wait(1.0)
	_check("the normal view comes back", get_viewport().get_camera_3d() == rig_camera)
	act.play(5.0)
	await _until(func() -> bool: return act.step == act.Step.GUESSING)
	_player.global_position += Vector3(0.0, 0.0, 7.0)
	_check("walking away ends it", await _until(func() -> bool: return act.step == act.Step.WAITING and get_viewport().get_camera_3d() == rig_camera))
	_life.finish(act)

	# Chess: every puzzle, and a wrong answer first.
	act = await _begin("chess_table", 1.2)
	_player.wallet.cash = 0.0
	act.seat.use(_player)
	await _wait(0.5)
	hud.choose(act._moves.find(act._puzzle.moves[1]))
	await _wait(1.5)
	_check("a wrong move wins nothing", act.solved == 0 and _player.wallet.cash == 0.0)
	for i in act.PUZZLES.size():
		await _until(func() -> bool: return hud.is_asking())
		hud.choose(act._moves.find(act._puzzle.moves[0]))
		await _wait(1.5)
	_check("all puzzles can be solved", act.solved == act.PUZZLES.size() and _player.wallet.cash == 5.0 * act.solved, act.solved)
	act.age = 9999.0
	_check("the game waits while you sit", not act.is_over())
	act.seat.use(_player)
	_check("and ends after you stand up", act.is_over() and _player.station == null)
	_life.finish(act)

	# Frisbee: the friends play alone, and then with you.
	act = await _begin("frisbee", 5.0)
	_check("two friends catch it", await _until(func() -> bool: return act.catches >= 2))
	act.use(act.actors[0], _player)
	_check("you get the frisbee", await _until(func() -> bool:
		if act.can_catch():
			act.catch_it()
		return act.is_yours(), 90.0))
	act.throw_back()
	_check("and throw it back", await _until(func() -> bool: return act._holder is Person))
	_check("a miss is picked up again", await _until(func() -> bool: return act.catches == 0, 90.0) and await _until(func() -> bool: return act._holder is Person, 30.0))
	_player.global_position += Vector3(0.0, 0.0, 30.0)
	await _wait(0.3)
	_check("walking away leaves the game", not act.has_joined and not act.must_stay)
	_life.finish(act)

	# The stoop sale.
	act = await _begin("stoop_sale", 1.3)
	_player.wallet.cash = 500.0
	var wanted: String = act.wares.keys()[0]
	var price: float = act.get_price(wanted)
	act.haggle(0.1)
	_check("haggling works", act.get_price(wanted) < price, act.get_price(wanted))
	for item: String in act.wares.keys():
		act._choose(item, _player, hud)
	_check("you can buy everything", act.wares.is_empty() and _player.wallet.has(wanted) and _player.wallet.cash < 500.0, _player.wallet.cash)
	_check("and then it is over", act.age + 30.0 > act.duration and not hud.panel.visible)
	_life.finish(act)

	# The litter.
	act = await _begin("litter_crew", 4.0)
	var ripples := _life.ripples
	_check("there is litter", act.litter.size() == act.AMOUNT, act.litter.size())
	_check("the neighbors pick it up too", await _until(func() -> bool: return act.litter.size() < act.AMOUNT, 40.0))
	while not act.litter.is_empty():
		act._pick_up(_player, act.litter[0])
		await _wait(0.1)
	_check("a clean block makes a ripple", _life.ripples == ripples + 1)
	_life.finish(act)

	# A portrait.
	act = await _begin("portrait_artist", 1.5)
	_player.wallet.cash = 20.0
	act.use(act.actors[0], _player)
	_check("the painter finishes", await _until(func() -> bool: return act.is_done, 30.0))
	hud.choose(0)
	_check("you can buy your portrait", _player.wallet.has("portrait") and is_equal_approx(_player.wallet.cash, 5.0))
	act.seat.use(_player)
	_life.finish(act)

	# The photo.
	act = await _begin("tourist_photo", 2.5)
	act.use(act.actors[0], _player)
	hud.choose(1)
	_check("the tourists get their photo", await _until(func() -> bool: return act.photos == 1 and not act._is_posing))
	_life.finish(act)

	# The guitarist, the bubbles and the chalk.
	act = await _begin("busker", 2.5)
	_player.wallet.cash = 3.0
	act._answer(0, _player)
	act._answer(2, _player)
	_check("a dollar and another song", is_equal_approx(_player.wallet.cash, 2.0) and act._speaker.playing)
	_life.finish(act)
	act = await _begin("bubble_maker", 3.0)
	_check("bubbles fly", await _until(func() -> bool: return act._bubbles.size() >= 3))
	act.blow(_player.global_position + Vector3.UP, 0.3, Vector3.ZERO)
	_check("and pop when you touch them", await _until(func() -> bool: return act.popped > 0))
	_life.finish(act)
	act = await _begin("chalk_artist", 2.2)
	act.use(act.actors[0], _player)
	_check("you draw a flower", act.drawings == 1)

	# Rain ends all of it.
	Weather.find(self).turn_to("rain", 0.1)
	await _wait(1.0)
	_check("rain ends the chalk", act.is_over())
	var dry := 0
	_life._free_at.clear()
	for i in 200:
		dry += 1 if StreetLife.ALL[_life._choose()].get("dry", false) else 0
	_check("and nobody starts something new in it", dry == 0, dry)
	Weather.find(self).turn_to("sunny", 0.1)
	_life.finish(act)


## Starts a scene on the plaza, with you standing in front of it.
func _begin(act_name: String, distance: float) -> Act:
	var act := _life.start(act_name, PLAZA)
	_player.global_position = act.to_global(Vector3(0.0, 0.1, -distance))
	_player.velocity = Vector3.ZERO
	await _wait(0.6)
	return act


func _until(is_true: Callable, seconds := 20.0) -> bool:
	for i in roundi(seconds * 10.0):
		if is_true.call():
			return true
		await _wait(0.1)
	return is_true.call()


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
