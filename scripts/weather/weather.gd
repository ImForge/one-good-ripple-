class_name Weather
extends Node3D
## Sunshine, clouds, rain, storms and fog. Every few minutes the weather slowly turns
## into another kind, and everything follows: the sky and the light (day_time.gd), wet
## streets, slippery roads, umbrellas, and what people talk about.
##
## F6 calls the next kind of weather right away.

signal changed(kind: String)

const GROUP := "weather"
## clouds: how much of the sky they cover. gloom: how gray it all is. likely: how
## often it comes. next: what it may turn into.
const KINDS := {
	"sunny": {clouds = 0.34, gloom = 0.0, rain = 0.0, fog = 0.0, wind = 0.5, likely = 4.0, news = "The sun comes out."},
	"cloudy": {clouds = 0.74, gloom = 0.55, rain = 0.0, fog = 0.06, wind = 1.0, likely = 3.0, news = "Clouds are moving in."},
	"rain": {clouds = 0.92, gloom = 0.82, rain = 0.62, fog = 0.16, wind = 1.4, likely = 2.0, news = "It starts to rain."},
	"storm": {clouds = 0.99, gloom = 1.0, rain = 1.0, fog = 0.24, wind = 3.0, likely = 0.7, news = "A storm rolls in over the city."},
	"fog": {clouds = 0.80, gloom = 0.75, rain = 0.0, fog = 1.0, wind = 0.2, likely = 1.2, news = "Fog settles between the buildings."},
}
const VALUES: Array[String] = ["clouds", "gloom", "rain", "fog", "wind"]
const TURNS_IN := 28.0         ## Seconds to blend from one kind to the next.
const DRIES_IN := 150.0        ## Seconds until wet streets are dry again.
const AREA := 26.0             ## It only rains in a box this wide around you.
const ROOF_STEP := 7.0         ## Looks for roofs again after moving this far.

## The shortest and longest time one kind of weather stays, in seconds.
@export var stays := Vector2(240.0, 520.0)
## How many drops, for low, medium and high graphics.
@export var drops: Array[int] = [900, 2200, 3600]

var kind := "sunny"
var clouds := 0.34
var gloom := 0.0
var rain := 0.0
var fog := 0.0
var wind := 0.5
var wet := 0.0
var flash := 0.0
var drift := Vector2.ZERO      ## How far the clouds have moved.

var _left := 200.0
var _speed := 1.0
var _drops: GPUParticles3D
var _roofs: GPUParticlesCollisionHeightField3D
var _rain_sound: AudioStreamPlayer
var _wind_sound: AudioStreamPlayer
var _next_bolt := 6.0
var _player: Player
var _graphics: Graphics


static func find(from: Node) -> Weather:
	return from.get_tree().get_first_node_in_group(GROUP) as Weather


static func get_rain(from: Node) -> float:
	var weather := find(from)
	return weather.rain if weather else 0.0


static func get_fog(from: Node) -> float:
	var weather := find(from)
	return weather.fog if weather else 0.0


static func get_wet(from: Node) -> float:
	var weather := find(from)
	return weather.wet if weather else 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_player = get_parent().get_node("Player")
	_graphics = get_parent().get_node("Graphics")
	_left = randf_range(stays.x, stays.y) * 0.6
	_make_rain()
	_rain_sound = _add_sound("rain")
	_wind_sound = _add_sound("wind")
	_graphics.changed.connect(func(_name: String) -> void: _drops.amount = drops[_graphics.level])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F6:
		var names: Array = KINDS.keys()
		turn_to(names[(names.find(kind) + 1) % names.size()], 5.0)


## Starts another kind of weather. "seconds" 0 changes it at once.
func turn_to(new_kind: String, seconds := TURNS_IN) -> void:
	kind = new_kind
	_left = randf_range(stays.x, stays.y)
	_speed = 1.0 / maxf(seconds, 0.001)
	if seconds <= 0.0:
		for value in VALUES:
			set(value, KINDS[kind][value])
		wet = 1.0 if rain > 0.0 else 0.0
		_show()
	var hud := Hud.find(self)
	if hud and seconds > 0.0:
		hud.announce(KINDS[kind].news)
	changed.emit(kind)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		turn_to(_choose())
	var goal: Dictionary = KINDS[kind]
	for value in VALUES:
		# Rain only falls once the clouds are there.
		var wanted: float = goal[value] if value != "rain" or clouds > 0.8 else 0.0
		set(value, move_toward(get(value), wanted, _speed * delta * maxf(absf(wanted - get(value)) * 0.4, 0.55)))
	wet = move_toward(wet, 1.0 if rain > 0.05 else 0.0, delta * (rain / 14.0 if rain > 0.05 else 1.0 / DRIES_IN))
	drift += Vector2(0.0026, 0.0011) * (0.6 + wind) * delta
	_flash(delta)
	_show()


func _choose() -> String:
	var total := 0.0
	var names: Array[String] = []
	var chances: Array[float] = []
	for name_of: String in KINDS:
		# Rain and storms come out of clouds, not out of a blue sky.
		if name_of == kind or (kind == "sunny" and name_of in ["rain", "storm"]) or (kind == "fog" and name_of == "storm"):
			continue
		total += KINDS[name_of].likely
		names.append(name_of)
		chances.append(total)
	return names[chances.bsearch(randf() * total)]


func _show() -> void:
	RenderingServer.global_shader_parameter_set("wet", wet)
	RenderingServer.global_shader_parameter_set("rain", rain)
	RenderingServer.global_shader_parameter_set("wind", wind)
	var camera := get_viewport().get_camera_3d()
	var is_raining := rain > 0.02
	_drops.emitting = is_raining
	_drops.visible = is_raining
	_roofs.visible = is_raining
	if is_raining and camera:
		_drops.amount_ratio = clampf(rain, 0.05, 1.0)
		var ahead := -camera.global_basis.z * AREA * 0.22
		_drops.global_position = camera.global_position + Vector3(ahead.x, 9.0, ahead.z)
		(_drops.material_override as ShaderMaterial).set_shader_parameter("clear_radius", 2.6 if _player.vehicle else 1.3)
		# A new look at all the roofs costs time, so only now and then.
		if _roofs.global_position.distance_to(camera.global_position) > ROOF_STEP:
			_roofs.global_position = camera.global_position.snapped(Vector3.ONE * 2.0)
	_set_volume(_rain_sound, rain, -7.0)
	_set_volume(_wind_sound, clampf((wind - 0.6) / 2.4, 0.0, 1.0), -9.0)


## Lightning, and the thunder that follows it.
func _flash(delta: float) -> void:
	flash = move_toward(flash, 0.0, delta * 3.2)
	if kind != "storm" or rain < 0.6:
		return
	_next_bolt -= delta
	if _next_bolt > 0.0:
		return
	_next_bolt = randf_range(7.0, 24.0)
	flash = 1.0
	get_tree().create_timer(0.16).timeout.connect(func() -> void: flash = 0.8)
	var distance := randf_range(0.4, 2.8)
	get_tree().create_timer(distance).timeout.connect(func() -> void:
		Sounds.play("thunder", self, _player.global_position + Vector3(randf_range(-30, 30), 40.0, randf_range(-30, 30)), 8.0 - distance * 3.0, 400.0, randf_range(0.8, 1.05)))


func _make_rain() -> void:
	_drops = GPUParticles3D.new()
	_drops.name = "Drops"
	_drops.amount = drops[_graphics.level]
	_drops.lifetime = 1.15
	_drops.preprocess = 1.0
	_drops.local_coords = false
	_drops.fixed_fps = 0
	_drops.interpolate = false
	_drops.collision_base_size = 0.02
	_drops.visibility_aabb = AABB(Vector3(-AREA, -30.0, -AREA), Vector3(AREA * 2.0, 40.0, AREA * 2.0))
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	_drops.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(AREA / 2.0, 2.0, AREA / 2.0)
	fall.direction = Vector3(0.10, -1.0, 0.04)
	fall.spread = 1.5
	fall.initial_velocity_min = 13.0
	fall.initial_velocity_max = 16.0
	fall.gravity = Vector3(0.0, -3.0, 0.0)
	fall.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_drops.process_material = fall
	var streak := QuadMesh.new()
	streak.size = Vector2(0.017, 0.62)
	_drops.draw_pass_1 = streak
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/rain.gdshader")
	_drops.material_override = look
	_drops.emitting = false
	add_child(_drops)

	_roofs = GPUParticlesCollisionHeightField3D.new()
	_roofs.name = "Roofs"
	_roofs.size = Vector3(AREA + ROOF_STEP * 3.0, 60.0, AREA + ROOF_STEP * 3.0)
	_roofs.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256
	_roofs.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	_roofs.position = Vector3(0.0, -500.0, 0.0)
	_roofs.visible = false
	add_child(_roofs)


func _add_sound(what: String) -> AudioStreamPlayer:
	var speaker := AudioStreamPlayer.new()
	speaker.stream = Sounds.get_loop(what)
	speaker.bus = &"Outdoors" # Walls muffle it.
	speaker.volume_db = -60.0
	add_child(speaker)
	return speaker


func _set_volume(speaker: AudioStreamPlayer, share: float, loudest: float) -> void:
	if share < 0.01:
		speaker.stop()
		return
	if not speaker.playing:
		speaker.play()
	speaker.volume_db = loudest + linear_to_db(sqrt(share))
