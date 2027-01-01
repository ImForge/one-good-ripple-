extends Node
## Plays the small quests from start to finish, using only things a phone can do:
## walking, the "use" button, and choosing an answer.
##
##   godot --headless --fixed-fps 60 res://tests/quest_test.tscn [-- pages|party|texts]

const CITY := preload("res://scenes/city.tscn")
## An open spot on the plaza.
const PLAZA := Vector3(3.3, 0.12, 10.8)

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
	for part: Array in [["pages", _test_pages], ["party", _test_party], ["texts", _test_texts]]:
		if only.is_empty() or part[0] in only:
			await (part[1] as Callable).call()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_pages() -> void:
	_player.global_position = PLAZA + Vector3(0.0, 0.1, 30.0)
	var act := _life.start("lost_pages", PLAZA)
	await _wait(3.0)
	_check("she holds her poem until you come", act.pages.is_empty())
	_player.global_position = PLAZA + Vector3(0.0, 0.1, 1.5)
	await _wait(2.5)
	_check("the wind takes six pages", act.pages.size() == 6, act.pages.size())
	await _wait(4.0)
	# Or on something low, like a step.
	_check("they land where you can reach them", act.pages.all(func(page: LoosePage) -> bool: return not page.is_flying and page.global_position.y > -0.05 and page.global_position.y < 0.8),
		act.pages.map(func(page: LoosePage) -> float: return snappedf(page.global_position.y, 0.01)))
	_check("there is no goal before you say yes", act.get_goal().is_empty())
	await _use(act.poet)
	_check("you said yes", act.step == act.Step.CATCHING and act.must_stay, act.step)
	var ripples := _life.ripples
	var flights := 0
	var left := 180.0
	while act.step == act.Step.CATCHING and left > 0.0:
		var page: LoosePage = act.pages[0]
		var before := page.gusts
		await _walk_to(page.global_position, 1.0)
		left -= 1.0
		if is_instance_valid(page) and page.gusts < before:
			flights += 1
	_check("running catches every page", act.step == act.Step.BRINGING, [act.step, act.pages.size()])
	_check("and some flew off first", flights >= 1, flights)
	await _walk_to(act.poet.global_position + Vector3(0.0, 0.0, 1.2), 40.0)
	await _use(act.poet)
	_check("she starts to read", act.step == act.Step.READING, act.step)
	for i in 60:
		await _wait(1.0)
		if act.step == act.Step.DONE:
			break
	_check("she reads it to the end", act.step == act.Step.DONE, act._line)
	_check("that made a ripple", _life.ripples == ripples + 1, _life.ripples - ripples)
	_check("the quest lets go of you", not act.must_stay and act.get_goal().is_empty())
	_life.finish(act)
	await _wait(0.5)


func _test_party() -> void:
	_player.global_position = PLAZA + Vector3(0.0, 0.1, 3.0)
	var act := _life.start("surprise_party", PLAZA)
	await _wait(2.0)
	await _use(act.host)
	_check("three friends are out there", act.friends.size() == 3 and act.step == act.Step.INVITING, act.friends.size())
	for i in 3:
		var friend: Person = act.friends[i]
		_check("%s can walk here" % act._get_name(friend), act.global_position.distance_to(friend.global_position) > 8.0, act.global_position.distance_to(friend.global_position))
		_player.global_position = friend.global_position + Vector3(0.9, 0.1, 0.0)
		await _wait(0.6)
		await _use(friend)
		if i == act.OMAR:
			_check("Omar needs a kind word", _hud.is_asking_about(friend) and friend not in act.invited)
			_hud.choose(0)
		_check("and says yes", friend in act.invited)
	# One of them gets pushed around on the way, and still comes.
	await _wait(3.0)
	act.friends[2].bump(Vector3(2.0, 0.0, 0.0))
	for i in 150:
		await _wait(1.0)
		if act.step == act.Step.READY:
			break
	_check("all of them arrive", act.step == act.Step.READY, act.friends.map(func(p: Person) -> float: return p.global_position.distance_to(act.global_position)))
	_player.global_position = act.host.global_position + Vector3(-0.9, 0.1, 0.3)
	var ripples := _life.ripples
	var muffins: int = _player.wallet.items.get("muffin", 0)
	await _wait(8.0)
	await _use(act.host)
	_check("everybody hides", act.step == act.Step.HIDING and act.friends.all(func(p: Person) -> bool: return p._moves == ["crouch"]))
	for i in 60:
		await _wait(1.0)
		if act.step == act.Step.PARTY:
			break
	_check("surprise!", act.step == act.Step.PARTY, act.walter.global_position.distance_to(act.global_position))
	await _wait(25.0)
	_check("the candles are out", not act._flames.visible)
	_check("that made a ripple", _life.ripples == ripples + 1, _life.ripples - ripples)
	_check("and you got one muffin", _player.wallet.items.get("muffin", 0) == muffins + 1)
	_check("the quest lets go of you", not act.must_stay and act.get_goal().is_empty())
	_life.finish(act)
	await _wait(0.5)
	_check("nobody is stuck in it", not _life.crowd.people.any(func(p: Person) -> bool: return p.act != null))


## A yes on the phone brings the quest to you, with a sign that shows the way.
func _test_texts() -> void:
	for start: String in ["lost_pages", "surprise_party"]:
		for text in Texts.ANY:
			if text.replies[0].get("start", "") == start:
				_phone.receive(text)
		_phone._show(_phone.chats[0])
		while not _phone.open_chat.coming.is_empty():
			await _wait(0.2)
		_phone.answer(0)
		var found: Act = null
		for i in 40:
			await _wait(0.5)
			for act in _life.acts:
				if act.get_meta("act") == start:
					found = act
			if found:
				break
		_check("a text starts %s" % start, found != null)
		if found:
			_check("and shows the way", not found.get_goal().is_empty(), found.get_goal())
			_life.finish(found)


## Looks at somebody and presses "use", the way the button on the screen does.
func _use(person: Person) -> void:
	var interactor: Interactor = _player.get_node("Interactor")
	for i in 150: # They can't be asked while they are still talking.
		var way := person.global_position - _player.global_position
		if way.length() > 1.6:
			_player.global_position = person.global_position - way.normalized() * 1.1 + Vector3.UP * 0.1
		(_player.get_node("CameraRig") as CameraRig).yaw = atan2(-way.x, -way.z)
		await _wait(0.1)
		if interactor.target is Greeting and (interactor.target as Greeting).person == person and person.act.get_prompt(person):
			break
	var is_ready := interactor.target is Greeting and (interactor.target as Greeting).person == person
	_check("you can use: %s" % (interactor.target.get_prompt() if is_ready else "nothing"), is_ready)
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	Input.parse_input_event(press)
	await _wait(0.1)
	press = InputEventAction.new()
	press.action = "interact"
	Input.parse_input_event(press)
	await _wait(0.1)


## Moves along the sidewalks at running speed.
func _walk_to(goal: Vector3, seconds: float) -> void:
	var path := (_city.get_node("Walkways") as Walkways).find_path(_player.global_position, goal)
	path.append(goal)
	var step := 5.5 / Engine.physics_ticks_per_second
	var left := seconds
	for point in path:
		while left > 0.0 and Vector2(point.x - _player.global_position.x, point.z - _player.global_position.z).length() > 0.3:
			_player.global_position = _player.global_position.move_toward(Vector3(point.x, _player.global_position.y, point.z), step)
			left -= 1.0 / Engine.physics_ticks_per_second
			await get_tree().physics_frame
	if left == seconds:
		await get_tree().physics_frame


func _check(what: String, is_good: bool, details: Variant = null) -> void:
	print(("ok    " if is_good else "FAIL  ") + what + ("" if details == null else "  (%s)" % [details]))
	if not is_good:
		_failures += 1


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
