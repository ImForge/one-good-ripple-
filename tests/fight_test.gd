extends Node
## Punches, kicks, grabs, carries and throws people, and checks how they take it.
##
##   godot --headless --fixed-fps 60 res://tests/fight_test.tscn

var _failures := 0
var _city: Node
var _player: Player
var _crowd: Crowd
var _life: StreetLife


func _ready() -> void:
	_city = (load("res://scenes/city.tscn") as PackedScene).instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_crowd = _city.get_node("Crowd")
	_life = _city.get_node("StreetLife")
	_life.amounts = [0, 0, 0] as Array[int]
	_crowd.amounts = [0, 0, 0] as Array[int]
	_city.get_node("Traffic").amounts = [0, 0, 0] as Array[int]
	await _wait(1.5)
	await _test_punch()
	await _test_moves()
	await _test_knockout()
	await _test_brave()
	await _test_witnesses()
	await _test_block_and_defeat()
	await _test_carry_and_throw()
	await _test_things()
	await _test_crouch()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_punch() -> void:
	var person := _meet(1.6, 0.1)
	var before := person.get_trouble().health
	_player.fighter.punch()
	await _wait(0.45)
	_check("a punch reaches someone two steps away", person.trouble.health < before, before - person.trouble.health)
	_check("they stumble", person.state == Person.State.TROUBLE)
	await _wait(2.0)
	_check("then they run", person.panic > 0.0 and person.walk_speed > 3.0, person.walk_speed)
	await _wait(3.0)
	var far := person.position.distance_to(_player.global_position)
	_check("far away", far > 6.0, far)
	_clear()


## Four different punches, two different kicks, and feet that stay where they stand.
func _test_moves() -> void:
	var model := _player.get_model()
	var seen := {}
	for i in 4:
		_player.fighter.punch()
		seen[model._doing] = true
		var skeleton := model._skeleton
		var foot := skeleton.find_bone("Bip01 R Toe0")
		await _wait(0.12)
		var before := skeleton.global_transform * skeleton.get_bone_global_pose(foot).origin
		await _wait(0.15)
		var slid := before.distance_to(skeleton.global_transform * skeleton.get_bone_global_pose(foot).origin)
		_check("the back foot stands still in %s" % _player.fighter._strike, slid < 0.09, slid)
		while _player.fighter.is_striking():
			await _wait(0.02)
	_check("a combo has four different punches", seen.size() == 4, seen.keys())
	seen.clear()
	for i in 2:
		_player.fighter.kick()
		seen[model._doing] = true
		while _player.fighter.is_striking():
			await _wait(0.02)
	_check("and there are two kicks", seen.size() == 2, seen.keys())
	_player.fighter.take_hit(5.0, Vector3.RIGHT, _player)
	_check("a hit throws you back", model.is_doing("hurt_high") or model.is_doing("hurt_low"), model._doing)
	await _wait(1.0)


func _test_knockout() -> void:
	var person := _meet(1.0, 0.1)
	person.get_trouble().health = 60.0
	_life.ripples = 3
	for i in 14:
		_player.fighter.punch()
		await _wait(0.2)
	_check("a combo knocks someone down", person.trouble.is_knocked_down(), person.trouble.health)
	_check("nobody dies", is_instance_valid(person) and person in _crowd.people)
	_check("and it costs a ripple", _life.ripples == 2, _life.ripples)
	await _wait(11.0)
	_check("they get up again", person.state != Person.State.TROUBLE, person.state)
	_clear()
	person = _meet(1.0, 0.1)
	_player.fighter.strike("kick")
	await _wait(0.6)
	_check("a kick sends people to the ground", person.trouble.mode == Trouble.Mode.DOWN, person.trouble.mode)
	_clear()


func _test_brave() -> void:
	var person := _meet(1.0, 1.0)
	person.get_trouble().health = 200.0
	_player.fighter.punch()
	await _wait(7.0)
	_check("the brave hit back", _player.fighter.health < 100.0, _player.fighter.health)
	_check("they stay close", person.position.distance_to(_player.global_position) < 2.5, person.position.distance_to(_player.global_position))
	_clear()
	await _wait(14.0)
	_check("you heal by yourself", _player.fighter.health > 95.0, _player.fighter.health)


func _test_witnesses() -> void:
	var person := _meet(1.0, 0.1)
	for i in 12:
		var witness := _crowd._make_person()
		witness.start_walking(_life.get_sidewalk(_player.global_position + Vector3.FORWARD.rotated(Vector3.UP, i) * 7.0))
	await _wait(0.2)
	_player.fighter.strike("punch_right")
	await _wait(1.0)
	var runs := _crowd.people.filter(func(p: Person) -> bool: return p != person and p.panic > 0.0).size()
	var stays := _crowd.people.filter(func(p: Person) -> bool: return p != person and p.state == Person.State.STANDING).size()
	_check("some witnesses run", runs > 0, runs)
	_check("not all of them", runs < 12, "%d film it" % stays)
	_clear()


func _test_block_and_defeat() -> void:
	_player.fighter.health = 100.0
	Input.action_press("block")
	await _wait(0.2)
	_check("the guard is up", _player.fighter.is_guarding())
	_player.fighter.take_hit(20.0, Vector3.RIGHT, _player)
	_check("blocking helps", _player.fighter.health == 96.0, _player.fighter.health)
	Input.action_release("block")
	await _wait(0.2)
	_player.fighter.take_hit(200.0, Vector3.RIGHT * 2.0, _player)
	await _wait(1.0)
	_check("you can lose", _player.is_down)
	await _wait(6.0)
	_check("and get up again", not _player.is_down and _player.fighter.health > 30.0, _player.fighter.health)
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	_check("and walk", _player.global_position.distance_to(_spot) > 0.8)


func _test_carry_and_throw() -> void:
	var person := _meet(1.0, 0.1)
	var other := _crowd._make_person()
	_player.fighter.grab()
	await _wait(1.6)
	_check("you can pick someone up", person.trouble.mode == Trouble.Mode.HELD and person.state == Person.State.TROUBLE)
	var height := person.global_position.y - _player.global_position.y
	_check("over your shoulder", height > 0.4, height)
	Input.action_press("move_back")
	await _wait(1.5)
	Input.action_release("move_back")
	await _wait(0.3)
	var gap := person.global_position.distance_to(_player.global_position)
	_check("they come along", gap < 1.0, gap)
	var way := _player.get_view_direction()
	other.start_standing(_player.global_position + way * 3.2, 0.0, ["idle"])
	var from := _player.global_position
	_player.fighter.throw()
	await _wait(1.6)
	var flown := person.global_position.distance_to(from)
	_check("a throw goes far", flown > 2.0, flown)
	_check("onto the ground", person.trouble.mode == Trouble.Mode.DOWN and absf(person.global_position.y - from.y) < 0.3, person.global_position.y)
	_check("and knocks others over", other.trouble != null and other.trouble.mode == Trouble.Mode.DOWN)
	_check("your hands are free", _player.fighter.carried == null and _player.burden == 1.0)
	_clear()
	person = _meet(1.0, 0.1)
	_player.fighter.grab()
	await _wait(1.6)
	_player.fighter.put_down()
	await _wait(1.5)
	_check("you can also put them down gently", person.state != Person.State.TROUBLE and person.position.y < 0.3, person.state)
	_clear()


func _test_things() -> void:
	var person := _meet(5.0, 0.1)
	var things := _city.get_node("LooseThings")
	var box := things._add("hit_box", things._make_box(), things._box_shape(), 2.5, _player.global_position + _player.get_view_direction() * 0.9 + Vector3.UP * 0.3, 0.0) as LooseThing
	await _wait(0.5)
	_player.fighter.grab()
	await _wait(1.5)
	_check("you can pick up a box", _player.fighter.carried == box and box.global_position.y > 0.9, box.global_position.y)
	_player.fighter.throw()
	await _wait(1.2)
	_check("a thrown box hurts", person.trouble != null)
	_clear()


func _test_crouch() -> void:
	Input.action_press("crouch")
	await _wait(0.5)
	var body := _player.get_node("CollisionShape3D") as CollisionShape3D
	_check("C makes you small", (body.shape as CapsuleShape3D).height < 1.3)
	Input.action_release("crouch")
	await _wait(0.5)
	_check("and tall again", (body.shape as CapsuleShape3D).height > 1.7)


var _spot := Vector3.INF


## Someone right in front of you, on a wide piece of sidewalk.
func _meet(distance: float, nerve: float) -> Person:
	if not _spot.is_finite():
		for i in 400:
			_spot = _life.find_spot(_player.global_position, 5.0, 120.0)
			if _spot.is_finite() and _life._has_room(_spot, 3.5):
				break
	_player.global_position = _spot + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	var person := _crowd._make_person()
	var way := _player.get_view_direction()
	person.start_standing(_spot + way * distance, atan2(way.x, way.z), ["idle"])
	person.get_trouble().nerve = nerve
	return person


func _clear() -> void:
	for person: Person in _crowd.people.duplicate():
		_crowd.remove(person)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, value: Variant = "") -> void:
	print("%s  %s  (%s)" % ["ok   " if passed else "FAIL ", what, value])
	if not passed:
		_failures += 1
