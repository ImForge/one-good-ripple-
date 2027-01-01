class_name Graphics
extends Node
## Graphics quality. F4 switches between low, medium and high, and the choice is
## remembered for next time.

signal changed(level_name: String)

const NAMES: Array[String] = ["low", "medium", "high"]
const SAVE_FILE := "user://graphics.cfg"
## On a phone the sun's shadows end closer to you. light_load.gd does the rest.
const PHONE_SHADOWS: Array[float] = [28.0, 45.0, 70.0]

@export var world: WorldEnvironment
@export var sun: DirectionalLight3D

var level := 1


func _ready() -> void:
	add_to_group("graphics")
	var config := ConfigFile.new()
	level = 0 if Handheld.is_on() else 1
	if config.load(SAVE_FILE) == OK:
		level = clampi(config.get_value("graphics", "level", level), 0, 2)
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("change_quality"):
		set_level((level + 1) % NAMES.size())


func set_level(new_level: int) -> void:
	level = new_level
	_apply()
	var config := ConfigFile.new()
	config.set_value("graphics", "level", level)
	config.save(SAVE_FILE)
	changed.emit(NAMES[level])


func _apply() -> void:
	var environment := world.environment
	var view := get_viewport()
	# Soft shade in corners and under things.
	environment.ssao_enabled = level >= 1
	# Light that bounces off nearby things: a red wall tints the sidewalk next to it.
	environment.ssil_enabled = level == 2
	environment.volumetric_fog_enabled = level == 2
	environment.glow_enabled = level >= 1
	sun.directional_shadow_max_distance = [45.0, 110.0, 170.0][level]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	if not Handheld.is_on():
		view.scaling_3d_scale = [0.75, 1.0, 1.0][level]
	if Handheld.is_on():
		environment.ssao_enabled = false
		environment.glow_enabled = level == 2
		sun.directional_shadow_max_distance = PHONE_SHADOWS[level]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if level == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][level]
