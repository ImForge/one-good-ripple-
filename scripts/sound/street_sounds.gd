class_name StreetSounds
extends Node3D
## The sound of the neighborhood around you: traffic far away, birds where there
## are trees, and people chatting around the fountain. Walls muffle all of it when
## you go inside. M turns the sound off and on.

signal muted_changed(is_muted: bool)

const TREE_DISTANCE := 30.0
const MANY_TREES := 9.0           ## This many trees nearby gives the most birds.
const OUTSIDE_CUTOFF := 20500.0   ## Hz. Everything you can hear gets through.
const INSIDE_CUTOFF := 650.0      ## Only the low rumble gets through walls.

@export var city_volume := -7.0
@export var birds_volume := -9.0
@export var murmur_volume := -5.0

var is_muted := false

var _birds: AudioStreamPlayer
var _trees := PackedVector2Array()
var _wait := 0.0
var _birds_goal := 0.0
var _walls: AudioEffectLowPassFilter
var _player: Player


func _ready() -> void:
	_player = get_parent().get_node("Player")
	var city: Dictionary = (get_parent().get_node("Neighborhood") as CityBuilder).city
	var trees: Array = city.trees
	for i in range(0, trees.size(), 3):
		_trees.append(Vector2(trees[i], trees[i + 1]))
	_add_everywhere("city", city_volume)
	_birds = _add_everywhere("birds", -60.0)

	var murmur := AudioStreamPlayer3D.new()
	murmur.stream = Sounds.get_loop("murmur")
	murmur.bus = &"Outdoors"
	murmur.volume_db = murmur_volume
	murmur.unit_size = 14.0
	murmur.max_distance = 75.0
	murmur.position = Vector3(city.fountain.x, 1.5, city.fountain.z)
	add_child(murmur)
	murmur.play()

	_walls = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Outdoors"), 0)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		_birds_goal = _count_trees() / MANY_TREES * (1.0 - DayTime.get_night(self)) # Birds sleep.
	var blend := 1.0 - exp(-2.0 * delta)
	var loudness := lerpf(db_to_linear(_birds.volume_db - birds_volume), clampf(_birds_goal, 0.0, 1.0), blend)
	_birds.volume_db = birds_volume + linear_to_db(maxf(loudness, 0.001))
	# Moves smoothly, so walking through a door sounds natural.
	var cutoff := INSIDE_CUTOFF if _player.is_indoors else OUTSIDE_CUTOFF
	_walls.cutoff_hz = lerpf(_walls.cutoff_hz, cutoff, 1.0 - exp(-7.0 * delta))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		is_muted = not is_muted
		AudioServer.set_bus_mute(0, is_muted)
		muted_changed.emit(is_muted)


func _add_everywhere(what: String, volume: float) -> AudioStreamPlayer:
	var speaker := AudioStreamPlayer.new()
	speaker.stream = Sounds.get_loop(what)
	speaker.bus = &"Outdoors"
	speaker.volume_db = volume
	add_child(speaker)
	speaker.play()
	return speaker


func _count_trees() -> int:
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	var count := 0
	for tree in _trees:
		if tree.distance_squared_to(here) < TREE_DISTANCE * TREE_DISTANCE:
			count += 1
	return count
