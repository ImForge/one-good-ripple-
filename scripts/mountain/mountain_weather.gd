class_name MountainWeather
extends Weather
## The weather on the pass: clear, light snow, or a blizzard. It takes the place of the
## city's Weather node, so the sky, the lights and the cars' grip follow it by themselves.
##
## The blizzard is made of GPU particles: the graphics card moves every flake on its own.

const PASS_KINDS := {
	"clear": {clouds = 0.36, gloom = 0.0, falling = 0.0, fog = 0.10, wind = 0.6, seconds = 150.0, news = "The sky clears over Ripple Pass."},
	"snow": {clouds = 0.80, gloom = 0.45, falling = 0.35, fog = 0.26, wind = 1.0, seconds = 90.0, news = "It begins to snow."},
	"blizzard": {clouds = 0.98, gloom = 0.88, falling = 1.0, fog = 0.66, wind = 3.0, seconds = 100.0, news = "A blizzard! Turn your lights on and slow down."},
}
const PASS_VALUES: Array[String] = ["clouds", "gloom", "falling", "fog", "wind"]
const ORDER: Array[String] = ["clear", "snow", "blizzard", "snow"]

## How many flakes, for low, medium and high graphics.
@export var flake_amounts: Array[int] = [2600, 6000, 11000]

var falling := 0.0             ## How much snow is in the air, from 0 to 1.
var fresh := 0.15              ## How much new snow lies on everything.

var _step := 0
var _storm: GPUParticles3D
var _wind_material: ShaderMaterial
var _streak: ShaderMaterial
var _howl: AudioStreamPlayer


func _ready() -> void:
	add_to_group(GROUP)
	_player = get_parent().get_node("Player")
	_graphics = get_parent().get_node("Graphics")
	_make_storm()
	_howl = _add_sound("wind")
	_graphics.changed.connect(func(_name: String) -> void: _storm.amount = _get_amount())
	set_kind("clear", true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F6:
		_step += 1
		set_kind(ORDER[_step % ORDER.size()])
		_speed = 0.22


## "at_once" skips the slow change.
func set_kind(new_kind: String, at_once := false) -> void:
	kind = new_kind
	_left = PASS_KINDS[kind].seconds
	_speed = 0.06
	if at_once:
		for value in PASS_VALUES:
			set(value, PASS_KINDS[kind][value])
		fresh = 0.15 + falling * 0.85
		_show_pass()
	else:
		var hud := Hud.find(self)
		if hud:
			hud.announce(PASS_KINDS[kind].news)
	changed.emit(kind)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_step += 1
		set_kind(ORDER[_step % ORDER.size()])
	for value in PASS_VALUES:
		set(value, move_toward(get(value), PASS_KINDS[kind][value], _speed * delta * (3.0 if value == "wind" else 1.0)))
	# It piles up while it snows, and the wind and the sun slowly take it away again.
	fresh = move_toward(fresh, 0.15 + falling * 0.85, delta * (0.03 if falling > 0.1 else 0.008))
	drift += Vector2(0.0026, 0.0011) * (0.6 + wind) * delta
	_show_pass()


func _show_pass() -> void:
	# "wet" makes the city's streets shine. Here it only tells the tires how slippery it is.
	wet = clampf(0.25 + falling * 0.75, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("wind", wind)
	MountainLook.set_fresh(fresh)
	var is_snowing := falling > 0.01
	_storm.visible = is_snowing
	_storm.emitting = is_snowing
	_set_volume(_howl, clampf(0.12 + falling * 0.88, 0.0, 1.0), -7.0)
	var camera := get_viewport().get_camera_3d()
	if not is_snowing or camera == null:
		return
	_storm.amount_ratio = clampf(falling, 0.05, 1.0)
	_storm.global_position = camera.global_position
	var gale := Vector3(3.2, -1.3, 1.7) * (0.25 + wind * 0.95)
	gale.y = -1.5 - wind * 0.5
	# What you see is the wind and your own speed together.
	var own := _player.vehicle.linear_velocity if _player.vehicle else Vector3.ZERO
	_wind_material.set_shader_parameter("eye", camera.global_position - camera.global_basis.z * 7.0)
	_wind_material.set_shader_parameter("gale", gale)
	_wind_material.set_shader_parameter("swirl", 0.5 + wind * 0.5)
	_streak.set_shader_parameter("gale", gale - own)
	var bright := lerpf(0.95, 0.16, DayTime.get_night(self))
	_streak.set_shader_parameter("light", Color(bright * 0.95, bright * 0.97, bright))


func _get_amount() -> int:
	return flake_amounts[_graphics.level] if not MountainLook.is_phone() else [900, 1600, 2600][_graphics.level]


func _make_storm() -> void:
	_wind_material = ShaderMaterial.new()
	_wind_material.shader = preload("res://shaders/mountain/blizzard_wind.gdshader")
	_streak = ShaderMaterial.new()
	_streak.shader = preload("res://shaders/mountain/flake_streak.gdshader")
	if MountainLook.is_phone():
		_streak.set_shader_parameter("size", 0.032) # Fewer, so a bit bigger.
	_storm = GPUParticles3D.new()
	_storm.name = "Storm"
	_storm.amount = _get_amount()
	_storm.lifetime = 60.0
	_storm.explosiveness = 1.0
	_storm.local_coords = false
	_storm.fixed_fps = 0
	_storm.interpolate = false
	_storm.process_material = _wind_material
	_storm.draw_pass_1 = QuadMesh.new()
	(_storm.draw_pass_1 as QuadMesh).size = Vector2.ONE * 2.0
	_storm.material_override = _streak
	_storm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_storm.visibility_aabb = AABB(Vector3.ONE * -30.0, Vector3.ONE * 60.0)
	_storm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_storm.emitting = false
	add_child(_storm)
