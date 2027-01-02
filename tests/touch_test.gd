extends Node
## Plays with pretend fingers: walks, looks, answers, shops, texts, drives and flies.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/touch_test.tscn
##
## With a window and "-- pictures" it also saves what the phone would show.

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _city: Node3D
var _player: Player
var _rig: CameraRig
var _hud: Hud
var _touch: TouchControls
var _road: Transform3D
var _takes_pictures := "pictures" in OS.get_cmdline_user_args()


func _ready() -> void:
	Handheld.pretend = true
	get_window().size = Vector2i(1600, 720) # A phone, held sideways.
	# Nobody sees the time in between, and drawing it takes long. Needs --fixed-fps.
	RenderingServer.render_loop_enabled = false
	_city = CITY.instantiate()
	if not _takes_pictures:
		for busy: String in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]:
			_city.get_node(busy).free()
	add_child(_city)
	_player = _city.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_hud = _city.get_node("Hud")
	_touch = _city.get_node("TouchControls")
	await _wait(1.0)

	await _test_walking()
	await _test_looking()
	await _test_buttons()
	await _test_answers()
	await _test_pockets()
	await _test_smoking()
	await _test_phone()
	await _test_seat()
	await _test_driving()
	await _test_flying()
	_test_sharpness()

	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_walking() -> void:
	await _picture("walk")
	var thumb := Vector2(150.0, _touch._inset.size.y - 140.0)
	_touch_at(0, thumb, true)
	_slide(0, thumb, thumb + Vector2(0.0, -48.0))
	await _wait(0.8)
	_check("half a push walks", absf(_player.get_ground_speed() - _player.walk_speed) < 0.3, _player.get_ground_speed())
	_slide(0, thumb + Vector2(0.0, -48.0), thumb + Vector2(0.0, -80.0))
	await _wait(0.8)
	_check("a full push runs", absf(_player.get_ground_speed() - _player.run_speed) < 0.4, _player.get_ground_speed())
	await _picture("run")
	# A second finger jumps while the first keeps running.
	await _tap("Jump", 1)
	await _wait(0.1)
	_check("two thumbs at once: run and jump", not _player.is_on_floor() and _player.get_ground_speed() > 4.0, _player.velocity)
	_touch_at(0, thumb, false)
	await _wait(1.0)
	_check("letting go stops", _player.get_ground_speed() < 0.1 and not Input.is_action_pressed("run"), _player.get_ground_speed())


func _test_looking() -> void:
	var yaw := _rig.yaw
	var spot := Vector2(_touch._inset.size.x * 0.6, 200.0)
	_touch_at(0, spot, true)
	_slide(0, spot, spot + Vector2(100.0, 0.0))
	_touch_at(0, spot, false)
	await _wait(0.1)
	_check("a drag turns the view", absf(angle_difference(yaw, _rig.yaw) + 0.52) < 0.05, angle_difference(yaw, _rig.yaw))
	_check("a drag is not a punch", not _player.fighter.is_striking(), "")


func _test_buttons() -> void:
	await _tap("Punch")
	_check("Punch punches", _player.fighter.is_striking(), "")
	await _wait(1.5)
	await _tap("Crouch")
	await _wait(0.3)
	_check("Crouch stays down after a tap", _player.is_crouching, "")
	await _tap("Crouch")
	await _wait(0.3)
	_check("and a second tap stands up", not _player.is_crouching, "")
	_touch_at(2, _find("Block").area.get_center(), true)
	await _wait(0.1)
	var blocked := _player.fighter.is_guarding()
	_touch._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(0.1)
	_check("a phone call lets go of Block", blocked and not _player.fighter.is_guarding(), blocked)
	await _tap("Menu")
	await _wait(0.1)
	await _picture("menu")
	await _tap("View")
	_check("the menu changes the view", _rig.first_person, "")
	await _tap("View")
	await _tap("Menu")


func _test_answers() -> void:
	var said: Array[int] = []
	_hud.ask(["Sure, follow me.", "Sorry, I am new here myself.", "Ask the pigeons."] as Array[String], func(number: int) -> void: said.append(number))
	await _wait(0.1)
	await _picture("answers")
	await _tap("Ask the pigeons.")
	_check("an answer is a button", said == [2], said)


func _test_pockets() -> void:
	for item: String in Goods.ALL.keys().slice(0, 10):
		_player.wallet.items[item] = 1
	await _tap("Bag")
	await _wait(0.1)
	_check("Bag opens your pockets", _hud.panel.visible, "")
	await _picture("pockets")
	await _tap("More")
	await _wait(0.1)
	_check("More shows the next page", _hud.panel._page == 1, _hud.panel._page)
	await _tap("More")
	await _wait(0.1)
	var wanted: String = _hud.panel._lines[2][0]
	var chosen: Array = []
	_hud.panel._choose = func(item: String) -> void: chosen.append(item)
	var area := _hud.panel._list.get_global_rect()
	await _tap_at(area.position + Vector2(40.0, area.size.y * 2.5 / 8.0))
	_check("a tap on the third row chooses it", chosen == [wanted], chosen)
	await _tap("Close")
	await _wait(0.1)
	_check("Close closes it", not _hud.panel.visible, "")


func _test_smoking() -> void:
	_player.wallet.items.merge({"cigarette": 2, "lighter": 1}, true)
	_player.pockets.use_item("cigarette")
	await _wait(0.5)
	await _tap("Light it")
	await _wait(2.0)
	await _picture("smoking")
	_check("a tap lights a cigarette", _player.pockets.smoking.state == Smoking.State.LIT, _names())
	await _tap("Put it out")
	await _wait(0.3)
	_check("and another puts it out", _player.pockets.smoking.state == Smoking.State.NONE, _names())
	_player.pockets.open()
	_player.pockets.show_shops()
	await _wait(0.3)
	await _picture("shops")
	var area := _hud.panel._list.get_global_rect()
	await _tap_at(area.position + Vector2(40.0, area.size.y * 0.5 / 8.0))
	_check("a tap shows the way to a shop", not _hud.panel.visible and not _hud._guide.is_empty(), _hud._guide)
	_hud._guide = {}


func _test_phone() -> void:
	var phone: Phone = _city.get_node("Phone")
	phone.receive({from = "Test", texts = ["Are you coming?"], replies = [{say = "On my way", then = ["Great"]}, {say = "No", then = []}]})
	await _wait(1.0)
	await _picture("text")
	_check("a new text makes Phone glow", _find("Phone").is_golden, "")
	await _tap("Phone")
	await _wait(0.6)
	await _picture("phone")
	await _tap("On my way")
	await _wait(0.1)
	_check("a text is answered with a tap", phone.open_chat.bubbles.any(func(bubble: Dictionary) -> bool: return bubble.text == "On my way"), "")
	_touch._go_back()
	await _wait(0.1)
	_check("Android's back button puts the phone away", not phone.is_open, "")


func _test_seat() -> void:
	var seat := Seat.new()
	_city.add_child(seat)
	seat.global_position = _player.global_position - _player.get_view_direction() * -0.9
	await _wait(0.3)
	var before := DayTime.find(self).hour
	await _tap("Sit down")
	await _wait(0.3)
	_check("the yellow button sits down", _player.station == seat, "")
	_touch_at(1, _find("Skip").area.get_center(), true)
	await _wait(1.0)
	_touch_at(1, Vector2.ZERO, false)
	_check("Skip makes the day fly by", DayTime.find(self).hour - before > 0.5, DayTime.find(self).hour - before)
	await _tap("Stand up")
	await _wait(0.5)
	_check("and it stands up again", _player.station == null, "")
	seat.queue_free()
	DayTime.find(self).set_hour(10.5)


func _test_driving() -> void:
	var car := Car.new()
	car.setup(Color.RED)
	_road = _find_road()
	car.transform = _road.translated_local(Vector3.UP * 0.1)
	_city.add_child(car)
	await _wait(0.5)
	car.enter(_player)
	await _wait(2.0)
	var start := car.global_position
	_touch_at(1, _find("Gas").area.get_center(), true)
	var thumb := Vector2(150.0, _touch._inset.size.y - 140.0)
	_touch_at(0, thumb, true)
	_slide(0, thumb, thumb + Vector2(0.0, 70.0))
	await _wait(1.5)
	await _picture("car")
	_check("Gas drives, and the stick never brakes", car.get_forward_speed() > 3.0, car.get_forward_speed())
	var facing := car.global_rotation.y
	_slide(0, thumb + Vector2(0.0, 70.0), thumb + Vector2(40.0, 0.0))
	await _wait(0.7)
	_check("the stick steers to the right", angle_difference(facing, car.global_rotation.y) < -0.05, angle_difference(facing, car.global_rotation.y))
	_touch_at(0, thumb, false)
	_touch_at(1, thumb, false)
	_touch_at(1, _find("Brake").area.get_center(), true)
	for i in 300:
		await get_tree().physics_frame
		if absf(car.get_forward_speed()) < 0.5:
			break
	_touch_at(1, thumb, false)
	await _wait(0.5)
	_check("Brake stops", absf(car.get_forward_speed()) < 2.5 and car.global_position.distance_to(start) > 3.0, car.get_forward_speed())
	await _wait(1.5)
	car.linear_velocity = Vector3.ZERO
	await _tap("Get out")
	await _wait(2.0)
	_check("and you get out", _player.vehicle == null, _names())


func _test_flying() -> void:
	var helicopter := Helicopter.new()
	helicopter.transform = _road.translated_local(Vector3.UP * 0.1)
	_city.add_child(helicopter)
	await _wait(0.5)
	helicopter.enter(_player)
	await _wait(5.0)
	_touch_at(1, _find("Up").area.get_center(), true)
	await _wait(3.0)
	var height := helicopter.global_position.y
	_check("Up takes off", height > 5.0, height)
	await _picture("helicopter")
	_touch_at(1, Vector2.ZERO, false)
	var from := helicopter.global_position
	var thumb := Vector2(150.0, _touch._inset.size.y - 140.0)
	_touch_at(0, thumb, true)
	_slide(0, thumb, thumb + Vector2(0.0, -72.0))
	await _wait(2.0)
	_touch_at(0, thumb, false)
	_check("the stick flies forward without sinking", helicopter.global_position.distance_to(from) > 8.0 and helicopter.global_position.y > height - 2.0, helicopter.global_position - from)


## The picture gets less sharp on a slow phone, but never below the limit.
func _test_sharpness() -> void:
	var load: LightLoad = _city.get_node("LightLoad")
	load._sharpness = 1.0 # A slow computer may have changed it by now.
	load._sharpen()
	var before := get_viewport().scaling_3d_scale
	load.adjust(20.0)
	var after := get_viewport().scaling_3d_scale
	for i in 20:
		load.adjust(10.0)
	var lowest := get_viewport().scaling_3d_scale * get_window().size.y
	for i in 40:
		load.adjust(60.0)
	_check("slow phones get a less sharp picture", after < before, [before, after])
	_check("but never too blurry", lowest > LightLoad.LOWEST - 5.0, lowest)
	_check("and it comes back", absf(get_viewport().scaling_3d_scale - before) < 0.01, get_viewport().scaling_3d_scale)


## The vehicle test already knows how to find a long, empty road.
func _find_road() -> Transform3D:
	var helper: Node = load("res://tests/vehicle_test.gd").new()
	helper._city = _city
	helper._player = _player
	var road: Transform3D = helper._find_long_road()
	helper.free()
	return road


# ---------- Pretend fingers ----------

func _find(words: String) -> TouchControls.TouchButton:
	for button in _touch.buttons:
		if button.words == words:
			return button
	_check("there is a button \"%s\"" % words, false, _names())
	return TouchControls.TouchButton.new()


func _names() -> Array:
	return _touch.buttons.map(func(button: TouchControls.TouchButton) -> String: return button.words)


func _tap(words: String, finger := 5) -> void:
	await _tap_at(_find(words).area.get_center(), finger)


func _tap_at(spot: Vector2, finger := 5) -> void:
	_touch_at(finger, spot, true)
	await _wait(0.06)
	_touch_at(finger, spot, false)
	await get_tree().process_frame


## Goes in where the real events go in, in the units of the glass.
func _touch_at(finger: int, spot: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = get_viewport().get_screen_transform() * spot
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _slide(finger: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = get_viewport().get_screen_transform() * to
	event.relative = get_viewport().get_screen_transform().basis_xform(to - from)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _picture(picture_name: String) -> void:
	if not _takes_pictures:
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://touch_%s.png" % picture_name)
	RenderingServer.render_loop_enabled = false


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, value: Variant) -> void:
	if not passed:
		_failures += 1
	print("%s  %s   (%s)" % ["ok  " if passed else "FAIL", what, value])
