extends Act
## Three cups and one red ball. Keep your eyes on the right cup and double your money.
## Nobody cheats here: the ball really is where it went. He is only fast.

enum Step { WAITING, SHOWING, MIXING, GUESSING, OPENING }

const SLOTS: Array[float] = [0.29, 0.0, -0.29] ## From your left to your right.
const TABLE := 0.78
const LIFTED := 0.20
const CALLS: Array[String] = ["Find the ball, double your money!", "Your eyes are fast. My hands are faster!", "Five bucks says you lose it!"]
const MOVES: Array[String] = ["idle", "look_around", "talk_relaxed"]

var step := Step.WAITING
var bet := 0.0
var wins := 0

var _dealer: Person
var _cups: Array[Node3D] = []  ## In the order they stand in now.
var _ball: Node3D
var _ball_cup: Node3D
var _look: CloseLook
var _right := Node3D.new()     ## Where his hands go.
var _left := Node3D.new()
var _moving: Array[Node3D] = []


func set_up() -> void:
	duration = 420.0
	var kit := MeshKit.new()
	var carton := Color(0.66, 0.49, 0.31)
	# Two old boxes with a green cloth, so he can run if he has to.
	kit.block("cloth", Vector3(0, 0, 0), Vector3(0.62, 0.40, 0.42), carton)
	kit.block("cloth", Vector3(0.02, 0.40, 0.01), Vector3(0.58, 0.36, 0.40), carton.lightened(0.08))
	kit.box("plain", Vector3(0, 0.20, -0.2105), Vector3(0.05, 0.40, 0.001), Color(0.78, 0.68, 0.48))
	kit.block("cloth", Vector3(0, 0.76, 0), Vector3(0.96, 0.02, 0.50), Color(0.07, 0.30, 0.17))
	kit.box("cloth", Vector3(0, 0.70, -0.25), Vector3(0.96, 0.15, 0.008), Color(0.06, 0.26, 0.15))
	add_mesh(kit, Vector3.ZERO, Vector3(0.96, 0.78, 0.5))
	for i in 3:
		var cup := MeshKit.new()
		var red := Color(0.72, 0.06, 0.07)
		cup.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.125, 0), 0.056, 0.040, 20, red)
		cup.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.010, 0), 0.060, 0.060, 20, red.lightened(0.15))
		cup.bar("plain", Vector3(0, 0.055, 0), Vector3(0, 0.063, 0), 0.0505, 0.0490, 20, Color(0.95, 0.92, 0.85))
		_cups.append(add_mesh(cup, Vector3(SLOTS[i], TABLE, 0)))
	var ball := MeshKit.new()
	ball.skin("cloth", [[Vector3(0, 0, -0.026), 0.0, 0.0], [Vector3(0, 0, -0.018), 0.019, 0.019], [Vector3.ZERO, 0.026, 0.026], [Vector3(0, 0, 0.018), 0.019, 0.019], [Vector3(0, 0, 0.026), 0.0, 0.0]], 14, Color(0.95, 0.30, 0.10))
	_ball = add_mesh(ball)
	_ball_cup = _cups[1]
	for hand: Array in [[_right, 0.2], [_left, -0.2]]:
		hand[0].position = Vector3(hand[1], TABLE + 0.16, 0.1)
		add_child(hand[0])
	_dealer = cast(["male_adult_12", "male_adult_18", "male_adult_01"].pick_random(), Vector3(0, 0, 0.56), Vector3(0, 0, -2), MOVES)


func _process(delta: float) -> void:
	# The ball slides along under its cup.
	_ball.position = Vector3(_ball_cup.position.x, TABLE + 0.026, _ball_cup.position.z)
	if _moving.is_empty():
		return
	# His right hand always takes the cup on his right, so his arms never cross.
	var is_right := _moving[0].position.x > _moving[1].position.x
	var grip := Vector3(0, 0.16, 0.07)
	var blend := 1.0 - exp(-25.0 * delta)
	_right.position = _right.position.lerp(_moving[0 if is_right else 1].position + grip, blend)
	_left.position = _left.position.lerp(_moving[1 if is_right else 0].position + grip, blend)


func beat(number: int) -> float:
	if step == Step.GUESSING:
		var hud := Hud.find(self)
		if hud and not hud.is_asking_about(_dealer):
			_dealer.say_silently("Walking away? Then the money stays here, my friend.")
			_end_round()
		return 0.5
	if step == Step.WAITING:
		if number % 3 == 0 and get_player_distance() < 14.0:
			_dealer.say_silently(CALLS.pick_random())
		elif number % 3 == 1:
			invite(1, 2.0, ["listen", "think", "nod"], 22.0, _dealer)
	return randf_range(3.0, 6.0) if step == Step.WAITING else 0.5


func get_prompt(_someone: Person) -> String:
	return "Find the ball" if step == Step.WAITING else ""


func use(_someone: Person, who: Player) -> void:
	var hud := Hud.find(self)
	if step != Step.WAITING or hud == null:
		return
	if wins >= 3:
		_dealer.say_silently("You again? No, no. Your eyes are too good for me.")
		return
	_dealer.keep_facing(who)
	_dealer.say_silently("One ball, three cups. How much?")
	hud.ask(["Bet $5", "Bet $20", "Just for fun", "Not today"], func(answer: int) -> void:
		if answer == 3:
			_dealer.say_silently("Tomorrow, then. I'm always here.")
			return
		play([5.0, 20.0, 0.0][answer]), _dealer)


func play(money: float) -> void:
	if step != Step.WAITING or not is_ready(_dealer):
		return
	if not player.wallet.pay(money):
		_dealer.say_silently("With what money? Come back when you have some.")
		return
	bet = money
	step = Step.SHOWING
	must_stay = true
	_look = CloseLook.begin(self, Vector3(0, 1.45, -0.66), Vector3(0, TABLE, 0.08))
	_dealer.set_moves(["idle"])
	_dealer.say_silently("Here is the ball. Watch it...")
	var tween := create_tween()
	tween.tween_property(_ball_cup, "position:y", TABLE + LIFTED, 0.35).set_delay(0.6)
	tween.tween_property(_ball_cup, "position:y", TABLE, 0.25).set_delay(0.9)
	tween.tween_callback(func() -> void:
		step = Step.MIXING
		Sounds.play("click", self, to_global(Vector3.UP * TABLE), -10.0, 10.0))
	# Every time you win, he goes faster and mixes longer.
	for i in 5 + wins * 2:
		tween.tween_callback(_swap.bind(0.46 - wins * 0.09))
		tween.tween_interval(0.50 - wins * 0.09)
	tween.tween_callback(_ask)


## Two cups trade places. One goes around the front and the other around the back.
func _swap(seconds: float) -> void:
	var a := randi() % 3
	var b := (a + 1 + randi() % 2) % 3
	var first := _cups[a]
	var second := _cups[b]
	_cups[a] = second
	_cups[b] = first
	var from := SLOTS[a]
	var to := SLOTS[b]
	create_tween().tween_method(func(share: float) -> void:
		var middle := (from + to) / 2.0
		var half := (from - to) / 2.0
		var out := 0.11 * sin(share * PI)
		first.position = Vector3(middle + half * cos(share * PI), TABLE, -out)
		second.position = Vector3(middle - half * cos(share * PI), TABLE, out), 0.0, 1.0, seconds)
	if is_ready(_dealer):
		_moving = [first, second]
		var hands := _dealer.get_model().hands
		hands.bend = 0.35
		hands.hold("right_hand", _right, Vector3.ZERO)
		hands.hold("left_hand", _left, Vector3.ZERO)
	Sounds.play("whoosh", self, to_global(Vector3.UP * TABLE), -22.0, 8.0, 1.5)


func _ask() -> void:
	step = Step.GUESSING
	var hud := Hud.find(self)
	if not is_instance_valid(_dealer) or hud == null:
		_end_round()
		return
	_rest_hands()
	_dealer.say_silently("So. Where is it?")
	hud.ask(["Left", "Middle", "Right"], guess, _dealer)


func guess(slot: int) -> void:
	if step != Step.GUESSING:
		return
	step = Step.OPENING
	var is_right := _cups[slot] == _ball_cup
	var tween := create_tween()
	tween.tween_property(_cups[slot], "position:y", TABLE + LIFTED, 0.3)
	if not is_right:
		tween.tween_property(_ball_cup, "position:y", TABLE + LIFTED, 0.3).set_delay(0.5)
	tween.tween_callback(_pay_out.bind(is_right))
	tween.tween_interval(1.8)
	for cup in _cups:
		tween.parallel().tween_property(cup, "position:y", TABLE, 0.3).set_delay(1.6)
	tween.tween_callback(_end_round)


func _pay_out(is_right: bool) -> void:
	if not is_right:
		_dealer.say_silently("Ohh, so close! One more time?")
		_dealer.set_moves(["laugh", "shrug"])
		return
	wins += 1
	if bet > 0.0:
		player.wallet.earn(bet * 2.0)
		Sounds.play("coins", self, to_global(Vector3.UP), -5.0, 14.0)
	Sounds.play("cheer", self, to_global(Vector3.UP * 1.5), -10.0, 25.0)
	_dealer.say_silently("Nobody is that lucky!" if wins < 3 else "Three times?! That's it, no more for you.")
	_dealer.set_moves(["annoyed"])


func _end_round() -> void:
	step = Step.WAITING
	must_stay = false
	bet = 0.0
	if is_instance_valid(_look):
		_look.end()
	if is_ready(_dealer):
		_rest_hands()
		_dealer.set_moves(MOVES)


func _rest_hands() -> void:
	_moving = []
	_dealer.get_model().hands.let_go()
	_dealer.get_model().hands.bend = 0.0
