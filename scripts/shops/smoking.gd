class_name Smoking
extends Node
## Take out a cigarette, light it, smoke it, and share one with somebody.
##
## What you can do stands on the screen as answers, like in a talk. So the number keys
## work, and on a phone every answer is a button.

signal finished

enum State {NONE, UNLIT, LIGHTING, LIT}

const BURNS := 95.0            ## Seconds, when nobody draws on it.
const DRAG := 0.11             ## The part that one pull burns away.
const LIGHTING_TAKES := 1.5
const FILTER := 0.024          ## Meters.
const PAPER := 0.056
const PUMP_ROOM := 7.0         ## Not this close to a gas pump.
const SHARE_REACH := 2.6
const LEFT_WRIST := Vector3(-0.06, -0.14, 0.02) ## From the end of the cigarette.
const OPTIONS := {light = "Light it", smoke = "Take a drag", share = "Offer one to %s", away = "Put it away", out = "Put it out"}

var state := State.NONE
var item := ""                 ## "cigarette" or "cigar".
var left := 1.0                ## How much of it is still there.
var smoked := 0                ## How many today. After a few, you cough.

var _player: Player
var _mouth: ToMouth
var _stick: Cigarette
var _lighter: Node3D
var _shift := Vector3.ZERO     ## Moves the left hand until the flame is in the right spot.
var _light_left := 0.0
var _breath_in := -1.0
var _shown: Array[String] = []
var _wait := 0.0


func setup(player: Player, mouth: ToMouth) -> void:
	_player = player
	_mouth = mouth


## Puts one in your hand. Returns false when you can't right now.
func take_out(what: String) -> bool:
	var hud := Hud.find(self)
	if state != State.NONE:
		hud.announce("You already have one in your hand.")
		return false
	if not _has_free_hands():
		hud.announce("You need your hands free for that.")
		return false
	if not _player.wallet.take(what):
		return false
	_mouth.stop() # Whatever you were eating.
	item = what
	left = 1.0
	state = State.UNLIT
	_stick = Cigarette.new()
	_stick.setup(item, true)
	_player.get_model().give(_stick)
	Sounds.play("shelf", _player, _player.global_position + Vector3.UP, -14.0, 6.0, 1.5)
	if not _player.wallet.has("lighter"):
		hud.announce("You need a lighter. SMOKES, DELI and MINI MART sell them.")
	_show_options()
	return true


func light() -> bool:
	if state != State.UNLIT:
		return false
	var hud := Hud.find(self)
	if not _player.wallet.has("lighter"):
		hud.announce("You need a lighter. SMOKES, DELI and MINI MART sell them.")
		return false
	if is_near_pump():
		hud.announce("Not next to the gas pumps!")
		return false
	if _get_shop():
		_get_shop().keeper.person.say_silently("Not in here, please. Outside!")
		return false
	state = State.LIGHTING
	_light_left = LIGHTING_TAKES
	_mouth.raise(LIGHTING_TAKES - ToMouth.UP, _stick)
	_lighter = _player.get_model().give(make_lighter(), "Bip01 L Hand")
	Sounds.play("click", _player, _player.global_position + Vector3.UP * 1.5, -8.0, 8.0, 1.6)
	return true


func drag() -> bool:
	if state != State.LIT or _mouth.is_up():
		return false
	_mouth.raise(0.8, _stick)
	_breath_in = ToMouth.UP * 2.0 + 0.75
	_stick.glow(ToMouth.UP, 0.8)
	return true


## Gives a cigarette to someone. Not everybody wants one.
func share(person: Person) -> bool:
	var wallet := _player.wallet
	if not wallet.has("cigarette") and not open_pack():
		return false
	var talk := person.get_talk()
	_player.get_model().hands.reach_once("right_hand" if state == State.NONE else "left_hand", person.global_position + Vector3.UP * 1.1)
	if not talk.wants_smoke():
		return false
	wallet.take("cigarette")
	talk.mood += 1
	SharedSmoke.give_to(person)
	return true


## A pack has ten in it. Returns false when you have none.
func open_pack() -> bool:
	if not _player.wallet.take("cigarettes"):
		return false
	var inside: Array = Goods.ALL["cigarettes"].pack
	_player.wallet.add(inside[0], inside[1])
	return true


## Throws it away, or back in your pocket when it was never lit.
func stop(why := "") -> void:
	if state == State.NONE:
		return
	if state == State.UNLIT:
		_player.wallet.add(item)
	else:
		Sounds.play("step_pavement", _player, _player.global_position, -10.0, 8.0, 1.3)
		smoked += 1
	state = State.NONE
	_breath_in = -1.0
	_mouth.stop()
	_put_lighter_away()
	_stick.get_parent().queue_free()
	_stick = null
	var hud := Hud.find(self)
	if hud:
		if hud.is_asking_about(_player):
			hud.stop_asking()
		if why:
			hud.announce(why)
	finished.emit()


func is_near_pump() -> bool:
	for station in (get_tree().get_first_node_in_group("city_builder") as CityBuilder).gas_stations:
		for pump in station.pumps:
			if pump.global_position.distance_to(_player.global_position) < PUMP_ROOM:
				return true
	return false


## Someone close by who has time for you.
func find_company() -> Person:
	var best: Person = null
	var closest := SHARE_REACH
	for person in _get_people():
		var distance := person.global_position.distance_to(_player.global_position)
		if distance < closest and person.act == null and person.can_talk() and not SharedSmoke.has_one(person):
			best = person
			closest = distance
	return best


func _get_people() -> Array[Person]:
	var people: Array[Person] = []
	var crowd := _player.get_parent().get_node_or_null("Crowd") as Crowd
	if crowd:
		people.assign(crowd.people.filter(func(person: Variant) -> bool: return is_instance_valid(person)))
	return people


func _get_shop() -> ShopRoom:
	for shop: ShopRoom in get_tree().get_nodes_in_group(ShopRoom.GROUP):
		if shop.keeper and is_instance_valid(shop.keeper.person) and shop.contains(_player.global_position):
			return shop
	return null


func _has_free_hands() -> bool:
	return _player.vehicle == null and _player.station == null and _player.game == null \
		and _player.fighter.carried == null and not _player.is_down


func _process(delta: float) -> void:
	if state == State.NONE:
		return
	if not _has_free_hands():
		stop()
		return
	if state == State.LIGHTING:
		_light_it(delta)
	elif state == State.LIT:
		_burn(delta)
	_wait -= delta
	if state != State.NONE and _wait <= 0.0:
		_wait = 0.25
		_look_around()
		_show_options()


func _light_it(delta: float) -> void:
	_light_left -= delta
	var model := _player.get_model()
	var strength := clampf(minf(_light_left, LIGHTING_TAKES - _light_left) / 0.35, 0.0, 1.0)
	# Bring the flame to the end of the cigarette, wherever that is right now.
	var flame := _lighter.get_child(0) as Node3D
	var end := model.to_local(_stick.to_global(_stick.get_tip()))
	if strength > 0.6:
		_shift = (_shift + (end - model.to_local(flame.to_global(Vector3.UP * 0.112))) * (1.0 - exp(-9.0 * delta))).limit_length(0.14)
	model.hands.hold("left_hand", model, end + LEFT_WRIST + _shift, strength, Vector3(0.6, -1.0, 0.0))
	flame.visible = _light_left < LIGHTING_TAKES - 0.45
	if _light_left <= 0.0:
		_put_lighter_away()
		state = State.LIT
		_stick.set_lit(true)
		_breathe_out()


func _put_lighter_away() -> void:
	if is_instance_valid(_lighter):
		_lighter.get_parent().queue_free()
		_player.get_model().hands.let_go("left_hand")
	_lighter = null


func _burn(delta: float) -> void:
	left -= delta / (BURNS * Goods.ALL[item].smoke)
	if _breath_in > 0.0:
		_breath_in -= delta
		if _breath_in <= 0.0:
			_finish_drag()
	_stick.show_left(left)
	if left <= 0.0 and _breath_in <= 0.0:
		stop("That was the last of it.")


func _finish_drag() -> void:
	left -= DRAG / Goods.ALL[item].smoke
	_breathe_out()
	# It isn't good for you, and after a few you feel it.
	if smoked >= 2:
		_player.fighter.health = maxf(_player.fighter.health - 2.0, minf(_player.fighter.health, 25.0))
		_player.fighter.health_changed.emit(_player.fighter.health)
		_player.get_model().hands.flinch(-0.35, 0.0)
		Hud.find(self).announce("You cough. Maybe that's enough for today.")


func _breathe_out() -> void:
	var way := -_player.get_model().global_basis.z
	Puffs.breathe(_player.get_parent(), _player.global_position + Vector3.UP * (1.15 if _player.is_crouching else 1.60) + way * 0.24, way)


func _look_around() -> void:
	if state != State.LIT:
		return
	var shop := _get_shop()
	if shop:
		shop.keeper.person.say_silently("Hey! No smoking in here!")
		stop("You put it out.")
	elif is_near_pump():
		stop("You put it out. Fire and gas pumps don't mix.")


## Shows what you can do now, unless somebody else is asking you something.
func _show_options() -> void:
	var hud := Hud.find(self)
	if hud == null or (hud.is_asking() and not hud.is_asking_about(_player)):
		return
	if state not in [State.UNLIT, State.LIT]:
		if hud.is_asking_about(_player):
			hud.stop_asking()
		return
	var phone := get_tree().get_first_node_in_group(Phone.GROUP) as Phone
	if hud.panel.visible or (phone and phone.is_open):
		if hud.is_asking_about(_player):
			hud.stop_asking() # The number keys belong to the list now.
		return
	var ids: Array[String] = []
	ids.append("light" if state == State.UNLIT else "smoke")
	var company := find_company()
	if company and (_player.wallet.has("cigarette") or _player.wallet.has("cigarettes")):
		ids.append("share")
	ids.append("away" if state == State.UNLIT else "out")
	if hud.is_asking_about(_player) and ids == _shown:
		return
	_shown = ids
	var words: Array[String] = []
	for id in ids:
		var text: String = OPTIONS[id]
		words.append(text % (company.get_talk().name if company.get_talk().knows_name else "them") if id == "share" else text)
	hud.ask(words, func(number: int) -> void: _choose(ids[number]), _player)


func _choose(id: String) -> void:
	_wait = 0.0
	match id:
		"light": light()
		"smoke": drag()
		"away": stop()
		"out": stop("You put it out.")
		"share":
			var person := find_company()
			if person:
				person.talk()
				person.get_talk().offer_smoke(_player, Hud.find(self))


## For the left hand, whose thumb points to -Z. The flame is its only child.
static func make_lighter() -> Node3D:
	var lighter := ShopFittings.make_item("lighter")
	lighter.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.085, 0.045, 0.0))
	var kit := MeshKit.new()
	kit.bar("amber_glow", Vector3(0, 0.078, 0), Vector3(0, 0.090, 0), 0.0035, 0.0055, 8)
	kit.bar("amber_glow", Vector3(0, 0.090, 0), Vector3(0, 0.116, 0), 0.0055, 0.0005, 8)
	var flame := kit.make_node("Flame")
	flame.visible = false
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shine := OmniLight3D.new()
	shine.position.y = 0.10
	shine.light_color = Color(1.0, 0.62, 0.28)
	shine.light_energy = 0.25
	shine.omni_range = 1.4
	flame.add_child(shine)
	lighter.add_child(flame)
	return lighter
