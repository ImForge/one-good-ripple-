class_name TouchControls
extends CanvasLayer
## Plays the game with your fingers. On a computer this removes itself.
##
## The idea is simple: every button on the glass presses the same key that a keyboard
## would. The rest of the game never knows the difference, so everything that works
## with a key works here too.
##
## Left thumb: a stick appears wherever you touch. Push it all the way to run.
## Right thumb: drag to look around, and tap the round buttons.
## Questions, shops and "E   Open door" are read from the Hud and become buttons.

## Help for the same situations as Hud.HELP. Anything missing there is shown as it is.
const HELP := {
	"walk": """Left thumb: walk. Push all the way to run.
Right thumb: drag to look around.
Tap the yellow button to use doors, people, shelves and cars.
Yellow doors open. Menu, Doors: show me the way to one.
Menu: view, weather, sound, graphics and this help.""",
	"car": """Left thumb: steer.   Right thumb: gas and brake.
Drag anywhere else to look around.
Watch the fuel. Gas stations have a pump you can use.""",
	"bike": """Left thumb: steer.   Right thumb: go and brake.
Drag anywhere else to look around.""",
	"helicopter": """Left thumb: fly.   Up and Down: climb and sink.
It flies where you look. Land before you get out.""",
	"court": """Hold Shoot and let go in the green.
Pass: throw it to a friend, or ask for the ball.
Without the ball: Steal, or Jump to block.""",
}
## Words about keys, and what to say instead. The first match wins, so long ones go first.
const WORDS := [
	["Hold left click and let go in the green to shoot. Right click passes.", "Hold Shoot and let go in the green. Pass throws to a friend."],
	["Hold Space: watch the day go by", "Hold Skip: watch the day go by"],
	["Space: faster", "Go: faster"], ["Space: one more", "Go: one more"],
	["P: take out your phone", "Tap Phone to answer"], ["Tab: next chat", "Next: next chat"], ["P: put it away", "Phone: put it away"],
	["N shows you the next one.", "Menu, Doors shows you the next one."],
	["Number: ", "Tap one to "], ["    Tab: more", ""], ["    E: close", ""],
]

const STICK_SIZE := 72.0       ## How far your thumb moves for full speed.
const RUN_FROM := 0.92         ## Pushing farther than this part of it runs.
const DEAD := 0.14             ## A thumb is never perfectly still.
const LOOK_SPEED := 0.0052     ## Radians turned per unit dragged.
const REACH := 10.0            ## Buttons also feel a finger this far outside.
const MARGIN := 18.0
const BIGGER := 1.2            ## Everything on a small screen is drawn this much larger.

const DARK := Color(0.05, 0.06, 0.08, 0.42)
const LIGHT := Color(1, 1, 1, 0.75)
const GOLD := Color(1.0, 0.86, 0.56)

## Something you can tap. It is either round (radius) or a box.
class TouchButton:
	var words: String
	var key := KEY_NONE        ## The key it presses...
	var action := ""           ## ...or the action, for things the mouse does.
	var area: Rect2
	var is_round := true
	var is_golden := false
	var stays := false         ## A tap holds it, and another tap lets go.
	var own := Callable()      ## Or it does something here.

	func get_id() -> String:
		return action if action else str(key) if key else words

	func has(spot: Vector2) -> bool:
		if is_round:
			return spot.distance_to(area.get_center()) < area.size.x / 2.0 + REACH
		return area.grow(REACH * 0.4).has_point(spot)

enum Job { STICK, LOOK, BUTTON, PANEL }

class Finger:
	var job: Job
	var start: Vector2
	var spot: Vector2
	var button: TouchButton

var buttons: Array[TouchButton] = []
var stick := Vector2.ZERO      ## Right and down are positive, like on the screen.

var _fingers := {}
var _pushed := {}              ## Which walking actions the stick holds, and how far.
var _latched := {}             ## Buttons that stay down until the next tap.
var _menu_open := false
var _canvas := Control.new()
var _hud: Hud
var _phone: Phone
var _player: Player
var _rig: CameraRig
var _drawn := 0
var _inset := Rect2()          ## What the camera hole and round corners leave free.


func _ready() -> void:
	if not Handheld.is_on():
		queue_free()
		return
	layer = 1
	var city := get_parent()
	_hud = city.get_node("Hud")
	_phone = city.get_node_or_null("Phone")
	_player = city.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_all)
	add_child(_canvas)
	get_window().content_scale_factor = BIGGER
	# A tap would also count as a left click, and every tap would be a punch.
	Input.emulate_mouse_from_touch = false
	Input.emulate_touch_from_mouse = not Handheld.is_real()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit_on_go_back = false
	_hud.panel.make_room_for_fingers()


func _exit_tree() -> void:
	if _rig:
		let_go()
		get_window().content_scale_factor = 1.0


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			let_go()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back()


## Android's back button closes whatever is open.
func _go_back() -> void:
	if _hud.panel.visible:
		_tap_key(KEY_E)
	elif _phone and _phone.is_open:
		_tap_key(KEY_P)
	else:
		_menu_open = not _menu_open


func _process(_delta: float) -> void:
	_inset = _find_free_space()
	_tidy_hud()
	_lay_out()
	if (_player.vehicle or _player.station) and not _latched.is_empty():
		_let_go_of_latched()
	_push_stick()
	# Only draws again when something changed.
	var now := [_inset, stick, _menu_open, _latched.keys()]
	for button in buttons:
		now.append([button.get_id(), button.words, button.area, _is_down(button)])
	for finger: Finger in _fingers.values():
		if finger.job == Job.STICK:
			now.append(finger.start)
	var mark := now.hash()
	if mark != _drawn:
		_drawn = mark
		_canvas.queue_redraw()


# ---------- Fingers ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_put_down(event.index, event.position)
		else:
			_lift(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)
	elif not event is InputEventMouse or Handheld.is_real():
		return # Keyboards and mice can be connected to a phone too.
	get_viewport().set_input_as_handled()


func _put_down(index: int, spot: Vector2) -> void:
	_lift(index)
	var finger := Finger.new()
	finger.start = spot
	finger.spot = spot
	finger.job = _find_job(finger)
	_fingers[index] = finger
	if finger.button:
		_press(finger.button)


func _find_job(finger: Finger) -> Job:
	var spot := finger.spot
	# The last one is drawn on top.
	for i in range(buttons.size() - 1, -1, -1):
		if buttons[i].has(spot):
			finger.button = buttons[i]
			return Job.BUTTON
	if _hud.panel.visible:
		return Job.PANEL if _hud.panel.get_global_rect().has_point(spot) else Job.LOOK
	if spot.x < _inset.position.x + _inset.size.x * 0.42 and spot.y > _inset.size.y * 0.3 and not _has_stick():
		return Job.STICK
	return Job.LOOK


func _drag(index: int, spot: Vector2, by: Vector2) -> void:
	var finger: Finger = _fingers.get(index)
	if finger == null:
		return
	finger.spot = spot
	match finger.job:
		Job.STICK:
			var way := (spot - finger.start) / STICK_SIZE
			# The stick follows a thumb that wanders off, so turning back is instant.
			if way.length() > 1.25:
				finger.start = spot - way.normalized() * STICK_SIZE * 1.25
			stick = way.limit_length(1.0) if way.length() > DEAD else Vector2.ZERO
		Job.LOOK:
			_rig.look(by * LOOK_SPEED)
		Job.BUTTON:
			# You can look around while you hold Block or the gas.
			if finger.button.is_round and not finger.button.own.is_valid():
				_rig.look(by * LOOK_SPEED * 0.6)


func _lift(index: int) -> void:
	var finger: Finger = _fingers.get(index)
	if finger == null:
		return
	_fingers.erase(index)
	match finger.job:
		Job.STICK:
			stick = Vector2.ZERO
		Job.BUTTON:
			if not finger.button.stays and not finger.button.own.is_valid():
				_send(finger.button, false)
		Job.PANEL:
			# Counts when you let go, so you can slide away if you change your mind.
			if _hud.panel.visible and finger.start.distance_to(finger.spot) < 30.0:
				var row := _hud.panel.get_row_at(finger.spot)
				if row >= 0:
					_tap_key(KEY_1 + row)


## Lets go of everything, for example when somebody calls you.
func let_go() -> void:
	for index: int in _fingers.keys():
		_lift(index)
	_let_go_of_latched()
	stick = Vector2.ZERO
	_push_stick()


func _let_go_of_latched() -> void:
	for button: TouchButton in _latched.values():
		_send(button, false)
	_latched.clear()


func _has_stick() -> bool:
	return _fingers.values().any(func(finger: Finger) -> bool: return finger.job == Job.STICK)


func _is_down(button: TouchButton) -> bool:
	return _latched.has(button.get_id()) or _fingers.values().any(func(finger: Finger) -> bool:
		return finger.job == Job.BUTTON and finger.button.get_id() == button.get_id())


# ---------- From fingers to keys ----------

func _press(button: TouchButton) -> void:
	if button.own.is_valid():
		button.own.call()
	elif not button.stays:
		_send(button, true)
	elif _latched.has(button.get_id()):
		_latched.erase(button.get_id())
		_send(button, false)
	else:
		_latched[button.get_id()] = button
		_send(button, true)


func _send(button: TouchButton, pressed: bool) -> void:
	if button.action:
		var event := InputEventAction.new()
		event.action = button.action
		event.pressed = pressed
		Input.parse_input_event(event)
	else:
		_send_key(button.key, pressed)


func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _tap_key(key: Key) -> void:
	_send_key(key, true)
	_send_key(key, false)


## The stick presses the walking actions, but only partly if you push it partly.
func _push_stick() -> void:
	var wanted := {}
	var push := stick.length()
	if push > 0.0:
		# Full walking speed comes early. Beyond that there is only running.
		var way := stick / push * clampf(push / 0.75, 0.0, 1.0)
		var steers_only := _player.vehicle != null and not _player.vehicle is Helicopter
		_want(wanted, "move_left", -way.x)
		_want(wanted, "move_right", way.x)
		if not steers_only:
			_want(wanted, "move_forward", -way.y)
			_want(wanted, "move_back", way.y)
			if push > RUN_FROM and _player.vehicle == null and _player.station == null:
				wanted["run"] = 1.0
	for action: String in _pushed.keys():
		if not wanted.has(action):
			Input.action_release(action)
			_pushed.erase(action)
	for action: String in wanted:
		if _pushed.get(action, -1.0) != wanted[action]:
			Input.action_press(action, wanted[action])
			_pushed[action] = wanted[action]


func _want(wanted: Dictionary, action: String, strength: float) -> void:
	if strength > 0.05:
		wanted[action] = strength


# ---------- Where everything is ----------

## Counted from the bottom right corner, where your right thumb is.
func _lay_out() -> void:
	buttons.clear()
	_add_top_row()
	if _hud.panel.visible:
		_add_panel_buttons()
		return
	var phone_is_out := _phone != null and _phone.is_open
	if not phone_is_out:
		_add_thumb_buttons()
	_add_use_button(phone_is_out)
	_add_answers(phone_is_out)


func _add_thumb_buttons() -> void:
	if _player.vehicle is Helicopter:
		_add_round("Up", KEY_SPACE, 76, 190, 46)
		_add_round("Down", KEY_SHIFT, 76, 78, 46)
	elif _player.vehicle:
		_add_round("Gas", KEY_W, 78, 120, 56)
		_add_round("Brake", KEY_S, 198, 74, 44)
		_add_round("Hand\nbrake", KEY_SPACE, 196, 178, 34)
		_add_round("Horn", KEY_H, 64, 232, 32)
		_add_round("Light", KEY_L, 140, 254, 30)
		if _player.vehicle is Car:
			_add_round("Radio", KEY_R, 214, 262, 30)
			_add_round("Right\nturn", KEY_X, 62, 314, 30)
			_add_round("Left\nturn", KEY_Z, 138, 326, 30)
	elif _player.station:
		_add_round("Skip" if _player.station is Seat else "Go", KEY_SPACE, 86, 100, 52)
	elif _player.game:
		_add_mouse_button("Shoot" if _player.game.has_ball() else "Steal", "punch", 84, 184, 52)
		_add_mouse_button("Pass", "block", 194, 138, 42)
		_add_round("Jump", KEY_SPACE, 84, 70, 42)
	else:
		_add_round("Jump", KEY_SPACE, 76, 74, 44)
		_add_mouse_button("Throw" if _player.fighter.carried else "Punch", "punch", 82, 184, 48)
		_add_round("Drop" if _player.fighter.carried else "Grab", KEY_G, 180, 76, 36)
		_add_round("Kick", KEY_F, 186, 166, 34)
		_add_mouse_button("Block", "block", 162, 248, 34)
		_add_round("Crouch", KEY_C, 72, 282, 34).stays = true


func _add_top_row() -> void:
	var names := ["Menu", "Bag", "Phone"]
	var right := _inset.end.x - MARGIN
	if _phone and _phone.is_open:
		right -= Phone.SIZE.x + 24.0 # Next to the phone in your hand, not behind it.
	var spot := Vector2(right, _inset.position.y + MARGIN)
	for words: String in names:
		spot.x -= 72.0
		var button := _add_box(words, Rect2(spot, Vector2(72.0, 44.0)))
		spot.x -= 10.0
		match words:
			"Menu":
				button.own = func() -> void: _menu_open = not _menu_open
			"Bag":
				button.key = KEY_I
			"Phone":
				button.key = KEY_P
				button.is_golden = _phone != null and _phone.chats.any(func(chat: Phone.Chat) -> bool: return chat.unread > 0)
	if not _menu_open:
		return
	var entries := [["View", KEY_V], ["Weather", KEY_F6], ["Sound", KEY_M], ["Graphics", KEY_F4], ["Speed", KEY_F3], ["Help", KEY_F1]]
	if get_parent().has_node("Seasons"):
		entries.append(["Season", KEY_F7])
	if get_parent().has_node("WayFinder"):
		entries.append(["Doors", KEY_N])
	spot = Vector2(right - 236.0, _inset.position.y + MARGIN + 54.0)
	for i in entries.size():
		var place := spot + Vector2((i % 2) * 120.0, (i / 2) * 52.0)
		_add_box(entries[i][0], Rect2(place, Vector2(116.0, 46.0))).key = entries[i][1]


func _add_panel_buttons() -> void:
	var list := _hud.panel.get_global_rect()
	var spot := Vector2(list.position.x - 126.0, list.end.y - 52.0)
	_add_box("Close", Rect2(spot, Vector2(112.0, 52.0)), true).key = KEY_E
	if _hud.panel.has_more():
		_add_box("More", Rect2(spot - Vector2(0.0, 64.0), Vector2(112.0, 52.0))).key = KEY_TAB


## Whatever the Hud says E would do.
func _add_use_button(phone_is_out: bool) -> void:
	var lines := _hud._prompt.text.split("\n")
	var last := lines[lines.size() - 1]
	var can_use := _hud._prompt.visible and last.begins_with("E ") and not phone_is_out
	# What is above it, such as how many push-ups you did, stays as words.
	_hud._prompt.text = put_in_words("\n".join(lines.slice(0, -1)))
	_hud._prompt.visible = can_use and lines.size() > 1
	if can_use:
		var words := last.substr(1).strip_edges()
		var wide := maxf(_measure(words, 20) + 44.0, 150.0)
		_add_box(words, Rect2(_inset.get_center().x - wide / 2.0, _inset.end.y - MARGIN - 56.0, wide, 56.0), true).key = KEY_E


## What you can say, each as a button of its own.
func _add_answers(phone_is_out: bool) -> void:
	_hud._choices.visible = false
	var source := _hud._choices.text if _hud.is_asking() else _phone._answers.text if phone_is_out else ""
	var answers: Array[String] = []
	for line in source.split("\n"):
		if line.length() > 4 and line.left(4) == "%d   " % (answers.size() + 1):
			answers.append(line.substr(4))
	var right := _inset.end.x - Phone.SIZE.x - 40.0 if phone_is_out else _inset.end.x
	var middle := (_inset.position.x + right) / 2.0
	var bottom := _inset.end.y - MARGIN - 70.0
	for i in answers.size():
		var wide := clampf(_measure(answers[i], 18) + 40.0, 180.0, right - _inset.position.x - MARGIN * 2.0)
		var top := bottom - (answers.size() - i) * 54.0
		_add_box(answers[i], Rect2(middle - wide / 2.0, top, wide, 46.0)).key = (KEY_1 + i) as Key
	if phone_is_out and _phone.chats.size() > 1:
		_add_box("Next", Rect2(right - 110.0, _inset.end.y - MARGIN - 50.0, 100.0, 50.0)).key = KEY_TAB


func _add_round(words: String, key: Key, from_right: float, from_bottom: float, radius: float) -> TouchButton:
	var button := TouchButton.new()
	button.words = words
	button.key = key
	button.area = Rect2(_inset.end - Vector2(from_right, from_bottom), Vector2.ZERO).grow(radius)
	buttons.append(button)
	return button


func _add_mouse_button(words: String, action: String, from_right: float, from_bottom: float, radius: float) -> void:
	_add_round(words, KEY_NONE, from_right, from_bottom, radius).action = action


func _add_box(words: String, area: Rect2, is_golden := false) -> TouchButton:
	var button := TouchButton.new()
	button.words = words
	button.area = area
	button.is_round = false
	button.is_golden = is_golden
	buttons.append(button)
	return button


## The part of the screen without the camera hole and the round corners.
func _find_free_space() -> Rect2:
	var all := get_viewport().get_visible_rect()
	if not Handheld.is_real():
		return all
	var window := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if safe.size.x < window.x * 0.5 or safe.size.y < window.y * 0.5:
		return all
	var unit := all.size / window
	return all.intersection(Rect2(safe.position * unit, safe.size * unit))


## The Hud was made for a keyboard. This moves its words out from under your thumbs
## and takes the names of keys out of them.
func _tidy_hud() -> void:
	var gauges := _hud.gauges
	var is_driving := _player.vehicle != null and _player.vehicle.is_driven()
	# Money and speed hang at the bottom of this box.
	gauges.set_anchors_preset(Control.PRESET_TOP_LEFT)
	gauges.position = _inset.position
	gauges.size = Vector2(330.0, 210.0) if is_driving else Vector2(330.0, 76.0)
	_hud._controls.text = HELP.get(_hud._help, put_in_words(_hud.HELP.get(_hud._help, "")))
	_hud._controls.position = _inset.position + (Vector2(350.0, 76.0) if is_driving else Vector2(26.0, 84.0))
	for label: Label in [_hud._stats, _hud._ripples]:
		label.position.x = _inset.end.x - MARGIN - 262.0 - label.size.x
	_translate(_hud._news)
	_hud.panel.translate(put_in_words)
	if _phone:
		_translate(_phone._answers)
		for label: Label in _phone._toast.find_children("*", "Label", true, false):
			_translate(label)
		# A new text shows up under the top row, where no thumb is.
		_phone._toast.position = Vector2(_inset.end.x - MARGIN - _phone._toast.size.x, _inset.position.y + MARGIN + 58.0)


func _translate(label: Label) -> void:
	var words := put_in_words(label.text)
	if words != label.text:
		label.text = words


static func put_in_words(text: String) -> String:
	for pair: Array in WORDS:
		text = text.replace(pair[0], pair[1])
	return text


# ---------- The look ----------

func _draw_all() -> void:
	_draw_stick()
	for button in buttons:
		var is_down := _is_down(button)
		var back := Color(GOLD, 0.92) if button.is_golden else Color(1, 1, 1, 0.45) if is_down else DARK
		var ink := Color(0.10, 0.08, 0.05) if button.is_golden else Color.WHITE
		if button.is_golden and is_down:
			back = Color.WHITE
		if button.is_round:
			var middle := button.area.get_center()
			_canvas.draw_circle(middle, button.area.size.x / 2.0, back, true, -1.0, true)
			_canvas.draw_arc(middle, button.area.size.x / 2.0, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 2.0, true)
		else:
			var box := StyleBoxFlat.new()
			box.bg_color = back if button.is_golden or is_down else Color(DARK, 0.72)
			box.set_corner_radius_all(14)
			_canvas.draw_style_box(box, button.area)
		_write(button, ink)


func _draw_stick() -> void:
	if _hud.panel.visible or (_phone and _phone.is_open):
		return
	var middle := Vector2(_inset.position.x + 140.0, _inset.end.y - 130.0)
	var strength := 0.5
	for finger: Finger in _fingers.values():
		if finger.job == Job.STICK:
			middle = finger.start
			strength = 1.0
	var is_running := _pushed.has("run")
	_canvas.draw_circle(middle, STICK_SIZE, Color(DARK, 0.34 * strength), true, -1.0, true)
	_canvas.draw_arc(middle, STICK_SIZE, 0.0, TAU, 64, Color(GOLD if is_running else LIGHT, 0.8 * strength), 3.0, true)
	_canvas.draw_circle(middle + stick * STICK_SIZE, 30.0, Color(GOLD if is_running else LIGHT, 0.75 * strength), true, -1.0, true)


func _write(button: TouchButton, ink: Color) -> void:
	var font := _canvas.get_theme_default_font()
	var lines := button.words.split("\n")
	var room := button.area.size.x * (0.84 if button.is_round else 1.0) - (0.0 if button.is_round else 16.0)
	var font_size := 17 if button.is_round else 20 if button.is_golden else 18
	for line in lines:
		while font_size > 11 and _measure(line, font_size) > room:
			font_size -= 1
	var middle := button.area.get_center()
	var tall := font_size * 1.1
	for i in lines.size():
		var spot := Vector2(middle.x - _measure(lines[i], font_size) / 2.0, middle.y + font_size * 0.35 + (i - (lines.size() - 1) / 2.0) * tall)
		_canvas.draw_string(font, spot, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


func _measure(words: String, font_size: int) -> float:
	return _canvas.get_theme_default_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
