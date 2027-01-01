class_name Gale
extends GPUParticles3D
## The blizzard. The graphics card moves every flake by itself, with the same two shaders
## as on the mountain: blizzard_wind.gdshader keeps them in a box of air around you, and
## flake_streak.gdshader stretches each one along the way it flies.

## For low, medium and high graphics.
const AMOUNTS: Array[int] = [900, 3000, 5200]
const AMOUNTS_ON_PHONE: Array[int] = [1200, 1800, 2600]

var _air := ShaderMaterial.new()
var _streak := ShaderMaterial.new()
var _graphics: Graphics


func _ready() -> void:
	_air.shader = preload("res://shaders/mountain/blizzard_wind.gdshader")
	_streak.shader = preload("res://shaders/mountain/flake_streak.gdshader")
	_streak.set_shader_parameter("size", 0.036 if Handheld.is_on() else 0.019)
	_graphics = get_tree().get_first_node_in_group("graphics")
	if _graphics:
		_graphics.changed.connect(func(_name: String) -> void: amount = _get_amount())
	amount = _get_amount()
	lifetime = 60.0
	explosiveness = 1.0
	local_coords = false
	fixed_fps = 0
	interpolate = false
	process_material = _air
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	draw_pass_1 = quad
	material_override = _streak
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(Vector3.ONE * -30.0, Vector3.ONE * 60.0)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	emitting = false
	visible = false


func _get_amount() -> int:
	return (AMOUNTS_ON_PHONE if Handheld.is_on() else AMOUNTS)[_graphics.level if _graphics else 1]


## weather.gd calls this every frame.
func blow(is_on: bool, camera: Camera3D, wind: float, snow: float, is_driving: bool) -> void:
	visible = is_on and camera != null
	if emitting != visible:
		emitting = visible
	if not visible:
		return
	amount_ratio = clampf(snow, 0.1, 1.0)
	global_position = camera.global_position
	var gust := 0.8 + 0.35 * sin(Time.get_ticks_msec() * 0.0007)
	var gale := Vector3(0.9, 0.0, 0.5).normalized() * wind * 3.0 * gust + Vector3.DOWN * 2.2
	_air.set_shader_parameter("eye", camera.global_position - camera.global_basis.z * (8.0 if is_driving else 5.0))
	_air.set_shader_parameter("gale", gale)
	_air.set_shader_parameter("swirl", 1.2)
	_streak.set_shader_parameter("gale", gale)
	var night := DayTime.get_night(self)
	_streak.set_shader_parameter("light", Color(0.92, 0.95, 1.0).lerp(Color(0.34, 0.37, 0.46), night))
