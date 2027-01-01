extends Act
## Two friends throw a frisbee, and there is always room for a third. Catch it when it
## comes close, and throw it back. Needs a lot of room, so look for them in the park.

const CALLS: Array[String] = ["Go long!", "Heads up!", "Nice one!", "To you!"]
const STREAK := 8              ## This many catches in a row is something to be proud of.
const CATCH_REACH := 2.6
const TOO_FAR := 13.0

var has_joined := false
var catches := 0               ## In a row, by everyone.
var is_flying := false

var _friends: Array[Person] = []
var _disc: MeshInstance3D
var _holder: Node3D            ## Who has it now, or null.
var _target: Node3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _time := 0.0
var _length := 1.0
var _curve := 0.0
var _wait := 2.0
var _is_winding_up := false


func set_up() -> void:
	duration = 420.0
	_friends.append(cast("sports_male_02", Vector3(-3.9, 0, 0), Vector3.ZERO, ["idle"]))
	_friends.append(cast("female_adult_07", Vector3(3.9, 0, 0), Vector3.ZERO, ["idle"]))
	_friends[0].keep_facing(_friends[1])
	_friends[1].keep_facing(_friends[0])
	var kit := MeshKit.new()
	var orange := Color(0.96, 0.40, 0.08)
	kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.014, 0), 0.136, 0.126, 26, orange)
	kit.bar("painted_metal", Vector3(0, 0.014, 0), Vector3(0, 0.022, 0), 0.126, 0.095, 26, orange)
	kit.bar("plain", Vector3(0, 0.022, 0), Vector3(0, 0.0226, 0), 0.055, 0.055, 20, Color(0.97, 0.95, 0.90))
	_disc = add_mesh(kit)
	_disc.top_level = true
	_disc.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_holder = _friends[0]
	var hand := FrisbeeHand.new()
	hand.act = self
	add_child(hand)


func _process(delta: float) -> void:
	if not _friends.all(func(friend: Variant) -> bool: return is_instance_valid(friend)):
		return
	if has_joined and (get_player_distance() > TOO_FAR or player.vehicle or player.station):
		_leave()
	if is_flying:
		_fly(delta)
	elif _holder:
		_disc.global_position = _get_hand(_holder)
		_disc.rotation = Vector3(0.25, 0.0, 0.25)
		_wait -= delta
		if _wait <= 0.0 and _holder is Person and not _is_winding_up:
			if is_ready(_holder as Person):
				throw_to(_choose_target())
			else:
				_wait = 1.0


func _get_hand(who: Node3D) -> Vector3:
	return (who as Variant).get_model().get_hand("R")


func _choose_target() -> Node3D:
	var others: Array[Node3D] = []
	for friend in _friends:
		if friend != _holder and is_ready(friend):
			others.append(friend)
	if has_joined: # You are the guest, so you get it more often.
		others.append_array([player, player])
	return others.pick_random() if not others.is_empty() else null


## The arm swings first, and the disc leaves the hand a moment later.
func throw_to(target: Node3D) -> void:
	if target == null:
		_wait = 1.0
		return
	_is_winding_up = true
	_target = target
	var model: CharacterModel = (_holder as Variant).get_model()
	if _holder is Person:
		(_holder as Person).keep_facing(target)
		(_holder as Person).set_moves(["idle"])
		if randf() < 0.3 or target == player:
			(_holder as Person).say_silently(CALLS.pick_random())
	model.do("throw_ball", 1.7)
	get_tree().create_timer(model.get_hit_time("throw_ball") / 1.7).timeout.connect(_release)


func _release() -> void:
	_is_winding_up = false
	if not is_instance_valid(_target) or not is_instance_valid(_holder):
		return
	_from = _get_hand(_holder)
	_to = _target.global_position + Vector3.UP * 1.25
	if _target == player: # A throw is never perfect. Take a step or two.
		_to += Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.2, 1.3)
	_length = maxf(_from.distance_to(_to) / 6.0, 0.5)
	_time = 0.0
	_curve = randf_range(-0.9, 0.9)
	_holder = null
	is_flying = true
	Sounds.play("whoosh", self, _from, -14.0, 15.0, 0.8)


func _fly(delta: float) -> void:
	_time += delta
	var share := _time / _length
	if share < 1.0:
		var side := (_to - _from).cross(Vector3.UP).normalized()
		_disc.global_position = _from.lerp(_to, share) + (side * _curve + Vector3.UP * 0.55) * sin(share * PI)
		_disc.rotation = Vector3(0.0, _time * 24.0, 0.0)
		_disc.basis = Basis(side.cross(Vector3.UP), _curve * 0.35 * cos(share * PI)) * _disc.basis
		return
	if _target is Person and is_ready(_target as Person):
		(_target as Person).get_model().hands.reach_once("right_hand", _to, 0.5)
		_catch(_target)
		return
	# Nobody caught it. It slides on for a moment, and a friend goes to get it.
	is_flying = false
	catches = 0
	var way := _to - _from
	way.y = 0.0
	_disc.rotation = Vector3.ZERO
	_disc.create_tween().tween_property(_disc, "global_position", Vector3(_to.x, global_position.y + 0.015, _to.z) + way.normalized() * 0.8, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_fetch()


func _fetch() -> void:
	var friend := _friends[0] if _friends[0].global_position.distance_to(_to) < _friends[1].global_position.distance_to(_to) else _friends[1]
	if not is_ready(friend):
		get_tree().create_timer(2.0).timeout.connect(_fetch)
		return
	friend.say_silently("I got it!")
	var home := friend.global_position
	friend.go_to(_to + Vector3.DOWN * 1.25, func() -> void:
		if not is_flying and _holder == null:
			_take(friend)
		friend.go_to(home, func() -> void:
			friend.start_standing(friend.position, friend.get_model().rotation.y, ["idle"])
			friend.keep_facing(self)))


func _catch(who: Node3D) -> void:
	is_flying = false
	catches += 1
	_take(who)
	Sounds.play("hit_ball", self, _to, -16.0, 14.0, 1.5)
	if has_joined and catches == STREAK:
		for friend in _friends:
			friend.say_silently("%d in a row!" % STREAK)
		make_ripple_once("Strangers ten minutes ago, a team now.")


func _take(who: Node3D) -> void:
	_holder = who
	_wait = randf_range(1.2, 2.4)


func can_catch() -> bool:
	return has_joined and is_flying and _target == player and _disc.global_position.distance_to(player.global_position + Vector3.UP * 1.1) < CATCH_REACH


func catch_it() -> void:
	player.get_model().hands.reach_once("right_hand", _disc.global_position, 0.45)
	_catch(player)


func is_yours() -> bool:
	return has_joined and _holder == player and not _is_winding_up


## Goes to the friend you look at.
func throw_back() -> void:
	var view := player.get_view_direction()
	var best := _friends[0]
	var most := -INF
	for friend in _friends:
		var facing := player.global_position.direction_to(friend.global_position).dot(view)
		if is_ready(friend) and facing > most:
			most = facing
			best = friend
	var offset := best.global_position - player.global_position
	player.get_model().rotation.y = atan2(-offset.x, -offset.z)
	throw_to(best)


func _leave() -> void:
	has_joined = false
	must_stay = false
	if _holder == player or (is_flying and _target == player):
		is_flying = false
		_is_winding_up = false
		_take(_friends[0])
	if is_ready(_friends[0]):
		_friends[0].say_silently("Thanks for playing!")


func get_prompt(_someone: Person) -> String:
	return "" if has_joined else "Can I play?"


func use(someone: Person, _who: Player) -> void:
	if has_joined:
		return
	has_joined = true
	must_stay = true
	someone.say_silently("Sure! Stand back a bit, and catch it when it reaches you.")


## What E does while you play.
class FrisbeeHand extends Interactable:
	var act: Act

	func get_focus() -> Vector3:
		return act.player.global_position + Vector3.UP * 1.1 + act.player.get_view_direction() * 0.3

	func get_prompt() -> String:
		return "Catch!" if act.can_catch() else "Throw it"

	func can_use(_player: Player) -> bool:
		return act.can_catch() or act.is_yours()

	func use(_player: Player) -> void:
		if act.can_catch():
			act.catch_it()
		elif act.is_yours():
			act.throw_back()
