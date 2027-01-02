class_name ParkScenes
extends Node3D
## The places in the park that are always there: an ice rink and markets in winter, and
## markets and picnics in the other seasons.
##
## The scenes in street_life.gd come and go by chance. These don't, so you can walk back
## to them and bring somebody along. Each one is an Act like all the others, but it only
## exists while you are close enough to see it.

const SEEN := 105.0
const GONE := 125.0
const WINTER_FROM := 0.35      ## This much snow makes it winter here.
const SNOWMEN := 6

## What is where: the scene, the middle, which way its front looks (in degrees), and when.
## All of these are lawns with enough room. tests/alive_test.gd checks that.
const PLACES: Array[Dictionary] = [
	{act = "ice_rink", spot = Vector2(-26.5, -54.5), turn = 212.0, winter = true},
	{act = "market", spot = Vector2(-36.0, -35.0), turn = 245.0, winter = true},
	{act = "market", spot = Vector2(-8.5, 43.0), turn = 0.0, winter = true},
	{act = "market", spot = Vector2(-36.0, -35.0), turn = 245.0, winter = false},
	{act = "picnic", spot = Vector2(-26.5, -54.5), turn = 212.0, winter = false},
	{act = "picnic", spot = Vector2(-8.5, 43.0), turn = 20.0, winter = false},
	{act = "picnic", spot = Vector2(50.0, -3.0), turn = 70.0, winter = false},
	{act = "picnic", spot = Vector2(-57.9, 5.7), turn = 200.0, winter = false},
]

var open := {}                 ## Number in PLACES: the Act that plays there now.

var _life: StreetLife
var _player: Player
var _seasons: Seasons
var _wait := 0.5
var _has_snowmen := false


func _ready() -> void:
	_life = get_parent().get_node("StreetLife")
	_player = get_parent().get_node("Player")
	_seasons = get_parent().get_node("Seasons")
	var lights := TreeLights.new()
	lights.name = "TreeLights"
	add_child(lights)
	lights.build((get_parent().get_node("Neighborhood") as CityBuilder).city)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not is_instance_valid(_life):
		return
	_wait = 0.4
	# Tests that empty the streets want an empty park too.
	if _life.amounts[0] <= 0:
		for number: int in open.keys():
			_close(number)
		return
	var is_winter := _seasons.cover > WINTER_FROM
	for i in PLACES.size():
		var place: Dictionary = PLACES[i]
		var spot := Vector3(place.spot.x, CityBuilder.CURB_HEIGHT, place.spot.y)
		var distance := spot.distance_to(_player.global_position)
		var is_time: bool = place.winter == is_winter
		if open.has(i):
			if distance > GONE or (not is_time and distance > 30.0):
				_close(i)
		elif is_time and distance < SEEN:
			_open(i, spot)
			return # One at a time, so the picture never stops.
	if is_winter and not _has_snowmen:
		_has_snowmen = true
		_build_snowmen()
	elif not is_winter:
		_has_snowmen = false


func _open(number: int, spot: Vector3) -> void:
	var place: Dictionary = PLACES[number]
	var act: Act = (load(StreetLife.FOLDER + place.act + ".gd") as GDScript).new()
	act.name = "%s%d" % [(place.act as String).to_pascal_case(), number]
	act.life = _life
	act.player = _player
	act.must_stay = true
	add_child(act)
	act.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(place.turn)), spot)
	act.set_up()
	open[number] = act


func _close(number: int) -> void:
	var act: Act = open[number]
	open.erase(number)
	for person in act.actors:
		if is_instance_valid(person) and person.act == act:
			_life.crowd.remove(person)
	act.queue_free()


## Somebody was here before you, and was good at it.
func _build_snowmen() -> void:
	for i in SNOWMEN:
		var spot := _seasons.find_lawn(_player.global_position, 14.0, 90.0, 1.6)
		if not spot.is_finite() or PLACES.any(func(place: Dictionary) -> bool: return Vector2(spot.x, spot.z).distance_to(place.spot) < 9.0):
			continue
		var snowman := Snowman.new()
		add_child(snowman)
		snowman.global_position = spot + Vector3.UP * 0.1
		snowman.rotation.y = randf() * TAU
		snowman.finish()
		_seasons.keep(snowman)
