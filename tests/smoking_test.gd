extends Node
## Finds a shop, buys cigarettes and a lighter, smokes, shares, and jumps on moon powder.
##
##   godot --headless --fixed-fps 60 res://tests/smoking_test.tscn
##
## "-- sharing powder" runs only those parts. With "-- pictures" and a screen it also saves pictures in user://.

var _failures := 0
var _city: Node
var _player: Player
var _hud: Hud
var _crowd: Crowd
var _smoking: Smoking
var _takes_pictures := "pictures" in OS.get_cmdline_user_args()


func _ready() -> void:
	_city = (load("res://scenes/city.tscn") as PackedScene).instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_hud = Hud.find(self)
	_crowd = _city.get_node("Crowd")
	_crowd.amounts = [0, 0, 0] as Array[int]
	(_city.get_node("StreetLife") as StreetLife).amounts = [0, 0, 0] as Array[int]
	_smoking = _player.pockets.smoking
	RenderingServer.render_loop_enabled = false # Only pictures are drawn. Needs --fixed-fps.
	await _wait(1.0)
	var parts := {finding = _test_finding, buying = _test_buying, smoking = _test_smoking, sharing = _test_sharing, rules = _test_rules, powder = _test_powder, scratching = _test_scratching}
	var wanted := Array(OS.get_cmdline_user_args()).filter(func(part: String) -> bool: return parts.has(part))
	for part: String in parts:
		if wanted.is_empty() or part in wanted:
			await parts[part].call()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_finding() -> void:
	_player.pockets.open()
	_check("empty pockets still show the way to shops", _hud.panel.visible)
	_press(KEY_1)
	_check("there is one of every kind", _hud.panel.visible and _hud.panel._lines.size() == Goods.SHOPS.size(), _hud.panel._lines.size())
	_press(KEY_1)
	var closest: ShopRoom = _player.pockets.find_shops().values()[0]
	_check("and it guides you there", _hud._guide.get("spot", Vector3.INF) == closest.get_door_spot() and not _hud.panel.visible, _hud._guide)
	_stand(closest.global_transform * Vector3(closest._get_door_x(), 0.1, 6.0), closest.global_rotation.y)
	await _wait(0.6)
	_check("its door is shut", not closest._door.is_open)
	await _take_picture("1_street")
	if _takes_pictures: # How it looks when you come walking down the sidewalk.
		_stand(closest.global_transform * Vector3(13.0, 0.1, 2.2), closest.global_rotation.y + PI / 2.0 + 0.1)
		await _wait(0.5)
		await _take_picture("0_sidewalk")
		_stand(closest.global_transform * Vector3(closest._get_door_x(), 0.1, 6.0), closest.global_rotation.y)
		await _wait(0.3)
	Input.action_press("move_forward")
	await _wait(3.5)
	Input.action_release("move_forward")
	_check("it opens by itself and you walk in", closest.contains(_player.global_position), closest.global_transform.affine_inverse() * _player.global_position)
	await _wait(1.0)
	_check("and it shuts behind you, or you stand in it", not closest._door.is_open or closest._is_at_door)


func _test_buying() -> void:
	var shop: ShopRoom = _player.pockets.find_shops()["smokes"]
	_stand(shop.global_transform * Vector3(-0.2, 0.1, -shop.depth + 3.0), shop.global_rotation.y)
	await _wait(1.2)
	var wallet := _player.wallet
	wallet.cash = 60.0
	shop.keeper.show_goods(_player, _hud)
	await _take_picture("2_counter")
	_press(KEY_1)
	_press(KEY_2)
	_check("the keys buy a pack and a lighter", wallet.has("cigarettes") and wallet.has("lighter") and is_equal_approx(wallet.cash, 45.5), wallet.cash)
	await _wait(0.1)
	_press(KEY_E)
	_player.pockets.use_item("cigarettes")
	_check("a pack has ten, and one is in your hand", _smoking.state == Smoking.State.UNLIT and wallet.items.get("cigarette") == 9, wallet.items)
	_check("no lighting up in a shop", not _smoking.light())
	_smoking.stop()
	_check("you can put it back", wallet.items.get("cigarette") == 10 and not _hud.is_asking())


func _test_smoking() -> void:
	_stand(_get_quiet_place(), 0.6)
	await _wait(0.8)
	_player.wallet.items.merge({"cigarette": 10, "lighter": 1}, true)
	_player.pockets.use_item("cigarette")
	await _wait(0.4)
	_check("the screen says what you can do", _hud.is_asking_about(_player) and "Light it" in _hud._choices.text, _hud._choices.text)
	_press(KEY_1)
	_check("the number lights it", _smoking.state == Smoking.State.LIGHTING)
	await _wait(0.85)
	await _take_picture("3_light", true)
	await _wait(1.3)
	_check("it burns", _smoking.state == Smoking.State.LIT and _smoking._stick.is_lit)
	var before := _smoking.left
	_press(KEY_1)
	await _wait(0.8)
	if _takes_pictures:
		var head := _player.pockets.to_mouth._anchor.global_transform.affine_inverse()
		print("the filter is at ", head * _smoking._stick.global_position, ", the end at ", head * _smoking._stick.to_global(_smoking._stick.get_tip()))
	await _take_picture("4_drag", true)
	await _wait(1.3)
	await _take_picture("5_breath", true)
	_check("a pull makes it shorter", _smoking.left < before - 0.1, _smoking.left)
	_check("it only goes up once at a time", _smoking.drag() and not _smoking.drag())
	await _wait(2.5)
	_smoking.left = 0.01
	await _wait(1.5)
	_check("and then it is over", _smoking.state == Smoking.State.NONE and not _hud.is_asking())
	_player.wallet.add("sandwich")
	_player.pockets.use_item("sandwich")
	await _wait(0.8)
	await _take_picture("6_eat", true)
	_check("you eat with your hand", _player.pockets.to_mouth.is_up())
	await _wait(3.0)
	_check("and then it is empty again", not _player.pockets.to_mouth.is_up())


func _test_sharing() -> void:
	_stand(_get_quiet_place(), 0.6)
	var person := _crowd.make_actor("male_adult_04", null)
	person.start_standing(_player.global_position + _player.get_view_direction() * 1.3, 0.6 + PI, ["idle"])
	await _wait(0.5)
	var talk := person.get_talk()
	talk.name = "Theo" # He smokes. Ravi never does, whatever his job.
	talk.job = "artist"
	_check("they would like one", talk.wants_smoke(), [talk.name, talk.job, hash(talk.name + talk.job) % 5])
	_player.wallet.items.merge({"cigarette": 5, "lighter": 1}, true)
	_player.pockets.use_item("cigarette")
	await _wait(0.6)
	var count: int = _player.wallet.items.get("cigarette", 0)
	_check("you can offer one", "Offer one" in _hud._choices.text, _hud._choices.text)
	_press(KEY_2)
	await _wait(1.0)
	_check("they take it", SharedSmoke.has_one(person) and _player.wallet.items.get("cigarette", 0) == count - 1, _player.wallet.items)
	_check("and like you more", talk.mood >= 1, talk.mood)
	await _take_picture("7_share", true, 2.4)
	var nurse := Conversation.new(person, Looks.find("medical_male_01"))
	_check("a nurse says no", not nurse.wants_smoke(), nurse.job)
	_hud.stop_asking()
	person.finish_talking()
	_smoking.stop()
	_crowd.people.erase(person)
	person.queue_free()


func _test_rules() -> void:
	var pump := (_city.get_node("Neighborhood") as CityBuilder).gas_stations[0].pumps[0]
	_player.wallet.items.merge({"cigarette": 5, "lighter": 1}, true)
	_stand(pump.global_transform * Vector3(0.5, 0.05, 1.4), 0.0)
	await _wait(0.5)
	_player.pockets.use_item("cigarette")
	_check("not next to a gas pump", not _smoking.light())
	_stand(_get_quiet_place(), 0.0)
	await _wait(0.5)
	_smoking.light()
	await _wait(2.0)
	_check("lit again", _smoking.state == Smoking.State.LIT)
	var shop: ShopRoom = _player.pockets.find_shops()["deli"]
	_stand(shop.global_transform * Vector3(-0.2, 0.1, -shop.depth + 3.0), 0.0)
	await _wait(1.5)
	_check("a shopkeeper makes you put it out", _smoking.state == Smoking.State.NONE)


func _test_powder() -> void:
	_stand(_get_quiet_place(), 0.6)
	await _wait(0.5)
	var usual := await _jump()
	_player.wallet.add("moon_powder")
	_player.pockets.use_item("moon_powder")
	await _wait(0.25)
	await _take_picture("8_powder", true, 2.0)
	var high := await _jump()
	_check("moon powder makes you jump high", high > usual * 2.0, "%.2f and %.2f" % [usual, high])
	_player.pockets.moon_dust.left = 0.1
	await _wait(0.5)
	_check("and wears off completely", is_equal_approx(await _jump(), usual) or absf(await _jump() - usual) < 0.05)


func _test_scratching() -> void:
	var wallet := _player.wallet
	wallet.cash = 0.0
	wallet.add("scratch_card", 2)
	var prizes: Array = Goods.ALL["scratch_card"].prizes
	_player.pockets._scratch("scratch_card", prizes, _hud, 0.0)
	_check("the best luck wins the most", wallet.cash == 100.0, wallet.cash)
	_player.pockets._scratch("scratch_card", prizes, _hud, 0.9)
	_check("most cards lose", wallet.cash == 100.0 and not wallet.has("scratch_card"), wallet.cash)
	var average := 0.0
	for prize: Array in prizes:
		average += prize[0] * prize[1]
	_check("on average you lose money", average < Goods.get_price("scratch_card"), average)


func _jump() -> float:
	var ground := _player.global_position.y
	var top := ground
	Input.action_press("jump")
	await _wait(0.05)
	Input.action_release("jump")
	for i in 200:
		await get_tree().physics_frame
		top = maxf(top, _player.global_position.y)
		if _player.is_on_floor() and i > 10:
			break
	await _wait(0.4)
	return top - ground


func _get_quiet_place() -> Vector3:
	var city: Dictionary = (_city.get_node("Neighborhood") as CityBuilder).city
	return Vector3(city.fountain.x, 0.4, city.fountain.z + 16.0)


func _stand(where: Vector3, facing: float) -> void:
	_player.global_position = where
	_player.velocity = Vector3.ZERO
	_player.get_model().rotation.y = facing
	(_player.get_node("CameraRig") as CameraRig).yaw = facing
	_player.reset_physics_interpolation()


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		get_viewport().push_input(event)


## "up_close" looks at your face from the front.
func _take_picture(picture: String, up_close := false, away := 1.0) -> void:
	if not _takes_pictures:
		return
	var camera := Camera3D.new()
	if up_close:
		add_child(camera)
		var turn := _player.get_model().global_rotation.y
		camera.global_position = _player.global_position + (Vector3(-0.75, 0, -1.25) * away + Vector3.UP * 1.62).rotated(Vector3.UP, turn)
		camera.look_at(_player.global_position + Vector3(0, 1.62 - 0.12 * away, 0))
		camera.fov = 50.0 if away > 1.0 else 26.0
		camera.current = true
		_hud.visible = away > 1.0
	RenderingServer.render_loop_enabled = true
	for i in 12: # Smoke only moves in frames that are drawn.
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shops_%s.png" % picture)
	RenderingServer.render_loop_enabled = false
	_hud.visible = true
	camera.queue_free()


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, value: Variant = "") -> void:
	print("%s  %s  (%s)" % ["ok   " if passed else "FAIL ", what, value])
	if not passed:
		_failures += 1
