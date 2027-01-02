class_name Wardrobe
extends Node
## Your clothes: which ones you own, which you wear, and the suitcase in your hand.
##
## Clothes are ordinary things in your pockets (scripts/shops/goods.gd), so every shop can
## sell them. Each outfit remembers its own stains. And people on the street notice.

const CHANGES_IN := 1.1
const NOTICES_FROM := 3.6
const BLOODY: Array[String] = ["Are you okay?! You're bleeding!", "Oh my god, your face! Sit down for a second.", "You should see the other guy, right? ...Right?", "Honey, there's a first aid kit at the hardware store."]
const MUDDY: Array[String] = ["Rough day?", "Did you lose a fight with a puddle?", "The fountain is right there, just saying."]
const SNOWY: Array[String] = ["You look like a snowman!", "Shake that off before you catch a cold!", "Your shoulders are white! How long have you been out here?"]
const SOAKED: Array[String] = ["You're soaked! Get an umbrella!", "Dripping wet and still smiling. Respect."]

## The outfit you wear, or "" for the clothes you came in.
var wearing := ""
## The one in your hand. One you put down is not yours to find here, it stands in the street.
var suitcase: Suitcase

var _dirt := {}                ## outfit: the stains it had when you took it off.
var _next: Variant = null      ## What you are changing into right now.
var _left := 0.0
var _quiet := 12.0             ## Seconds until somebody says something again.
var _since_change := INF
var _hinted := {}

@onready var _player: Player = get_parent()


func _ready() -> void:
	_player.wallet.changed.connect(func(_change: float) -> void: _check_belongings())


func get_outfits() -> Array[String]:
	var mine: Array[String] = []
	for item: String in _player.wallet.items:
		if Goods.ALL[item].has("outfit"):
			mine.append(item)
	return mine


## The list of everything you could wear.
func open() -> void:
	var hud := Hud.find(self)
	if hud == null:
		return
	var lines: Array[Array] = [["", "Your own clothes", _describe("")]]
	for item in get_outfits():
		lines.append([item, Goods.ALL[item].name, _describe(Goods.ALL[item].outfit)])
	if lines.size() == 1:
		hud.announce("You only have what you wear. The clothes shop has more.")
		return
	hud.panel.open("CLOTHES", lines, "Number: put on    Tab: more    E: close", null, func(item: String) -> void:
		hud.panel.close()
		change_into(Goods.ALL[item].outfit if item else ""))


func _describe(outfit: String) -> String:
	if outfit == wearing:
		return "you wear this"
	var dirt: Dictionary = _dirt.get(outfit, {})
	return "bloody" if dirt.get("blood", 0.0) > 0.2 else "dirty" if dirt.get("mud", 0.0) > 0.25 else "clean"


## Choosing what you already wear puts your own clothes back on.
func use_outfit(item: String) -> bool:
	var outfit: String = Goods.ALL[item].outfit
	return change_into("" if outfit == wearing else outfit)


func change_into(outfit: String) -> bool:
	if outfit == wearing or _next != null:
		return false
	var hud := Hud.find(self)
	if _player.vehicle or _player.station or _player.is_down or _player.fighter.is_striking() or _player.fighter.carried or not _player.is_on_floor():
		if hud:
			hud.announce("You need to stand somewhere quiet to change.")
		return false
	_next = outfit
	_left = CHANGES_IN
	_player.perform("stretch", CHANGES_IN)
	Sounds.play("shelf", _player, _player.global_position + Vector3.UP, -6.0, 10.0, 0.8)
	return true


func _change_now(outfit: String) -> void:
	var garments := _player.get_model().garments
	_dirt[wearing] = garments.get_dirt()
	garments.wear(outfit)
	garments.set_dirt(_dirt.get(outfit, {}))
	wearing = outfit
	_since_change = 0.0
	_quiet = minf(_quiet, 4.0)
	Sounds.play("shelf", _player, _player.global_position + Vector3.UP, -6.0, 10.0, 1.1)


## Wet wipes: good for the clothes you wear and for your face.
func wipe_clean() -> bool:
	var garments := _player.get_model().garments
	var hud := Hud.find(self)
	if garments.get_dirtiness() < 0.04 and garments.bloody_fists < 0.04:
		if hud:
			hud.announce("You are clean already.")
		return false
	garments.clean()
	if hud:
		hud.announce("Good as new.")
	return true


# ---------- The suitcase ----------

func put_down() -> void:
	if suitcase == null:
		return
	var body := _player.get_body_place()
	var spot := body * Vector3(-0.42, 0.0, -0.05)
	var from := spot + Vector3.UP * 1.0
	var space := _player.get_world_3d().direct_space_state
	# Not through a wall, and onto whatever is below.
	var chest := _player.global_position + Vector3.UP * 1.0
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, from, CityBuilder.LAYER_WORLD)):
		from = chest
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, CityBuilder.LAYER_WORLD))
	from.y = ground.position.y if ground else _player.global_position.y
	var standing := suitcase
	suitcase = null
	standing.stand_at(_player.get_parent(), Transform3D(body.basis, from))
	Sounds.play("shelf", _player, from, -3.0, 12.0, 0.7)
	_player.wallet.take("suitcase")


func pick_up(standing: Suitcase) -> void:
	standing.queue_free()
	standing.remove_from_group(Interactable.GROUP)
	Sounds.play("shelf", _player, _player.global_position, -4.0, 12.0, 0.8)
	_player.wallet.add("suitcase")


## You may have bought or sold something you wear or carry.
func _check_belongings() -> void:
	var has_suitcase := _player.wallet.has("suitcase")
	if has_suitcase and suitcase == null:
		suitcase = Suitcase.give_to(_player.get_model(), Goods.ALL["suitcase"].color)
	elif not has_suitcase and suitcase:
		suitcase.queue_free()
		suitcase = null
	if wearing and not _player.wallet.has(_find_item(wearing)):
		_change_now("")


func _find_item(outfit: String) -> String:
	for item: String in Goods.ALL:
		if Goods.ALL[item].get("outfit", "") == outfit:
			return item
	return ""


# ---------- As time goes by ----------

func _physics_process(delta: float) -> void:
	_since_change += delta
	if _next != null:
		_left -= delta
		if _left <= CHANGES_IN * 0.4:
			var outfit: String = _next
			_next = null
			_change_now(outfit)
	if suitcase:
		suitcase.is_away = _player.vehicle != null or _player.station != null
		# Nobody boxes with a suitcase in the hand.
		if _player.is_down or _player.fighter.is_striking() or _player.fighter.is_guarding() or _player.fighter.carried:
			put_down()
	_quiet -= delta
	if _quiet <= 0.0:
		_quiet = 1.0
		_give_hint()
		_let_someone_notice()


## Each of these only once, so you know why you turn white and how to get clean.
func _give_hint() -> void:
	var garments := _player.get_model().garments
	if garments.snow > 0.45:
		_hint("snow", "Snow is piling up on you. It melts where it is warm.")
	elif maxf(garments.mud, garments.blood) > 0.4:
		_hint("dirt", "Your clothes are dirty. Rain, the fountain or wet wipes clean them.")


func _hint(what: String, text: String) -> void:
	var hud := Hud.find(self)
	if hud and not _hinted.has(what):
		_hinted[what] = true
		hud.announce(text)


func _let_someone_notice() -> void:
	var words := _get_remark()
	var crowd := get_tree().get_first_node_in_group("crowd") as Crowd
	if words.is_empty() or crowd == null or _player.vehicle:
		return
	for person in crowd.people:
		if person.act or person.is_speaking() or person.panic > 0.0 or person.state not in [Person.State.WALKING, Person.State.RESTING, Person.State.STANDING]:
			continue
		var offset := person.global_position - _player.global_position
		if offset.length() < NOTICES_FROM and offset.normalized().dot(_player.get_view_direction()) > 0.0:
			person.say_silently(words.pick_random())
			person.look_at_noise(3.0)
			_quiet = randf_range(28.0, 50.0)
			return


func _get_remark() -> Array:
	var garments := _player.get_model().garments
	if maxf(garments.bloody_face, garments.blood) > 0.4:
		return BLOODY
	if garments.snow > 0.6:
		return SNOWY
	if garments.mud > 0.5:
		return MUDDY
	if garments.wet > 0.8:
		return SOAKED
	if wearing and _since_change < 240.0:
		return Outfits.ALL[wearing].nice
	return []
