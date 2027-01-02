class_name Trouble
extends RefCounted
## What someone goes through in a fight: they get hit, stumble, fall, get up again,
## hit back or run. Nobody dies in this game. They do remember who started it.

enum Mode { STAGGER, DOWN, GETTING_UP, FIGHTING, HELD, FLYING }

const SCARED: Array[String] = ["What is going on?!", "Somebody do something!", "I'm out of here!", "Oh no. Oh no no no.", "Not on this street!", "Call someone!"]
const HURT: Array[String] = ["Ow! What was that for?", "Hey! My face!", "Are you out of your mind?", "Ow, ow, ow!", "I didn't do anything!"]
const ANGRY: Array[String] = ["Oh, you picked the wrong one.", "Alright. Let's go.", "My grandma hits harder!", "You're going to regret that.", "I took ONE karate class!"]
const HELD: Array[String] = ["Put me down!", "Hey! HEY!", "This is not my stop!", "I'm afraid of heights!", "Is this a taxi?"]
const PLEASE: Array[String] = ["Okay, okay! I'm leaving!", "I'm good down here, thanks.", "You win! You win!", "Not worth it. NOT worth it."]

const GRAVITY := 16.0
const REACH := 1.25
const LOSES_HEART := 26.0      ## Below this much health nobody wants to go on.

var mode := Mode.STAGGER
var health := randf_range(55.0, 95.0)
## From 0 to 1. The brave hit back.
var nerve := randf()
var culprit: Node3D

var _person: Person
var _model: CharacterModel
var _velocity := Vector3.ZERO
var _left := 0.0
var _next_punch := 0.8
var _lands_in := INF
var _punch := ""
var _since_hit := 0.0
var _was_standing := false
var _bowled: Array[Person] = []


func _init(person: Person) -> void:
	_person = person
	_model = person.get_model()


func is_knocked_down() -> bool:
	return _person.state == Person.State.TROUBLE and mode in [Mode.DOWN, Mode.GETTING_UP]


func take_hit(damage: float, push: Vector3, from: Node3D) -> void:
	culprit = from
	_since_hit = 0.0
	health -= damage
	var facing := _model.global_basis
	_model.hands.flinch(clampf(push.dot(facing.z) * 0.22, -0.7, 0.9), clampf(push.dot(facing.x) * 0.25, -0.8, 0.8))
	Sounds.play("punch", _person, _person.global_position + Vector3.UP * 1.3, -3.0 + damage * 0.15, 30.0)
	_model.garments.take_hit(damage)
	Blood.spray(_person, push, damage)
	if _person.state == Person.State.TRAINING:
		_say(HURT)
		return
	if mode == Mode.DOWN and _person.state == Person.State.TROUBLE:
		_left = maxf(_left, 2.0)
		return
	_begin()
	_velocity = push
	if health <= 0.0 or push.length() > 5.5:
		fall(push)
		return
	mode = Mode.STAGGER
	_left = 0.55
	# Low blows fold you up, and high ones throw your head back.
	_drop_fists()
	_model.do("hurt_low" if randf() < 0.35 else "hurt_high", 1.0, 0.05)
	if randf() < 0.65:
		_say(HURT)


## Flat on the back, sliding a little way in the direction of the push.
func fall(push: Vector3) -> void:
	_begin()
	mode = Mode.DOWN
	_velocity = Vector3(push.x, 0.0, push.z).limit_length(4.0)
	if _velocity.length() > 0.5:
		# People fall away from the hit, so they face it.
		_person._facing = atan2(_velocity.x, _velocity.z)
		_model.rotation.y = _person._facing
	_drop_fists()
	_model.do("fall_back", 1.15, 0.08)
	_model.garments.fall_down()
	_left = randf_range(2.6, 4.2) + (2.5 if health <= 0.0 else 0.0)


## Two people with a problem. "other" can be you or someone else.
func start_fight(other: Node3D) -> void:
	culprit = other
	_begin()
	mode = Mode.FIGHTING
	_since_hit = 0.0
	_next_punch = randf_range(0.5, 1.2)


func be_held() -> void:
	_begin()
	mode = Mode.HELD
	_drop_fists()
	_model.show_move("carried")
	_left = 0.8


func be_flung(velocity: Vector3, from: Node3D) -> void:
	culprit = from
	_since_hit = 0.0
	_begin()
	let_go(velocity)


func let_go(velocity: Vector3) -> void:
	_velocity = velocity
	_model.rotation.y = 0.0
	_person._facing = 0.0
	_bowled.clear()
	if velocity.length() < 2.0:
		mode = Mode.GETTING_UP
		_left = 0.1
		_person.collision_layer = CityBuilder.LAYER_PEOPLE
		return
	mode = Mode.FLYING
	_person._facing = atan2(velocity.x, velocity.z)
	_model.rotation.y = _person._facing
	_person.rotation = Vector3.ZERO
	_model.do("fall_back", 0.9, 0.12)


func update(delta: float) -> void:
	_since_hit += delta
	match mode:
		Mode.STAGGER:
			_slide(delta, 7.0)
			_left -= delta
			if _left <= 0.0:
				_decide()
		Mode.DOWN:
			_slide(delta, 5.0)
			if not _model.is_doing():
				_model.show_move("lie")
			_left -= delta
			if _left <= 0.0:
				mode = Mode.GETTING_UP
				_model.do("get_up", 1.15, 0.3)
				_left = _model.get_length("get_up") / 1.15
		Mode.GETTING_UP:
			_settle(delta)
			_left -= delta
			if _left <= 0.0:
				health = maxf(health, 0.0) + 22.0
				_decide()
		Mode.FIGHTING:
			_fight(delta)
		Mode.HELD:
			_left -= delta
			if _left <= 0.0:
				_left = randf_range(3.0, 6.0)
				_say(HELD)
		Mode.FLYING:
			_fly(delta)


# ---------- Inside ----------

func _begin() -> void:
	if _person.state == Person.State.TROUBLE:
		return
	_was_standing = _person.state == Person.State.STANDING and _person.act != null
	if _person.state == Person.State.SITTING:
		_person._crowd.leave_bench(_person)
		_person.position += _person.global_basis.z * 0.55
		_person._facing = _person.rotation.y + PI
		_person.rotation = Vector3.ZERO
		_model.rotation.y = _person._facing
	_person.state = Person.State.TROUBLE
	_person.velocity = Vector3.ZERO


## Fight back, or get out of here?
func _decide() -> void:
	var wants_more := nerve > 0.62 and health > LOSES_HEART and is_instance_valid(culprit)
	if wants_more and _get_distance() < 14.0:
		if mode != Mode.FIGHTING:
			_say(ANGRY)
		start_fight(culprit)
		return
	_calm_down()
	if is_instance_valid(culprit):
		if randf() < 0.6:
			_say(PLEASE)
		_person.run_away(culprit.global_position, 11.0)


## The next movement has its own arms.
func _drop_fists() -> void:
	_model.hands.fists = 0.0
	_model.hands.twist = 0.0


func _calm_down() -> void:
	_drop_fists()
	_person.state = Person.State.STANDING
	if _was_standing and _since_hit > 8.0:
		_person.start_standing(_person.position, _person._home_facing, _person._moves)
	else:
		_person._choose_destination()


func _fight(delta: float) -> void:
	if not is_instance_valid(culprit) or _get_distance() > 16.0 or _since_hit > 25.0 or _is_beaten(culprit):
		_calm_down()
		return
	var offset := culprit.global_position - _person.position
	offset.y = 0.0
	_person._turn_to(atan2(-offset.x, -offset.z), delta)
	_lands_in -= delta
	if _lands_in <= 0.0:
		_lands_in = INF
		if offset.length() < REACH + 0.25:
			var power: float = {"punch_left": 7.0, "punch_right": 10.0, "hook_left": 9.0, "kick": 13.0}[_punch]
			var push := offset.normalized() * power * 0.22
			if culprit is Player:
				(culprit as Player).fighter.take_hit(power, push, _person)
			else:
				(culprit as Person).hit(power * 1.3, push, _person)
	if _model.is_doing():
		return
	if offset.length() > REACH - 0.15:
		var speed := 3.4 if offset.length() > 3.0 else 1.6
		var spot := _person._on_walkway(_person.position + offset.normalized() * speed * delta)
		# Whoever stands in the road is still reachable from the curb, more or less.
		var moved := spot.distance_to(_person.position) / delta
		_person.position = spot
		if moved > 0.4 and speed > 2.0:
			_drop_fists()
			_model.animate(speed, true, delta)
		else:
			_model.animate_guard(Vector2(0.0, -moved), delta)
	else:
		var is_too_close := offset.length() < 0.7
		_model.animate_guard(Vector2(0.0, 1.2 if is_too_close else 0.0), delta)
		if is_too_close:
			_person.position = _person._on_walkway(_person.position - offset.normalized() * 1.2 * delta)
		_next_punch -= delta
		if _next_punch <= 0.0:
			_next_punch = randf_range(0.7, 1.7)
			_punch = ["punch_left", "punch_right", "hook_left", "punch_right", "kick"].pick_random()
			_drop_fists()
			_model.do(_punch, 1.1, 0.12)
			_lands_in = _model.get_hit_time(_punch) / 1.1
			Sounds.play("whoosh", _person, _person.global_position + Vector3.UP * 1.3, -12.0, 15.0)


func _is_beaten(other: Node3D) -> bool:
	if other is Player:
		return (other as Player).is_down or (other as Player).vehicle != null
	var trouble := (other as Person).trouble
	return trouble != null and trouble.is_knocked_down()


func _get_distance() -> float:
	return _person.global_position.distance_to(culprit.global_position)


func _slide(delta: float, friction: float) -> void:
	var goal := _person.position + _velocity * delta
	_person.position = _person._on_walkway(goal) if _is_on_walkway() else _keep_out_of_walls(goal)
	_velocity = _velocity.move_toward(Vector3.ZERO, friction * delta)
	_settle(delta)


func _is_on_walkway() -> bool:
	return _person._on_walkway(_person.position).distance_to(_person.position) < 0.3


func _keep_out_of_walls(goal: Vector3) -> Vector3:
	var from := _person.position + Vector3.UP * 0.5
	var way := goal - _person.position
	way.y = 0.0
	if way.length() < 0.001:
		return goal
	var query := PhysicsRayQueryParameters3D.create(from, from + way + way.normalized() * 0.4, CityBuilder.LAYER_WORLD | CityBuilder.LAYER_MAP_EDGE, [_person.get_rid()])
	if _person.get_world_3d().direct_space_state.intersect_ray(query):
		_velocity = Vector3.ZERO
		return _person.position
	return goal


## Feet, or backs, on the ground.
func _settle(delta: float) -> void:
	_person.position.y = move_toward(_person.position.y, _person._get_ground(_person.position), 3.0 * delta)


func _fly(delta: float) -> void:
	_velocity.y -= GRAVITY * delta
	var way := Vector3(_velocity.x, 0.0, _velocity.z)
	var before := _velocity
	_person.position = _keep_out_of_walls(_person.position + way * delta)
	_person.position.y += _velocity.y * delta
	if _velocity == Vector3.ZERO: # Into a wall.
		_velocity = Vector3(-before.x * 0.15, minf(before.y, 0.0), -before.z * 0.15)
		Sounds.play("hit_body", _person, _person.global_position + Vector3.UP, 0.0)
	for other in _person._crowd.people:
		var gap := other.position - _person.position
		if other != _person and other not in _bowled and Vector2(gap.x, gap.z).length() < 0.8 and absf(gap.y) < 1.7:
			_bowled.append(other)
			other.hit(18.0, way.normalized() * 6.0, culprit)
	var ground := _find_ground()
	if _velocity.y < 0.0 and _person.position.y <= ground:
		_person.position.y = ground
		mode = Mode.DOWN
		_person.collision_layer = CityBuilder.LAYER_PEOPLE
		_velocity = way * 0.5
		_left = randf_range(3.0, 4.5)
		health -= 15.0
		Sounds.play("hit_body", _person, _person.global_position, 2.0, 35.0, 0.85)
		_say(HURT)


func _find_ground() -> float:
	var query := PhysicsRayQueryParameters3D.create(_person.position + Vector3.UP * 1.2, _person.position + Vector3.DOWN * 3.0, CityBuilder.LAYER_WORLD, [_person.get_rid()])
	var hit := _person.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position.y if hit else 0.0


func _say(lines: Array[String]) -> void:
	if not _person.is_speaking():
		_person.say_silently(lines.pick_random())
