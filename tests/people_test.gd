extends Node
## Checks the people, their voices, the water and the loose things.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/people_test.tscn

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _city: Node3D
var _player: Player
var _crowd: Crowd
var _fountain: Fountain


func _ready() -> void:
	_city = CITY.instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_crowd = _city.get_node("Crowd")
	_fountain = _city.get_node("Neighborhood/Fountain")
	await _wait(1.5)

	_test_voices()
	await _test_crowd()
	await _test_talking()
	await _test_bump()
	await _test_water()
	await _test_ball()

	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_voices() -> void:
	var missing: Array[String] = []
	var lines := 0
	for look in Looks.ALL:
		for kind: String in ["greetings", "complaints"]:
			for line: Dictionary in Voices.get_lines()[look.voice][kind]:
				lines += 1
				if not ResourceLoader.exists(Voices.FOLDER + line.file + ".ogg") or (line.text as String).is_empty():
					missing.append(line.file)
	_check("every line has a voice", missing.is_empty() and lines == Looks.ALL.size() * 10, missing)
	var silent := Sounds.VERSIONS.keys().filter(func(what: String) -> bool:
		return Sounds.get_effect(what).streams_count != Sounds.VERSIONS[what])
	_check("every sound effect loads", silent.is_empty(), silent)


## Watches everyone for 20 seconds.
func _test_crowd() -> void:
	var graphics: Graphics = _city.get_node("Graphics")
	var wanted := _crowd.amounts[graphics.level]
	_check("the streets are full", _crowd.people.size() >= wanted - 3, _crowd.people.size())
	var sitting := _crowd.people.filter(func(p: Person) -> bool: return p.state == Person.State.SITTING).size()
	sitting += _crowd.far.walkers.filter(func(walker: FarCrowd.Walker) -> bool: return walker.does == FarCrowd.Does.SITS).size()
	_check("some people sit on benches", sitting >= 3, sitting)

	var start := {}
	for person in _crowd.people:
		if person.act == null: # People in a scene have a reason to stay.
			start[person] = person.position
	var walkways: Walkways = _city.get_node("Walkways")
	var lost := 0
	var where: Variant = null
	var overlaps := 0
	var looks := 0
	for second in 20:
		await _wait(1.0)
		for person in _crowd.people:
			if person.state == Person.State.SITTING or person.act:
				continue # People in a scene may stand on a crate.
			looks += 1
			var nearest := walkways.get_nearest(person.position)
			if Vector2(nearest.x - person.position.x, nearest.z - person.position.z).length() > 0.3 or absf(person.position.y - 0.06) > 0.12:
				lost += 1
				where = [person.act.name if person.act else &"nobody special", person.state, person.position, nearest]
			if not _crowd.get_near(person, 0.35).is_empty():
				overlaps += 1
	_check("nobody leaves the sidewalks", lost == 0, "%d of %d %s" % [lost, looks, where])
	_check("people rarely walk through each other", overlaps < looks * 0.02, "%d of %d" % [overlaps, looks])
	var moved := 0
	var still_here := 0 # The others walked so far that they became small figures in the distance.
	for person: Variant in start:
		if is_instance_valid(person):
			still_here += 1
			moved += int((person as Person).position.distance_to(start[person]) > 3.0)
	_check("most people are going somewhere", moved > still_here * 0.45, "%d of %d" % [moved, still_here])


func _test_talking() -> void:
	_crowd._next_greeting = INF # So nobody says a second hello by themselves.
	var person := await _meet(Person.State.WALKING)
	await _wait(0.2)
	var interactor: Interactor = _player.get_node("Interactor")
	_check("the screen offers to say hello", interactor.target is Greeting and interactor.target.get_prompt() == "Talk", interactor.target)
	person.talk()
	await _wait(0.7)
	var speech: Label3D = person.get("_speech")
	var speaker: AudioStreamPlayer3D = person.get("_speaker")
	_check("you hear them", speaker.playing and speaker.stream != null, speaker.stream)
	_check("and can read it", speech.visible and not speech.text.is_empty(), speech.text)
	var model: Node3D = person.get("_model")
	var to_player := (_player.global_position - person.global_position).normalized()
	_check("they turn to you", (-model.global_basis.z).dot(to_player) > 0.9, (-model.global_basis.z).dot(to_player))
	_check("you can't interrupt them", not person.can_talk(), "")
	await _wait(8.0)
	_check("then they go on with their day", person.state in [Person.State.WALKING, Person.State.RESTING] and not speech.visible, person.state)


func _test_bump() -> void:
	var person := await _meet(Person.State.WALKING)
	var before := person.position
	_player.velocity = (person.global_position - _player.global_position).normalized() * 6.0
	_player.global_position = person.global_position - _player.velocity.normalized() * 0.7
	_crowd._check_bumps()
	_check("running into someone bumps them", person.state == Person.State.BUMPED, person.state)
	await _wait(0.6)
	_check("they stumble", person.position.distance_to(before) > 0.2, person.position.distance_to(before))
	_check("and complain", person.is_speaking(), "")
	await _wait(4.0)
	_check("and get over it", person.state != Person.State.BUMPED, person.state)


func _test_water() -> void:
	var center := _fountain.global_position
	_player.velocity = Vector3.ZERO
	_player.global_position = center + Vector3(0, 1.2, 8.8)
	_player.reset_physics_interpolation()
	await _wait(1.0)
	_check("you can stand in the fountain", _player.in_water and _player.is_on_floor(), _player.global_position.y)
	(_player.get_node("CameraRig") as CameraRig).yaw = PI / 2.0
	Input.action_press("move_forward")
	await _wait(1.0)
	var speed := _player.get_ground_speed()
	Input.action_release("move_forward")
	_check("wading is slower than walking", speed > 0.8 and speed < 1.5, speed)
	var ripples: PackedVector4Array = _fountain.get("_ripples")
	var made := Array(ripples).filter(func(r: Vector4) -> bool: return r.w > 0.0).size()
	_check("walking makes ripples", made >= 3, made)
	# Facing south, toward the rim, 2 m away.
	_player.global_position = center + Vector3(0, 0.0, _fountain.radius - 1.6)
	(_player.get_node("CameraRig") as CameraRig).yaw = PI
	await _wait(0.2)
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _wait(1.6)
	Input.action_release("jump")
	await _wait(0.8)
	Input.action_release("move_forward")
	_check("you can jump back out", not _player.in_water and _player.global_position.z > center.z + _fountain.radius - 0.6, _player.global_position - center)


func _test_ball() -> void:
	var balls := get_tree().get_nodes_in_group(LooseThing.GROUP).filter(func(t: LooseThing) -> bool: return t.sound == "hit_ball")
	var ball: LooseThing = balls[0]
	ball.global_position = _fountain.global_position + Vector3(3.5, 1.5, 3.5)
	ball.linear_velocity = Vector3.ZERO
	ball.sleeping = false
	await _wait(4.0)
	var height := ball.global_position.y - _fountain.global_position.y - Fountain.WATER_LEVEL
	_check("a ball floats", absf(height) < 0.12, height)

	# Walk into another ball on the open plaza.
	var other: LooseThing = balls[1]
	var spot := _fountain.global_position + Vector3(0, 0, _fountain.radius + 6.0)
	for person in _crowd.people:
		person.position.y = -50.0 # Out of the way, just for this check.
	_player.global_position = spot
	_player.velocity = Vector3.ZERO
	other.global_position = spot + Vector3(0, 0.13, 1.5)
	other.linear_velocity = Vector3.ZERO
	other.angular_velocity = Vector3.ZERO
	other.sleeping = false
	await _wait(0.3)
	var before := other.global_position
	Input.action_press("move_forward")
	await _wait(1.6)
	Input.action_release("move_forward")
	_check("walking into a ball kicks it away", other.global_position.distance_to(before) > 0.8, other.global_position.distance_to(before))


## Puts the player in front of someone, looking at them.
func _meet(state: Person.State) -> Person:
	var walkers := _crowd.people.filter(func(p: Person) -> bool: return p.act == null and p.state == state and p.position.y > 0.1)
	var person: Person = walkers.pick_random()
	_player.velocity = Vector3.ZERO
	_player.global_position = person.global_position + Vector3(0.0, 0.05, 1.3)
	_player.reset_physics_interpolation()
	(_player.get_node("CameraRig") as CameraRig).yaw = 0.0
	await get_tree().physics_frame
	return person


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, measured: Variant) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, measured])
	if not passed:
		_failures += 1
