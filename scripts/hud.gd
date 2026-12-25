extends CanvasLayer
## Everything drawn on top of the game: the help text, the "E: Open door" prompt,
## and the speed counter.

@onready var _controls: Label = $Controls
@onready var _stats: Label = $Stats
@onready var _prompt: Label = $Prompt


func _ready() -> void:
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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_stats"):
		_stats.visible = not _stats.visible
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_F1:
		_controls.modulate.a = 0.0 if _controls.modulate.a > 0.5 else 1.0


func _process(_delta: float) -> void:
	if _stats.visible:
		_stats.text = "%d frames per second" % Engine.get_frames_per_second()
	var player := get_tree().get_first_node_in_group("player")
	# Untyped, because the thing may have just disappeared from the world.
	var target: Variant = player.get_node("Interactor").target if player else null
	_prompt.visible = is_instance_valid(target)
	if player and player.station:
		_prompt.text = "%s\nE   Stop" % player.station.get_status()
		return
	if _prompt.visible:
		_prompt.text = "E   %s" % target.get_prompt()


func _on_quality_changed(level_name: String) -> void:
	_stats.visible = true
	_stats.text = "Graphics: %s" % level_name
