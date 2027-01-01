extends Act
## Two neighbors build a snowman: they roll three balls, lift them on top of each other,
## and give it a face. You can help with E. It stays there until it melts.

enum Step { ROLL, LIFT, DRESS, ADMIRE }

const ROLL_TIME := 9.0
const LOOP := 0.95             ## Radius of the circle they roll the ball along.
const LINES: Array[Array] = [
	["Push! It's stuck to my shoe!", "Rounder! It has to be ROUND."],
	["This one is the belly.", "He had a big lunch."],
	["Careful with the head!", "I AM being careful. Mostly."],
]

var snowman: Snowman

var _step := Step.ROLL
var _ball := 0
var _time := 0.0
var _dressed_in := 3.0
var _boost := 0.0              ## Seconds of working faster, because you help.
var _has_helped := false
var _is_kept := false
var _helper: Helper


func set_up() -> void:
	duration = 150.0
	snowman = Snowman.new()
	add_child(snowman)
	var pair: Array = [["male_adult_06", "female_adult_07"], ["female_adult_01", "male_adult_18"], ["male_adult_12", "male_adult_20"]].pick_random()
	cast(pair[0], Vector3(-1.2, 0, -0.9), Vector3.ZERO, ["talk", "look_around", "laugh"])
	cast(pair[1], Vector3(-1.5, 0, 0.7), Vector3.ZERO, ["talk", "clap", "laugh"])
	for person in actors:
		person.get_model().give(HandThings.make_scarf(), "Bip01 Neck")
	_helper = Helper.new()
	_helper.scene = self
	add_child(_helper)
	_start_ball()


func beat(number: int) -> float:
	if _step == Step.ADMIRE or not _are_fine():
		return 60.0
	var talker := actors[number % 2]
	if talker.state == Person.State.STANDING and get_player_distance() < 25.0:
		talker.say_silently((LINES[mini(_ball, 2)] as Array).pick_random())
	return randf_range(5.0, 8.0)


func _physics_process(delta: float) -> void:
	super(delta)
	if not _are_fine():
		return
	_boost = maxf(_boost - delta, 0.0)
	var quick := delta * (2.5 if _boost > 0.0 else 1.0)
	match _step:
		Step.ROLL:
			_roll(delta, quick)
		Step.LIFT:
			_lift(quick)
		Step.DRESS:
			_dress(quick)


## Who pushes this ball. They take turns.
func _get_roller() -> Person:
	return actors[_ball % 2]


func _start_ball() -> void:
	_step = Step.ROLL
	_time = 0.0
	snowman.add_ball(_get_ball_spot(0.0))


## The first ball ends in the middle, and the others right next to it.
func _get_ball_spot(part: float) -> Vector3:
	var angle := part * TAU
	var middle := Vector3(0, 0, LOOP) if _ball == 0 else Vector3(0.80 + LOOP, 0, 0)
	var start := -PI / 2.0 if _ball == 0 else PI
	return middle + Vector3(cos(start + angle), 0, sin(start + angle)) * LOOP


func _roll(delta: float, quick: float) -> void:
	var roller := _get_roller()
	if roller.state in [Person.State.TALKING, Person.State.BUMPED]:
		return
	if roller.state != Person.State.TRAINING:
		roller.start_training()
	_time = minf(_time + quick / ROLL_TIME, 1.0)
	var ball := snowman.balls[_ball]
	var size := lerpf(0.11, Snowman.SIZES[_ball], sqrt(_time))
	var spot := _get_ball_spot(_time)
	var way := (_get_ball_spot(_time + 0.01) - spot).normalized()
	ball.position = spot + Vector3.UP * size * 0.9
	ball.scale = Vector3.ONE * size
	var turned := ball.basis.orthonormalized()
	ball.basis = (Basis(Vector3.UP.cross(way).normalized(), TAU * LOOP * quick / ROLL_TIME / size) * turned).orthonormalized() * Basis.from_scale(Vector3.ONE * size)
	# They walk behind it, bent over, with both hands on the snow.
	var place := spot - way * (size + 0.46)
	var goal := to_global(Vector3(place.x, 0, place.z))
	var before := roller.global_position
	roller.global_position = before.move_toward(goal, delta * 2.2)
	var model := roller.get_model()
	var look := global_basis * way
	model.global_rotation.y = lerp_angle(model.global_rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-8.0 * delta))
	model.animate(before.distance_to(roller.global_position) / delta, true, delta)
	if before.distance_to(goal) < 0.15:
		var side := way.cross(Vector3.UP)
		model.hands.bend = 0.75
		for limb: String in ["left_hand", "right_hand"]:
			var x := (-0.6 if limb == "left_hand" else 0.6) * size
			model.hands.hold(limb, snowman, ball.position - way * size * 0.72 + side * x + Vector3.UP * size * 0.45)
	if _time >= 1.0:
		_let_go(roller)
		_time = 0.0
		_step = Step.LIFT


func _let_go(person: Person) -> void:
	var model := person.get_model()
	model.hands.let_go()
	model.hands.bend = 0.0
	if person.state == Person.State.TRAINING:
		person.start_calmly(["talk", "clap", "laugh", "look_around"])
		person.keep_facing(self)


func _lift(quick: float) -> void:
	var ball := snowman.balls[_ball]
	if _ball > 0 and _time == 0.0:
		for person in actors:
			person.get_model().hands.reach_once("right_hand", to_global(ball.position), 1.2)
	_time = minf(_time + quick / 1.3, 1.0)
	var from := _get_ball_spot(1.0) + Vector3.UP * Snowman.SIZES[_ball] * 0.9
	var part := smoothstep(0.0, 1.0, _time)
	ball.position = from.lerp(Vector3.UP * Snowman.HEIGHTS[_ball], part) + Vector3.UP * sin(part * PI) * 0.18 * minf(_ball, 1.0)
	if _time < 1.0:
		return
	Sounds.play("step_snow", self, snowman.to_global(ball.position), -8.0, 16.0, 0.8)
	_ball += 1
	if _ball < 3:
		_start_ball()
		return
	_step = Step.DRESS
	for i in 2:
		_step_to(actors[i], Vector3(-0.85 + 1.7 * i, 0, -0.45))


## A few steps on the grass, where the sidewalk map knows no way.
func _step_to(person: Person, place: Vector3) -> void:
	if person.state != Person.State.STANDING:
		return
	person.start_training()
	var goal := to_global(place)
	var model := person.get_model()
	var offset := goal - person.global_position
	model.global_rotation.y = atan2(-offset.x, -offset.z)
	model.show_move("walk")
	var tween := person.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(person, "global_position", goal, offset.length() / 1.1)
	tween.tween_callback(_let_go.bind(person))


func _dress(quick: float) -> void:
	_dressed_in -= quick
	if _dressed_in > 0.0:
		return
	_dressed_in = 1.5
	if not snowman.is_complete():
		var person := actors[snowman.parts % 2]
		person.get_model().hands.reach_once("right_hand", to_global(Vector3(0, 1.2, -0.25)), 0.9)
		snowman.add_part()
		Sounds.play("shelf", self, to_global(Vector3.UP), -14.0, 10.0)
		return
	_step = Step.ADMIRE
	duration = age + 25.0
	actors[0].say_silently("He's perfect. Look at him!")
	for person in actors:
		person.set_moves(["photo", "clap", "laugh", "cheer"])
	invite(2, 2.3, ["photo", "laugh", "clap"], 15.0, snowman)
	if _has_helped:
		life.make_ripple("You helped build a snowman. Everybody smiles at him.")
	var seasons := Seasons.find(self)
	if seasons:
		seasons.keep(snowman)
		_is_kept = true


func can_help() -> bool:
	return _step != Step.ADMIRE and _boost <= 0.0 and _are_fine() and get_player_distance() < 3.6


func help(who: Player) -> void:
	_has_helped = true
	_boost = 6.0
	who.get_model().hands.reach_once("right_hand", to_global(snowman.balls[-1].position) if _step != Step.DRESS else to_global(Vector3.UP), 0.9)
	Sounds.play("step_snow", self, who.global_position, -8.0, 16.0)
	for person in actors:
		if person.state == Person.State.STANDING:
			person.say_silently(["Yes! More hands!", "You're good at this!", "Thanks! He's getting big."].pick_random())
			break


func is_over() -> bool:
	return super() or not _are_fine()


func _are_fine() -> bool:
	return actors.size() == 2 and actors.all(func(person: Variant) -> bool: return is_instance_valid(person) and person.act == self and person.state != Person.State.TROUBLE)


func _exit_tree() -> void:
	# Somebody stopped halfway. Nobody may walk on with their hands in the air.
	for person: Variant in actors:
		if is_instance_valid(person) and person.get_model():
			_let_go(person)


## What you use to help.
class Helper extends Interactable:
	var scene: Act

	func get_focus() -> Vector3:
		return scene.global_position + Vector3.UP * 0.9

	func get_prompt() -> String:
		return "Help build the snowman"

	func can_use(player: Player) -> bool:
		return scene.can_help() and not player.is_down

	func use(player: Player) -> void:
		scene.help(player)
