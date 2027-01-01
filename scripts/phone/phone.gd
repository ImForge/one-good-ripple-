class_name Phone
extends CanvasLayer
## Your phone. P takes it out and puts it away, 1 to 3 answer, Tab shows the next chat.
## People text you while you play. What they say is in texts.gd.

signal received(who: String)

const GROUP := "phone"
const SIZE := Vector2(330.0, 560.0)
const THEIRS := Color(0.20, 0.21, 0.24)
const MINE := Color(0.13, 0.42, 0.86)

## Seconds until the first text, and between two later ones.
@export var first_text := 40.0
@export var text_pause := Vector2(75.0, 150.0)

## One chat with one person.
class Chat:
	var who: String
	var bubbles: Array[Dictionary] = [] ## Each {text, is_mine}.
	var coming: Array[String] = []      ## Still being typed.
	var wait := 0.0
	var replies: Array = []             ## What you can say, once they are done typing.
	var unread := 0

var chats: Array[Chat] = []             ## The newest first.
var open_chat: Chat
var is_open := false

var _player: Player
var _bag: Array[Dictionary] = []
var _next_text := 0.0
var _later: Array[Array] = []           ## Texts that follow something you did: [seconds, conversation].
var _told_pump := false
var _card: PanelContainer
var _name: Label
var _clock: Label
var _bubbles: VBoxContainer
var _scroll: ScrollContainer
var _answers: Label
var _toast: PanelContainer
var _toast_text: Label
var _toast_left := 0.0
var _slide := 0.0


## Any scene can call this when something is worth a text.
static func tell(from: Node, id: String) -> void:
	var phone := from.get_tree().get_first_node_in_group(GROUP) as Phone
	if phone:
		phone._later.append([9.0, Texts.AFTER[id]])


func _ready() -> void:
	add_to_group(GROUP)
	layer = 2
	_player = get_parent().get_node("Player")
	_next_text = first_text
	_build()


func _process(delta: float) -> void:
	_next_text -= delta
	if _next_text <= 0.0:
		_next_text = randf_range(text_pause.x, text_pause.y)
		_send_next()
	for later: Array in _later.duplicate():
		later[0] -= delta
		if later[0] <= 0.0:
			_later.erase(later)
			receive(later[1])
	if not _told_pump and _player.get_model().pump > 0.5:
		_told_pump = true
		tell(self, "pump")
	for chat in chats:
		_type(chat, delta)
	_animate(delta)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_P:
		set_open(not is_open)
	elif is_open and key.physical_keycode == KEY_TAB and not chats.is_empty():
		_show(chats[(chats.find(open_chat) + 1) % chats.size()])
	elif is_open and key.physical_keycode in [KEY_1, KEY_2, KEY_3] and not Hud.find(self).is_asking():
		answer(key.physical_keycode - KEY_1)
	else:
		return
	get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	is_open = open
	_player.get_model().rest_style = "text" if open else "idle"
	if open:
		_toast_left = 0.0
		var unread := chats.filter(func(chat: Chat) -> bool: return chat.unread > 0)
		_show(unread[0] if not unread.is_empty() else open_chat if open_chat else chats[0] if not chats.is_empty() else null)


## Starts a conversation, or goes on with one.
func receive(conversation: Dictionary) -> void:
	var chat := _get_chat(conversation.from)
	chat.replies = conversation.get("replies", [])
	chat.coming.assign(conversation.texts)
	chat.wait = 0.1
	chats.erase(chat)
	chats.push_front(chat)


## Sends your answer to the open chat.
func answer(number: int) -> void:
	if open_chat == null or not open_chat.coming.is_empty() or number >= open_chat.replies.size():
		return
	var chat := open_chat
	var reply: Dictionary = chat.replies[number]
	chat.bubbles.append({text = reply.say, is_mine = true})
	chat.replies = reply.get("replies", [])
	chat.coming.assign(reply.get("then", []))
	chat.wait = 1.3
	Sounds.play("shutter", _player, _player.global_position + Vector3.UP, -22.0, 4.0, 2.4)
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if reply.has("ripple") and life:
		life.make_ripple(reply.ripple)
	match reply.get("start", ""):
		"date":
			if life:
				life.promise("your_date")
		"gym":
			_show_way_to_gym()
		"lost_pages", "surprise_party":
			if life:
				life.promise(reply.start)
	_show(chat)


func _show_way_to_gym() -> void:
	var best: EnterableBuilding = null
	for home in (get_parent().get_node("Neighborhood") as CityBuilder).enterable:
		if home.has_gym and (best == null or home.global_position.distance_to(_player.global_position) < best.global_position.distance_to(_player.global_position)):
			best = home
	if best:
		var middle_of_hall := (best.left + best.strip_right) / 2.0
		Hud.find(self).guide("Ripple Gym", best.global_transform * Vector3(middle_of_hall, 0.0, best.depth / 2.0 + 1.0))


func _get_chat(who: String) -> Chat:
	for chat in chats:
		if chat.who == who:
			return chat
	var chat := Chat.new()
	chat.who = who
	return chat


func _send_next() -> void:
	if _bag.is_empty():
		_bag = Texts.ANY.duplicate()
		_bag.shuffle()
		if chats.is_empty():
			_bag.append(Texts.FIRST)
	receive(_bag.pop_back())


## Bubbles arrive one by one, and longer ones take longer to type.
func _type(chat: Chat, delta: float) -> void:
	if chat.coming.is_empty():
		return
	chat.wait -= delta
	if chat.wait > 0.0:
		return
	var text: String = chat.coming.pop_front()
	chat.bubbles.append({text = text, is_mine = false})
	if not chat.coming.is_empty():
		chat.wait = 0.9 + chat.coming[0].length() * 0.03
	if is_open and chat == open_chat:
		_show(chat)
	else:
		chat.unread += 1
		_toast_text.text = "%s\n%s" % [chat.who, text]
		_toast_left = 7.0
	Sounds.play("phone", _player, _player.global_position + Vector3.UP, -14.0, 6.0)
	received.emit(chat.who)


# ---------- The look ----------

func _build() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.06, 0.075, 0.97), 30, 14))
	_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_card.custom_minimum_size = SIZE
	_card.size = SIZE
	add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_card.add_child(column)
	_clock = _make_label(13)
	_clock.modulate.a = 0.6
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_clock)
	_name = _make_label(20)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_name)
	column.add_child(HSeparator.new())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	column.add_child(_scroll)
	_bubbles = VBoxContainer.new()
	_bubbles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bubbles.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bubbles.alignment = BoxContainer.ALIGNMENT_END
	_bubbles.add_theme_constant_override("separation", 6)
	_scroll.add_child(_bubbles)
	column.add_child(HSeparator.new())
	_answers = _make_label(15)
	_answers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_answers.custom_minimum_size.x = SIZE.x - 40.0
	column.add_child(_answers)

	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.06, 0.075, 0.9), 16, 12))
	_toast.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast.custom_minimum_size = Vector2(300.0, 0.0)
	add_child(_toast)
	var rows := VBoxContainer.new()
	_toast.add_child(rows)
	_toast_text = _make_label(16)
	_toast_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_text.custom_minimum_size.x = 276.0
	rows.add_child(_toast_text)
	var hint := _make_label(13)
	hint.text = "P: take out your phone"
	hint.modulate.a = 0.6
	rows.add_child(hint)
	_animate(0.0)


func _animate(delta: float) -> void:
	if is_open:
		_clock.text = DayTime.get_clock(self)
	_slide = move_toward(_slide, 1.0 if is_open else 0.0, delta * 4.0)
	var screen := get_viewport().get_visible_rect().size
	var up := smoothstep(0.0, 1.0, _slide)
	_card.visible = _slide > 0.0
	_card.position = Vector2(screen.x - SIZE.x - 28.0, screen.y - up * (SIZE.y + 28.0))
	_toast_left -= delta
	_toast.visible = _toast_left > 0.0 and not is_open
	if _toast.visible:
		_toast.modulate.a = clampf(_toast_left, 0.0, 1.0)
		_toast.reset_size()
		# It shakes for a moment, like a phone in a pocket.
		var shake := sin(_toast_left * 90.0) * 3.0 * clampf(_toast_left - 6.4, 0.0, 1.0)
		_toast.position = Vector2(screen.x - _toast.size.x - 28.0 + shake, screen.y - _toast.size.y - 28.0)


func _show(chat: Chat) -> void:
	open_chat = chat
	for old in _bubbles.get_children():
		old.queue_free()
	if chat == null:
		_name.text = "Messages"
		_answers.text = "Nobody texted you yet.\n\nP: put it away"
		return
	chat.unread = 0
	_name.text = chat.who
	for bubble in chat.bubbles:
		_bubbles.add_child(_make_bubble(bubble.text, bubble.is_mine))
	var lines: Array[String] = []
	if chat.coming.is_empty():
		for i in chat.replies.size():
			lines.append("%d   %s" % [i + 1, chat.replies[i].say])
	else:
		_bubbles.add_child(_make_bubble(". . .", false))
	var others := chats.filter(func(other: Chat) -> bool: return other != chat and other.unread > 0).size()
	lines.append("Tab: next chat%s     P: put it away" % (" (%d new)" % others if others else ""))
	_answers.text = "\n".join(lines)
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical = 100000


func _make_bubble(text: String, is_mine: bool) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END if is_mine else BoxContainer.ALIGNMENT_BEGIN
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _make_style(MINE if is_mine else THEIRS, 14, 9))
	var words := _make_label(16)
	words.text = text
	# Short texts get a small bubble, long ones wrap.
	var width := words.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	if width > 215.0:
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = 215.0
	box.add_child(words)
	row.add_child(box)
	return row


func _make_label(size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	return label


func _make_style(color: Color, corner: int, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(corner)
	style.set_content_margin_all(margin)
	return style
