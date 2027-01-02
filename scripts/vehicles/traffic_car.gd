class_name TrafficCar
extends AnimatableBody3D
## One car, motorcycle or bicycle in traffic, with someone at the wheel. It follows its lane instead of
## using real suspension, so a street full of them stays fast.
## The front is +Z, like every other vehicle.

const SPEED_UP := 2.2          ## Meters per second, every second.
const SLOW_DOWN := 3.2         ## Normal braking...
const EMERGENCY := 9.0         ## ...and when a child runs after a ball.
const TURN_SPEED := 4.6
const HALF_LENGTH := 2.45
const KEEP_CLEAR := 1.8        ## Meters left to whatever is in front.
const LOOK_AGAIN := 0.1
const CLOSE := 32.0            ## Only this close can you see who is driving.

var traffic: Traffic
var lane: Traffic.Lane
var turn: Traffic.Turn         ## Where it goes at the end of the lane.
var is_turning := false        ## True while on the crossing.
var entered_from: Traffic.Lane
var along := 0.0               ## Meters along the lane, or along the turn.
var speed := 0.0
var limit := 9.0
var blocked_for := 0.0
var who: Dictionary            ## The look of the person who drives.
var type := "sedan"
var is_taxi := false
var paint := Color.WHITE

var _before: PackedVector3Array ## What it drove on last, for the back wheels.
var _gap := INF
var slow_for := 0.0           ## Seconds since it last really drove.
var _is_going := false         ## The light turned yellow too late to stop.
var _detour := 0.0             ## Meters to the side, to get around something in the way.
var _detour_from := 0.0
var _route: Array[Traffic.Lane] = []
var _wait := randf() * LOOK_AGAIN
var _honk_wait := randf_range(4.0, 9.0)
var _wheels: Array[Node3D] = []
var _brake_lights: Node3D
var _indicators: Array[Node3D] = []
var _headlight: SpotLight3D
var _driver: CharacterModel
var _engine: AudioStreamPlayer3D
var _heading := 0.0
var _axle := 1.4
var _wheel_size := 0.33
var _bike: Dictionary          ## The parts of a motorcycle or bicycle. Empty for cars.
var _look: Node3D
var _far := 0.0                ## Meters to you. Far away, everything happens less often.
var _last_heading := 0.0

static var _bodies := {}


static func read_path(points: PackedVector3Array, distance: float) -> Vector3:
	for i in range(1, points.size()):
		var size := points[i - 1].distance_to(points[i])
		if distance <= size or i == points.size() - 1:
			return points[i - 1].lerp(points[i], distance / maxf(size, 0.001))
		distance -= size
	return points[0]


## Builds every kind of car in every color while the game loads. Doing that when a car
## first drives up would stop the picture for a moment.
static func prepare() -> void:
	for kind: String in CarShape.TYPES:
		CarParts.get_inside(kind, true) # For when you take or hit one.
		for paint: Color in CityBuilder.get_car_colors(kind):
			_get_body(kind, paint, false)
	CarParts.forget_outsides()
	for paint: Color in CityBuilder.CAR_COLORS:
		for kind: String in Bike.TYPES:
			BikeParts.make(kind, paint).frame.free()
	_get_body("sedan", CityBuilder.TAXI_YELLOW, true)


## Give this a duplicate() before you use it.
static func _get_body(kind: String, color: Color, taxi: bool) -> Node3D:
	var key := "%s %s %s" % [kind, color, taxi]
	if not _bodies.has(key):
		_bodies[key] = CarParts.make_body(kind, color, taxi)
	return _bodies[key]


func start(new_lane: Traffic.Lane, where: float) -> void:
	lane = new_lane
	along = where
	limit = randf_range(8.0, 11.0)
	speed = limit * 0.5
	_choose_way()


func _ready() -> void:
	sync_to_physics = false
	collision_layer = CityBuilder.LAYER_WORLD
	collision_mask = 0
	is_taxi = randf() < 0.3
	type = "sedan" if is_taxi else CityBuilder.CAR_TYPES.pick_random()
	var luck := randf()
	if luck < 0.17:
		is_taxi = false
		type = "motorcycle" if luck < 0.10 else "bicycle"
		if type == "bicycle":
			limit = randf_range(5.2, 6.8)
	paint = CityBuilder.TAXI_YELLOW if is_taxi else (CityBuilder.CAR_COLORS if is_bike() else CityBuilder.get_car_colors(type)).pick_random()
	if is_bike():
		_build_bike()
	else:
		_build()
	var handle := TrafficHandle.new()
	handle.car = self
	add_child(handle)
	_place()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_far = global_position.distance_to(traffic._player.global_position)
		_wait = LOOK_AGAIN * (1.0 if _far < 70.0 else 2.0)
		_gap = _look_ahead()
		if speed > 0.8:
			traffic.warn_people(self)
		_update_details()
	var goal := minf(limit, _get_safe_speed(_gap))
	if is_turning:
		goal = minf(goal, _get_turn_speed())
	elif turn:
		# Slow down in time for the turn, and stop at the line if we may not go.
		var left := lane.length - along
		goal = minf(goal, sqrt(_get_turn_speed() ** 2 + 2.0 * SLOW_DOWN * maxf(left, 0.0)))
		# At yellow, only cars that can't stop in time go on. Somebody who had to stop
		# anyway, for a person perhaps, waits for the next green.
		var light := traffic.get_light(lane)
		if light == Traffic.Light.GREEN or left >= speed * speed / (2.0 * SLOW_DOWN):
			_is_going = false
		elif light == Traffic.Light.YELLOW:
			_is_going = true
		if left < 34.0 and not _is_going and (light != Traffic.Light.GREEN or not traffic.may_enter(self)):
			goal = minf(goal, _get_safe_speed(left - 0.3))
	var brake := EMERGENCY if _gap < speed * speed / (2.0 * SLOW_DOWN) else SLOW_DOWN * 1.4
	_brake_lights.visible = goal < speed - 0.25 or speed < 0.2
	speed = move_toward(speed, goal, (SPEED_UP if goal > speed else brake) * delta)
	blocked_for = blocked_for + delta if speed < 0.1 else 0.0
	slow_for = slow_for + delta if speed < 3.0 else 0.0
	_honk_if_stuck(delta)
	if blocked_for > 4.0 and not is_turning:
		_try_detour()
	_advance(speed * delta)
	if is_queued_for_deletion():
		return
	_place()
	if _far > 70.0:
		return # Nobody sees wheels turn from there.
	if is_bike():
		_ride(delta)
		return
	for wheel in _wheels:
		wheel.get_child(0).rotate_x(speed * delta / _wheel_size)


## The speed from which it can still stop within this distance.
func _get_safe_speed(distance: float) -> float:
	return sqrt(2.0 * SLOW_DOWN * maxf(distance, 0.0))


func _get_turn_speed() -> float:
	return TURN_SPEED if turn and absf(turn.angle) > 0.45 else limit


func _advance(distance: float) -> void:
	along += distance
	if is_turning and along >= turn.length:
		along -= turn.length
		traffic.crossings[lane.to].inside.erase(self)
		_before = turn.points
		lane = turn.next
		_detour = 0.0
		is_turning = false
		_choose_way()
	elif not is_turning and along >= lane.length:
		if turn == null:
			traffic.remove(self) # The end of the map.
			return
		along -= lane.length
		_before = lane.points
		entered_from = lane
		is_turning = true
		_is_going = false
		traffic.crossings[lane.to].inside.append(self)


func _choose_way() -> void:
	turn = lane.ways.pick_random() if not lane.ways.is_empty() else null
	if _route.is_empty():
		return
	for way in lane.ways:
		if way.next == _route[0]:
			turn = way
	_route.remove_at(0)


## Drives along these lanes first, and after that wherever it likes.
func follow(route: Array[Traffic.Lane]) -> void:
	_route = route
	_choose_way()


## The road ahead or behind, in meters from the middle of the car.
func _get_point(offset: float) -> Vector3:
	var points := turn.points if is_turning else lane.points
	var length := turn.length if is_turning else lane.length
	var distance := along + offset
	if distance < 0.0:
		if _before.is_empty():
			return points[0] + (points[0] - points[1]).normalized() * -distance
		var size := 0.0
		for i in range(1, _before.size()):
			size += _before[i - 1].distance_to(_before[i])
		return read_path(_before, maxf(size + distance, 0.0))
	if distance > length:
		if is_turning:
			return read_path(turn.next.points, distance - length)
		if turn:
			return read_path(turn.points, distance - length)
		return points[-1] + (points[-1] - points[-2]).normalized() * (distance - length)
	if _detour != 0.0 and not is_turning:
		# Out over five meters, along the obstacle, and back in.
		var part := distance - _detour_from
		var aside := smoothstep(0.0, 6.0, part) * (1.0 - smoothstep(15.0, 22.0, part))
		var way := (read_path(points, distance + 0.5) - read_path(points, maxf(distance - 0.5, 0.0))).normalized()
		return read_path(points, distance) + way.cross(Vector3.UP) * _detour * aside
	return read_path(points, distance)


## Steers around a car somebody left in the road, on the side that is free.
func _try_detour() -> void:
	if _gap > 2.5 or lane.length - along < 24.0 or (_detour != 0.0 and along - _detour_from < 22.0):
		return
	if not range(3, 8).any(func(ahead: int) -> bool: return traffic.is_abandoned(_get_point(float(ahead)))):
		return
	_detour_from = along
	for side: float in [-2.7, 2.7]:
		var beside := global_position + global_basis.x * -side
		if traffic.cars.any(func(other: TrafficCar) -> bool: return other != self and other.global_position.distance_to(beside) < 10.0 and absf(global_basis.x.dot(other.global_position - global_position)) > 1.2):
			continue # Somebody is driving there.
		_detour = side
		if _look_ahead() > 9.0:
			return
	_detour = 0.0


## Both axles stay on the road, so the car turns like a real one.
func _place() -> void:
	var front := _get_point(_axle)
	var back := _get_point(-_axle)
	var way := front - back
	if way.length() < 0.1:
		return
	_heading = atan2(way.x, way.z)
	global_transform = Transform3D(Basis(Vector3.UP, _heading), (front + back) / 2.0)
	var ahead := _get_point(_axle + 1.5) - front
	var steer := clampf(angle_difference(_heading, atan2(ahead.x, ahead.z)) * 1.6, -0.6, 0.6)
	if is_bike():
		_bike.steering.rotation.y = lerp_angle(_bike.steering.rotation.y, steer * 0.7, 0.2)
		return
	for i in 2:
		_wheels[i].rotation.y = lerp_angle(_wheels[i].rotation.y, steer, 0.2)


## Meters of free road in front of the bumper.
func _look_ahead() -> float:
	var reach := speed * speed / (2.0 * SLOW_DOWN) + 9.0
	var obstacles := traffic.get_obstacles(self, reach)
	if obstacles.is_empty():
		return INF
	var distance := HALF_LENGTH * 0.6
	while distance < reach + HALF_LENGTH:
		var spot := _get_point(distance)
		for obstacle: Array in obstacles:
			var offset: Vector3 = obstacle[0] - spot
			if absf(offset.y) > 2.5:
				continue
			offset.y = 0.0
			var wide: float = obstacle[1] + 1.02
			if offset.length_squared() < wide * wide and offset.dot(global_basis.z) > -0.5 * float(distance > HALF_LENGTH):
				return maxf(distance - HALF_LENGTH - obstacle[1] - KEEP_CLEAR + 1.0, 0.0)
		distance += 1.0
	return INF


## New Yorkers wait a moment. Just a moment.
func _honk_if_stuck(delta: float) -> void:
	if speed > 0.5 or _gap > 2.0:
		_honk_wait = maxf(_honk_wait, 4.0)
		return
	if not is_turning and traffic.get_light(lane) == Traffic.Light.RED:
		return
	_honk_wait -= delta
	if _honk_wait <= 0.0:
		_honk_wait = randf_range(7.0, 16.0)
		Sounds.play("horn", self, global_position + global_basis.z * 2.0 + Vector3.UP, -9.0, 60.0, randf_range(0.92, 1.12))
		get_tree().call_group("crowd", "hear_horn", global_position)


func is_bike() -> bool:
	return type in Bike.TYPES


## Leans into corners, turns the pedals, and puts a foot down at a red light.
func _ride(delta: float) -> void:
	var turning := angle_difference(_last_heading, _heading) / maxf(delta, 0.001)
	_last_heading = _heading
	var lean := clampf(-atan(speed * turning / 9.8), -0.6, 0.6) if speed > 0.5 else -0.09
	_look.rotation.z = lerpf(_look.rotation.z, lean, 1.0 - exp(-6.0 * delta))
	var roll := speed * delta / _wheel_size
	_bike.front_wheel.rotate_x(roll)
	_bike.back_wheel.rotate_x(roll)
	if type == "bicycle" and speed > 0.3:
		_bike.crank.rotate_x(roll * 0.42)
		for pedal: Node3D in [_bike.left_pedal, _bike.right_pedal]:
			pedal.global_basis = _look.global_basis
	var foot_down := speed < 0.3
	if _driver.visible and foot_down != _driver.get_meta("foot_down", false):
		_driver.set_meta("foot_down", foot_down)
		if foot_down:
			_driver.hands.hold("left_foot", self, Vector3(0.34, 0.09, _driver.position.z + 0.16))
		else:
			_driver.hands.hold("left_foot", _bike.left_pedal, Vector3(0, 0.10, -0.07))


# ---------- The look ----------

func _build_bike() -> void:
	var settings: Dictionary = Bike.TYPES[type]
	_axle = settings.axle
	_wheel_size = settings.wheel
	_look = Node3D.new()
	add_child(_look)
	_bike = BikeParts.make(type, paint)
	_look.add_child(_bike.frame)
	if _bike.has("stand"):
		_bike.stand.visible = false
	_brake_lights = _bike.brake_light if _bike.has("brake_light") else Node3D.new()
	_headlight = _bike.light
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.5, 1.8)
	var collision := CollisionShape3D.new()
	collision.shape = box
	collision.position.y = 0.85
	add_child(collision)
	_add_driver(_look, settings.seat)
	_driver.hands.bend = settings.bend
	for limb: Array in [["left_hand", "left_grip", Vector3.ZERO], ["right_hand", "right_grip", Vector3.ZERO],
			["left_foot", "left_pedal", Vector3(0, 0.10, -0.07)], ["right_foot", "right_pedal", Vector3(0, 0.10, -0.07)]]:
		_driver.hands.hold(limb[0], _bike[limb[1]], limb[2])
	_add_engine()
	_engine.unit_size = 5.0
	if type == "bicycle":
		_engine.stop()


func _add_driver(parent: Node3D, where: Vector3) -> void:
	who = Looks.ALL.pick_random()
	_driver = CharacterModel.new()
	_driver.person = load(CharacterModel.FOLDER + who.file + ".glb")
	_driver.is_woman = who.file.contains("female")
	_driver.rotation.y = PI
	_driver.position = where
	parent.add_child(_driver)
	_driver.show_move("sit")


func _add_engine() -> void:
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = Sounds.get_loop("engine")
	_engine.bus = &"Outdoors"
	_engine.unit_size = 4.0
	_engine.max_distance = 38.0
	_engine.max_db = -6.0
	add_child(_engine)
	_engine.play(randf() * 2.0)


func _build() -> void:
	var shape: Dictionary = CarShape.TYPES[type]
	var lift: float = shape.seat_lift
	_axle = shape.axle
	_wheel_size = shape.wheel
	var look := Node3D.new()
	look.rotation.y = -PI / 2.0
	add_child(look)
	look.add_child(_get_body(type, paint, is_taxi).duplicate())
	_brake_lights = CarParts.make_brake_lights(type)
	look.add_child(_brake_lights)
	for z: float in [_axle, -_axle]:
		var track: float = CarShape.read_type(type, "track")
		for x: float in [track, -track]:
			var holder := Node3D.new()
			holder.position = Vector3(x, _wheel_size, z)
			holder.set_meta("wheel", true) # damage.gd leaves these round.
			var spin := Node3D.new()
			var wheel_key := "wheel %s %s" % [signf(x), type]
			if not _bodies.has(wheel_key):
				_bodies[wheel_key] = CarParts.make_wheel(-signf(x), _wheel_size, type)
			spin.add_child((_bodies[wheel_key] as Node3D).duplicate())
			holder.add_child(spin)
			add_child(holder)
			_wheels.append(holder)
	var top: Array = shape.top
	_indicators = CarParts.make_signals(type)
	for lamp in _indicators:
		add_child(lamp)
	_headlight = SpotLight3D.new()
	_headlight.position = Vector3(0.0, 0.72 + lift, top[-1][0] + 0.05)
	_headlight.rotation = Vector3(deg_to_rad(-7.0), PI, 0.0)
	_headlight.spot_range = 22.0
	_headlight.spot_angle = 40.0
	_headlight.light_energy = 5.0
	_headlight.light_color = Color(1.0, 0.95, 0.86)
	_headlight.light_cull_mask = 1
	_headlight.visible = false
	add_child(_headlight)

	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.25, HALF_LENGTH * 2.0 - 0.2)
	var collision := CollisionShape3D.new()
	collision.shape = box
	collision.position.y = 0.85 + lift
	add_child(collision)

	_add_driver(self, Vector3(0.38, -0.14 + lift, -0.12))
	var up := Vector3.UP * lift
	_driver.hands.hold("left_hand", self, Vector3(0.56, 0.87, 0.36) + up)
	_driver.hands.hold("right_hand", self, Vector3(0.20, 0.87, 0.36) + up)

	_add_engine()


## Ten times a second is plenty for these.
func _update_details() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var distance := global_position.distance_to(player.global_position)
	var is_close := distance < (CLOSE if not is_bike() else 75.0) # A bike without a rider looks odd.
	if _driver.visible != is_close:
		_driver.visible = is_close
		_driver.process_mode = Node.PROCESS_MODE_INHERIT if is_close else Node.PROCESS_MODE_DISABLED
	_headlight.visible = distance < 60.0 and DayTime.is_dim(self)
	_engine.pitch_scale = (1.0 if is_bike() else 0.62) + clampf(speed / 12.0, 0.0, 1.0) * 0.65
	_engine.volume_db = -20.0 + clampf(speed / 9.0, 0.0, 1.0) * 7.0
	var blinks := fposmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.4
	var is_near_turn := turn != null and absf(turn.angle) > 0.45 and (is_turning or lane.length - along < 28.0)
	if _indicators.is_empty():
		return
	_indicators[0].visible = is_near_turn and turn.angle > 0.0 and blinks
	_indicators[1].visible = is_near_turn and turn.angle < 0.0 and blinks
