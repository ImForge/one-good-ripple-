extends Act
## Quest: Walter brought the mail for forty years, and today is his birthday.
## Invite his three friends, give the signal, and everybody hides.

enum Step { ASKING, INVITING, READY, HIDING, PARTY }

## Who is invited, what they say, and where they stand at the party.
const FRIENDS: Array[Dictionary] = [
	{name = "Theo", file = "male_adult_10", place = Vector3(1.25, 0, -0.95), moves = ["phone", "look_around", "text"],
		line = "Walter? He taught me to ride a bike! I'm coming right now."},
	{name = "Mei", file = "female_adult_06", place = Vector3(0.25, 0, -1.35), moves = ["music", "drink", "look_around"],
		line = "He wrote my name on every postcard by hand. Of course I'll be there!"},
	{name = "Omar", file = "male_adult_12", place = Vector3(-1.75, 0, 0.1), moves = ["think", "idle", "look_around"],
		line = "Oh no. Today? I don't have a present. I can't come without a present."},
]
const OMAR := 2
## Every answer works. They just make him smile in a different way.
const PEP_TALK: Array[Array] = [
	["You are the present.", "...That's the nicest thing anyone said to me all week. Let's go!"],
	["There's a very big cake.", "Why didn't you start with that? I'm already running!"],
	["He just wants to see you.", "You're right. Forty years he came to my door. My turn."],
]
const HOST_PLACE := Vector3(-0.95, 0, -1.15)
const WALTER_PLACE := Vector3(0, 0, 1.65)
const BALLOONS: Array[Color] = [Color(0.90, 0.18, 0.24), Color(0.98, 0.76, 0.16), Color(0.16, 0.52, 0.86), Color(0.28, 0.70, 0.40), Color(0.92, 0.45, 0.68)]

var step := Step.ASKING
var host: Person
var walter: Person
var friends: Array[Person] = []
var invited: Array[Person] = []

var _balloons: Array[Node3D] = []
var _flames: Node3D
var _glow: OmniLight3D
var _scene := 0                ## How far along the party is.


func set_up() -> void:
	duration = 420.0
	_set_table()
	_hang_banner()
	_tie_balloons()
	host = cast("female_adult_14", HOST_PLACE, WALTER_PLACE, ["nervous", "look_around", "think"])


func beat(_number: int) -> float:
	match step:
		Step.ASKING:
			if get_player_distance() < 11.0:
				host.keep_facing(player)
				return host.say_silently("Psst! It's Walter's birthday, and he thinks we all forgot. Help me surprise him?") + 13.0
		Step.INVITING:
			_keep_coming()
			if invited.size() == friends.size() and friends.all(_is_here):
				step = Step.READY
				host.keep_facing(player)
				host.set_moves(["cheer", "greet", "nervous"])
				return host.say_silently("Everyone's here! Tell me when, and I'll call him.")
		Step.HIDING:
			if walter.state == Person.State.RESTING:
				_call_walter()
		Step.PARTY:
			return _celebrate()
	return 1.0


func get_prompt(person: Person) -> String:
	if step == Step.ASKING and person == host:
		return "Help with the surprise"
	if step == Step.INVITING and person in friends and person not in invited:
		return "Invite %s" % _get_name(person)
	if step == Step.READY and person == host:
		return "Give the signal"
	if step == Step.PARTY and person == walter:
		return "Happy birthday, Walter!"
	return ""


func use(person: Person, who: Player) -> void:
	match step:
		Step.ASKING:
			_send_out(who)
		Step.INVITING:
			person.keep_facing(who)
			if friends.find(person) == OMAR:
				_cheer_up(person)
			elif person not in invited:
				_invite_friend(person, FRIENDS[friends.find(person)].line)
		Step.READY:
			_hide()
		Step.PARTY:
			who.perform("clap", 2.0, walter.global_position)
			walter.say_silently(["Thank you, kid. Eat some cake!", "Eighty-one! I feel like seventy-nine.", "I know every door on this street. Today they all came to me."].pick_random())


# ---------- Inviting ----------

func _send_out(who: Player) -> void:
	step = Step.INVITING
	must_stay = true
	duration = age + 1800.0
	who.perform("nod", 1.4, host.global_position)
	host.say_silently("You're the best! Find Theo, Mei and Omar. They're all around here somewhere.")
	for friend in FRIENDS:
		var spot := _find_home()
		friends.append(cast(friend.file, to_local(spot), Vector3.ZERO, friend.moves))


## Somewhere close, apart from the others, and with a way to walk here.
func _find_home() -> Vector3:
	var best := find_place(global_position, 10.0, 20.0)
	var best_score := -INF
	for attempt in 14:
		var spot := find_place(global_position, 22.0, 48.0)
		var path := (life.get_parent().get_node("Walkways") as Walkways).find_path(spot, global_position)
		if path.size() < 2 or path[-1].distance_to(global_position) > 2.0:
			continue
		var meters := 0.0
		for i in path.size() - 1:
			meters += path[i].distance_to(path[i + 1])
		var score := -maxf(meters - 55.0, 0.0) * 0.5 - (30.0 if life.crowd.is_seen(spot) else 0.0)
		for friend in friends:
			score -= maxf(20.0 - friend.global_position.distance_to(spot), 0.0)
		if score > best_score:
			best_score = score
			best = spot
	return best


func _cheer_up(omar: Person) -> void:
	var hud := Hud.find(self)
	if hud.is_asking_about(omar):
		return
	omar.set_moves(["think", "shrug"])
	omar.say_silently(FRIENDS[OMAR].line)
	var words: Array[String] = []
	for answer in PEP_TALK:
		words.append(answer[0])
	hud.ask(words, func(number: int) -> void:
		if is_instance_valid(omar) and omar not in invited:
			_invite_friend(omar, PEP_TALK[number][1]), omar)


func _invite_friend(friend: Person, answer: String) -> void:
	invited.append(friend)
	player.perform("greet", 1.4, friend.global_position)
	friend.say_silently(answer)
	friend.get_model().show_move("cheer")
	Hud.find(self).announce("%s is coming! %d of %d" % [_get_name(friend), invited.size(), friends.size()])
	await get_tree().create_timer(1.8).timeout
	if is_instance_valid(friend) and step == Step.INVITING:
		friend.walk_speed = 2.5
		_bring(friend)


func _bring(friend: Person) -> void:
	var place: Vector3 = FRIENDS[friends.find(friend)].place
	friend.keep_facing(null)
	friend.go_to(to_global(place), func() -> void:
		friend.start_standing(friend.position, _angle(place, Vector3.ZERO), ["talk_excited", "look_around", "laugh", "clap"]))


## Somebody bumped into them, or a fight scared them off? They try again.
func _keep_coming() -> void:
	for friend in invited:
		friend.act = self
		if not _is_here(friend) and friend.state == Person.State.RESTING:
			_bring(friend)


func _is_here(friend: Person) -> bool:
	return friend.state == Person.State.STANDING and friend.global_position.distance_to(global_position) < 3.5


func _get_name(person: Person) -> String:
	return FRIENDS[friends.find(person)].name


# ---------- The surprise ----------

func _hide() -> void:
	step = Step.HIDING
	host.keep_facing(null)
	host.say_silently("Walter! Can you come here for a second? ...Everybody down!")
	_everyone(["crouch"], WALTER_PLACE)
	var spot := Vector3.ZERO
	for attempt in 12:
		spot = find_place(global_position, 13.0, 20.0)
		if not life.crowd.is_seen(spot):
			break
	walter = cast("male_adult_05", to_local(spot), Vector3.ZERO, ["idle"])
	walter.walk_speed = 1.5
	_call_walter()


func _call_walter() -> void:
	walter.go_to(to_global(WALTER_PLACE), func() -> void:
		if walter.global_position.distance_to(global_position) < 4.0:
			_surprise())


## Turns the host and the friends to one place, all doing the same few things.
func _everyone(moves: Array, toward: Vector3) -> void:
	for person: Person in [host] + friends:
		person.keep_facing(null)
		person.start_standing(person.position, _angle(to_local(person.position), toward), moves)


func _surprise() -> void:
	if step != Step.HIDING:
		return
	step = Step.PARTY
	_next_beat = 3.2
	_everyone(["cheer", "clap", "cheer", "dance"], WALTER_PLACE)
	for person: Person in [host] + friends:
		person.say_silently("SURPRISE!")
	walter.start_standing(walter.position, _angle(WALTER_PLACE, Vector3.ZERO), ["laugh_loud", "laugh"])
	walter.get_model().hands.flinch(0.7, 0.25)
	for side: float in [-1.0, 1.0]:
		Confetti.burst(self, to_global(Vector3(side * 1.2, 1.3, -0.3)))
	Sounds.play("cheer", self, global_position + Vector3.UP, -2.0, 45.0)
	if get_player_distance() < 9.0 and player.vehicle == null and player.station == null:
		player.perform("cheer", 3.0, walter.global_position)
	invite(3, 3.4, ["clap", "laugh", "photo"], 25.0, walter)


func _celebrate() -> float:
	_scene += 1
	match _scene:
		1:
			return walter.say_silently("Oh! Oh, my heart. All of you? For ME?") + 0.5
		2:
			host.say_silently("Forty years of mail, Walter. Now make a wish!")
			return 3.5
		3:
			# One big breath, and the candles are out.
			walter.get_model().hands.bend = 0.35
			var mouth := walter.global_position + Vector3.UP * 1.45
			Puffs.breathe(self, mouth, (_flames.global_position - mouth).normalized())
			return 0.9
		4:
			walter.get_model().hands.bend = 0.0
			_flames.visible = false
			_glow.visible = false
			Confetti.burst(self, _flames.global_position, 40)
			_everyone(["clap", "dance", "laugh", "cheer"], WALTER_PLACE)
			must_stay = false
			duration = age + 45.0
			life.make_ripple("Nobody forgot Walter.")
			Phone.tell(self, "walter")
			return 2.5
		5:
			if get_player_distance() > 9.0:
				return 2.0
			player.wallet.add("muffin")
			host.keep_facing(player)
			return host.say_silently("You made this happen. Take a muffin for the road, I baked forty!") + 2.0
		6:
			return walter.say_silently("I kept every one of your thank-you cards, you know.") + 3.0
	return 10.0


func get_goal() -> Dictionary:
	match step:
		Step.ASKING:
			if is_expected:
				return {text = "Rosa's secret party", spot = host.global_position}
		Step.INVITING:
			var nearest: Person = null
			for friend in friends:
				if friend not in invited and (nearest == null or friend.global_position.distance_to(player.global_position) < nearest.global_position.distance_to(player.global_position)):
					nearest = friend
			if nearest:
				return {text = "Invite %s: %d of %d" % [_get_name(nearest), invited.size(), friends.size()], spot = nearest.global_position}
			return {text = "Go back to the party", spot = global_position}
		Step.READY:
			return {text = "Tell Rosa you're ready", spot = host.global_position}
		Step.HIDING:
			return {text = "Shh! Here comes Walter", spot = Vector3.INF}
	return {}


# ---------- What it looks like ----------

func _set_table() -> void:
	var kit := MeshKit.new()
	var cloth := Color(0.93, 0.94, 0.97)
	kit.box("cloth", Vector3(0, 0.74, 0), Vector3(1.40, 0.03, 0.75), cloth)
	for side: float in [-1.0, 1.0]:
		kit.box("cloth", Vector3(0, 0.60, side * 0.377), Vector3(1.40, 0.26, 0.008), cloth.darkened(0.06))
		kit.box("cloth", Vector3(side * 0.702, 0.60, 0), Vector3(0.008, 0.26, 0.75), cloth.darkened(0.06))
		for end: float in [-1.0, 1.0]:
			kit.bar("painted_metal", Vector3(side * 0.62, 0, end * 0.30), Vector3(side * 0.62, 0.73, end * 0.30), 0.016, 0.016, 6, Color(0.3, 0.3, 0.32))
	# A cake with three floors, each with a ring of cream.
	var base := 0.755
	for floor_size: Array in [[0.21, 0.13, Color(0.97, 0.80, 0.84)], [0.15, 0.11, Color(0.99, 0.95, 0.88)], [0.09, 0.09, Color(0.97, 0.80, 0.84)]]:
		kit.bar("plain", Vector3(0, base, 0), Vector3(0, base + floor_size[1], 0), floor_size[0], floor_size[0], 20, floor_size[2])
		kit.bar("plain", Vector3(0, base, 0), Vector3(0, base + 0.022, 0), floor_size[0] + 0.012, floor_size[0] + 0.006, 20, Color(1.0, 0.98, 0.95))
		base += floor_size[1]
	# Muffins, and two presents with a ribbon.
	for i in 6:
		var spot := Vector3(0.36 + (i % 3) * 0.11, 0.755, -0.16 + (i / 3) * 0.12)
		kit.bar("cloth", spot, spot + Vector3.UP * 0.045, 0.026, 0.036, 8, Color(0.45, 0.30, 0.50))
		kit.bar("plain", spot + Vector3.UP * 0.045, spot + Vector3.UP * 0.075, 0.040, 0.014, 8, Color(0.80, 0.62, 0.42))
	for gift: Array in [[Vector3(-0.50, 0.755, -0.10), Vector3(0.26, 0.17, 0.22), Color(0.16, 0.46, 0.72)], [Vector3(-0.36, 0.755, 0.18), Vector3(0.18, 0.11, 0.16), Color(0.86, 0.30, 0.26)]]:
		kit.block("plain", gift[0], gift[1], gift[2])
		kit.block("plain", gift[0], Vector3(0.03, gift[1].y + 0.004, gift[1].z + 0.004), Color(0.98, 0.84, 0.35))
		kit.block("plain", gift[0], Vector3(gift[1].x + 0.004, gift[1].y + 0.004, 0.03), Color(0.98, 0.84, 0.35))
	var fire := MeshKit.new()
	for i in 5:
		var foot := Vector3(cos(TAU * i / 5.0) * 0.055, base, sin(TAU * i / 5.0) * 0.055)
		kit.bar("plain", foot, foot + Vector3.UP * 0.07, 0.006, 0.006, 6, BALLOONS[i])
		fire.bar("lamp_glow", foot + Vector3.UP * (0.075 - base), foot + Vector3.UP * (0.105 - base), 0.007, 0.001, 6)
	add_mesh(kit, Vector3.ZERO, Vector3(1.4, 0.8, 0.75))
	_flames = add_mesh(fire, Vector3(0, base, 0))
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.72, 0.38)
	_glow.light_energy = 0.5
	_glow.omni_range = 2.0
	_glow.distance_fade_enabled = true # Far away, nobody sees what a candle lights.
	_glow.distance_fade_begin = 15.0
	_glow.position = Vector3(0, base + 0.15, 0)
	add_child(_glow)


## High enough that nobody's words end up behind it.
func _hang_banner() -> void:
	var kit := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		kit.bar("wood", Vector3(side * 1.5, 0, -2.0), Vector3(side * 1.5, 3.05, -2.0), 0.022, 0.018, 7, Color(0.62, 0.46, 0.30))
	kit.box("cloth", Vector3(0, 2.80, -2.0), Vector3(2.96, 0.46, 0.012), Color(0.97, 0.94, 0.86))
	for i in 12:
		kit.box("cloth", Vector3(-1.36 + i * 0.247, 2.54, -2.0), Vector3(0.15, 0.15, 0.010), BALLOONS[i % BALLOONS.size()], Basis(Vector3.BACK, PI / 4.0))
	add_mesh(kit)
	var words := Label3D.new()
	words.text = "HAPPY BIRTHDAY WALTER"
	words.font_size = 64
	words.pixel_size = 0.0034
	words.outline_size = 0
	words.modulate = Color(0.80, 0.16, 0.24)
	words.double_sided = false
	words.shaded = true
	words.position = Vector3(0, 2.80, -1.99)
	words.visibility_range_end = 60.0
	add_child(words)


## Two bunches, tied to the poles. Each bunch is one mesh, so the phone draws it once.
func _tie_balloons() -> void:
	# The outline of a balloon: how wide it is, and how high.
	var outline: Array[Vector2] = [Vector2(0.006, 0.0), Vector2(0.055, 0.05), Vector2(0.115, 0.14), Vector2(0.135, 0.22), Vector2(0.115, 0.30), Vector2(0.06, 0.345), Vector2(0.004, 0.36)]
	for side: float in [-1.0, 1.0]:
		var kit := MeshKit.new()
		for i in 3:
			var up := Vector3(side * (0.12 + i * 0.22), 1.0, 0.16 * (i - 1)).normalized()
			var knot := up * (1.0 + 0.2 * ((i + 1) % 3))
			var color := BALLOONS[(i + (2 if side > 0.0 else 0)) % BALLOONS.size()]
			kit.bar("plain", Vector3.ZERO, knot, 0.002, 0.002, 4, Color(0.9, 0.9, 0.9), false)
			for r in outline.size() - 1:
				kit.bar("painted_metal", knot + up * outline[r].y, knot + up * outline[r + 1].y, outline[r].x, outline[r + 1].x, 12, color, false)
		_balloons.append(add_mesh(kit, Vector3(side * 1.5, 1.3, -2.0)))


## They sway in the wind, but only while you are close enough to see it.
func _process(_delta: float) -> void:
	if get_player_distance() > 45.0:
		return
	var time := Time.get_ticks_msec() / 1000.0
	for i in _balloons.size():
		_balloons[i].rotation = Vector3(sin(time * 1.1 + i * 1.7), 0, cos(time * 0.9 + i * 2.3)) * 0.07
	if _flames.visible:
		_glow.light_energy = 0.5 + sin(time * 11.0) * 0.06 + sin(time * 17.3) * 0.05
