class_name Hud
extends CanvasLayer
## Everything drawn on top of the game: the help text, the "E: Open door" prompt,
## where to go, what you can say, the good things you did, and the speed counter.

const GROUP := "hud"
const ARRIVED := 6.0           ## Meters. A guide disappears once you are this close.

@onready var _controls: Label = $Controls
@onready var _stats: Label = $Stats
@onready var _prompt: Label = $Prompt
@onready var _ripples: Label = $Ripples
@onready var _news: Label = $News
@onready var _choices: Label = $Choices

var _life: StreetLife
var panel := ListPanel.new()
var gauges := Gauges.new()

var _markers: Array[Label] = []
var _guide := {}
var _answered := Callable()
var _choice_count := 0
var _asked_by: Node3D          ## Walk away from them and the question is gone.
var _news_tween: Tween


static func find(from: Node) -> Hud:
	return from.get_tree().get_first_node_in_group(GROUP) as Hud


func _ready() -> void:
	add_to_group(GROUP)
	# The help fades away by itself. F1 brings it back.
	get_tree().create_timer(14.0).timeout.connect(func() -> void:
		create_tween().tween_property(_controls, "modulate:a", 0.0, 1.5))
	var graphics := get_parent().get_node_or_null("Graphics") as Graphics
	if graphics:
		graphics.changed.connect(_on_quality_changed)
	var sounds := get_parent().get_node_or_null("StreetSounds") as StreetSounds
	if sounds:
		sounds.muted_changed.connect(func(is_muted: bool) -> void:
			_stats.visible = true
			_stats.text = "Sound: %s" % ("off" if is_muted else "on"))
	add_child(gauges)
	add_child(panel)
	var player := get_parent().get_node_or_null("Player") as Player
	if player:
		player.ready.connect(gauges.watch.bind(player)) if not player.is_node_ready() else gauges.watch(player)
	_life = get_parent().get_node_or_null("StreetLife") as StreetLife
	if _life:
		_life.ripple_made.connect(_on_ripple_made)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_stats"):
		_stats.visible = not _stats.visible
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F1:
			_controls.modulate.a = 0.0 if _controls.modulate.a > 0.5 else 1.0
		elif is_asking() and event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + _choice_count:
			choose(event.physical_keycode - KEY_1)


func _process(_delta: float) -> void:
	if _stats.visible:
		_stats.text = "%d frames per second" % Engine.get_frames_per_second()
	var player := get_tree().get_first_node_in_group("player") as Player
	_show_goals(player)
	if is_asking() and player and _asked_by != null:
		if not is_instance_valid(_asked_by) or player.vehicle or _asked_by.global_position.distance_to(player.global_position) > Conversation.TOO_FAR:
			stop_asking()
	# Untyped, because the thing may have just disappeared from the world.
	var target: Variant = player.get_node("Interactor").target if player else null
	_prompt.visible = is_instance_valid(target)
	if player and player.station:
		_prompt.text = "%s\nE   %s" % [player.station.get_status(), player.station.get_leave_prompt()]
	elif _prompt.visible:
		_prompt.text = "E   %s" % target.get_prompt()


## Lets you choose what to say with the number keys. "answered" gets 0, 1, 2 and so on.
## With "who", the question disappears when you walk away from them.
func ask(options: Array[String], answered: Callable, who: Node3D = null) -> void:
	_answered = answered
	_asked_by = who
	_choice_count = options.size()
	var lines: Array[String] = []
	for i in options.size():
		lines.append("%d   %s" % [i + 1, options[i]])
	_choices.text = "\n".join(lines)
	_choices.visible = true


func is_asking() -> bool:
	return _answered.is_valid()


func is_asking_about(who: Node3D) -> bool:
	return is_asking() and _asked_by == who


func choose(number: int) -> void:
	var answered := _answered
	stop_asking()
	answered.call(number)


func stop_asking() -> void:
	_answered = Callable()
	_asked_by = null
	_choices.visible = false


## Shows the way to a place until you get there.
func guide(text: String, spot: Vector3) -> void:
	_guide = {text = text, spot = spot}


## A line at the top of the screen for a few seconds.
func announce(text: String) -> void:
	_news.text = text
	if _news_tween:
		_news_tween.kill()
	_news_tween = create_tween()
	_news_tween.tween_property(_news, "modulate:a", 1.0, 0.4)
	_news_tween.tween_interval(3.5)
	_news_tween.tween_property(_news, "modulate:a", 0.0, 1.2)


func _on_ripple_made(why: String) -> void:
	announce(why)
	_ripples.text = "Ripples   %d" % _life.ripples


## Words that float over the place you should go. Off screen, they wait at the edge.
func _show_goals(player: Player) -> void:
	var goals: Array[Dictionary] = []
	if _life:
		for act in _life.acts:
			var goal := act.get_goal()
			if not goal.is_empty():
				goals.append(goal)
	if player and not _guide.is_empty():
		if player.global_position.distance_to(_guide.spot) < ARRIVED:
			_guide = {}
		else:
			goals.append(_guide)
	while _markers.size() < goals.size():
		var marker := _prompt.duplicate() as Label
		marker.set_anchors_preset(Control.PRESET_TOP_LEFT)
		marker.add_theme_font_size_override("font_size", 18)
		add_child(marker)
		_markers.append(marker)
	var hints := 0
	for i in _markers.size():
		var marker := _markers[i]
		marker.visible = i < goals.size()
		if not marker.visible:
			continue
		var screen := get_viewport().get_visible_rect().size
		var spot: Vector3 = goals[i].spot
		if not spot.is_finite():
			# A hint without a place, below the top of the screen.
			marker.text = goals[i].text
			marker.reset_size()
			marker.position = Vector2((screen.x - marker.size.x) / 2.0, 74.0 + hints * 26.0)
			hints += 1
			continue
		marker.text = "%s\n%d m" % [goals[i].text, player.global_position.distance_to(spot)]
		marker.reset_size()
		marker.position = _place_on_screen(spot + Vector3.UP * 2.4, screen, marker.size)


func _place_on_screen(spot: Vector3, screen: Vector2, size: Vector2) -> Vector2:
	var camera := get_viewport().get_camera_3d()
	var point := camera.unproject_position(spot)
	if camera.is_position_behind(spot):
		# Behind you, the picture is upside down. Push it to the side you should turn to.
		point.x = 0.0 if camera.to_local(spot).x < 0.0 else screen.x
		point.y = screen.y * 0.45
	point -= Vector2(size.x / 2.0, size.y)
	return point.clamp(Vector2(24.0, 60.0), screen - size - Vector2(24.0, 190.0))


func _on_quality_changed(level_name: String) -> void:
	_stats.visible = true
	_stats.text = "Graphics: %s" % level_name
