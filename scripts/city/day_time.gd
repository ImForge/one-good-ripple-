class_name DayTime
extends Node3D
## The time of day. It moves the sun and the moon, colors the sky, switches the
## street lamps on, and tells everyone else how late it is.
##
## One day takes 48 real minutes. On a bench, holding Space makes it fly by.

const GROUP := "day_time"
const SUNRISE := 6.0
const SUNSET := 19.5
const STEP := 0.5              ## Seconds between changes. Every change redraws the sky's light.
const HURRY := 90.0
const LAMPS_SHINE := 120.0     ## Street lamps farther away than this only glow.

@export var hour := 10.5
@export var minutes_per_day := 48.0
## How many street lamps really shine, for low, medium and high graphics.
@export var lamp_amounts: Array[int] = [8, 16, 26]

## What each time looks like. Everything in between is blended.
const LOOKS: Array[Dictionary] = [
	{hour = 0.0, top = Color(0.012, 0.020, 0.055), horizon = Color(0.060, 0.068, 0.120), cloud = Color(0.075, 0.080, 0.125), shade = Color(0.035, 0.040, 0.075), ambient = Color(0.50, 0.55, 0.72), energy = 0.42, night = 1.0},
	{hour = 5.0, top = Color(0.020, 0.035, 0.090), horizon = Color(0.120, 0.110, 0.180), cloud = Color(0.12, 0.11, 0.17), shade = Color(0.05, 0.05, 0.10), ambient = Color(0.50, 0.54, 0.70), energy = 0.45, night = 1.0},
	{hour = 6.3, top = Color(0.14, 0.24, 0.50), horizon = Color(0.98, 0.62, 0.42), cloud = Color(1.0, 0.66, 0.50), shade = Color(0.42, 0.36, 0.50), ambient = Color(0.72, 0.66, 0.74), energy = 0.72, night = 0.35},
	{hour = 8.0, top = Color(0.17, 0.37, 0.70), horizon = Color(0.78, 0.80, 0.84), cloud = Color(1.0, 0.95, 0.88), shade = Color(0.62, 0.66, 0.75), ambient = Color(0.86, 0.84, 0.84), energy = 0.95, night = 0.0},
	{hour = 10.5, top = Color(0.16, 0.36, 0.70), horizon = Color(0.68, 0.79, 0.89), cloud = Color(1.0, 0.98, 0.95), shade = Color(0.62, 0.67, 0.75), ambient = Color(0.86, 0.85, 0.84), energy = 1.0, night = 0.0},
	{hour = 16.5, top = Color(0.16, 0.35, 0.68), horizon = Color(0.74, 0.79, 0.84), cloud = Color(1.0, 0.96, 0.90), shade = Color(0.62, 0.65, 0.72), ambient = Color(0.86, 0.84, 0.82), energy = 0.95, night = 0.0},
	{hour = 18.7, top = Color(0.15, 0.24, 0.50), horizon = Color(0.95, 0.66, 0.48), cloud = Color(1.0, 0.62, 0.42), shade = Color(0.44, 0.34, 0.46), ambient = Color(0.80, 0.73, 0.72), energy = 0.76, night = 0.25},
	{hour = 19.8, top = Color(0.055, 0.085, 0.22), horizon = Color(0.46, 0.26, 0.32), cloud = Color(0.38, 0.24, 0.32), shade = Color(0.14, 0.12, 0.22), ambient = Color(0.48, 0.46, 0.68), energy = 0.55, night = 0.85},
	{hour = 21.0, top = Color(0.014, 0.024, 0.065), horizon = Color(0.080, 0.080, 0.140), cloud = Color(0.085, 0.085, 0.135), shade = Color(0.04, 0.04, 0.08), ambient = Color(0.52, 0.55, 0.71), energy = 0.46, night = 1.0},
	{hour = 24.0, top = Color(0.012, 0.020, 0.055), horizon = Color(0.060, 0.068, 0.120), cloud = Color(0.075, 0.080, 0.125), shade = Color(0.035, 0.040, 0.075), ambient = Color(0.50, 0.55, 0.72), energy = 0.42, night = 1.0},
]

## 0 by day and 1 at night.
var night := 0.0
var hurry := false

var _sun: DirectionalLight3D
var _environment: Environment
var _sky: ShaderMaterial
var _graphics: Graphics
var _player: Player
var _wait := 0.0
var _weather: Weather
var _lamps := PackedVector3Array() ## The light bulbs of every street lamp.
var _lights: Array[SpotLight3D] = []
var _sights: Array[SpotLight3D] = [] ## Lights on the arch and in the fountain.
var _lamps_near := Nearby.new()
var _out := {}                 ## The numbers of lamps that somebody drove over.
var _light_of := {}            ## Which light shines at which lamp.


static func find(from: Node) -> DayTime:
	return from.get_tree().get_first_node_in_group(GROUP) as DayTime


static func get_night(from: Node) -> float:
	var day := find(from)
	return day.night if day else 0.0


## Dark or gray enough to drive with the lights on.
static func is_dim(from: Node) -> bool:
	return get_night(from) > 0.3 or Weather.get_rain(from) > 0.2 or Weather.get_fog(from) > 0.5


## 1 in the afternoon and little at four in the morning. Even New York naps.
static func get_busyness(from: Node) -> float:
	var day := find(from)
	if day == null:
		return 1.0
	var hours_from_four := absf(wrapf(day.hour - 4.0, -12.0, 12.0))
	return lerpf(0.22, 1.0, smoothstep(0.5, 5.0, hours_from_four))


## Like "7:05 PM".
static func get_clock(from: Node) -> String:
	var day := find(from)
	if day == null:
		return ""
	var minutes := int(day.hour * 60.0)
	var hours := minutes / 60 % 24
	return "%d:%02d %s" % [(hours + 11) % 12 + 1, minutes % 60, "AM" if hours < 12 else "PM"]


func _ready() -> void:
	add_to_group(GROUP)
	var city := get_parent()
	_sun = city.get_node("Sun")
	_environment = (city.get_node("WorldEnvironment") as WorldEnvironment).environment
	_sky = _environment.sky.sky_material
	# The light from the sky is redrawn over several frames instead of all at once.
	_environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_graphics = city.get_node("Graphics")
	_player = city.get_node("Player")
	_weather = city.get_node_or_null("Weather")
	if not city.get_node_or_null("Neighborhood") is CityBuilder:
		apply() # The mountain has a sky, but no street lamps and no arch.
		return
	var spots: Array = (city.get_node("Neighborhood") as CityBuilder).city.lamps
	for i in range(0, spots.size(), 3):
		var place := Transform3D(Basis(Vector3.UP, spots[i + 2]), Vector3(spots[i], CityBuilder.CURB_HEIGHT, spots[i + 1]))
		_lamps.append(place * Vector3(0.0, 5.75, 1.2))
	for spot: Transform3D in (city.get_node("Neighborhood") as CityBuilder).park_lamps:
		_lamps.append(spot * Vector3(0.0, 3.55, 0.0))
	for i in _lamps.size():
		_lamps_near.add(i, _lamps[i])
	_light_the_sights((city.get_node("Neighborhood") as CityBuilder).city)
	apply()


func _process(delta: float) -> void:
	hour = fposmod(hour + delta * 24.0 / (minutes_per_day * 60.0) * (HURRY if hurry else 1.0), 24.0)
	_wait -= delta * (6.0 if hurry else 1.0)
	if _wait <= 0.0 or (_weather and _weather.flash > 0.0):
		_wait = STEP
		apply()
	for light in _lights:
		light.light_energy = move_toward(light.light_energy, light.get_meta("goal", 0.0), delta * 5.0)


func set_hour(new_hour: float) -> void:
	hour = new_hour
	apply()


func apply() -> void:
	var look := _get_look()
	night = look.night
	_move_sun()
	if _weather:
		_add_weather(look)
	_sky.set_shader_parameter("top_color", look.top)
	_sky.set_shader_parameter("horizon_color", look.horizon)
	_sky.set_shader_parameter("ground_color", (look.horizon as Color).darkened(0.35).lerp(Color(0.50, 0.52, 0.53) * (look.energy as float), 0.7 * (1.0 - night)))
	_sky.set_shader_parameter("cloud_light", look.cloud)
	_sky.set_shader_parameter("cloud_shade", look.shade)
	_sky.set_shader_parameter("stars", smoothstep(0.7, 1.0, night))
	_environment.ambient_light_color = look.ambient
	_environment.ambient_light_energy = look.energy
	# Image-based lighting: by day two thirds of the light in the shade are the picture of the
	# sky itself, so its evening red lands on every wall. At night the sky is too dark for that.
	_environment.ambient_light_sky_contribution = lerpf(0.66, 0.4, night)
	_environment.fog_light_color = (look.horizon as Color).lerp(look.top, 0.15)
	RenderingServer.global_shader_parameter_set("night", night)
	# Car paint and car windows mirror these (car_coat.gdshaderinc).
	RenderingServer.global_shader_parameter_set("sky_top", look.top)
	RenderingServer.global_shader_parameter_set("sky_horizon", look.horizon)
	# Lights go on in the evening, and most people sleep after midnight.
	var asleep := smoothstep(22.5, 25.5, hour if hour > 12.0 else hour + 24.0) * (1.0 - smoothstep(4.5, 6.5, hour) * float(hour < 12.0))
	RenderingServer.global_shader_parameter_set("dark_rooms", lerpf(0.86, lerpf(0.42, 0.90, asleep), night))
	for light in _sights:
		light.visible = night > 0.2
		light.light_energy = light.get_meta("full") * smoothstep(0.2, 0.8, night)
	_place_lights()


## Clouds take the color out of everything, and fog swallows what is far away.
func _add_weather(look: Dictionary) -> void:
	var gloom := _weather.gloom
	var light := (look.horizon as Color).get_luminance()
	look.horizon = (look.horizon as Color).lerp(Color(light * 0.86, light * 0.89, light * 0.93), gloom)
	look.top = (look.top as Color).lerp(Color(light * 0.56, light * 0.60, light * 0.66), gloom)
	look.cloud = (look.cloud as Color).lerp(Color(light * 0.92, light * 0.94, light * 0.97), gloom)
	look.shade = (look.shade as Color).lerp(Color(light * 0.46, light * 0.49, light * 0.55), gloom)
	look.ambient = (look.ambient as Color).lerp(Color(0.80, 0.84, 0.90) * lerpf(1.0, 0.85, night), gloom * 0.8)
	# At night low clouds catch the light of the whole city.
	var city_glow := Color(0.085, 0.070, 0.072) * gloom * night
	look.cloud += city_glow
	look.shade += city_glow * 0.55
	look.horizon += city_glow * 0.8
	look.energy *= lerpf(1.0, 1.12, gloom) + _weather.flash * 1.6
	_sun.light_energy *= 1.0 - 0.93 * smoothstep(0.0, 1.0, gloom)
	_sun.shadow_enabled = _sun.light_energy > 0.03
	_sky.set_shader_parameter("cloudiness", _weather.clouds)
	_sky.set_shader_parameter("drift", _weather.drift)
	_sky.set_shader_parameter("gloom", gloom)
	_sky.set_shader_parameter("haze", _weather.fog)
	_sky.set_shader_parameter("flash", _weather.flash)
	_environment.fog_density = lerpf(0.0011, 0.021, _weather.fog * _weather.fog)
	_environment.fog_sky_affect = _weather.fog * 0.55


func _get_look() -> Dictionary:
	for i in range(1, LOOKS.size()):
		if hour <= LOOKS[i].hour:
			var before := LOOKS[i - 1]
			var after := LOOKS[i]
			var part: float = inverse_lerp(before.hour, after.hour, hour)
			var look := {}
			for key: String in before:
				look[key] = lerp(before[key], after[key], part)
			return look
	return LOOKS[0]


## The sun rises in the east, stands in the south at noon and sets in the west.
## At night the same light becomes the moon.
func _move_sun() -> void:
	var way := (hour - SUNRISE) / (SUNSET - SUNRISE)
	var is_day := way > 0.0 and way < 1.0
	if not is_day:
		way = fposmod(hour - SUNSET, 24.0) / (24.0 - SUNSET + SUNRISE)
	var angle := way * PI
	var height := deg_to_rad(56.0 if is_day else 48.0)
	var spot := Vector3(cos(angle), sin(angle) * sin(height), sin(angle) * cos(height))
	# Never quite flat, or every shadow would be a kilometer long.
	spot.y = maxf(spot.y, 0.06)
	_sun.look_at_from_position(spot, Vector3.ZERO, Vector3.UP if absf(spot.y) < 0.99 else Vector3.FORWARD)
	var low := 1.0 - smoothstep(0.05, 0.55, spot.y)
	var strength := smoothstep(0.0, 0.05, way) * smoothstep(1.0, 0.95, way)
	if is_day:
		_sun.light_color = Color(1.0, 0.94, 0.84).lerp(Color(1.0, 0.56, 0.26), low)
		_sun.light_energy = lerpf(1.7, 1.15, low) * strength
		_sky.set_shader_parameter("sun_color", Color(1.0, 0.85, 0.6).lerp(Color(1.0, 0.45, 0.18), low))
		_sky.set_shader_parameter("sun_size", 1.0)
	else:
		_sun.light_color = Color(0.66, 0.76, 1.0)
		_sun.light_energy = 0.16 * strength
		_sky.set_shader_parameter("sun_color", Color(0.75, 0.82, 1.0) * strength)
		_sky.set_shader_parameter("sun_size", 0.35)


## Real lights cost time, so only the lamps around you have one. The others glow.
func _place_lights() -> void:
	var amount := lamp_amounts[_graphics.level] if night > 0.2 else 0
	while _lights.size() < amount:
		_lights.append(_make_light())
	var eye := _player.global_position
	var order := Array(_lamps_near.find(eye, LAMPS_SHINE)) if amount > 0 else []
	if not _out.is_empty():
		order = order.filter(func(lamp: int) -> bool: return not _out.has(lamp))
	order.sort_custom(func(a: int, b: int) -> bool: return _lamps[a].distance_squared_to(eye) < _lamps[b].distance_squared_to(eye))
	var wanted := order.slice(0, amount)
	for lamp: int in _light_of.keys():
		if lamp not in wanted:
			_light_of[lamp].light_energy = 0.0
			_light_of[lamp].set_meta("goal", 0.0)
			_light_of.erase(lamp)
	var free := _lights.filter(func(light: SpotLight3D) -> bool: return light not in _light_of.values())
	for lamp: int in wanted:
		if not _light_of.has(lamp):
			_light_of[lamp] = free.pop_back()
			_light_of[lamp].global_position = _lamps[lamp]
		_light_of[lamp].set_meta("goal", 7.0 * smoothstep(0.2, 0.7, night))
	for light in _lights:
		light.visible = night > 0.2 and light in _light_of.values()


## A lamp that lies on the street doesn't shine. breakables.gd calls this.
func put_out(foot: Vector3, is_out: bool) -> void:
	for lamp in _lamps_near.find(foot, 3.0):
		if Vector2(_lamps[lamp].x - foot.x, _lamps[lamp].z - foot.z).length() < 1.5:
			if is_out:
				_out[lamp] = true
			else:
				_out.erase(lamp)
	_place_lights()


## The places of the lamps that really shine right now.
func get_shining() -> Array[SpotLight3D]:
	return _lights.filter(func(light: SpotLight3D) -> bool: return light.visible and light.light_energy > 0.2)


func _make_light() -> SpotLight3D:
	var light := SpotLight3D.new()
	light.rotation.x = -PI / 2.0
	light.spot_angle = 68.0
	light.spot_range = 13.0
	light.spot_attenuation = 0.9
	light.light_color = Color(1.0, 0.78, 0.48)
	light.light_energy = 0.0
	light.light_volumetric_fog_energy = 1.5
	light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Not through the ceiling into someone's living room.
	light.light_cull_mask = 1
	add_child(light)
	return light


## The arch is lit from below at night, and the fountain from inside.
func _light_the_sights(city: Dictionary) -> void:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for i in range(0, city.arch.size(), 3):
		var corner := Vector2(city.arch[i], city.arch[i + 2])
		low = low.min(corner)
		high = high.max(corner)
	var arch := Vector3((low.x + high.x) / 2.0, 0.0, (low.y + high.y) / 2.0)
	var fountain := Vector3(city.fountain.x, 0.0, city.fountain.z)
	var front := (fountain - arch).normalized()
	var side := front.cross(Vector3.UP)
	for way: float in [-1.0, 1.0]:
		for x: float in [-7.0, 7.0]:
			_add_sight(arch + front * way * 11.0 + side * x + Vector3.UP * 0.3, arch + side * x * 0.7 + Vector3.UP * 12.0, Color(1.0, 0.84, 0.62), 9.0, 30.0, 42.0)
	for i in 4:
		var angle := TAU * i / 4.0
		var way := Vector3(cos(angle), 0.0, sin(angle))
		_add_sight(fountain + way * 4.5 + Vector3.UP * 0.5, fountain + way * 1.0 + Vector3.UP * 5.0, Color(0.66, 0.90, 1.0), 9.0, 15.0, 55.0)


func _add_sight(from: Vector3, to: Vector3, color: Color, energy: float, reach: float, angle: float) -> void:
	var light := SpotLight3D.new()
	light.light_color = color
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 0.7
	light.light_cull_mask = 1
	light.distance_fade_enabled = true
	light.distance_fade_begin = 150.0
	light.set_meta("full", energy)
	light.visible = false
	add_child(light)
	light.look_at_from_position(from, to)
	_sights.append(light)
