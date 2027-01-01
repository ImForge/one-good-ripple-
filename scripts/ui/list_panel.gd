class_name ListPanel
extends PanelContainer
## A list on the right of the screen: what a shop sells, or what is in your pockets.
## The number keys choose, Tab shows the next page, and E closes it.

const PAGE := 8

var _title := Label.new()
var _list := Label.new()
var _prices := Label.new()
var _help := Label.new()
var _lines: Array[Array] = []
var _page := 0
var _near: Node3D
var _choose: Callable
var _opened_at := 0


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 40)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.06, 0.07, 0.08, 0.86)
	back.set_corner_radius_all(10)
	back.set_content_margin_all(22.0)
	back.border_color = Color(1.0, 0.86, 0.56, 0.7)
	back.border_width_left = 3
	add_theme_stylebox_override("panel", back)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	add_child(rows)
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
	rows.add_child(_title)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	for label: Label in [_list, _prices]:
		label.add_theme_font_size_override("font_size", 19)
		label.add_theme_constant_override("line_spacing", 7)
		columns.add_child(label)
	_prices.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rows.add_child(columns)
	_help.add_theme_font_size_override("font_size", 15)
	_help.modulate = Color(1, 1, 1, 0.6)
	rows.add_child(_help)


## Each line is [id, words, price]. "near" closes the list when you walk away from it.
func open(title: String, lines: Array[Array], help: String, near: Node3D, choose: Callable) -> void:
	if _title.text != title:
		_page = 0
	_title.text = title
	_lines = lines
	_help.text = help
	_near = near
	_choose = choose
	_page = mini(_page, maxi(0, (lines.size() - 1) / PAGE))
	if not visible:
		_opened_at = Engine.get_process_frames()
	visible = true
	_show()


func close() -> void:
	visible = false


## Rows far enough apart for a finger.
func make_room_for_fingers() -> void:
	for label: Label in [_list, _prices]:
		label.add_theme_constant_override("line_spacing", 19)


## Which row of the page is at this spot of the screen, from 0, or -1.
func get_row_at(spot: Vector2) -> int:
	var area := _list.get_global_rect()
	var rows := _list.get_line_count()
	var row := floori((spot.y - area.position.y) / area.size.y * rows)
	return row if row >= 0 and row < rows else -1


func has_more() -> bool:
	return _lines.size() > PAGE


## "change" gets the help at the bottom and returns what to show instead.
func translate(change: Callable) -> void:
	_help.text = change.call(_help.text)


func _show() -> void:
	var words: Array[String] = []
	var prices: Array[String] = []
	for i in PAGE:
		var number := _page * PAGE + i
		if number < _lines.size():
			words.append("%d   %s" % [i + 1, _lines[number][1]])
			prices.append(_lines[number][2])
	_list.text = "\n".join(words)
	_prices.text = "\n".join(prices)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 40)


func _process(_delta: float) -> void:
	if visible and _near and (not is_instance_valid(_near) or \
			(get_tree().get_first_node_in_group("player") as Player).global_position.distance_to(_near.global_position) > 4.0):
		close()


## Before anything else in the game sees the key.
func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).physical_keycode
	if key >= KEY_1 and key < KEY_1 + PAGE:
		var number := _page * PAGE + key - KEY_1
		if number < _lines.size():
			_choose.call(_lines[number][0])
	elif key == KEY_TAB:
		_page = (_page + 1) % maxi(1, ceili(_lines.size() / float(PAGE)))
		_show()
	elif key == KEY_E and Engine.get_process_frames() > _opened_at + 2:
		close()
	else:
		return
	get_viewport().set_input_as_handled()
