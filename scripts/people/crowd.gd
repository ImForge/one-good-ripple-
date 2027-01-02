class_name Crowd
extends Node3D
## Keeps the streets around the player busy.
##
## A real neighborhood has thousands of people, but you only see those nearby. So
## people appear out of sight as you move, and leave once they are far behind you.

const APPEAR_CLOSEST := 14.0     ## Never pops up closer than this.
const APPEAR_FARTHEST := 75.0
const ALWAYS_HIDDEN := 55.0      ## Past this, appearing in view is hard to notice.
const LEAVE_DISTANCE := 90.0
const BUMP_SPEED := 3.5          ## Walking into someone is fine. Running is not.
const CLOSE_BY := 38.0           ## Most people are within this, where you notice them.

## How many people are around you, for low, medium and high graphics.
@export var amounts: Array[int] = [28, 50, 75]
@export_range(0.0, 1.0) var sitting_share := 0.22
## How often two friends chatting appear instead of one person walking.
@export_range(0.0, 1.0) var chatting_share := 0.14
## Now and then someone says hi first. The shortest and longest wait, in seconds.
@export var greeting_pause := Vector2(9.0, 18.0)

var people: Array[Person] = []
var player: Player

var _walkways: Walkways
var _graphics: Graphics
var _benches: Array[Transform3D] = []
var _benches_near := Nearby.new()
var _taken := {} # Which bench each sitting person uses.
var _started := false
var _wait := 0.0
var _next_greeting := 6.0


func _ready() -> void:
	add_to_group("crowd")
	_walkways = get_parent().get_node("Walkways")
	_graphics = get_parent().get_node("Graphics")
	player = get_parent().get_node("Player")
	var spots: Array = (get_parent().get_node("Neighborhood") as CityBuilder).city.benches
	for i in range(0, spots.size(), 3):
		_benches_near.add(_benches.size(), Vector3(spots[i], 0.0, spots[i + 1]))
		_benches.append(Transform3D(Basis(Vector3.UP, spots[i + 2]), Vector3(spots[i], CityBuilder.CURB_HEIGHT, spots[i + 1])))


func _physics_process(delta: float) -> void:
	_check_bumps()
	_next_greeting -= delta
	if _next_greeting <= 0.0:
		_let_someone_greet()
	_wait -= delta
	if _wait > 0.0 or not _walkways.is_ready():
		return
	_wait = 0.15
	_remove_far_people()
	_mind_the_rain()
	var wanted := roundi(amounts[_graphics.level] * DayTime.get_busyness(self) * (1.0 - Weather.get_rain(self) * 0.35))
	if not _started:
		# Fill the streets right away, before anyone can see them appear.
		_started = true
		while people.size() < wanted and _add_someone(true):
			pass
	elif people.size() < wanted:
		_add_someone(false)


## One person at a time notices the rain, so umbrellas open here and there.
func _mind_the_rain() -> void:
	if people.is_empty():
		return
	var rain := Weather.get_rain(self)
	var person: Person = people.pick_random()
	if person.state == Person.State.TROUBLE:
		person.set_umbrella(false)
	elif rain > 0.25 and person.act == null:
		if person.state == Person.State.SITTING:
			person.stand_up()
		elif person.get_instance_id() % 10 < 7: # Three in ten forgot theirs, and hurry.
			person.set_umbrella(true)
		elif person.panic <= 0.0:
			person.walk_speed = maxf(person.walk_speed, 2.3)
	elif rain < 0.08:
		person.set_umbrella(false)


## The positions of everyone within a distance, the player included.
func get_near(person: Person, distance: float) -> Array[Vector3]:
	var near: Array[Vector3] = []
	var limit := distance * distance
	for other in people:
		if other != person and other.position.distance_squared_to(person.position) < limit:
			near.append(other.position)
	if player.global_position.distance_squared_to(person.position) < limit:
		near.append(player.global_position)
	return near


func _add_someone(at_start: bool) -> bool:
	var bench := _find_bench() if Weather.get_rain(self) + Weather.get_snow(self) < 0.2 and _taken.size() < amounts[_graphics.level] * sitting_share else -1
	var farthest := CLOSE_BY if randf() < 0.6 else APPEAR_FARTHEST
	var spot := _benches[bench].origin if bench >= 0 else _walkways.find_spot(
		player.global_position, 6.0 if at_start else APPEAR_CLOSEST, farthest)
	if not spot.is_finite():
		return at_start
	if not at_start and is_seen(spot):
		return false
	if bench >= 0:
		var person := _make_person()
		_taken[person] = bench
		person.start_sitting(_benches[bench].translated_local(Vector3.RIGHT * [-0.45, 0.45].pick_random()))
	elif randf() < chatting_share:
		_add_friends(spot)
	else:
		_make_person().start_walking(spot)
	return true


func _make_person() -> Person:
	var person := Person.new()
	var look := _choose_look()
	person.set_meta("look", look)
	person.setup(self, _walkways, Looks.ALL[look])
	add_child(person)
	people.append(person)
	return person


## Someone with this look, who goes on with their day like everyone else.
func make_known(look: Dictionary) -> Person:
	var person := Person.new()
	person.set_meta("look", Looks.ALL.find(look))
	person.setup(self, _walkways, look)
	add_child(person)
	people.append(person)
	return person


## Someone with a part to play in a scene. The scene decides when they leave.
func make_actor(file: String, act: Act) -> Person:
	var person := Person.new()
	person.act = act
	person.set_meta("look", -1)
	person.setup(self, _walkways, Looks.find(file))
	add_child(person)
	people.append(person)
	return person


func remove(person: Person) -> void:
	people.erase(person)
	_taken.erase(person)
	person.queue_free()


## Two people who stopped to chat. One mostly talks and the other mostly listens.
func _add_friends(spot: Vector3) -> void:
	var angle := randf() * TAU
	var half := Vector3.FORWARD.rotated(Vector3.UP, angle) * 0.52
	# Both must stand on the sidewalk, not on a bench or in the road.
	for side: float in [1.0, -1.0]:
		var place := spot + half * side
		if _walkways.get_nearest(place).distance_to(place) > 0.1:
			_make_person().start_walking(spot)
			return
	_make_person().start_standing(spot + half, angle + PI, ["talk", "talk_relaxed", "talk_excited", "laugh"])
	_make_person().start_standing(spot - half, angle, ["listen", "listen", "nod", "laugh", "talk_relaxed"])


## A look that few people nearby have right now, so you don't meet twins.
func _choose_look() -> int:
	var used := PackedInt32Array()
	used.resize(Looks.ALL.size())
	for person in people:
		if person.get_meta("look") >= 0:
			used[person.get_meta("look")] += 1
	var best := 0
	var best_score := INF
	for i in used.size():
		var score := used[i] + randf() * 0.9
		if score < best_score:
			best_score = score
			best = i
	return best


## Someone walking past you says hi, if anyone is near and in front of you.
func _let_someone_greet() -> void:
	_next_greeting = 0.5 # Nobody near? Look again soon.
	for person in people:
		var offset := person.position - player.global_position
		if person.act or person.state != Person.State.WALKING or person.is_speaking() or offset.length() > 4.5:
			continue
		if offset.normalized().dot(player.get_view_direction()) > 0.3:
			person.call_out()
			_next_greeting = randf_range(greeting_pause.x, greeting_pause.y)
			return


func _find_bench() -> int:
	var near := _benches_near.find(player.global_position, APPEAR_FARTHEST)
	for attempt in mini(12, near.size()):
		var index := near[randi() % near.size()]
		var distance := _benches[index].origin.distance_to(player.global_position)
		if distance > APPEAR_CLOSEST and distance < APPEAR_FARTHEST and index not in _taken.values():
			return index
	return -1


## The closest bench nobody sits on, or IDENTITY if there is none.
func find_free_bench(near: Vector3, farthest: float) -> Transform3D:
	var best := Transform3D.IDENTITY
	for i in _benches_near.find(near, farthest):
		var distance := _benches[i].origin.distance_to(near)
		if distance < farthest and i not in _taken.values():
			farthest = distance
			best = _benches[i]
	return best


func get_traffic() -> Traffic:
	return get_tree().get_first_node_in_group("traffic") as Traffic


func leave_bench(person: Person) -> void:
	_taken.erase(person)


## A fight, or something as scary. Some run, some film it, and some just stare.
func alarm(where: Vector3, victim: Person = null) -> void:
	for person in people:
		var distance := person.position.distance_to(where)
		if person == victim or person.act or distance > 13.0 or person.panic > 0.0:
			continue
		if person.state not in [Person.State.WALKING, Person.State.RESTING, Person.State.STANDING, Person.State.SITTING]:
			continue
		var luck := randf()
		if luck < 0.5 or distance < 3.0:
			person.run_away(where)
			if luck < 0.2:
				person.say_silently(Trouble.SCARED.pick_random())
		elif luck < 0.8 and person.state != Person.State.SITTING:
			person.stare(where, 9.0)
		else:
			person.look_at_noise(4.0)


func is_seen(spot: Vector3) -> bool:
	if spot.distance_to(player.global_position) > ALWAYS_HIDDEN:
		return false
	return get_viewport().get_camera_3d().is_position_in_frustum(spot + Vector3.UP)


func _remove_far_people() -> void:
	for i in range(people.size() - 1, -1, -1):
		var person := people[i]
		if person.act == null and person.position.distance_to(player.global_position) > LEAVE_DISTANCE:
			people.remove_at(i)
			_taken.erase(person)
			person.queue_free()


func _check_bumps() -> void:
	if player.vehicle:
		_clear_the_way(player.vehicle)
		return
	if player.get_ground_speed() < BUMP_SPEED:
		return
	for person in people:
		var offset := person.position - player.global_position
		if offset.length() < 0.85 and offset.dot(player.velocity) > 0.0:
			person.bump(Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.45)


## Whoever is in the way of a moving vehicle jumps aside, if it isn't too fast.
func _clear_the_way(vehicle: Vehicle) -> void:
	var speed := Vector3(vehicle.linear_velocity.x, 0.0, vehicle.linear_velocity.z)
	if speed.length() < 0.8:
		return
	var ahead := speed.normalized()
	var right := ahead.cross(Vector3.UP)
	var far := 3.2 + speed.length() * 0.75
	for person in people:
		var offset := person.global_position - vehicle.global_position
		if absf(offset.y) > 2.0:
			continue
		var forward := offset.dot(ahead)
		var side := offset.dot(right)
		if forward > -2.6 and forward < far and absf(side) < 1.7:
			# Most people are quick enough. At high speed some just stand there and stare.
			if speed.length() > 8.0 and (person.get_instance_id() / 64 + Time.get_ticks_msec() / 6000) % 5 < 2:
				continue
			var way := right * (1.0 if side >= 0.0 else -1.0)
			person.jump_aside(way, 1.9 - absf(side))


## Everyone close by looks up at a horn.
func hear_horn(from: Vector3) -> void:
	for person in people:
		if person.global_position.distance_to(from) < 14.0:
			person.look_at_noise(1.8)
