class_name Traffic
extends Node3D
## Cars that drive through the neighborhood: they keep their distance, stop at red
## lights, brake for people and turn where the real streets let them.
##
## The lanes come from the city's own street data, so the one-way streets are the
## real ones. Every lane ends at a crossing. A crossing lets one direction through at
## a time, and only when there is room on the other side, so nothing ever jams.

const GREEN := 13.0
const YELLOW := 4.0
const ALL_RED := 2.0
const CLOSEST := 40.0          ## Never appears closer than this...
const FARTHEST := 125.0
const GONE := 150.0
const HIDDEN := 95.0          ## ...nor in view, unless it is this far away.
const LIGHTS_WORK := 190.0     ## Traffic lights farther away than this can't be seen.
const APART := 13.0
const TO_CROSS := 9.0          ## Seconds people need to get to the other side.
const ROOM_EACH := 16.0        ## New cars only start where every car has this much street.
const PASSES_BY := 60.0        ## Streets this close to you get most of the cars.

enum Light { GREEN, YELLOW, RED }

## How many cars drive around you, for low, medium and high graphics.
@export var amounts: Array[int] = [16, 30, 44]

## A piece of street from one crossing to the next.
class Lane:
	var points: PackedVector3Array
	var length := 0.0
	var from := -1             ## Which crossing it leaves, or -1 at the edge of the map.
	var to := -1
	var ways: Array[Turn] = [] ## Where you can go at the end.
	var before: Array[Lane] = [] ## The lanes that lead into this one.
	var is_second := false     ## Crossings have two directions, which take turns.
	var street := ""

## The curve through a crossing, from one lane into another.
class Turn:
	var points: PackedVector3Array
	var length := 0.0
	var next: Lane
	var angle := 0.0           ## Left is positive.

class Crossing:
	var has_lights := false
	var offset := 0.0
	var inside: Array[TrafficCar] = []
	var middle := Vector3.ZERO
	var arriving: Array[Lane] = []

var lanes: Array[Lane] = []
var crossings: Array[Crossing] = []
var cars: Array[TrafficCar] = []
var clock := 0.0

var _signals: Array[TrafficLight] = []
var _signals_near: Array[TrafficLight] = []
var _lanes_near := Nearby.new()
var _player: Player
var _graphics: Graphics
var _crowd: Crowd
var _wait := 0.0
var _is_started := false


func _ready() -> void:
	add_to_group("traffic")
	_player = get_parent().get_node("Player")
	_graphics = get_parent().get_node("Graphics")
	_crowd = get_parent().get_node_or_null("Crowd")
	TrafficCar.prepare()
	_read_lanes((get_parent().get_node("Neighborhood") as CityBuilder).city)


func _physics_process(delta: float) -> void:
	clock += delta
	for light in _signals_near:
		light.show_light(get_light(light.lane))
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	_signals_near = _signals.filter(func(light: TrafficLight) -> bool:
		return light.global_position.distance_squared_to(_player.global_position) < LIGHTS_WORK * LIGHTS_WORK)
	for car: TrafficCar in cars.duplicate():
		var distance := car.global_position.distance_to(_player.global_position)
		if distance > GONE or ((car.blocked_for > 30.0 or (car.slow_for > 25.0 and distance > 45.0)) and not _is_seen(car.global_position)):
			remove(car)
	var wanted := roundi(amounts[_graphics.level] * DayTime.get_busyness(self))
	if not _is_started:
		_is_started = true
		for i in wanted * 15:
			if cars.size() < wanted:
				_add_somewhere(true)
	elif cars.size() < wanted:
		# Many are missing when you drive fast. Then the streets fill up again quicker.
		for i in clampi((wanted - cars.size()) / 5, 1, 3):
			if randf() < 0.75:
				_add_on_the_way()
			else:
				_add_somewhere(false)


## What a car at the end of this lane sees.
func get_light(lane: Lane) -> Light:
	if lane.to < 0 or not crossings[lane.to].has_lights:
		return Light.GREEN
	var half := GREEN + YELLOW + ALL_RED
	var time := fposmod(clock + crossings[lane.to].offset - (half if lane.is_second else 0.0), half * 2.0)
	return Light.GREEN if time < GREEN else Light.YELLOW if time < GREEN + YELLOW else Light.RED


## How much longer a lane has a red light. 0 when it is green or yellow.
func get_seconds_of_red(lane: Lane) -> float:
	var half := GREEN + YELLOW + ALL_RED
	var time := fposmod(clock + crossings[lane.to].offset - (half if lane.is_second else 0.0), half * 2.0)
	return half * 2.0 - time if time >= GREEN + YELLOW else 0.0


## May somebody at this curb cross the street in this direction? Only while the cars
## that would come at them have a red light. Streets without lights are always fine:
## cars brake there.
func may_walk(spot: Vector3, direction: Vector3) -> bool:
	for i in crossings.size():
		if not crossings[i].has_lights or crossings[i].middle.distance_to(spot) > 17.0:
			continue
		for lane in crossings[i].arriving:
			if absf(_get_end_direction(lane).dot(direction)) < 0.7 and get_seconds_of_red(lane) < TO_CROSS:
				return false
		return true
	return true


## True when a car may leave its lane and drive through the crossing.
func may_enter(car: TrafficCar) -> bool:
	if car.lane.to < 0 or car.turn == null:
		return true
	if get_light(car.lane) == Light.RED:
		return false
	for other in crossings[car.lane.to].inside:
		if is_instance_valid(other) and other != car and other.entered_from != car.lane:
			return false
	# Never stop in the middle of a crossing.
	for other in cars:
		if other != car and other.lane == car.turn.next and not other.is_turning and other.along < 9.0:
			return false
		if other != car and other.is_turning and other.turn.next == car.turn.next:
			return false
	return true


## A street with a queue on it doesn't need more cars.
func _is_full(lane: Lane) -> bool:
	return cars.filter(func(car: TrafficCar) -> bool: return car.lane == lane).size() >= maxi(1, int(lane.length / ROOM_EACH))


## Puts a new car on a lane. Returns null if there is no room.
func add(lane: Lane, along: float) -> TrafficCar:
	var spot := TrafficCar.read_path(lane.points, along)
	for other in cars:
		if other.global_position.distance_to(spot) < APART:
			return null
	for vehicle: Node3D in get_tree().get_nodes_in_group(Vehicle.GROUP):
		if vehicle.global_position.distance_to(spot) < APART:
			return null
	var car := TrafficCar.new()
	car.traffic = self
	car.start(lane, along)
	add_child(car)
	cars.append(car)
	return car


## Swaps a car in traffic for a real one that you can drive. "in_a_crash" is when you drove
## into it.
func hand_over(car: TrafficCar, in_a_crash := false) -> Vehicle:
	var real: Vehicle
	if car.is_bike():
		real = Bike.new()
		(real as Bike).setup(car.type, car.paint)
	else:
		real = KnockedCar.new() if in_a_crash else Car.new()
		(real as Car).setup(car.paint, car.type, car.is_taxi)
	real.fuel = randf_range(0.3, 0.95)
	real.transform = car.global_transform.translated_local(Vector3.UP * 0.05)
	remove(car)
	car.get_parent().remove_child(car)
	get_tree().current_scene.add_child(real) if get_tree().current_scene else get_parent().add_child(real)
	real.reset_physics_interpolation()
	if in_a_crash and real is Car:
		Wrecks.of(self).add(real)
	return real


func remove(car: TrafficCar) -> void:
	cars.erase(car)
	for crossing in crossings:
		crossing.inside.erase(car)
	car.queue_free()


## Everything a driver has to watch out for near a spot: [where, how wide].
func get_obstacles(car: TrafficCar, reach: float) -> Array[Array]:
	var found: Array[Array] = []
	var limit := (reach + 4.0) * (reach + 4.0)
	var middle := car.global_position
	for other in cars:
		if other != car and other.global_position.distance_squared_to(middle) < limit:
			for z: float in ([-0.6, 0.0, 0.6] if other.is_bike() else [-1.4, 0.0, 1.4]):
				found.append([other.global_position + other.global_basis.z * z, 0.4 if other.is_bike() else 1.0])
	for vehicle: Node3D in get_tree().get_nodes_in_group(Vehicle.GROUP):
		if vehicle.global_position.distance_squared_to(middle) < limit:
			# A bicycle at the curb is a lot smaller than a car.
			var is_bike := vehicle is Bike
			for z: float in ([-0.6, 0.0, 0.6] if is_bike else [-1.4, 0.0, 1.4]):
				found.append([vehicle.global_position + vehicle.global_basis.z * z, 0.3 if is_bike else 1.0])
	if _player.vehicle == null and _player.global_position.distance_squared_to(middle) < limit:
		found.append([_player.global_position, 0.45])
	if is_instance_valid(_crowd):
		for person in _crowd.people:
			if person.global_position.distance_squared_to(middle) < limit:
				found.append([person.global_position, 0.4])
				# Drivers also watch where someone is about to walk.
				if person.state == Person.State.WALKING:
					found.append([person.global_position + person.velocity * 0.7, 0.4])
					found.append([person.global_position + person.velocity * 1.4, 0.3])
		for walker in _crowd.far.crossing:
			var place := _crowd.far.get_place(walker)
			if place.distance_squared_to(middle) < limit:
				found.append([place, 0.4])
				found.append([place + walker.way, 0.4])
	return found


## Nobody ever gets hit: whoever is right in front of a moving car jumps back.
func warn_people(car: TrafficCar) -> void:
	if not is_instance_valid(_crowd):
		return
	for person in _crowd.people:
		if person.global_position.distance_squared_to(car.global_position) > 30.0:
			continue
		var spot := car.global_transform.affine_inverse() * person.global_position
		if absf(spot.x) < 1.35 and spot.z > -2.0 and spot.z < 2.6 + car.speed * 0.45:
			var side := signf(spot.x) if absf(spot.x) > 0.05 else 1.0
			person.jump_aside(car.global_basis.x * side, 1.9 - absf(spot.x))


## Is something standing here that will not drive on by itself?
func is_abandoned(spot: Vector3) -> bool:
	for vehicle: Vehicle in get_tree().get_nodes_in_group(Vehicle.GROUP):
		if vehicle.driver == null and vehicle.linear_velocity.length() < 0.3 and vehicle.global_position.distance_to(spot) < 2.4:
			return true
	return false


func _add_somewhere(at_start: bool) -> void:
	var near := _lanes_near.find(_player.global_position, FARTHEST)
	if near.is_empty():
		return
	var lane := lanes[near[randi() % near.size()]]
	var along := randf_range(4.0, maxf(lane.length - 6.0, 4.0))
	var spot := TrafficCar.read_path(lane.points, along)
	var distance := spot.distance_to(_player.global_position)
	if distance > FARTHEST or distance < (20.0 if at_start else CLOSEST):
		return
	if at_start or not _is_seen(spot):
		add(lane, along)


## Starts a car out of sight, on streets that lead past you. Without this, most cars
## would drive somewhere else, and the street you stand in would stay empty.
func _add_on_the_way() -> void:
	var here := _player.global_position
	var near: Array[Lane] = []
	for i in _lanes_near.find(here, PASSES_BY):
		if _get_distance(lanes[i], here) < PASSES_BY:
			near.append(lanes[i])
	if near.is_empty():
		_add_somewhere(false)
		return
	for attempt in 6:
		var route: Array[Lane] = [near.pick_random()]
		for step in 4:
			var lane := route[0]
			var along := randf_range(3.0, maxf(lane.length - 8.0, 3.0))
			var spot := TrafficCar.read_path(lane.points, along)
			var distance := spot.distance_to(here)
			if distance > CLOSEST and distance < FARTHEST and not _is_full(lane) and not _is_seen(spot):
				var car := add(lane, along)
				if car:
					route.remove_at(0)
					car.follow(route)
					return
			var before := lane.before.filter(func(other: Lane) -> bool: return other not in route)
			if before.is_empty():
				break
			route.push_front(before.pick_random())


func _get_distance(lane: Lane, spot: Vector3) -> float:
	var best := INF
	for i in range(1, lane.points.size()):
		best = minf(best, Geometry3D.get_closest_point_to_segment(spot, lane.points[i - 1], lane.points[i]).distance_to(spot))
	return best


func _is_seen(spot: Vector3) -> bool:
	if spot.distance_to(_player.global_position) > HIDDEN:
		return false
	var camera := get_viewport().get_camera_3d()
	return camera.is_position_in_frustum(spot + Vector3.UP) and not Crowd.is_hidden(camera, spot)


# ---------- Building the network ----------

func _read_lanes(city: Dictionary) -> void:
	for i in city.crossings.size():
		var crossing := Crossing.new()
		crossing.has_lights = city.crossings[i].lights
		crossing.offset = i * 7.3
		crossings.append(crossing)
	for data: Dictionary in city.lanes:
		var lane := Lane.new()
		lane.from = int(data.from)
		lane.to = int(data.to)
		lane.street = data.street
		for i in range(0, data.points.size(), 2):
			lane.points.append(Vector3(data.points[i], 0.0, data.points[i + 1]))
		lane.length = _measure(lane.points)
		var area := Rect2(lane.points[0].x, lane.points[0].z, 0.0, 0.0)
		for point in lane.points:
			area = area.expand(Vector2(point.x, point.z))
		_lanes_near.add_area(lanes.size(), area)
		lanes.append(lane)
	for i in crossings.size():
		var ends := PackedVector3Array()
		for lane in lanes:
			if lane.to == i:
				ends.append(lane.points[-1])
				crossings[i].arriving.append(lane)
			if lane.from == i:
				ends.append(lane.points[0])
		for end in ends:
			crossings[i].middle += end / ends.size()
	var first_way := {}
	for i in lanes.size():
		var lane := lanes[i]
		if lane.to < 0:
			continue
		var direction := _get_end_direction(lane)
		if not first_way.has(lane.to):
			first_way[lane.to] = direction
		lane.is_second = absf(direction.dot(first_way[lane.to])) < 0.7
		for next in lanes:
			if next.from == lane.to:
				_connect(lane, next)
		# Turning around is only for dead ends.
		var onward := lane.ways.filter(func(turn: Turn) -> bool: return absf(turn.angle) < 2.6)
		if not onward.is_empty():
			lane.ways.assign(onward)
		for turn in lane.ways:
			turn.next.before.append(lane)
		if crossings[lane.to].has_lights and city.lanes[i].pole:
			var light := TrafficLight.new()
			light.setup(lane, Vector3(city.lanes[i].pole[0], CityBuilder.CURB_HEIGHT, city.lanes[i].pole[1]), direction)
			add_child(light)
			_signals.append(light)


func _connect(lane: Lane, next: Lane) -> void:
	var from := lane.points[-1]
	var to := next.points[0]
	var out := _get_end_direction(lane)
	var into := (next.points[1] - next.points[0]).normalized()
	var turn := Turn.new()
	turn.next = next
	turn.angle = out.signed_angle_to(into, Vector3.UP)
	# A smooth curve that leaves and arrives in the right direction.
	var pull := from.distance_to(to) * 0.42
	for i in 13:
		turn.points.append(from.bezier_interpolate(from + out * pull, to - into * pull, to, i / 12.0))
	turn.length = _measure(turn.points)
	lane.ways.append(turn)


func _get_end_direction(lane: Lane) -> Vector3:
	return (lane.points[-1] - lane.points[-2]).normalized()


func _measure(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total
