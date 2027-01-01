class_name Lift
extends Node3D
## A lift that really travels: a car that goes up and down, with doors that slide,
## a button for every floor and a display that counts along.
##
## The node sits on the ground floor, in the middle of the doorway. +Z points out
## into the hall and the car hangs behind it, at -Z. Each floor's doors and call
## button are a LiftLanding, which the building adds when it builds that floor.
##
## What it does, in order:
##   1. Somebody presses a button, so that floor is added to "wanted".
##   2. The doors close, unless someone stands in between.
##   3. The car speeds up, travels and slows down, and takes you along.
##   4. The doors open, the button goes dark, and it waits a few seconds.

enum State { WAITING, CLOSING, MOVING, OPENING, OPEN }

const GAP := 0.14              ## From the hall's edge to the car, filled by two sills.
const TALL := 2.25             ## The inside of the car.
const DOOR_TALL := 2.08
const DOOR_TIME := 0.85        ## Seconds to slide open or shut.
const STAY_OPEN := 4.0
const BOOST := 1.3             ## How hard it speeds up and brakes, in m/s².

var hole: Vector2              ## Width and depth of the shaft.
var door_wide: float
var stops: Array[float] = []   ## Height of every stop above the first one.
var names: Array[String] = []  ## What is written on each button.
var top_speed := 1.6

var landings := {}             ## Stop number: LiftLanding.
var wanted: Array[int] = []    ## Where it still has to go.
var at := 0                    ## The last stop it was at.
var state := State.WAITING
var car: Node3D
var panel: LiftPanel

var _speed := 0.0
var _direction := 0            ## 1 is up, -1 is down, 0 is neither.
var _open := 0.0               ## 0 is shut and 1 is wide open.
var _time_left := 0.0
var _shutters: Array[Node3D] = []
var _gate: CollisionShape3D
var _display: Label3D
var _hum: AudioStreamPlayer3D
var _shown := ""


## Call this before adding the lift to the scene. "hole_size" is the width and depth
## of the shaft, seen from the hall.
func setup(hole_size: Vector2, door_width: float, heights: Array[float], stop_names: Array[String]) -> void:
	hole = hole_size
	door_wide = door_width
	stops = heights
	names = stop_names
	# Tall buildings have fast lifts, so the ride never takes much over 20 seconds.
	top_speed = clampf(stops[-1] / 12.0, 1.6, 4.5)
	_build_car()


func add_landing(landing: LiftLanding) -> void:
	landing.lift = self
	landings[landing.stop] = landing
	landing.show_open(_open if landing.stop == at and state != State.MOVING else 0.0)
	landing.show_text(_shown)
	landing.show_called(landing.stop in wanted)


func remove_landing(stop: int) -> void:
	landings.erase(stop)


# ---------- Who wants to go where ----------

## Somebody pressed a button, in the car or in the hall.
func call_to(stop: int) -> void:
	if stop == at and state != State.MOVING:
		open_doors()
		return
	if stop not in wanted:
		wanted.append(stop)
		_show_wanted(stop)
	if state == State.OPEN:
		_time_left = minf(_time_left, 1.2)


func open_doors() -> void:
	if state == State.MOVING:
		return
	if state != State.OPEN and state != State.OPENING:
		_play("lift_door", -12.0)
		state = State.OPENING
	_time_left = STAY_OPEN


func close_doors() -> void:
	if state == State.OPEN:
		_time_left = 0.0


func is_here(stop: int) -> bool:
	return stop == at and state != State.MOVING


func is_open_at(stop: int) -> bool:
	return is_here(stop) and _open > 0.6


## Inside the car, or standing on its doorstep.
func is_aboard(player: Player) -> bool:
	if player == null or player.vehicle:
		return false
	var spot := car.global_transform.affine_inverse() * player.global_position
	return absf(spot.x) < hole.x / 2.0 and spot.z < -GAP and spot.z > -hole.y and spot.y > -0.5 and spot.y < TALL


## On its way with you in it.
func is_carrying() -> bool:
	return state == State.MOVING and is_aboard(_player())


## Where it goes next: on in the same direction first, like a real one.
func get_next() -> int:
	var best := -1
	var best_far := INF
	for stop in wanted:
		var far := absf(stops[stop] - car.position.y)
		if _direction != 0 and signf(stops[stop] - car.position.y) != _direction:
			far += 1000.0
		if state == State.MOVING and signf(stops[stop] - car.position.y) == _direction \
				and far < _braking_distance() - 0.02:
			far += 2000.0 # Too late to stop there. Next time around.
		if far < best_far:
			best_far = far
			best = stop
	return best


# ---------- Every moment ----------

func _physics_process(delta: float) -> void:
	match state:
		State.WAITING:
			if not wanted.is_empty():
				state = State.MOVING
				_speed = 0.0
				_direction = 0
				_direction = int(signf(stops[get_next()] - car.position.y))
		State.MOVING:
			_travel(delta)
		State.OPENING:
			_slide(_open + delta / DOOR_TIME)
			if _open >= 1.0:
				state = State.OPEN
				_time_left = STAY_OPEN
		State.OPEN:
			_time_left -= delta
			if _time_left <= 0.0:
				if _is_blocked():
					_time_left = 0.6
				else:
					state = State.CLOSING
					_play("lift_door", -13.0)
		State.CLOSING:
			if _is_blocked():
				state = State.OPENING # Real ones do this too, so nobody gets squeezed.
			else:
				_slide(_open - delta / DOOR_TIME)
				if _open <= 0.0:
					state = State.WAITING
	_show_floor()


func _travel(delta: float) -> void:
	var next := get_next()
	if next < 0:
		state = State.WAITING
		return
	var left := stops[next] - car.position.y
	# School physics again: v² = 2as says how fast we may still go and stop in time.
	var limit := minf(top_speed, sqrt(2.0 * BOOST * absf(left)) + 0.02)
	_speed = minf(_speed + BOOST * delta, limit)
	var step := clampf(left, -_speed * delta, _speed * delta)
	# First take along whoever is inside, then the car itself.
	var player := _player()
	if is_aboard(player):
		player.global_position.y += step
	car.position.y += step
	_hum.volume_db = lerpf(-34.0, -19.0, _speed / top_speed)
	if not _hum.playing:
		_hum.play(randf() * 2.0)
	if absf(stops[next] - car.position.y) < 0.002:
		# In tall buildings the floor may still be on its way. Wait with closed doors.
		if not landings.has(next):
			_speed = 0.0
			return
		_arrive(next)


func _arrive(stop: int) -> void:
	car.position.y = stops[stop]
	at = stop
	wanted.erase(stop)
	_show_wanted(stop)
	_speed = 0.0
	_direction = 0
	_hum.stop()
	_play("lift_ding", -9.0)
	state = State.WAITING
	open_doors()


func _braking_distance() -> float:
	return _speed * _speed / (2.0 * BOOST)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


## Is somebody standing between the doors?
func _is_blocked() -> bool:
	var player := _player()
	if player == null:
		return false
	var spot := car.global_transform.affine_inverse() * player.global_position
	return absf(spot.x) < door_wide / 2.0 + 0.3 and spot.z > -GAP - 0.36 and spot.z < 0.42 and absf(spot.y) < 1.5


func _slide(amount: float) -> void:
	_open = clampf(amount, 0.0, 1.0)
	slide_shutters(_shutters, door_wide, _open)
	_gate.disabled = _open > 0.0
	if landings.has(at):
		(landings[at] as LiftLanding).show_open(_open)


## Two steel sheets that meet in the middle. There is little room beside the doorway,
## so like the folding doors of small lifts they get narrower as they slide aside.
static func slide_shutters(shutters: Array[Node3D], wide: float, amount: float) -> void:
	var eased := smoothstep(0.0, 1.0, amount)
	var half := wide / 2.0
	var inner := eased * (half - 0.01)
	var width := lerpf(half, 0.20, eased)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		shutters[i].position.x = side * (inner + width / 2.0)
		shutters[i].scale.x = width / half


# ---------- What you see and hear ----------

## Which floor the car is passing now.
func _show_floor() -> void:
	var nearest := 0
	for i in stops.size():
		if absf(stops[i] - car.position.y) < absf(stops[nearest] - car.position.y):
			nearest = i
	if state == State.MOVING:
		at = nearest
	var arrow := ""
	if state == State.MOVING:
		arrow = "▲ " if _direction > 0 else "▼ "
	var text := arrow + names[nearest]
	if text == _shown:
		return
	_shown = text
	_display.text = text
	for stop: int in landings:
		(landings[stop] as LiftLanding).show_text(text)


func _show_wanted(stop: int) -> void:
	panel.light(stop, stop in wanted)
	if landings.has(stop):
		(landings[stop] as LiftLanding).show_called(stop in wanted)


func _play(what: String, volume: float) -> void:
	Sounds.play(what, self, car.global_position + Vector3.UP * 1.5, volume, 18.0)


# ---------- Building the car ----------

func _build_car() -> void:
	car = Node3D.new()
	car.name = "Car"
	add_child(car)
	var wide := hole.x - 0.08
	var deep := hole.y - GAP - 0.04
	var middle := Vector3(0.0, 0.0, -GAP - deep / 2.0)
	var side := (wide - door_wide) / 2.0
	var steel := Color(0.62, 0.63, 0.65)
	var panelling := Color(0.52, 0.36, 0.24)

	var kit := MeshKit.new()
	kit.box("rubber", middle + Vector3.DOWN * 0.04, Vector3(wide, 0.08, deep), Color(1.5, 1.4, 1.3))
	kit.box("metal", Vector3(0, -0.02, -GAP + 0.025), Vector3(door_wide, 0.04, 0.05), steel)
	kit.box("painted_metal", middle + Vector3.UP * (TALL + 0.03), Vector3(wide, 0.06, deep), Color(0.88, 0.88, 0.86))
	for x: float in [-1.0, 1.0]:
		kit.box("painted_metal", middle + Vector3(x * (wide / 2.0 - 0.02), TALL / 2.0, 0), Vector3(0.04, TALL, deep), steel)
		kit.box("wood", middle + Vector3(x * (wide / 2.0 - 0.045), 0.56, 0), Vector3(0.012, 0.86, deep - 0.16), panelling)
		kit.box("painted_metal", Vector3(x * (wide - side) / 2.0, TALL / 2.0, -GAP - 0.02), Vector3(side, TALL, 0.04), steel)
		kit.bar("car_chrome", middle + Vector3(x * (wide / 2.0 - 0.09), 0.95, -deep / 2.0 + 0.1), middle + Vector3(x * (wide / 2.0 - 0.09), 0.95, deep / 2.0 - 0.2), 0.017, 0.017, 10)
	kit.box("painted_metal", middle + Vector3(0, TALL / 2.0, -deep / 2.0 + 0.02), Vector3(wide, TALL, 0.04), steel)
	kit.box("wood", middle + Vector3(0, 0.56, -deep / 2.0 + 0.045), Vector3(wide - 0.12, 0.86, 0.012), panelling)
	kit.box("mirror", middle + Vector3(0, 1.52, -deep / 2.0 + 0.045), Vector3(wide - 0.30, 0.86, 0.008))
	kit.bar("car_chrome", middle + Vector3(-wide / 2.0 + 0.1, 0.95, -deep / 2.0 + 0.10), middle + Vector3(wide / 2.0 - 0.1, 0.95, -deep / 2.0 + 0.10), 0.017, 0.017, 10)
	kit.box("painted_metal", Vector3(0, (TALL + DOOR_TALL) / 2.0, -GAP - 0.02), Vector3(door_wide, TALL - DOOR_TALL, 0.04), steel)
	for x: float in [-0.25, 0.25]:
		kit.box("lamp_glow", middle + Vector3(x * wide, TALL - 0.005, 0), Vector3(0.16, 0.012, deep * 0.6))
	var look := kit.make_node("Look")
	look.layers = EnterableBuilding.INDOOR_LAYER
	car.add_child(look)

	# Solid boxes, which are cheap to move around.
	var body := StaticBody3D.new()
	body.name = "CarBody"
	car.add_child(body)
	var back := -GAP - deep
	_add_solid(body, Vector3(0, -0.06, (back - 0.08) / 2.0), Vector3(wide, 0.12, absf(back) - 0.08))
	_add_solid(body, middle + Vector3.UP * (TALL + 0.05), Vector3(wide, 0.10, deep))
	_add_solid(body, Vector3(0, TALL / 2.0, back + 0.02), Vector3(wide, TALL, 0.04))
	for x: float in [-1.0, 1.0]:
		_add_solid(body, middle + Vector3(x * (wide / 2.0 - 0.02), TALL / 2.0, 0), Vector3(0.04, TALL, deep))
		_add_solid(body, Vector3(x * (wide - side) / 2.0, TALL / 2.0, -GAP - 0.02), Vector3(side, TALL, 0.04))
	_gate = _add_solid(body, Vector3(0, TALL / 2.0, -GAP - 0.02), Vector3(door_wide, TALL, 0.04))

	_shutters = make_shutters(car, door_wide, -GAP + 0.018)

	var lamp := OmniLight3D.new()
	lamp.name = "CarLamp"
	lamp.position = middle + Vector3.UP * (TALL - 0.35)
	lamp.light_color = Color(1.0, 0.93, 0.82)
	lamp.light_energy = 0.7
	lamp.omni_range = 2.4
	lamp.light_specular = 0.3
	lamp.light_cull_mask = EnterableBuilding.INDOOR_LAYER | Mirror.ONLY_MIRRORS
	car.add_child(lamp)

	_display = Label3D.new()
	_display.font_size = 64
	_display.pixel_size = 0.0016
	_display.outline_size = 0
	_display.modulate = Color(1.0, 0.45, 0.16)
	_display.position = Vector3(0, DOOR_TALL + 0.085, -GAP - 0.045)
	_display.rotation.y = PI
	_display.layers = EnterableBuilding.INDOOR_LAYER
	car.add_child(_display)

	panel = LiftPanel.new()
	panel.name = "Buttons"
	# On your right when you turn around to face the doors.
	panel.position = Vector3(-(wide - side) / 2.0, 1.25, -GAP - 0.042)
	panel.rotation.y = PI
	panel.setup(self, side - 0.05)
	car.add_child(panel)

	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sounds.get_loop("lift_hum")
	_hum.bus = &"Effects"
	_hum.max_distance = 14.0
	_hum.position = middle + Vector3.UP * TALL
	car.add_child(_hum)
	_slide(0.0)


static func make_shutters(parent: Node3D, wide: float, z: float) -> Array[Node3D]:
	var made: Array[Node3D] = []
	for i in 2:
		var kit := MeshKit.new()
		var steel := Color(0.66, 0.67, 0.69)
		kit.box("metal", Vector3(0, DOOR_TALL / 2.0, 0), Vector3(wide / 2.0 - 0.004, DOOR_TALL, 0.022), steel)
		for k in 3: # Pressed lines, so you can see it is two sheets and not a wall.
			kit.box("painted_metal", Vector3((k - 1) * wide * 0.14, DOOR_TALL / 2.0, 0), Vector3(0.006, DOOR_TALL - 0.24, 0.025), steel.darkened(0.45))
		var shutter := kit.make_node("Shutter%d" % (i + 1))
		shutter.layers = EnterableBuilding.INDOOR_LAYER
		shutter.position.z = z
		parent.add_child(shutter)
		made.append(shutter)
	return made


func _add_solid(body: StaticBody3D, center: Vector3, size: Vector3) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = center
	body.add_child(shape)
	return shape
