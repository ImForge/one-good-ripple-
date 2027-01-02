extends Node
## Gets snowed on, muddy and bloody, buys clothes, changes, washes, and carries a suitcase.
##
##   godot --headless --fixed-fps 60 res://tests/clothes_test.tscn

var _failures := 0
var _city: Node
var _player: Player
var _garments: Garments
var _weather: Weather
var _seasons: Seasons
var _crowd: Crowd


func _ready() -> void:
	_city = (load("res://scenes/city.tscn") as PackedScene).instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_garments = _player.get_model().garments
	_weather = _city.get_node("Weather")
	_seasons = Seasons.find(self)
	_crowd = _city.get_node("Crowd")
	(_city.get_node("StreetLife") as StreetLife).amounts = [0, 0, 0] as Array[int]
	_crowd.amounts = [0, 0, 0] as Array[int]
	(_city.get_node("Traffic") as Traffic).amounts = [0, 0, 0] as Array[int]
	_weather.stays = Vector2(9000, 9000)
	_weather.turn_to("sunny", 0.0)
	await _wait(1.0)
	await _test_snow()
	await _test_rain_and_mud()
	await _test_blood()
	await _test_outfits()
	await _test_suitcase()
	await _test_neighbors()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_snow() -> void:
	await _wait(1.0)
	_check("clean and dry at the start", _garments.snow == 0.0 and _garments.blood == 0.0 and _garments.mud < 0.05)
	_seasons.turn_to("winter", 0.0)
	_weather.turn_to("snow", 0.0)
	await _wait(25.0)
	_check("snow piles up on your clothes", _garments.snow > 0.3, _garments.snow)
	Input.action_press("move_forward")
	await _wait(5.0)
	Input.action_release("move_forward")
	_check("walking through it covers your legs", _garments.snow_on_legs > 0.05, _garments.snow_on_legs)
	var before := _garments.snow
	_player.pockets.wear("umbrella")
	await _wait(8.0)
	_check("an umbrella keeps it off", _garments.snow < before + 0.06, _garments.snow - before)
	_player.pockets.wear("umbrella")
	# Into a shop, where it is warm.
	var outside := _player.global_position
	var shop := _find_shop("clothes")
	_player.global_position = shop.global_transform * Vector3(0.0, 0.1, -2.0)
	await _wait(26.0)
	_check("it melts indoors", _garments.snow < 0.02 and _garments.snow_on_legs < 0.02, _garments.snow)
	_check("and leaves you damp", _garments.wet > 0.05, _garments.wet)
	_player.global_position = outside


func _test_rain_and_mud() -> void:
	_seasons.turn_to("summer", 0.0)
	_weather.turn_to("rain", 0.0)
	_garments.clean()
	await _wait(1.0)
	_garments.mud = 0.0
	Input.action_press("move_forward")
	Input.action_press("run")
	var start := _player.global_position
	await _wait(4.0)
	Input.action_release("run")
	Input.action_release("move_forward")
	_check("running on wet streets splashes mud", _garments.mud > 0.01, _garments.mud)
	_player.global_position = start # Out from under the arch, which keeps the rain off.
	await _wait(25.0)
	_check("the rain soaks you", _garments.wet > 0.6, _garments.wet)
	_weather.turn_to("sunny", 0.0)
	_weather.wet = 0.0
	_garments.mud = 0.6
	_player.in_water = true
	_garments._let_it_act(5.0)
	_player.in_water = false
	_check("the fountain washes clothes", _garments.mud < 0.1, _garments.mud)


func _test_blood() -> void:
	var person := _meet()
	person.get_trouble().health = 500.0
	for i in 5:
		_player.fighter.punch()
		await _wait(0.5)
	var theirs := person.get_model().garments
	_check("punches leave blood and bruises", theirs.bloody_face > 0.2 and theirs.bruises > 0.1, theirs.bloody_face)
	_check("and some on your fists", _garments.bloody_fists > 0.05, _garments.bloody_fists)
	var marks := person.get_parent().get_node_or_null("BloodMarks") as Blood
	_check("drops land on the ground", marks != null and marks.stamped > 0, marks.stamped if marks else 0)
	_crowd.remove(person)
	await _wait(0.5)
	_garments.clean()
	_player.fighter.take_hit(10.0, Vector3.BACK, null)
	_check("you bleed too", _garments.bloody_face > 0.05, _garments.bloody_face)
	_player.wallet.add("first_aid")
	_player.pockets.use_item("first_aid")
	_check("first aid patches you up", _garments.bloody_face == 0.0 and _garments.bruises == 0.0)
	_garments.mud = 0.5
	_player.wallet.add("wet_wipes")
	_player.pockets.use_item("wet_wipes")
	_check("wet wipes clean you and are used up", _garments.mud == 0.0 and not _player.wallet.has("wet_wipes"))
	_player.fighter.heal(100.0)
	await _wait(4.0)


func _test_outfits() -> void:
	var broken: Array[String] = []
	var for_sale: Array = Goods.SHOPS.clothes.sells
	for outfit: String in Outfits.ALL:
		var item := _player.wardrobe._find_item(outfit)
		if item.is_empty() or item not in for_sale:
			broken.append(outfit + " is not for sale")
			continue
		_player.wallet.add(item)
		_player.pockets.use_item(item)
		await _wait(1.4)
		var clothes := _garments._other
		if _player.wardrobe.wearing != outfit or clothes == null or clothes.get_skeleton_path().is_empty() or clothes.get_surface_override_material(0) == null:
			broken.append(outfit)
	_check("every outfit can be bought and worn", broken.is_empty(), broken)
	_garments.mud = 0.5
	_player.wardrobe.change_into("black_suit")
	await _wait(1.4)
	_check("other clothes are clean", _garments.mud < 0.05, _garments.mud)
	var last: String = Outfits.ALL.keys().back()
	_player.wardrobe.change_into(last)
	await _wait(1.4)
	_check("dirty ones stay dirty", _garments.mud > 0.4, _garments.mud)
	_player.wallet.take(_player.wardrobe._find_item(last))
	_check("sell what you wear and you have your own again", _player.wardrobe.wearing == "" and _garments._other == null)
	_player.wardrobe.open()
	_check("the list shows your clothes", Hud.find(self).panel.visible)
	Hud.find(self).panel.close()


func _test_suitcase() -> void:
	_player.wallet.add("suitcase")
	await _wait(0.5)
	var suitcase := _player.wardrobe.suitcase
	_check("you carry the suitcase", suitcase != null and suitcase.is_carried() and suitcase.visible)
	var gap := _player.get_model().get_hand("L").distance_to(suitcase.global_position)
	_check("the hand is at its handle", gap < 0.16, gap)
	_player.pockets.use_item("suitcase")
	await _wait(0.3)
	_check("you can put it down", _player.wardrobe.suitcase == null and not _player.wallet.has("suitcase") and not suitcase.is_carried())
	var bottom := suitcase.global_position.y - Suitcase.SIZE.y - 0.06 - _player.global_position.y
	_check("it stands on the ground", absf(bottom) < 0.15, bottom)
	_check("and can be used", suitcase.can_use(_player) and suitcase.is_in_group(Interactable.GROUP))
	_player.wardrobe.pick_up(suitcase)
	await _wait(0.3)
	_check("and picked up again", _player.wardrobe.suitcase != null)
	_player.fighter.punch()
	await _wait(0.3)
	_check("a fight needs both hands", _player.wardrobe.suitcase == null)
	await _wait(2.0)


func _test_neighbors() -> void:
	_seasons.turn_to("winter", 0.0)
	_weather.turn_to("snow", 0.0)
	_player.respawn()
	var person := _meet()
	await _wait(2.0)
	_check("neighbors have snow on them too", person.get_model().garments.snow > 0.1, person.get_model().garments.snow)
	_garments.snow = 0.9
	_player.wardrobe._quiet = 0.0
	person.get_model().scale = Vector3.ONE
	await _wait(1.5)
	_check("and notice the snow on you", person.is_speaking(), person._speech.text)
	_crowd.remove(person)


func _find_shop(kind: String) -> ShopRoom:
	for shop: ShopRoom in get_tree().get_nodes_in_group(ShopRoom.GROUP):
		if shop.kind == kind:
			return shop
	return null


## Somebody right in front of you.
func _meet() -> Person:
	var person := _crowd._make_person()
	var way := _player.get_view_direction()
	person.start_standing(_player.global_position + way * 1.1, atan2(way.x, way.z), ["idle"])
	person.get_trouble().nerve = 0.0
	return person


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, value: Variant = "") -> void:
	print("%s  %s  (%s)" % ["ok   " if passed else "FAIL ", what, value])
	if not passed:
		_failures += 1
