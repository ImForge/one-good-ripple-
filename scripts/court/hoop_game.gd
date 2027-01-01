class_name HoopGame
extends Node3D
## Three against three on one basket, to eleven. Everybody really plays: they dribble,
## look for an open friend, drive, shoot, guard, steal, block and fight for rebounds.
##
## You can take somebody's place. With the ball, hold the left mouse button and let go
## at the right moment to shoot, and press the right one to pass. Without it, the left
## one tries to steal and the right one calls for the ball. Jump next to a shot to block.

signal scored(team: int)

const COLORS: Array[Color] = [Color(0.80, 0.10, 0.10), Color(0.10, 0.28, 0.75)]
const TEAMS: Array[String] = ["RED", "BLUE"]
const WHO: Array[String] = ["sports_male_02", "sports_male_03", "sports_male_04", "sports_female_02", "male_adult_01", "male_adult_18", "male_adult_09", "female_adult_05"]
const TO_WIN := 11
const ARC := 6.0               ## Shots from farther away count two.
const PERFECT := 0.72          ## When to let go, on a scale from 0 to 1.
const SPOTS: Array[Vector2] = [Vector2(-5.2, 0.6), Vector2(5.2, 0.6), Vector2(-3.6, 4.6), Vector2(3.6, 4.6), Vector2(0.0, 6.6), Vector2(-2.0, 1.8), Vector2(2.0, 1.8)]

const NICE: Array[String] = ["Nothing but net!", "Too easy!", "That's how we do it!", "Cash!", "Did you SEE that?"]
const MISSED: Array[String] = ["Ugh, so close.", "The wind took it!", "My bad, my bad."]
const CALLS: Array[String] = ["I'm open!", "Here, here!", "Ball!", "Got your back!"]
const TO_YOU: Array[String] = ["Nice one!", "Look at this one play!", "You're with us from now on!"]

var court: Court
var ball: Basketball
var ballers: Array[Baller] = []
var score: Array[int] = [0, 0]
var you: Baller

var _holder: Baller
var _receiver: Baller
var _shooter: Baller
var _last_touch: Baller
var _points := 1
var _leaves_in := INF          ## The ball leaves the hands of a shot or pass.
var _wants_shot := false
var _shot_luck := 0.0
var _pause := 0.0
var _must_clear := false       ## After a rebound, first go back behind the arc.
var _turn_of := 0              ## Which team gets the ball after a score.
var _charge := -1.0
var _attack := 0.0             ## Seconds since this team got the ball.
var _bench: Person             ## Whose place you took.
var _act: Act
var _life: StreetLife
var _talk := 0.0


func set_up(new_court: Court, life: StreetLife, with_people: bool) -> void:
	court = new_court
	_life = life
	_act = Act.new()
	_act.life = life
	_act.player = life._player
	_act.duration = INF
	add_child(_act)
	ball = Basketball.new()
	ball.court = court
	add_child(ball)
	ball.global_position = court.to_global(Vector3(0.0, 1.0, 1.0))
	ball.drop(Vector3.ZERO)
	if with_people:
		var files := WHO.duplicate()
		files.shuffle()
		for i in 6:
			var baller := Baller.new()
			baller.team = i % 2
			baller.person = life.crowd.make_actor(files[i], _act)
			_act.actors.append(baller.person)
			baller.person.position = court.to_global(Vector3(SPOTS[i].x, 0.0, SPOTS[i].y))
			baller.person.start_training()
			baller.person.reset_physics_interpolation()
			baller.put_on_band(COLORS[baller.team])
			ballers.append(baller)
		_match_up()
		_restart(randi() % 2)


func _exit_tree() -> void:
	leave(false)
	for baller in ballers:
		if is_instance_valid(baller.person):
			_life.crowd.remove(baller.person)
	if is_instance_valid(_bench):
		_life.crowd.remove(_bench)


# ---------- You ----------

func join(player: Player) -> void:
	you = Baller.new()
	you.you = player
	you.team = 0
	player.game = self
	if not ballers.is_empty():
		# The losing team can use you more.
		var weak := 0 if score[0] <= score[1] else 1
		var out: Baller = ballers.filter(func(baller: Baller) -> bool: return baller.team == weak and baller != _holder)[0]
		you.team = weak
		ballers.erase(out)
		out.take_off_band()
		_bench = out.person
		_bench.start_standing(court.to_global(Vector3(-court.width / 2.0 + 0.8, 0.0, 3.0)), court.global_rotation.y - PI / 2.0, ["clap", "cheer", "listen", "idle"])
		_bench.say_silently("Take my spot, I need water anyway!")
		if _receiver == out or _shooter == out:
			_receiver = null
	you.put_on_band(COLORS[you.team])
	ballers.append(you)
	_match_up()


func leave(comes_back := true) -> void:
	if you == null:
		return
	if _holder == you:
		_lose_ball(Vector3.ZERO)
	you.take_off_band()
	if is_instance_valid(you.you):
		you.you.game = null
	ballers.erase(you)
	if comes_back and is_instance_valid(_bench):
		var baller := Baller.new()
		baller.team = you.team
		baller.person = _bench
		_bench.start_training()
		baller.put_on_band(COLORS[you.team])
		ballers.append(baller)
		_bench = null
	you = null
	_charge = -1.0
	_match_up()


func _unhandled_input(event: InputEvent) -> void:
	if you == null or you.is_busy():
		return
	if event.is_action_pressed("punch"):
		if _holder == you and _pause <= 0.0:
			_charge = 0.0
			you.get_model().show_move("dribble")
		elif _holder != you:
			_try_steal(you, 0.45)
	elif event.is_action_released("punch") and _charge >= 0.0:
		_release_shot()
	elif event.is_action_pressed("block"):
		if _holder == you:
			_pass_where_you_look()
		elif _holder and _holder.team == you.team and not _holder.is_busy() and _pause <= 0.0:
			_start_pass(_holder, you)


## True while you have the ball.
func has_ball() -> bool:
	return you != null and _holder == you


## How far the shot is, for the bar on the screen. Below 0 there is none.
func get_charge() -> float:
	return _charge


func _release_shot() -> void:
	# The closer to the perfect moment, the better.
	var timing := 1.0 - clampf(absf(_charge - PERFECT) / 0.45, 0.0, 1.0)
	_charge = -1.0
	_start_shot(you, 0.12 + timing * 0.80)


func _pass_where_you_look() -> void:
	var view := you.you.get_view_direction()
	var best: Baller = null
	var best_score := -INF
	for friend in ballers:
		if friend.team == you.team and friend != you:
			var fit := (friend.get_spot() - you.get_spot()).normalized().dot(view)
			if fit > best_score:
				best_score = fit
				best = friend
	if best:
		_start_pass(you, best)


# ---------- Every moment of the game ----------

func _physics_process(delta: float) -> void:
	for baller: Baller in ballers.duplicate():
		if not baller.is_alive():
			_drop_out(baller)
	_pause -= delta
	_talk -= delta
	if _pause <= 0.0 and not _must_clear:
		_attack += delta
	if _charge >= 0.0:
		_charge += delta * 1.05
		if _charge > 1.0 or _holder != you:
			if _holder == you:
				_release_shot()
			_charge = -1.0
	_think(delta)
	var eye := ball.global_position
	for baller in ballers:
		var look := eye if baller != _holder else court.get_rim()
		baller.move(delta, baller == _holder and _leaves_in == INF, look, ballers)
		if baller.person:
			_keep_inside(baller.person)
	_move_ball(delta)


func _keep_inside(person: Person) -> void:
	var spot := court.to_local(person.global_position)
	spot.x = clampf(spot.x, -court.width / 2.0 + 0.5, court.width / 2.0 - 0.5)
	spot.z = clampf(spot.z, court.board_z + 0.3, court.depth / 2.0 - 0.6)
	spot.y = 0.0
	person.global_position = court.to_global(spot)


func _move_ball(delta: float) -> void:
	var ground := court.global_position.y
	if _holder:
		var model := _holder.get_model()
		if _leaves_in < INF:
			ball.hold((model.get_hand("R") + model.get_hand("L")) / 2.0)
			_leaves_in -= delta
			if _leaves_in <= 0.0:
				_let_go()
		else:
			ball.dribble(model.get_hand("R"), ground, _holder.get_velocity().length(), delta)
		return
	match ball.state:
		Basketball.State.PASS:
			if ball.fly(delta):
				if _receiver and _receiver.is_alive() and _receiver.get_spot().distance_to(ball.global_position) < 2.2:
					_take(_receiver)
				else:
					ball.drop(ball.velocity * 0.6)
			else:
				_intercept()
		Basketball.State.SHOT:
			if ball.fly(delta):
				_reach_rim()
		Basketball.State.LOOSE:
			ball.roll(ground, delta)
			if _pause <= 0.0:
				_fight_for_it()


## Everyone decides where to go. A few times a second is often enough.
func _think(delta: float) -> void:
	if _pause > 0.0 and not ballers.is_empty() and _holder == null and ball.state == Basketball.State.LOOSE:
		return
	for baller in ballers:
		baller.next_idea -= delta
		if baller == you or baller.is_busy():
			continue
		if _holder == null and ball.state == Basketball.State.LOOSE:
			if _is_closest(baller):
				baller.goal = ball.global_position + ball.velocity * 0.25
				baller.hurry = 1.0
			continue
		var attacks := _holder != null and baller.team == _holder.team
		if _holder == null and ball.state == Basketball.State.SHOT:
			# Everybody to the rebound.
			baller.goal = court.to_global(Vector3(signf(court.to_local(baller.get_spot()).x) * 1.1, 0.0, court.rim_z + 1.5))
			baller.hurry = 0.75
		elif _holder == null:
			if baller == _receiver:
				baller.goal = baller.get_spot()
		elif baller == _holder:
			_play_ball(baller)
		elif attacks:
			_get_open(baller)
		else:
			_guard(baller)


func _play_ball(baller: Baller) -> void:
	if _pause > 0.0:
		baller.goal = court.to_global(Vector3(0.0, 0.0, 5.6))
		baller.hurry = 0.6
		return
	var rim := court.get_rim()
	var here := baller.get_spot()
	var distance := _flat(here - rim)
	if _must_clear:
		var back := court.to_local(here)
		baller.goal = court.to_global(Vector3(back.x * 0.6, 0.0, 5.8))
		baller.hurry = 0.85
		if distance > ARC:
			_must_clear = false
		return
	if baller.next_idea > 0.0:
		return
	baller.next_idea = randf_range(0.30, 0.60)
	var room := _get_room(baller)
	# The longer the attack takes, the less picky they get.
	var hurry := clampf(_attack / 6.5, 0.0, 1.0)
	var is_open := room > lerpf(1.45, 0.75, hurry) and distance < 7.4
	if distance < 2.0 or (is_open and randf() < 0.34 + hurry * 0.5 - distance * 0.02) or _attack > 9.0:
		_start_shot(baller, _get_chance(baller, distance, room))
		return
	var friend := _find_open_friend(baller)
	if friend and (room < 1.1 and randf() < 0.20 or randf() < 0.05):
		_start_pass(baller, friend)
		return
	# Around the defender, on the side with more space.
	var ahead := (rim - here) * Vector3(1, 0, 1)
	var side := ahead.normalized().cross(Vector3.UP)
	var dodge := 0.0
	if baller.mark and room < 2.2:
		dodge = -signf((baller.mark.get_spot() - here).dot(side) + randf_range(-0.2, 0.2)) * randf_range(0.6, 1.5)
	baller.goal = here + ahead.normalized() * minf(ahead.length(), randf_range(1.0, 2.6)) + side * dodge
	baller.hurry = randf_range(0.55, 1.0)


func _get_open(baller: Baller) -> void:
	if baller.next_idea > 0.0:
		return
	baller.next_idea = randf_range(1.4, 3.4)
	var best := baller.goal
	var best_score := -INF
	for spot in SPOTS:
		var place := court.to_global(Vector3(spot.x * minf(court.width / 17.0, 1.05), 0.0, spot.y))
		var free := 9.0
		for other in ballers:
			if other != baller:
				free = minf(free, other.get_spot().distance_to(place) * (1.4 if other.team == baller.team else 1.0))
		var value := free + randf_range(0.0, 3.0)
		if value > best_score:
			best_score = value
			best = place
	baller.goal = best
	baller.hurry = randf_range(0.6, 1.0)
	if _talk <= 0.0 and randf() < 0.3 and baller.person:
		_talk = 5.0
		baller.person.say_silently(CALLS.pick_random())


func _guard(baller: Baller) -> void:
	if baller.mark == null or not baller.mark.is_alive():
		return
	var man := baller.mark.get_spot()
	var to_rim := ((court.get_rim() - man) * Vector3(1, 0, 1)).normalized()
	var has_ball := baller.mark == _holder
	baller.goal = man + to_rim * (0.95 if has_ball else 1.9) + baller.mark.get_velocity() * 0.12
	baller.hurry = 0.92
	if has_ball and _pause <= 0.0 and baller.next_idea <= 0.0:
		baller.next_idea = 0.5
		_try_steal(baller, 0.045)


# ---------- What happens to the ball ----------

func _take(baller: Baller) -> void:
	var changed := _last_touch != null and _last_touch.team != baller.team
	_holder = baller
	if _last_touch == null or changed or ball.state == Basketball.State.LOOSE:
		_attack = 0.0
	_last_touch = baller
	_receiver = null
	_leaves_in = INF
	baller.next_idea = randf_range(0.4, 0.9)
	if changed and _pause <= 0.0:
		_must_clear = true
	Sounds.play("hit_ball", ball, ball.global_position, -12.0, 18.0, 1.3)


func _start_shot(baller: Baller, chance: float) -> void:
	var rim := court.get_rim()
	_points = 2 if _flat(baller.get_spot() - rim) > ARC else 1
	_wants_shot = true
	_shot_luck = chance
	_shooter = baller
	baller.do("shoot", 1.75, rim)
	_leaves_in = baller.get_model().get_hit_time("shoot") / 1.75


func _start_pass(from: Baller, to: Baller) -> void:
	_wants_shot = false
	_receiver = to
	from.do("throw_ball", 1.9, to.get_spot())
	_leaves_in = from.get_model().get_hit_time("throw_ball") / 1.9


func _let_go() -> void:
	var from := _holder
	_leaves_in = INF
	_holder = null
	if _wants_shot:
		for other in ballers:
			if other.team == from.team or other.get_spot().distance_to(from.get_spot()) > 1.45:
				continue
			var jumps := other.you != null and not other.you.is_on_floor()
			if randf() < (0.6 if jumps else 0.07):
				_last_touch = other
				var away := (from.get_spot() - other.get_spot()).normalized()
				ball.drop(away * 3.0 + Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)))
				Sounds.play("punch", ball, ball.global_position, -8.0, 25.0)
				if other.person:
					other.person.say_silently("Not in my house!")
				return
		ball.shoot(court.get_rim(), randf() < _shot_luck)
	elif _receiver and _receiver.is_alive():
		var lead := _receiver.get_velocity() * 0.25
		ball.pass_to(_receiver.get_spot() + lead + Vector3.UP * 1.25)
	else:
		ball.drop(Vector3.UP)


func _intercept() -> void:
	for other in ballers:
		if _last_touch and other.team != _last_touch.team and not other.is_busy() and other.get_spot().distance_to(ball.global_position - Vector3.UP * 1.1) < 0.65:
			if randf() < 0.10 or other == you:
				_take(other)
				return


func _reach_rim() -> void:
	var rim := court.get_rim()
	if ball.goes_in:
		Sounds.play("swish", ball, rim, -2.0, 45.0)
		court.swing_net()
		ball.global_position = rim - Vector3.UP * 0.1
		ball.drop(Vector3(0.0, -2.2, 0.0))
		_count(_shooter)
		return
	Sounds.play("rim", ball, rim, -2.0, 45.0)
	var out := court.global_basis * Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(0.2, 1.2)).normalized()
	ball.drop(out * randf_range(1.2, 2.6) + Vector3.UP * randf_range(1.2, 2.6))
	if _shooter and _shooter.person and randf() < 0.35:
		_shooter.person.say_silently(MISSED.pick_random())


func _count(shooter: Baller) -> void:
	if ballers.size() < 2:
		return
	score[shooter.team] += _points
	court.show_score(score)
	scored.emit(shooter.team)
	_turn_of = 1 - shooter.team
	_pause = 2.6
	for baller in ballers:
		if baller.team == shooter.team and randf() < 0.7:
			baller.cheer(["cheer", "clap"].pick_random(), 1.6)
	if shooter.person:
		shooter.person.say_silently(NICE.pick_random())
	elif shooter == you:
		var friend: Array = ballers.filter(func(baller: Baller) -> bool: return baller.person != null)
		if not friend.is_empty():
			(friend.pick_random() as Baller).person.say_silently(TO_YOU.pick_random())
	if score[shooter.team] >= TO_WIN:
		_win(shooter.team)
	else:
		get_tree().create_timer(1.5, true, true).timeout.connect(_restart.bind(_turn_of))


func _win(team: int) -> void:
	_pause = 7.0
	Sounds.play("cheer", self, court.global_position + Vector3.UP * 1.5, 0.0, 50.0)
	for baller in ballers:
		if baller.team == team:
			baller.cheer(["cheer", "dance"].pick_random(), 6.0)
		elif baller.person:
			baller.cheer(["clap", "shrug"].pick_random(), 4.0)
	var hud := Hud.find(self)
	if you and hud:
		if you.team == team:
			_life.make_ripple("Your team won! The whole block saw it.")
			you.you.wallet.earn(15.0)
		else:
			hud.announce("%s wins. Good game! Rematch?" % TEAMS[team])
	get_tree().create_timer(6.0, true, true).timeout.connect(func() -> void:
		score = [0, 0]
		court.show_score(score)
		_restart(1 - team))


## The ball goes to somebody behind the arc, and everyone gets back to their places.
func _restart(team: int) -> void:
	var mates := ballers.filter(func(baller: Baller) -> bool: return baller.team == team)
	if mates.is_empty():
		return
	mates.sort_custom(func(a: Baller, b: Baller) -> bool: return a.get_spot().distance_to(ball.global_position) < b.get_spot().distance_to(ball.global_position))
	_must_clear = false
	_last_touch = null
	_pause = maxf(_pause, 1.6)
	_take(mates[0])


func _fight_for_it() -> void:
	for baller in ballers:
		var reach := baller.get_spot() + Vector3.UP * 1.0
		if not baller.is_busy() and Vector2(reach.x - ball.global_position.x, reach.z - ball.global_position.z).length() < 0.85 and ball.global_position.y < court.global_position.y + 2.5:
			_take(baller)
			return


func _try_steal(thief: Baller, chance: float) -> void:
	if _holder == null or _holder.team == thief.team or _pause > 0.0 or thief.get_spot().distance_to(_holder.get_spot()) > 1.5:
		return
	thief.get_model().hands.reach_once("right_hand", ball.global_position, 0.4)
	if randf() < chance:
		_lose_ball((thief.get_spot() - _holder.get_spot()).normalized() * 2.0)
		_last_touch = thief


func _lose_ball(push: Vector3) -> void:
	_holder = null
	_leaves_in = INF
	_charge = -1.0
	ball.drop(push + Vector3.UP * 0.8)


## Somebody was carried off the court, or ran away from a fight.
func _drop_out(baller: Baller) -> void:
	if baller == _holder:
		_lose_ball(Vector3.ZERO)
	baller.take_off_band()
	ballers.erase(baller)
	if is_instance_valid(baller.person) and baller.person.act == _act:
		baller.person.act = null
	_match_up()


# ---------- Looking around ----------

func _match_up() -> void:
	var sides: Array[Array] = [[], []]
	for baller in ballers:
		baller.mark = null
		sides[baller.team].append(baller)
	for i in mini(sides[0].size(), sides[1].size()):
		sides[0][i].mark = sides[1][i]
		sides[1][i].mark = sides[0][i]


func _is_closest(baller: Baller) -> bool:
	var mine := _flat(baller.get_spot() - ball.global_position)
	return not ballers.any(func(other: Baller) -> bool:
		return other != baller and other.team == baller.team and other != you and _flat(other.get_spot() - ball.global_position) < mine)


## How far away the closest defender is.
func _get_room(baller: Baller) -> float:
	var room := 9.0
	for other in ballers:
		if other.team != baller.team:
			room = minf(room, _flat(other.get_spot() - baller.get_spot()))
	return room


func _get_chance(baller: Baller, distance: float, room: float) -> float:
	return clampf(baller.skill + 0.32 - distance * 0.055 + minf(room - 1.2, 1.2) * 0.10, 0.12, 0.90)


func _find_open_friend(baller: Baller) -> Baller:
	var best: Baller = null
	var best_room := 1.5
	for friend in ballers:
		if friend.team == baller.team and friend != baller and not friend.is_busy():
			var room := _get_room(friend) + (0.8 if friend == you else 0.0)
			if room > best_room:
				best_room = room
				best = friend
	return best


func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()
