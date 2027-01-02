class_name Conversation
extends RefCounted
## A talk with somebody on the street. You choose what to say, and they answer as who
## they are: their job, the hour, the weather, what the neighborhood says about you,
## and what you did to them before.
##
## Everyone keeps their own Conversation, so they remember you.

const TOO_FAR := 4.2
const BRIBE := 10.0

var name := ""
var job := ""
## Below 0 they don't like you. Gifts and jokes help, and fists don't.
var mood := 0
var has_met := false
var knows_name := false        ## You asked who they are.

var _person: Person
var _player: Player
var _hud: Hud
var _patience := 0
var _asked := {}


func _init(person: Person, look: Dictionary) -> void:
	_person = person
	name = SmallTalk.pick_name(look)
	job = SmallTalk.get_job(look)


func begin(player: Player, hud: Hud) -> void:
	_player = player
	_hud = hud
	_patience = 3 + clampi(mood, 0, 3)
	_asked.clear()
	if was_hurt():
		_say(SmallTalk.COLD.pick_random(), "annoyed")
		_offer_peace()
		return
	var life := _get_life()
	if has_met and _person.get_model():
		_say(SmallTalk.KNOWN.pick_random(), "greet")
	elif life and life.get_talk() < 0 and randf() < 0.7:
		_patience = 1
		_say(SmallTalk.SAW_BAD.pick_random(), "annoyed")
	elif life and life.get_talk() > 0 and randf() < 0.6:
		mood += 1
		_say(SmallTalk.SAW_GOOD.pick_random(), "talk_excited")
	# Otherwise their recorded hello is still playing.
	has_met = true
	_offer_choices()


func was_hurt() -> bool:
	return _person.trouble != null and _person.trouble.culprit == _player and mood <= 0


## True while you are talking and still close to each other.
func is_going_on() -> bool:
	return _hud != null and _hud.is_asking_about(_person)


# ---------- What you can say ----------

func _offer_choices() -> void:
	var options: Array[String] = []
	var answers: Array[Callable] = []
	var add := func(text: String, answer: Callable) -> void:
		if options.size() < 4 and not _asked.has(text):
			options.append(text)
			answers.append(func() -> void:
				_asked[text] = true
				answer.call())
	var gifts := _player.wallet.get_gifts()
	if not gifts.is_empty():
		add.call("I got you something: %s" % (Goods.ALL[gifts[0]].name as String).to_lower(), _give.bind(gifts[0]))
	if (_player.wallet.has("cigarette") or _player.wallet.has("cigarettes")) and not SharedSmoke.has_one(_person):
		add.call("Want a cigarette?", _offer_smoke)
	add.call("How's your day going?", _tell_day)
	if not knows_name:
		add.call("Who are you?", _tell_name)
	else:
		add.call("What's new around here?", _tell_news)
	add.call("Can I help you with anything?", _tell_wish)
	add.call("Know any good places?", _show_place)
	add.call("Want to hear a joke?", _hear_joke)
	add.call("What's new around here?", _tell_news)
	options.append("Take care!")
	answers.append(_say_goodbye)
	_hud.ask(options, func(number: int) -> void: answers[number].call(), _person)


func _offer_peace() -> void:
	var options: Array[String] = ["I'm sorry. I was wrong.", "Here, take %s. Please." % Goods.write_price(BRIBE), "Forget it."]
	_hud.ask(options, _on_peace, _person)


func _on_peace(number: int) -> void:
	if number == 0 and randf() < 0.55:
		_forgive(1)
	elif number == 0:
		mood -= 1
		_say(SmallTalk.SORRY_NO.pick_random(), "annoyed")
		_leave()
	elif number == 1 and _player.wallet.pay(BRIBE):
		Sounds.play("coins", _person, _person.global_position + Vector3.UP, -5.0, 12.0)
		_forgive(1)
	elif number == 1:
		_say("You don't even have ten dollars? ...Keep it. You need it more.", "annoyed")
		_leave()
	else:
		_say("Yeah. That's what I thought.", "annoyed")
		_leave()


func _forgive(better: int) -> void:
	mood = maxi(mood, 0) + better
	_person.trouble.culprit = null
	_say(SmallTalk.SORRY_OK.pick_random(), "talk_relaxed")
	var life := _get_life()
	if life:
		life.make_ripple("You made peace with someone you hurt.")
	_leave()


# ---------- What they answer ----------

func _tell_day() -> void:
	var lines: Array = SmallTalk.DAY[job]
	var day := DayTime.find(_person)
	var hour := day.hour if day else 12.0
	if randf() < 0.6:
		if Weather.get_rain(_person) > 0.3:
			lines = SmallTalk.RAIN
		elif Weather.get_snow(_person) > 0.2:
			lines = SmallTalk.SNOW
		elif Weather.get_fog(_person) > 0.4:
			lines = SmallTalk.FOG
		elif hour > 20.5 or hour < 4.5:
			lines = SmallTalk.NIGHT
		elif hour < 9.0:
			lines = SmallTalk.MORNING
	_answer(lines.pick_random())


func _tell_name() -> void:
	knows_name = true
	_answer("I'm %s. %s" % [name, SmallTalk.WORK[job]])


func _tell_news() -> void:
	_answer(SmallTalk.STREET.pick_random(), "talk_excited")


func _hear_joke() -> void:
	var joke: Array = SmallTalk.JOKES.pick_random()
	_hud.announce("%s  %s" % joke)
	var is_funny := randf() < 0.65 + mood * 0.08
	if is_funny:
		mood += 1
	_answer((SmallTalk.LAUGH if is_funny else SmallTalk.NO_LAUGH).pick_random(), "talk_excited" if is_funny else "annoyed", 1.2)


## The way to something close by that is really there.
func _show_place() -> void:
	var here := _person.global_position
	var builder := _person.get_tree().current_scene.get_node_or_null("Neighborhood") as CityBuilder if _person.get_tree().current_scene else null
	if builder == null:
		builder = _person._crowd.get_parent().get_node("Neighborhood")
	var places: Array[Dictionary] = []
	for shop in builder.shops:
		places.append({text = shop.get_info().name, spot = shop.get_door_spot(), line = "Try the %s place. Tell them I sent you." % shop.kind})
	for station in builder.gas_stations:
		places.append({text = "RIPPLE GAS", spot = station.global_position, line = "The gas station has everything. Even umbrellas."})
	for place: Dictionary in builder.city.places:
		if place.kind == "court":
			places.append({text = "BASKETBALL COURT", spot = Vector3(place.x, 0.0, place.z), line = "Go watch the game at the court. Or play, if you dare!"})
	places = places.filter(func(place: Dictionary) -> bool: return here.distance_to(place.spot) > 12.0)
	places.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return here.distance_to(a.spot) < here.distance_to(b.spot))
	if places.is_empty():
		_answer("Honestly? Just walk. Every corner here is good.")
		return
	var place: Dictionary = places.slice(0, 5).pick_random()
	_hud.guide(place.text, place.spot)
	_answer(place.line)


func _tell_wish() -> void:
	var life := _get_life()
	var is_busy := life == null or life.acts.any(func(act: Act) -> bool: return act.get_meta("act") == "favor" and not act.is_over())
	if is_busy or randf() < 0.45 or _person.state == Person.State.SITTING:
		_answer(SmallTalk.FINE.pick_random())
		return
	var wish: String = SmallTalk.WISHES.keys().pick_random()
	_say(SmallTalk.WISHES[wish], "talk")
	var options: Array[String] = ["I'll get you one!", "Sorry, I can't right now."]
	_hud.ask(options, _on_wish.bind(wish), _person)


func _on_wish(number: int, wish: String) -> void:
	if number != 0:
		_answer("No worries. Thanks for stopping.")
		return
	_person.finish_talking()
	var life := _get_life()
	var favor := life.start("favor", _person.global_position)
	if favor:
		favor.promise_to(_person, wish)


func _give(gift: String) -> void:
	if not _player.wallet.take(gift):
		return
	var worth: int = Goods.ALL[gift].gift
	if Goods.ALL[gift].has("dust"):
		MoonDust.burst(_person.get_parent(), _person.global_position + Vector3.UP * 1.7)
	mood += worth
	_player.get_model().hands.reach_once("right_hand", _person.global_position + Vector3.UP * 1.2)
	Sounds.play("shelf", _person, _person.global_position + Vector3.UP, -8.0, 10.0)
	_answer(SmallTalk.THANKS.pick_random(), "talk_excited")
	var life := _get_life()
	if life and worth >= 2:
		life.make_ripple("A gift for a stranger. %s won't forget it." % name)


## Nurses, coaches and some others say no, and they always will.
func wants_smoke() -> bool:
	return job not in ["medical", "coach"] and absi(hash(name + job)) % 5 != 0


## You hold one out to someone you weren't talking to yet.
func offer_smoke(player: Player, hud: Hud) -> void:
	_player = player
	_hud = hud
	_patience = 2
	_asked.clear()
	if was_hurt():
		_say(SmallTalk.COLD.pick_random(), "annoyed")
		_leave()
		return
	has_met = true
	_offer_smoke()


func _offer_smoke() -> void:
	_asked["Want a cigarette?"] = true
	if _player.pockets.smoking.share(_person):
		Sounds.play("click", _person, _person.global_position + Vector3.UP * 1.5, -8.0, 8.0, 1.6)
		_answer(SmallTalk.SMOKE_YES.pick_random(), "talk_relaxed")
	else:
		_answer(SmallTalk.SMOKE_NO.pick_random(), "talk")


func _say_goodbye() -> void:
	_say(SmallTalk.BYES.pick_random(), "greet")
	_leave()


# ---------- Inside ----------

## Says it, and then lets you go on, until they run out of time for you.
func _answer(text: String, move := "", wait := 0.0) -> void:
	if wait > 0.0:
		await _person.get_tree().create_timer(wait).timeout
		if not is_instance_valid(_person) or _person.state != Person.State.TALKING:
			return
	_patience -= 1
	_say(text, move if move else ["talk", "talk_relaxed", "talk_excited"].pick_random())
	if _patience > 0:
		_offer_choices()
	else:
		_hud.stop_asking()
		_leave()


func _say(text: String, move: String) -> void:
	_person.stay_talking(_person.say_silently(text), move)


func _leave() -> void:
	_hud = null


func _get_life() -> StreetLife:
	return _person.get_tree().get_first_node_in_group("street_life") as StreetLife
