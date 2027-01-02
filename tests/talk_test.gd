extends Node
## Talks to people in every way there is, and goes through every kind of weather.
##
##   godot --headless --fixed-fps 60 res://tests/talk_test.tscn

var _failures := 0
var _city: Node
var _player: Player
var _crowd: Crowd
var _life: StreetLife
var _hud: Hud
var _weather: Weather


func _ready() -> void:
	_city = (load("res://scenes/city.tscn") as PackedScene).instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_crowd = _city.get_node("Crowd")
	_life = _city.get_node("StreetLife")
	_hud = _city.get_node("Hud")
	_weather = _city.get_node("Weather")
	_life.amounts = [0, 0, 0] as Array[int]
	await _wait(1.5)
	await _test_every_answer()
	await _test_gift_and_memory()
	await _test_walking_away()
	await _test_favor()
	await _test_peace()
	await _test_weather()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _meet() -> Person:
	for i in 200:
		for person in _crowd.people:
			if person.act == null and person.state == Person.State.WALKING and person._talk == null:
				_player.global_position = person.global_position + Vector3(1.0, 0.1, 0.0)
				_player.velocity = Vector3.ZERO
				person._greeting.use(_player)
				await _wait(0.1)
				return person
		await _wait(0.2)
	return null


func _get_options() -> PackedStringArray:
	return (_hud.get_node("Choices") as Label).text.split("\n")


func _pick(text: String) -> bool:
	var options := _get_options()
	for i in options.size():
		if text in options[i]:
			_hud.choose(i)
			return true
	return false


func _test_every_answer() -> void:
	var heard := {}
	var stuck := 0
	for i in 14:
		var person: Person = await _meet()
		if person == null:
			stuck += 1
			continue
		_check("a talk begins", _hud.is_asking_about(person) or person.get_talk().was_hurt())
		var turns := 0
		while _hud.is_asking() and turns < 8:
			var options := _get_options()
			var number := mini(turns % 4, options.size() - 2) if options.size() > 2 else 0
			_hud.choose(number)
			await _wait(1.4)
			heard[person._speech.text] = true
			turns += 1
		if turns >= 8:
			stuck += 1
		for act: Act in _life.acts.duplicate():
			act.must_stay = false
			_life.finish(act)
		await _wait(4.0)
		if is_instance_valid(person) and person.state == Person.State.TALKING: # They may have walked off for good.
			await _wait(4.0)
		if is_instance_valid(person) and person.state == Person.State.TALKING:
			stuck += 1
	_check("every talk ends", stuck == 0, stuck)
	_check("people say many different things", heard.size() >= 15, heard.size())


func _test_gift_and_memory() -> void:
	_player.wallet.add("tulips")
	var person: Person = await _meet()
	var before := _life.ripples
	_check("you can give a present", _pick("bunch of tulips") and not _player.wallet.has("tulips"))
	_check("and they like you for it", person.get_talk().mood >= 4 and _life.ripples == before + 1, person.get_talk().mood)
	_pick("Who are you?")
	_check("they tell you their name", person.get_talk().name in person._speech.text, person._speech.text)
	_pick("Take care!")
	await _wait(5.0)
	_check("the prompt knows it too", person.get_talk().name in person._greeting.get_prompt(), person._greeting.get_prompt())
	_check("life goes on", person.state != Person.State.TALKING)


func _test_walking_away() -> void:
	var person: Person = await _meet()
	_player.global_position += Vector3(0.0, 0.0, 9.0)
	await _wait(0.3)
	_check("walk away and the question is gone", not _hud.is_asking(), person.state)


func _test_favor() -> void:
	var person: Person = await _meet()
	var talk := person.get_talk()
	talk._on_wish(0, "coffee")
	await _wait(0.5)
	var act := person.act
	_check("they wait for you", act != null and "coffee" in act.get_goal().get("text", ""), act.get_goal() if act else {})
	act.use(person, _player)
	_check("without a coffee nothing happens", not act._is_done)
	_player.wallet.add("coffee")
	var cash := _player.wallet.cash
	act.use(person, _player)
	_check("with one, they pay you back", _player.wallet.cash > cash + 5.0 and not _player.wallet.has("coffee"), _player.wallet.cash - cash)
	await _wait(18.0)
	_life.finish(act) if is_instance_valid(act) and act in _life.acts else null
	await _wait(0.5)
	_check("then they go on with their day", not is_instance_valid(person) or person.act == null)


func _test_peace() -> void:
	var person: Person = await _meet()
	_pick("Take care!")
	person.get_trouble().nerve = 0.0
	person.get_trouble().culprit = _player
	person.get_talk().mood = 0
	await _wait(4.0)
	_player.global_position = person.global_position + Vector3(1.0, 0.1, 0.0)
	person._greeting.use(_player)
	_check("they remember that you hit them", "sorry" in (_hud.get_node("Choices") as Label).text, _get_options())
	_player.wallet.cash = 50.0
	_check("ten dollars and a sorry help", _pick("Please") and _player.wallet.cash == 40.0 and not person.get_talk().was_hurt())


func _test_weather() -> void:
	var sun: DirectionalLight3D = _city.get_node("Sun")
	var bright := {}
	for kind: String in Weather.KINDS:
		_weather.turn_to(kind, 0.0)
		await _wait(1.0)
		bright[kind] = sun.light_energy
	_check("the sun hides behind clouds", bright.sunny > 1.0 and bright.cloudy < bright.sunny * 0.8 and bright.storm < 0.2, bright)
	_weather.turn_to("rain", 0.0)
	await _wait(30.0)
	var umbrellas := _crowd.people.filter(func(person: Person) -> bool: return person._umbrella != null).size()
	var sitting := _crowd.people.filter(func(person: Person) -> bool: return person.state == Person.State.SITTING and person.act == null).size()
	_check("umbrellas open", umbrellas > _crowd.people.size() * 0.4, "%d of %d" % [umbrellas, _crowd.people.size()])
	_check("nobody stays on a wet bench", sitting <= 2, sitting)
	_check("the streets are wet", _weather.wet > 0.9)
	_weather.turn_to("sunny", 5.0)
	await _wait(30.0)
	umbrellas = _crowd.people.filter(func(person: Person) -> bool: return person._umbrella != null).size()
	_check("and close again", umbrellas <= 3, umbrellas)
	_check("streets dry slowly", _weather.wet < 0.95 and _weather.wet > 0.3, _weather.wet)
	for i in 40:
		_weather.kind = "sunny"
		if _weather._choose() in ["rain", "storm", "sunny"]:
			_check("no rain out of a blue sky", false)
	_weather._left = 0.0
	await _wait(0.2)
	_check("the weather changes by itself", _weather.kind != "sunny", _weather.kind)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, value: Variant = "") -> void:
	print("%s  %s  (%s)" % ["ok   " if passed else "FAIL ", what, value])
	if not passed:
		_failures += 1
