class_name WayFinder
extends Node3D
## Shows the way to a door that opens, and then to the lift behind it.
##
## The first time you play it starts by itself, until you have ridden a lift once.
## After that N, or Menu and then Doors on a phone, asks where you want to go.

const SAVE_FILE := "user://way_finder.cfg"
const CLOSE := 2.6             ## Meters. From here the door itself says what to do.

var target: EnterableBuilding

var _city: CityBuilder
var _player: Player
var _knows_lifts := false      ## You have ridden one, now or in an earlier game.
var _takes_closest := false    ## Nobody chose a place, so any door with a lift will do.
var _wait := 0.0
var _wants_lift := true        ## Keep showing the way after the front door.
var _from := -1                ## The floor where you got into the lift.


func _ready() -> void:
	_city = get_parent().get_node("Neighborhood")
	_player = get_parent().get_node("Player")
	var doors := PaintedDoors.new()
	doors.name = "PaintedDoors"
	doors.setup(_city.city, _city.get_shop_spots())
	add_child(doors)
	var config := ConfigFile.new()
	_knows_lifts = _is_real_game() and config.load(SAVE_FILE) == OK and config.get_value("lifts", "known", false)
	if not _knows_lifts:
		show_nearest.call_deferred()


func show_nearest() -> void:
	target = find_nearest(func(home: EnterableBuilding) -> bool: return home.has_lift())
	_wants_lift = true
	_takes_closest = true


func stop() -> void:
	target = null


func find_nearest(fits: Callable) -> EnterableBuilding:
	var best: EnterableBuilding = null
	var nearest := INF
	for home in _city.enterable:
		var far := get_distance(home)
		if far < nearest and fits.call(home):
			nearest = far
			best = home
	return best


func get_distance(home: EnterableBuilding) -> float:
	return get_door_spot(home).distance_to(_player.global_position)


## In the middle of the doorway. Towers have two doors, and it is between them.
static func get_door_spot(home: EnterableBuilding) -> Vector3:
	var spot := home.front_door.position + Vector3(home.front_door.size.x / (1.0 if home.front_door.partner else 2.0), 0.0, 0.3)
	return home.global_transform * spot


## What the Hud draws, as {text, spot}, or nothing.
func get_goal() -> Dictionary:
	if not is_instance_valid(target) or _player.station or _player.game:
		return {}
	if not target.contains(_player.global_position):
		if get_distance(target) < CLOSE:
			return {}
		return {text = "Yellow door, with a lift" if target.has_lift() else "Yellow door", spot = get_door_spot(target) + Vector3.UP * 1.3}
	var lift := _find_lift()
	if lift == null or lift.is_aboard(_player) or _get_level() != 0:
		return {}
	# The Hud writes this a little above the spot, and there it must stay under the ceiling.
	return {text = "Lift", spot = lift.global_transform * Vector3(0.0, -1.1, 0.2)}


func _get_level() -> int:
	return target.get_level(target.to_local(_player.global_position).y)


func _find_lift() -> Lift:
	var best: Lift = null
	for lift in target.lifts:
		if best == null or lift.global_position.distance_to(_player.global_position) < best.global_position.distance_to(_player.global_position):
			best = lift
	return best


func _physics_process(delta: float) -> void:
	_wait -= delta
	if target and _takes_closest and _wait <= 0.0 and not target.contains(_player.global_position):
		_wait = 1.0
		show_nearest()
	if not is_instance_valid(target) or not target.is_loaded or not target.contains(_player.global_position):
		_from = -1
		return
	if not _wants_lift or not target.has_lift():
		target = null
		return
	for lift in target.lifts:
		if lift.is_aboard(_player):
			if _from < 0:
				_from = lift.at
			elif lift.at != _from and lift.is_open_at(lift.at):
				_arrive()
			return
	_from = -1


func _arrive() -> void:
	target = null
	_from = -1
	if _knows_lifts:
		return
	_knows_lifts = true
	if _is_real_game():
		_remember()
	var hud := Hud.find(self)
	if hud:
		hud.announce("Every yellow door opens. N shows you the next one.")


## In a test the city is part of something else. Those always play like the first time.
func _is_real_game() -> bool:
	return get_tree().current_scene == null or get_tree().current_scene == get_parent()


func _remember() -> void:
	var config := ConfigFile.new()
	config.set_value("lifts", "known", true)
	config.save(SAVE_FILE)


# ---------- Where to? ----------

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode == KEY_N:
		ask()
		get_viewport().set_input_as_handled()


func ask() -> void:
	var hud := Hud.find(self)
	if hud == null:
		return
	if hud.panel.visible:
		hud.panel.close()
		return
	var places: Array[EnterableBuilding] = []
	var lines: Array[Array] = []
	var kinds: Array[Array] = [
		["The closest lift", func(home: EnterableBuilding) -> bool: return home.has_lift()],
		["A tower with offices", func(home: EnterableBuilding) -> bool: return home is TowerBuilding and not (home as TowerBuilding).is_flats],
		["A house with flats", func(home: EnterableBuilding) -> bool: return not home is TowerBuilding and not home.has_gym],
		["A high roof with a view", func(home: EnterableBuilding) -> bool: return home.has_lift() and home.height > 40.0],
		["The gym", func(home: EnterableBuilding) -> bool: return home.has_gym],
	]
	for kind in kinds:
		var home := find_nearest(kind[1])
		if home:
			lines.append([places.size(), "%s (%d floors)" % [kind[0], home.floors], "%d m" % roundi(get_distance(home))])
			places.append(home)
	if target:
		lines.append([-1, "Stop showing me the way", ""])
	hud.panel.open("Show me the way to...", lines, "E: close", _player, func(number: int) -> void:
		hud.panel.close()
		if number < 0:
			stop()
			return
		target = places[number]
		_takes_closest = false
		_wants_lift = target.has_lift() and not target.has_gym)
