class_name Trip
## Takes you from the city to Ripple Pass and back. They are two separate scenes, so a
## phone only ever has to hold one of them. What you carry comes along.

const CITY := "res://scenes/city.tscn"
const PASS := "res://scenes/mountain.tscn"

static var _carried := {}
static var _is_going := false


static func go(player: Player, scene: String) -> void:
	if _is_going:
		return
	_is_going = true
	var tree := player.get_tree()
	var day := DayTime.find(player)
	var life := tree.get_first_node_in_group("street_life") as StreetLife
	_carried = {
		to = scene, cash = player.wallet.cash, items = player.wallet.items.duplicate(),
		health = player.fighter.health, hour = day.hour if day else 10.5,
		ripples = life.ripples if life else _carried.get("ripples", 0),
	}
	var curtain := _make_curtain("On the way to Ripple Pass..." if scene == PASS else "On the way back to the city...")
	tree.root.add_child(curtain)
	# The words must be on the screen before everything stops to load.
	for i in 3:
		await tree.process_frame
	tree.change_scene_to_file(scene)
	for i in 12:
		await tree.process_frame
	curtain.queue_free()
	_is_going = false


## True once, when you have just arrived in this scene from the other one.
static func arrive(player: Player, scene: String) -> bool:
	if _carried.get("to", "") != scene:
		return false
	_carried.to = ""
	player.wallet.cash = _carried.cash
	player.wallet.items = _carried.items
	player.fighter.health = _carried.health
	player.wallet.changed.emit(0.0)
	var day := DayTime.find(player)
	if day:
		day.set_hour(_carried.hour)
	var life := player.get_tree().get_first_node_in_group("street_life") as StreetLife
	if life:
		life.ripples = _carried.ripples
	return true


static func _make_curtain(words: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.07, 0.10)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dark)
	var text := Label.new()
	text.text = words
	text.add_theme_font_size_override("font_size", 30)
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(text)
	return layer
