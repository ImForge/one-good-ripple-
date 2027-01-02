class_name StreetLife
extends Node3D
## Decides what is going on in the streets around you.
##
## Every so often it picks a scene from ALL, finds room for it somewhere out of
## sight, and lets it play. Common scenes make the city busy. Rare ones are the
## stories you tell a friend. The same scene never comes back quickly.

signal ripple_made(why: String)

enum Rarity { COMMON, UNCOMMON, RARE, VERY_RARE }
const CHANCE: Array[float] = [10.0, 5.0, 2.0, 0.5]
const FOLDER := "res://scripts/life/acts/"

## room: meters of free space it needs around it. rest: seconds before it returns.
## dry: nobody does this in the rain.
## needs_snow: only on a snowy lawn. chance: how likely, instead of the usual for its rarity.
const ALL := {
	"food_cart": {rarity = Rarity.COMMON, room = 1.7, rest = 60.0},
	"street_fight": {rarity = Rarity.UNCOMMON, room = 1.5, rest = 420.0},
	"smoker": {rarity = Rarity.COMMON, room = 0.8, rest = 60.0},
	"music_lover": {rarity = Rarity.COMMON, room = 0.8, rest = 60.0},
	"coffee_break": {rarity = Rarity.COMMON, room = 1.0, rest = 60.0},
	"dog_walker": {rarity = Rarity.COMMON, room = 1.0, rest = 45.0},
	"jogger": {rarity = Rarity.COMMON, room = 1.0, rest = 60.0},
	"delivery": {rarity = Rarity.COMMON, room = 1.6, rest = 90.0},
	"sidewalk_date": {rarity = Rarity.COMMON, room = 1.5, rest = 150.0},
	"makeup": {rarity = Rarity.UNCOMMON, room = 1.6, rest = 200.0},
	"streamer": {rarity = Rarity.UNCOMMON, room = 2.0, rest = 200.0},
	"dancer": {rarity = Rarity.UNCOMMON, room = 3.2, rest = 200.0},
	"pickup_line": {rarity = Rarity.UNCOMMON, room = 1.2, rest = 200.0},
	"workout_class": {rarity = Rarity.UNCOMMON, room = 3.0, rest = 240.0},
	"pigeon_talk": {rarity = Rarity.UNCOMMON, room = 1.4, rest = 240.0},
	"cheerful_speech": {rarity = Rarity.UNCOMMON, room = 2.4, rest = 300.0},
	"lost_dog": {rarity = Rarity.UNCOMMON, room = 1.2, rest = 1500.0},
	"need_a_ride": {rarity = Rarity.UNCOMMON, room = 1.0, rest = 900.0},
	"lost_pages": {rarity = Rarity.UNCOMMON, room = 1.2, rest = 1500.0},
	"surprise_party": {rarity = Rarity.UNCOMMON, room = 2.6, rest = 1800.0},
	"snowman": {rarity = Rarity.COMMON, room = 2.7, rest = 100.0, needs_snow = true, chance = 45.0},
	"snowball_fight": {rarity = Rarity.COMMON, room = 3.4, rest = 150.0, needs_snow = true, chance = 25.0},
	"star": {rarity = Rarity.RARE, room = 2.4, rest = 400.0},
	"mafia": {rarity = Rarity.RARE, room = 1.8, rest = 400.0},
	# Things people do that you can join in with.
	"busker": {rarity = Rarity.COMMON, room = 2.0, rest = 200.0, dry = true},
	"stoop_sale": {rarity = Rarity.COMMON, room = 1.8, rest = 200.0, dry = true},
	"bubble_maker": {rarity = Rarity.COMMON, room = 2.0, rest = 200.0, dry = true},
	"litter_crew": {rarity = Rarity.COMMON, room = 2.0, rest = 300.0, dry = true},
	"cup_game": {rarity = Rarity.COMMON, room = 1.7, rest = 240.0, dry = true},
	"chess_table": {rarity = Rarity.COMMON, room = 1.8, rest = 240.0, dry = true},
	"tourist_photo": {rarity = Rarity.UNCOMMON, room = 1.8, rest = 300.0, dry = true},
	"frisbee": {rarity = Rarity.COMMON, room = 4.4, rest = 240.0, dry = true},
	"portrait_artist": {rarity = Rarity.UNCOMMON, room = 2.0, rest = 240.0, dry = true},
	"chalk_artist": {rarity = Rarity.UNCOMMON, room = 2.0, rest = 300.0, dry = true},
	"cone_talk": {rarity = Rarity.VERY_RARE, room = 1.2, rest = 900.0},
}

## The first helicopter lands this many seconds into the game, and then again
## after a while, if the last one is gone.
@export var first_visit := 70.0
@export var visit_pause := 420.0

const CLOSEST := 16.0
const FARTHEST := 75.0
const GONE := 105.0

## How many scenes play around you, for low, medium and high graphics.
@export var amounts: Array[int] = [4, 7, 10]

var crowd: Crowd
var acts: Array[Act] = []
## Good things you did for others.
var ripples := 0
var _last_deed := 0            ## 1 was good and -1 was bad.
var _deed_at := -INF

var _promised: Array[String] = [] ## These start as soon as there is room.
var _walkways: Walkways
var _graphics: Graphics
var _player: Player
var _wait := 1.0
var _clock := 0.0
var _free_at := {}
var _next_visit := 0.0
var _city: Dictionary


func _ready() -> void:
	add_to_group("street_life")
	var city := get_parent()
	crowd = city.get_node("Crowd")
	_walkways = city.get_node("Walkways")
	_graphics = city.get_node("Graphics")
	_player = city.get_node("Player")
	_city = (city.get_node("Neighborhood") as CityBuilder).city
	_next_visit = first_visit


func _physics_process(delta: float) -> void:
	_clock += delta
	_wait -= delta
	if _wait > 0.0 or not _walkways.is_ready():
		return
	_wait = 0.7
	for act: Act in acts.duplicate():
		var far := act.get_player_distance() > GONE and not act.must_stay
		if far or (act.is_over() and not _is_visible(act)):
			if far and act.get_player_distance() > GONE and not act.is_over():
				# You left before it was over. It may soon happen again somewhere else, or
				# a fast car would use up every scene there is and leave the city empty.
				_free_at[act.get_meta("act")] = _clock + 20.0
			finish(act)
	if _clock > _next_visit and _player.vehicle == null and not _player.is_indoors:
		_invite_helicopter()
	for act_name: String in _promised.duplicate():
		# Narrow streets have no room for a table, so look farther away as well.
		var room := maxf(ALL[act_name].room, 1.5) if ALL.has(act_name) else 1.5
		var spot := _find_room(room)
		if not spot.is_finite():
			spot = _find_room(room, 260.0)
		var act := start(act_name, spot) if spot.is_finite() else null
		if act:
			_promised.erase(act_name)
			_expect(act)
	if acts.size() < ceili(amounts[_graphics.level] * DayTime.get_busyness(self)):
		start(_choose())


## Starts a scene by name, somewhere that fits. Returns null if there is no room.
func start(act_name: String, where := Vector3.INF) -> Act:
	if act_name.is_empty():
		return null
	var room: float = ALL[act_name].room if ALL.has(act_name) else 1.5
	if not where.is_finite():
		where = _find_lawn(room) if ALL.get(act_name, {}).get("needs_snow", false) else _find_room(room)
	if not where.is_finite():
		return null
	var act: Act = (load(FOLDER + act_name + ".gd") as GDScript).new()
	act.name = act_name.to_pascal_case()
	act.set_meta("act", act_name)
	act.life = self
	act.player = _player
	act.needs_dry = ALL.has(act_name) and ALL[act_name].get("dry", false)
	add_child(act, true)
	act.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), where)
	act.set_up()
	acts.append(act)
	_free_at[act_name] = _clock + act.duration + (ALL[act_name].rest if ALL.has(act_name) else 0.0)
	return act


## The people go on with their day if you can see them, and vanish if you can't.
func finish(act: Act) -> void:
	acts.erase(act)
	for person in act.actors:
		if not is_instance_valid(person) or person.act != act:
			continue
		if person.state == Person.State.SITTING or not crowd.is_seen(person.position):
			crowd.remove(person)
		else:
			person.move_on()
	act.queue_free()


## Makes sure a scene will happen soon, like a date you said yes to.
func promise(act_name: String) -> void:
	for act in acts:
		if act.get_meta("act") == act_name and not act.is_over():
			_expect(act)
			return
	if act_name not in _promised:
		_promised.append(act_name)


## It waits for you, and shows you the way.
func _expect(act: Act) -> void:
	act.is_expected = true
	act.must_stay = true
	act.duration = maxf(act.duration, act.age + 900.0)


## The closest spot people can walk on.
func get_sidewalk(spot: Vector3) -> Vector3:
	return _walkways.get_nearest(spot)


func make_ripple(why: String) -> void:
	ripples += 1
	_last_deed = 1
	_deed_at = _clock
	ripple_made.emit(why)


## Hurting people has a price here.
func lose_ripple(why: String) -> void:
	ripples = maxi(ripples - 1, 0)
	_last_deed = -1
	_deed_at = _clock
	ripple_made.emit(why)


## What people say about you: 1 is good, -1 is bad, and 0 means nobody talks.
func get_talk() -> int:
	return _last_deed if _clock - _deed_at < 240.0 else 0


func is_walkable(spot: Vector3) -> bool:
	var nearest := _walkways.get_nearest(spot)
	return Vector2(nearest.x - spot.x, nearest.z - spot.z).length() < 0.12


func find_spot(near: Vector3, closest: float, farthest: float) -> Vector3:
	return _walkways.find_spot(near, closest, farthest)


func _invite_helicopter() -> void:
	if acts.any(func(act: Act) -> bool: return act.get_meta("act") == "helicopter_visit"):
		_next_visit = _clock + visit_pause
		return
	var visit: GDScript = load(FOLDER + "helicopter_visit.gd")
	for attempt in 4: # Looking at a few spots each time keeps this cheap.
		var spot := _walkways.find_spot(_player.global_position, 17.0, 60.0)
		if not spot.is_finite() or acts.any(func(act: Act) -> bool: return act.get_middle().distance_to(spot) < 11.0):
			continue
		if visit.has_open_sky(spot, _city, get_world_3d().direct_space_state):
			start("helicopter_visit", spot)
			_next_visit = _clock + visit_pause
			return


func _choose() -> String:
	var names: Array[String] = []
	var total := 0.0
	var chances: Array[float] = []
	var is_raining := Weather.get_rain(self) > 0.15
	for act_name: String in ALL:
		var is_here := acts.any(func(act: Act) -> bool: return act.get_meta("act") == act_name)
		if is_here or _clock < _free_at.get(act_name, 0.0):
			continue
		if is_raining and ALL[act_name].get("dry", false):
			continue
		if ALL[act_name].get("needs_snow", false) and Seasons.get_cover(self) < Seasons.DEEP:
			continue
		names.append(act_name)
		total += ALL[act_name].get("chance", CHANCE[ALL[act_name].rarity])
		chances.append(total)
	if names.is_empty():
		return ""
	return names[chances.bsearch(randf() * total)]


func _find_room(room: float, farthest := FARTHEST) -> Vector3:
	for attempt in 8:
		var spot := _walkways.find_spot(_player.global_position, CLOSEST, farthest)
		if spot.is_finite() and not crowd.is_seen(spot) and _has_room(spot, room):
			return spot
	return Vector3.INF


func _find_lawn(room: float) -> Vector3:
	var seasons := Seasons.find(self)
	var spot := seasons.find_lawn(_player.global_position, CLOSEST, FARTHEST, room) if seasons else Vector3.INF
	if not spot.is_finite() or crowd.is_seen(spot):
		return Vector3.INF
	for act in acts:
		if act.get_middle().distance_to(spot) < room + 5.0:
			return Vector3.INF
	return spot


func _has_room(spot: Vector3, room: float) -> bool:
	for act in acts:
		if act.get_middle().distance_to(spot) < room + 6.0:
			return false
	for i in 8:
		if not is_walkable(spot + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * room):
			return false
	return true


func _is_visible(act: Act) -> bool:
	return crowd.is_seen(act.get_middle()) or act.actors.any(func(person: Person) -> bool:
		return is_instance_valid(person) and crowd.is_seen(person.position))
