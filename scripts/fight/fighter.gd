class_name Fighter
extends Node
## Your fists, your feet, and your strong back.
##
## Left click punches, and clicking on makes a combo. F kicks, holding the right mouse
## button blocks. G picks up a person or a thing. Then a click throws, and G puts down.

signal health_changed(health: float)

## Jab, cross, hook, and an uppercut to finish.
const COMBO: Array[String] = ["punch_left", "punch_right", "hook_left", "punch_heavy"]
const KICKS: Array[String] = ["kick", "kick_high"]
## [damage, how hard it shoves, how fast the movement plays]
const STRIKES := {
	"punch_left": [13.0, 1.6, 1.3], "punch_right": [17.0, 2.2, 1.25], "hook_left": [17.0, 2.4, 1.2],
	"punch_heavy": [34.0, 6.0, 1.1], "kick": [27.0, 6.2, 1.15], "kick_high": [30.0, 6.4, 1.1],
}
const REACH := 1.45
const SEES := 3.0              ## You turn to someone this close when you swing.
const COMBO_PAUSE := 0.55
const HEALS_AFTER := 7.0
const GRAB_REACH := 1.9
const FULL := 100.0

var health := FULL
## The person or thing in your arms, or null.
var carried: Node3D

var _strike := ""
var _lands_in := INF
var _wants_more := false
var _combo := 0
var _kicks := 0
var _since_strike := INF
var _since_hurt := INF
var _down_left := 0.0
var _lifts_in := INF
var _thing_layer := 0
var _hold_place := Transform3D.IDENTITY
var _hold_from := Transform3D.IDENTITY
var _held_for := 0.0

@onready var _player: Player = get_parent()
@onready var _model: CharacterModel = _player.get_node("Model")
@onready var _rig: CameraRig = _player.get_node("CameraRig")


func is_striking() -> bool:
	return _strike != "" or _lifts_in < INF


func is_guarding() -> bool:
	return Input.is_action_pressed("block") and _can_act() and carried == null and not is_striking()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("punch"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not event is InputEventMouseButton:
			punch()
	elif event.is_action_pressed("kick"):
		kick()
	elif event.is_action_pressed("grab"):
		if carried:
			put_down()
		else:
			grab()


func punch() -> void:
	if carried:
		throw()
		return
	if _strike:
		_wants_more = true
		return
	_combo = _combo + 1 if _since_strike < COMBO_PAUSE else 0
	strike(COMBO[_combo % COMBO.size()])


func kick() -> void:
	strike(KICKS[_kicks % KICKS.size()])
	if is_striking():
		_kicks += 1


func strike(move: String) -> void:
	if not _can_act() or is_striking() or carried or not _player.is_on_floor():
		return
	_strike = move
	_wants_more = false
	var speed: float = STRIKES[move][2]
	_model.hands.twist = 0.0
	_model.hands.fists = 0.0
	_model.do(move, speed, 0.07)
	_lands_in = _model.get_hit_time(move) / speed
	Sounds.play("whoosh", _player, _player.global_position + Vector3.UP * 1.3, -9.0, 15.0)
	var target := _find_person(SEES, 0.1)
	var way := _player.get_view_direction()
	if target:
		way = target.global_position - _player.global_position
		way.y = 0.0
		# A step closer, so the fist arrives where it should.
		var missing := way.length() - 0.95
		_player.velocity = way.normalized() * clampf(missing / maxf(_lands_in, 0.1) * 1.6, 0.0, 6.5)
	_model.rotation.y = atan2(-way.x, -way.z)


func grab() -> void:
	if not _can_act() or is_striking() or not _player.is_on_floor():
		return
	var best := _find_grabbable()
	if best == null:
		return
	carried = best
	var way := best.global_position - _player.global_position
	_model.rotation.y = atan2(-way.x, -way.z)
	_player.velocity = Vector3.ZERO
	_model.do("lift", 2.1, 0.12)
	_lifts_in = _model.get_length("lift") / 2.1 * 0.62
	if best is Person:
		(best as Person).get_trouble().culprit = _player


func throw() -> void:
	var way := _player.get_view_direction()
	_model.rotation.y = atan2(-way.x, -way.z)
	_model.do("throw", 1.4, 0.08)
	Sounds.play("whoosh", _player, _player.global_position + Vector3.UP * 1.5, -5.0, 18.0, 0.8)
	_release(way * 7.0 + Vector3.UP * 3.6 + _player.velocity * 0.5)


func put_down() -> void:
	_release(-_model.global_basis.z * 0.6)


## Someone hits you back.
func take_hit(damage: float, push: Vector3, _from: Node3D) -> void:
	if _player.is_down or _player.vehicle or _player.station:
		return
	var blocked := is_guarding()
	health -= damage * (0.2 if blocked else 1.0)
	_since_hurt = 0.0
	_player.velocity += push * (0.4 if blocked else 1.0)
	_model.hands.flinch(0.15 if blocked else 0.3, randf_range(-0.4, 0.4))
	if not blocked and not is_striking() and carried == null and health > 0.0 and _player.get_ground_speed() < 3.0:
		_model.do("hurt_high" if randf() < 0.6 else "hurt_low", 1.2, 0.05)
	_model.freeze(0.03 if blocked else 0.05)
	_rig.shake(0.03 if blocked else 0.09)
	Sounds.play("punch", _player, _player.global_position + Vector3.UP * 1.4, -8.0 if blocked else -1.0)
	if not blocked:
		_model.garments.take_hit(damage)
		Blood.spray(_player, push, damage)
	health_changed.emit(health)
	if health <= 0.0:
		knock_down(push)


func knock_down(push: Vector3) -> void:
	if _player.is_down:
		return
	if carried:
		put_down()
	_strike = ""
	_lands_in = INF
	health = maxf(health, 0.0)
	_player.is_down = true
	_model.hands.fists = 0.0
	_model.hands.twist = 0.0
	_down_left = 5.4
	_player.velocity = push
	if push.length() > 0.3:
		_model.rotation.y = atan2(push.x, push.z)
	_model.lean = Vector2.ZERO
	_model.do("fall_back", 1.15, 0.08)
	_model.garments.fall_down()
	Sounds.play("hit_body", _player, _player.global_position, 0.0)
	# Some of your money rolls away while you lie there.
	var lost := snappedf(minf(_player.wallet.cash * 0.15, 40.0), 0.25)
	if health <= 0.0 and lost >= 1.0:
		_player.wallet.pay(lost)
		var hud := Hud.find(self)
		if hud:
			hud.announce("Ouch. %s fell out of your pocket." % Goods.write_price(lost))


## Thrown off a bike. It hurts, but never so much that you lose money over it.
func fall_off(push: Vector3) -> void:
	health = maxf(health - push.length() * 2.5, minf(health, 12.0))
	_since_hurt = 0.0
	health_changed.emit(health)
	_rig.shake(0.16)
	knock_down(push)


func heal(amount: float) -> void:
	health = minf(health + amount, FULL)
	health_changed.emit(health)


func _physics_process(delta: float) -> void:
	_since_strike += delta
	_since_hurt += delta
	if _player.is_down:
		_lie_there(delta)
		return
	if health < FULL and _since_hurt > HEALS_AFTER:
		heal(9.0 * delta)
	if _strike:
		_lands_in -= delta
		if _lands_in <= 0.0:
			_lands_in = INF
			_land(_strike)
		# Once it has landed, the next punch may cut it short.
		var is_past := _lands_in == INF and _wants_more
		if is_past or not _model.is_doing(_strike):
			_strike = ""
			_since_strike = 0.0
			if is_past:
				punch()
	elif carried:
		_carry(delta)
	elif is_guarding():
		var view := _player.get_view_direction()
		# The legs may point somewhere else, see CharacterModel.animate_guard().
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-view.x, -view.z) + _model.hands.twist, 0.25)
	_model.rest_style = "guard" if is_guarding() or minf(_since_strike, _since_hurt) < 3.0 else "idle"


func _lie_there(delta: float) -> void:
	_down_left -= delta
	if _down_left > 2.9:
		if not _model.is_doing():
			_model.show_move("lie")
	elif not _model.is_doing("get_up") and _down_left > 0.4:
		_model.do("get_up", 1.2, 0.3)
	if _down_left <= 0.0:
		_player.is_down = false
		_model.stop_doing()
		heal(45.0)


func _land(move: String) -> void:
	var damage: float = STRIKES[move][0]
	var shove: float = STRIKES[move][1]
	# Lifting weights pays off.
	damage *= 1.0 + _model.pump * 0.5
	var ahead := -_model.global_basis.z
	var hit_any := false
	for person: Person in _get_people():
		var offset := person.global_position - _player.global_position
		offset.y = 0.0
		if offset.length() > REACH or offset.normalized().dot(ahead) < 0.45:
			continue
		hit_any = true
		if "kick" not in move:
			_model.garments.bloody_hands(damage)
		var before := person.trouble != null and person.trouble.is_knocked_down()
		person.hit(damage, ahead * shove, _player)
		var heavy := damage > 25.0
		_model.freeze(0.09 if heavy else 0.05)
		person.get_model().freeze(0.09 if heavy else 0.05)
		_after_hit(person, before)
		if move not in KICKS:
			break
	for thing: LooseThing in get_tree().get_nodes_in_group(LooseThing.GROUP):
		var offset := thing.global_position - _player.global_position
		if offset.length() < REACH + 0.2 and Vector3(offset.x, 0, offset.z).normalized().dot(ahead) > 0.4 and not thing.freeze:
			thing.apply_central_impulse((ahead * shove * 1.3 + Vector3.UP * shove * 0.5) * thing.mass)
			hit_any = true
	if hit_any:
		_rig.shake(0.05 if damage < 25.0 else 0.09)
		return
	var breakables := Breakables.find(_player)
	if breakables and breakables.strike(_player.global_position + Vector3.UP * 0.9, ahead, REACH, damage):
		_rig.shake(0.06)
		return
	# A wall, a car or a lamp post. That one hurts you more than it.
	var from := _player.global_position + Vector3.UP * 1.25
	var query := PhysicsRayQueryParameters3D.create(from, from + ahead * 1.05, CityBuilder.LAYER_WORLD)
	var wall := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if wall:
		_rig.shake(0.04)
		Sounds.play("punch", _player, wall.position, -8.0, 20.0, 0.7)


func _after_hit(person: Person, was_down: bool) -> void:
	var crowd := get_tree().get_first_node_in_group("crowd") as Crowd
	crowd.alarm(person.global_position, person)
	if person.act:
		# Friends stand up for each other.
		for friend in person.act.actors:
			if is_instance_valid(friend) and friend != person and friend.state != Person.State.TROUBLE:
				if friend.act.get_meta("act") == "mafia":
					friend.get_trouble().nerve = 1.0
					friend.get_trouble().start_fight(_player)
				else:
					friend.run_away(_player.global_position)
	if person.trouble and person.trouble.is_knocked_down() and not was_down:
		var life := get_tree().get_first_node_in_group("street_life") as StreetLife
		if life:
			life.lose_ripple("People saw that. Word gets around.")


# ---------- Carrying ----------

func _find_grabbable() -> Node3D:
	var best: Node3D = _find_person(GRAB_REACH, 0.0)
	var best_distance := best.global_position.distance_to(_player.global_position) if best else GRAB_REACH
	for thing: LooseThing in get_tree().get_nodes_in_group(LooseThing.GROUP):
		var offset := thing.global_position - _player.global_position
		if offset.length() < best_distance and Vector3(offset.x, 0, offset.z).normalized().dot(_player.get_view_direction()) > 0.0 and not thing.freeze:
			best_distance = offset.length()
			best = thing
	return best


func _carry(delta: float) -> void:
	if not is_instance_valid(carried):
		_forget()
		return
	if _lifts_in < INF:
		_lifts_in -= delta
		if _lifts_in > 0.0:
			return
		_lifts_in = INF
		_pick_up()
	# It takes a moment to get someone from the ground onto your shoulder.
	_held_for += delta
	var part := smoothstep(0.0, 0.45, _held_for)
	var place := _model.global_transform * _hold_place
	var from := _hold_from
	from.origin.y += sin(part * PI) * 0.15
	carried.global_transform = from.interpolate_with(place, part)
	if _player.is_down or _player.vehicle or _player.station:
		put_down()


func _pick_up() -> void:
	_held_for = 0.0
	_hold_from = carried.global_transform
	if carried is Person:
		var person := carried as Person
		person.get_trouble().be_held()
		_hold_from.basis = Basis(Vector3.UP, person.get_model().global_rotation.y)
		person.get_model().rotation.y = 0.0
		person.collision_layer = 0
		# Over the right shoulder, face down. Their hips lie on it.
		_hold_place = Transform3D(Basis(Vector3.UP, PI), Vector3(0.17, 0.62, -0.10))
		_model.hands.hold("right_hand", person, Vector3(0.05, 0.62, 0.17))
		_player.burden = 0.62
		var crowd := get_tree().get_first_node_in_group("crowd") as Crowd
		crowd.alarm(person.global_position, person)
	else:
		var thing := carried as LooseThing
		thing.freeze = true
		_thing_layer = thing.collision_layer
		thing.collision_layer = 0
		_hold_place = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.12, -0.42))
		var half := 0.13 if thing.sound == "hit_ball" else 0.25
		_model.hands.hold("left_hand", thing, Vector3(-half, -0.06, 0.03))
		_model.hands.hold("right_hand", thing, Vector3(half, -0.06, 0.03))
		_player.burden = 1.0 if thing.mass < 1.0 else 0.85


func _release(velocity: Vector3) -> void:
	if not is_instance_valid(carried) or _lifts_in < INF:
		_forget()
		return
	if carried is Person:
		var person := carried as Person
		var ahead := -_model.global_basis.z
		person.global_transform = Transform3D(Basis.IDENTITY, _player.global_position + ahead * 0.75 + Vector3.UP * (0.9 if velocity.length() > 2.0 else 0.0))
		person.reset_physics_interpolation()
		person.get_trouble().let_go(velocity)
	else:
		var thing := carried as LooseThing
		thing.collision_layer = _thing_layer
		thing.freeze = false
		thing.thrown_by = _player
		thing.linear_velocity = velocity * (1.35 if thing.mass < 3.0 else 1.0)
		thing.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	_forget()


func _forget() -> void:
	carried = null
	_lifts_in = INF
	_player.burden = 1.0
	_model.hands.let_go()


# ---------- Finding ----------

func _can_act() -> bool:
	return not _player.is_down and _player.vehicle == null and _player.station == null and _player.game == null


func _get_people() -> Array:
	var crowd := get_tree().get_first_node_in_group("crowd") as Crowd
	return crowd.people.duplicate() if crowd else []


## The best person to hit or grab: close, and where you look or walk.
func _find_person(reach: float, least_facing: float) -> Person:
	var best: Person = null
	var best_score := INF
	var ahead := -_model.global_basis.z
	for person: Person in _get_people():
		var offset := person.global_position - _player.global_position
		if absf(offset.y) > 1.2:
			continue
		offset.y = 0.0
		var facing := maxf(offset.normalized().dot(_player.get_view_direction()), offset.normalized().dot(ahead))
		if offset.length() > reach or facing < least_facing:
			continue
		var score := offset.length() - facing
		if score < best_score:
			best_score = score
			best = person
	return best
