class_name Seasons
extends Node3D
## Spring, summer, autumn and winter. The season slowly changes the trees, the grass and
## the kind of weather, and decides how much snow lies on the ground.
##
## The real game starts in the season it is outside right now. F7 calls the next one.

signal changed(season: String)

const GROUP := "seasons"
## blossom, autumn and bare are what shaders/leaves.gdshader and surface.gdshader draw.
## weather: how much more often each kind comes than usual. 0 is never.
const ALL := {
	"spring": {blossom = 1.0, autumn = 0.0, bare = 0.0, news = "Spring is here. The trees are in blossom.",
		weather = {"rain": 1.6, "snow": 0.0}},
	"summer": {blossom = 0.0, autumn = 0.0, bare = 0.0, news = "Summer in the city.",
		weather = {"storm": 1.8, "fog": 0.4, "snow": 0.0}},
	"autumn": {blossom = 0.0, autumn = 1.0, bare = 0.25, news = "Autumn. The leaves are turning.",
		weather = {"rain": 1.6, "fog": 1.8, "snow": 0.0}},
	"winter": {blossom = 0.0, autumn = 0.0, bare = 1.0, news = "Winter. Put on something warm.",
		weather = {"rain": 0.2, "storm": 0.0, "fog": 0.6, "snow": 3.0}},
}
const LOOKS: Array[String] = ["blossom", "autumn", "bare"]
const TURNS_IN := 60.0         ## Seconds to blend from one season to the next.
const SNOWS_IN := 100.0        ## Seconds of snowfall until everything is white.
const MELTS_IN := 80.0
const OLD_SNOW := 0.45         ## In winter this much stays, even in the sun.
const DEEP := 0.5              ## Enough snow to build something with.
const KEPT_SNOWMEN := 8
const LAWN_SQUARE := 12.0

## Real minutes until the next season.
@export var minutes_per_season := 15.0
## How many leaves are in the air, for low, medium and high graphics.
@export var leaf_amounts: Array[int] = [30, 90, 150]

var season := "summer"
var blossom := 0.0
var autumn := 0.0
var bare := 0.0
## How much snow lies on the ground, from 0 to 1.
var cover := 0.0
var snowmen: Array[Snowman] = []

var _left := 0.0
var _speed := 1.0 / TURNS_IN
var _rush := 0.0               ## Seconds of very quick snow or thaw, after pressing F7.
var _wait := 0.0
var _next_breath := 2.0
var _weather: Weather
var _player: Player
var _crowd: Crowd
var _graphics: Graphics
var _leaves: GPUParticles3D
var _tracks := SnowTracks.new()
var _heaps := SnowHeaps.new()
var _lawn := PackedVector2Array() ## Triangles of grass, for building snowmen on.
var _lawn_at := {}             ## Which triangles touch each square of the map.
var _walks_in_snow := {}       ## Everybody whose steps leave prints.


static func find(from: Node) -> Seasons:
	return from.get_tree().get_first_node_in_group(GROUP) as Seasons


## How much snow lies on the ground, from 0 to 1.
static func get_cover(from: Node) -> float:
	var seasons := find(from)
	return seasons.cover if seasons else 0.0


func _ready() -> void:
	add_to_group(GROUP)
	var city := get_parent()
	_weather = city.get_node("Weather")
	_player = city.get_node("Player")
	_crowd = city.get_node_or_null("Crowd")
	_graphics = city.get_node("Graphics")
	var grass: Array = (city.get_node("Neighborhood") as CityBuilder).city.ground.grass
	for i in range(0, grass.size(), 2):
		_lawn.append(Vector2(grass[i], grass[i + 1]))
	for i in range(0, _lawn.size(), 3):
		var low := (_lawn[i].min(_lawn[i + 1]).min(_lawn[i + 2]) / LAWN_SQUARE).floor()
		var high := (_lawn[i].max(_lawn[i + 1]).max(_lawn[i + 2]) / LAWN_SQUARE).floor()
		for x in range(int(low.x), int(high.x) + 1):
			for y in range(int(low.y), int(high.y) + 1):
				_lawn_at.get_or_add(Vector2i(x, y), []).append(i)
	_tracks.name = "Tracks"
	add_child(_tracks)
	_heaps.name = "Heaps"
	add_child(_heaps)
	_make_leaves()
	_graphics.changed.connect(func(_name: String) -> void: _leaves.amount = leaf_amounts[_graphics.level])
	_left = minutes_per_season * 60.0
	# Tests put the city inside their own scene. Those always begin in summer, so that
	# they measure the same thing in every month of the year.
	if get_tree().current_scene == city:
		turn_to(get_season_outside(), 0.0)
	else:
		turn_to("summer", 0.0)


## The season in New York, by the date of this computer.
static func get_season_outside() -> String:
	var month: int = Time.get_date_dict_from_system().month
	return ["winter", "spring", "summer", "autumn"][month % 12 / 3]


func get_next() -> String:
	var names: Array = ALL.keys()
	return names[(names.find(season) + 1) % names.size()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F7:
		turn_to(get_next(), 6.0)


## Starts a season. "seconds" 0 changes everything at once.
func turn_to(new_season: String, seconds := TURNS_IN) -> void:
	var before := season
	season = new_season
	_left = minutes_per_season * 60.0
	_speed = 1.0 / maxf(seconds, 0.001)
	_rush = 20.0 if seconds < 15.0 else 0.0
	if seconds <= 0.0:
		_rush = 0.0
		for look in LOOKS:
			set(look, ALL[season][look])
		cover = 0.8 if season == "winter" else 0.0
	var hud := Hud.find(self)
	if hud and seconds > 0.0:
		hud.announce(ALL[season].news)
	# Winter begins with snow, and no snow falls in any other season.
	if season == "winter":
		_weather.turn_to("snow", seconds, false)
	elif _weather.kind in ["snow", "blizzard"] or (before == "winter" and _weather.kind != "sunny"):
		_weather.turn_to("sunny", seconds, false)
	_show()
	changed.emit(season)


## How often a kind of weather comes in this season, compared to usual.
func get_chance(kind: String) -> float:
	return ALL[season].weather.get(kind, 1.0)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		turn_to(get_next())
	for look in LOOKS:
		set(look, move_toward(get(look), ALL[season][look], _speed * delta))
	_rush -= delta
	_let_it_lie(delta * (12.0 if _rush > 0.0 else 1.0))
	_show()
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		_dress_someone()
		_mind_the_snowmen()
	_next_breath -= delta
	if _next_breath <= 0.0:
		_next_breath = randf_range(0.5, 0.9)
		_breathe()


func _let_it_lie(delta: float) -> void:
	if _weather.snow > 0.05:
		cover = move_toward(cover, 1.0, delta * _weather.snow / SNOWS_IN)
	elif season != "winter":
		cover = move_toward(cover, 0.0, delta / MELTS_IN)
	elif _weather.rain > 0.1:
		cover = move_toward(cover, 0.0, delta / MELTS_IN * 0.5)
	elif cover > OLD_SNOW:
		cover = move_toward(cover, OLD_SNOW, delta / 900.0)


func _show() -> void:
	for look in LOOKS:
		RenderingServer.global_shader_parameter_set(look, get(look))
	RenderingServer.global_shader_parameter_set("snow_cover", cover)
	_heaps.visible = cover > 0.15
	_tracks.visible = cover > 0.35
	var is_falling := not _player.is_indoors and (autumn > 0.3 or blossom > 0.3)
	_leaves.emitting = is_falling
	_leaves.visible = is_falling
	var camera := get_viewport().get_camera_3d()
	if is_falling and camera:
		_leaves.global_position = Vector3(camera.global_position.x, _player.global_position.y + 5.0, camera.global_position.z)


# ---------- People in the cold ----------

## Some tests take the crowd away, to measure the city without it.
func _get_people() -> Array[Person]:
	if is_instance_valid(_crowd):
		return _crowd.people
	var nobody: Array[Person] = []
	return nobody


## One neighbor at a time puts a scarf on or takes it off.
func _dress_someone() -> void:
	_leave_prints(_player.get_model(), _player)
	var people := _get_people()
	if people.is_empty():
		return
	var person: Person = people.pick_random()
	_leave_prints(person.get_model(), person)
	var has_scarf := person.has_meta("scarf")
	var is_cold := season == "winter"
	if is_cold and not has_scarf and person.get_instance_id() % 10 < 6:
		person.set_meta("scarf", person.get_model().give(HandThings.make_scarf(), "Bip01 Neck"))
	elif not is_cold and has_scarf:
		(person.get_meta("scarf") as Node3D).get_parent().queue_free()
		person.remove_meta("scarf")


func _leave_prints(model: CharacterModel, who: Node3D) -> void:
	var id := who.get_instance_id()
	if _walks_in_snow.has(id):
		return
	_walks_in_snow[id] = true
	who.tree_exited.connect(func() -> void: _walks_in_snow.erase(id))
	model.stepped.connect(func() -> void:
		if cover < 0.35 or not who.is_inside_tree() or who.global_position.distance_squared_to(_player.global_position) > 900.0:
			return
		if who == _player and (_player.is_indoors or not _player.is_on_floor()):
			return
		if not Lawns.press(who.global_position, 0.20, 0.9):
			_tracks.stamp(who.global_position, model.global_rotation.y))


## Breath you can see, from you and from whoever is near.
func _breathe() -> void:
	if season != "winter" or _player.is_indoors or _player.vehicle:
		return
	var close: Array[CharacterModel] = [_player.get_model()]
	for person in _get_people():
		if person.position.distance_to(_player.global_position) < 9.0:
			close.append(person.get_model())
	var model: CharacterModel = close.pick_random()
	var way := -model.global_basis.z.normalized()
	if model == _player.get_model() and get_viewport().get_camera_3d().global_position.distance_to(_player.global_position + Vector3.UP * 1.6) < 0.7:
		return # Not into your own eyes.
	Puffs.breathe(self, model.global_position + Vector3.UP * 1.58 * model.scale.y + way * 0.16, way)


# ---------- Snowmen ----------

## A finished snowman stays where it is until it melts.
func keep(snowman: Snowman) -> void:
	snowman.reparent(self)
	snowman.make_solid()
	snowmen.append(snowman)
	if snowmen.size() > KEPT_SNOWMEN:
		snowmen.pop_front().queue_free()


func _mind_the_snowmen() -> void:
	for snowman: Snowman in snowmen.duplicate():
		if snowman.melt(cover):
			snowmen.erase(snowman)
			snowman.queue_free()


## A free spot on the grass, or Vector3.INF. Only call this from _physics_process.
func find_lawn(near: Vector3, closest: float, farthest: float, room: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = room
	shape.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = CityBuilder.LAYER_WORLD | CityBuilder.LAYER_PEOPLE | CityBuilder.LAYER_LOOSE
	for attempt in 40:
		var i := randi() % (_lawn.size() / 3) * 3
		var a := randf()
		var b := randf()
		if a + b > 1.0:
			a = 1.0 - a
			b = 1.0 - b
		var flat := _lawn[i] + (_lawn[i + 1] - _lawn[i]) * a + (_lawn[i + 2] - _lawn[i]) * b
		var spot := Vector3(flat.x, CityBuilder.CURB_HEIGHT, flat.y)
		var distance := flat.distance_to(Vector2(near.x, near.z))
		if distance < closest or distance > farthest or not _is_lawn(flat, room):
			continue
		query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.9)
		if space.intersect_shape(query, 1).is_empty():
			return spot
	return Vector3.INF


## Grass all around, and not just a strip next to the road.
func _is_lawn(flat: Vector2, room: float) -> bool:
	for k in 6:
		var edge := flat + Vector2.from_angle(TAU * k / 6.0) * room
		var is_inside := false
		for i: int in _lawn_at.get(Vector2i((edge / LAWN_SQUARE).floor()), []):
			if Geometry2D.point_is_inside_triangle(edge, _lawn[i], _lawn[i + 1], _lawn[i + 2]):
				is_inside = true
				break
		if not is_inside:
			return false
	return true


func _make_leaves() -> void:
	_leaves = GPUParticles3D.new()
	_leaves.name = "FallingLeaves"
	_leaves.amount = leaf_amounts[_graphics.level]
	_leaves.lifetime = 6.0
	_leaves.preprocess = 4.0
	_leaves.local_coords = false
	_leaves.visibility_aabb = AABB(Vector3(-25, -12, -25), Vector3(50, 24, 50))
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leaves.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(18.0, 1.5, 18.0)
	fall.direction = Vector3(0.6, -1.0, 0.25)
	fall.spread = 25.0
	fall.initial_velocity_min = 0.7
	fall.initial_velocity_max = 1.1
	fall.gravity = Vector3.ZERO
	fall.turbulence_enabled = true
	fall.turbulence_noise_strength = 0.6
	fall.turbulence_noise_scale = 4.0
	fall.turbulence_influence_min = 0.03
	fall.turbulence_influence_max = 0.08
	_leaves.process_material = fall
	var card := QuadMesh.new()
	card.size = Vector2(0.10, 0.08)
	_leaves.draw_pass_1 = card
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/falling_leaf.gdshader")
	_leaves.material_override = look
	add_child(_leaves)
