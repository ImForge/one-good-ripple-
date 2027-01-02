class_name CrashSense
extends RefCounted
## Feels what one vehicle runs into, and decides what that does to both sides.
##
## It works in two steps. Just before a crash it looks a few frames ahead: parked cars and
## bikes, and cars in traffic, are only drawn or stand perfectly still, so hitting them was
## like hitting a wall. They become real, loose bodies right before you touch them, and the
## physics pushes them away. After that, it reads from the physics where things touched and
## how hard, and passes it on to damage.gd.

const HARD := 1.6              ## Meters per second lost at once. Less than that is a bump.
const QUIET := 0.22            ## Seconds between two bangs of the same crash.
const LOOK_FAR := 7.5

var _vehicle: Vehicle
var _before := Vector3.ZERO
var _fastest := Vector3.ZERO   ## Right before the last bang.
var _quiet := 1.0              ## Everything settles first.
var _grind := 0.0
var _warm := 0.0
static var _said_at := -100.0


func _init(vehicle: Vehicle) -> void:
	_vehicle = vehicle


func update(delta: float) -> void:
	_quiet -= delta
	_grind -= delta
	if _vehicle.freeze:
		_before = Vector3.ZERO
		return
	var now := _vehicle.linear_velocity
	_fastest = _before
	_feel(now)
	_before = now
	if now.length() > 1.2 and not _vehicle is Helicopter:
		_look_ahead(now, delta)


## The size of a vehicle seen from above: half its width, and half its length.
static func get_half(vehicle: Node3D) -> Vector2:
	if vehicle is Bike or (vehicle is TrafficCar and (vehicle as TrafficCar).is_bike()):
		return Vector2(0.24, 0.90)
	var kind: Variant = vehicle.get("type")
	return get_half_of(kind) if kind is String else Vector2(0.9, 2.3)


static func get_half_of(type: String) -> Vector2:
	if not CarShape.TYPES.has(type):
		return Vector2(0.9, 2.3)
	var top: Array = CarShape.TYPES[type].top
	return Vector2(CarShape.read_type(type, "half"), (top[-1][0] - top[0][0]) / 2.0)


## Do two rectangles on the ground overlap? If there is any direction from which you can see
## a gap between them, they don't (the "separating axis" rule).
static func overlap(a: Transform3D, half_a: Vector2, b: Transform3D, half_b: Vector2) -> bool:
	var gap := b.origin - a.origin
	if absf(gap.y) > 1.6:
		return false
	for axis: Vector3 in [a.basis.x, a.basis.z, b.basis.x, b.basis.z]:
		var line := Vector3(axis.x, 0.0, axis.z).normalized()
		var reach := absf(a.basis.x.dot(line)) * half_a.x + absf(a.basis.z.dot(line)) * half_a.y \
			+ absf(b.basis.x.dot(line)) * half_b.x + absf(b.basis.z.dot(line)) * half_b.y
		if absf(gap.dot(line)) > reach:
			return false
	return true


## This vehicle only just became real, in the middle of a crash, so it feels everything at once.
func wake(velocity: Vector3) -> void:
	_quiet = 0.0
	_before = velocity


func get_speed_before() -> Vector3:
	return _fastest


## A person on the hood leaves a soft dent, and at high speed a cracked windshield.
func hit_person(person: Person, speed: float) -> void:
	var touch := _get_touch(person.global_position)
	var damage := Damage.of(_vehicle)
	damage.hit(touch + Vector3.UP * 0.25, -_vehicle.linear_velocity, clampf(speed * 0.30, 1.4, 5.0))
	if speed > 12.0 and not _vehicle is Bike:
		damage.hit(_vehicle.global_transform * Vector3(0.25, 1.15, 0.75), Vector3.DOWN - _vehicle.linear_velocity.normalized(), 1.9)
		Sounds.play("glass", _vehicle, touch, -8.0, 30.0)
	if _vehicle.driver:
		var rig := _vehicle.driver.get_node_or_null("CameraRig") as CameraRig
		if rig:
			rig.shake(clampf(speed * 0.006, 0.02, 0.10))


## We drove through something that breaks: a lamp, a hydrant, a bench.
func hit_thing(where: Vector3, size: Vector3, force: float) -> void:
	var touch := _get_touch(where)
	touch.y = clampf(where.y + size.y * 0.5, where.y + 0.35, where.y + 0.75)
	_bang(force, touch, _vehicle.linear_velocity, Color(0, 0, 0, 0), false)


# ---------- Before the crash ----------

func _look_ahead(velocity: Vector3, delta: float) -> void:
	var tree := _vehicle.get_tree()
	var speed := velocity.length()
	var half := get_half(_vehicle) + Vector2(0.06, 0.06)
	var step := velocity * delta * 2.0
	var soon := _vehicle.global_transform.orthonormalized().translated(step / 2.0)
	var way := _vehicle.global_basis.orthonormalized().inverse() * step
	half += Vector2(absf(way.x), absf(way.z)) / 2.0 # Covers the whole way there.
	for other: Vehicle in tree.get_nodes_in_group(Vehicle.GROUP):
		if other == _vehicle or not other.freeze or other is Helicopter or other.global_position.distance_squared_to(soon.origin) > LOOK_FAR * LOOK_FAR:
			continue
		if not _is_toward(other.global_position, velocity) or not overlap(soon, half, other.global_transform, get_half(other)):
			continue
		if other is Bike:
			_hit_bike(other, velocity)
		else:
			other.freeze = false
			other.sleeping = false
	var parked := _get_parked()
	var traffic := tree.get_first_node_in_group("traffic") as Traffic
	if speed > 2.0 and parked:
		for spot in parked.get_near(soon.origin, LOOK_FAR):
			# Parked cars are drawn facing +X.
			var place := spot.place * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
			if _is_toward(place.origin, velocity) and overlap(soon, half, place, get_half_of(spot.type)):
				var car := parked.knock(spot)
				car.get_crash_sense().wake(Vector3.ZERO)
				if speed > 3.0:
					CarAlarm.start(car)
				if speed > 4.0:
					_tell("Somebody has to pay for that car.")
	if speed > 2.5 and traffic:
		for car: TrafficCar in traffic.cars.duplicate():
			if car.global_position.distance_squared_to(soon.origin) > LOOK_FAR * LOOK_FAR or not _is_toward(car.global_position, velocity):
				continue
			if (velocity - car.global_basis.z * car.speed).length() > 2.5 and overlap(soon, half, car.global_transform, get_half(car)):
				_hit_traffic(car, traffic, velocity)
	_warm -= delta
	if _warm <= 0.0 and _vehicle.driver and speed > 2.0:
		_warm = 0.25
		_prepare(soon.origin + velocity * 0.9, parked, traffic)


func _is_toward(where: Vector3, velocity: Vector3) -> bool:
	return (where - _vehicle.global_position).dot(velocity) > 0.0


func _get_parked() -> ParkedCars:
	var builder := _vehicle.get_tree().get_first_node_in_group("city_builder")
	return builder.get_node_or_null("ParkedCars") as ParkedCars if builder else null


## Cars you may hit in the next second are drawn now.
func _prepare(where: Vector3, parked: ParkedCars, traffic: Traffic) -> void:
	CrashBits.warm_up(_vehicle.get_viewport().get_camera_3d())
	if parked:
		for spot in parked.get_near(where, 9.0).slice(0, 4):
			KnockedCar.prepare(spot.type, spot.paint, spot.is_taxi)
	if traffic:
		for car in traffic.cars:
			if not car.is_bike() and car.global_position.distance_squared_to(where) < 196.0:
				KnockedCar.prepare(car.type, car.paint, car.is_taxi)


func _hit_bike(bike: Bike, velocity: Vector3) -> void:
	var touch := _get_touch(bike.global_position)
	# A heavy car hardly slows down for a bike. Another bike does.
	var share := _vehicle.mass / (_vehicle.mass + bike.mass)
	# It bounces off to the side it was hit on, instead of being pushed along in front.
	var right := velocity.cross(Vector3.UP).normalized()
	var side := clampf((bike.global_position - _vehicle.global_position).dot(right) * 1.5, -1.0, 1.0)
	if absf(side) < 0.3:
		side = 0.5 if randf() < 0.5 else -0.5
	bike.fall(velocity * share * 1.25 + right * side * velocity.length() * 0.40, touch)
	var hurt := velocity.length() * share
	Damage.of(bike).hit(touch, velocity, hurt + 1.5, Vector3.ZERO, get_paint(_vehicle))
	_bang(velocity.length() * 0.5, touch, velocity, get_paint(bike), false)
	_vehicle.linear_velocity = velocity * lerpf(1.0, share, 0.8)
	_before = _vehicle.linear_velocity
	if velocity.length() > 3.0:
		_tell("That bike belonged to somebody.")


## The driver of the other car gets out, and has something to say about it.
func _hit_traffic(car: TrafficCar, traffic: Traffic, velocity: Vector3) -> void:
	var who := car.who
	var place := car.global_transform
	var moving := place.basis.z * car.speed
	var is_bike := car.is_bike()
	var real := traffic.hand_over(car, true)
	real.linear_velocity = moving
	real.get_crash_sense().wake(moving)
	var tree := _vehicle.get_tree()
	var crowd := tree.get_first_node_in_group("crowd") as Crowd
	if is_bike:
		_hit_bike(real as Bike, velocity)
		if crowd:
			var rider := crowd.make_known(who)
			rider.start_walking(place.origin + Vector3.UP * 0.4)
			rider.fling(velocity * 0.45 + moving * 0.3 + Vector3.UP * 2.6, _vehicle.driver if _vehicle.driver else _vehicle)
		return
	_tell("You crashed into someone.")
	if crowd:
		tree.create_timer(1.6).timeout.connect(_step_out.bind(real.get_instance_id(), crowd, who))


static func _step_out(number: int, crowd: Crowd, who: Dictionary) -> void:
	var car := instance_from_id(number) as Vehicle
	if car == null or not is_instance_valid(crowd) or car.driver:
		return
	var life := car.get_tree().get_first_node_in_group("street_life") as StreetLife
	var side := car.global_transform * Vector3(1.7, 0.0, 0.2)
	var spot := life.get_sidewalk(side) if life else side
	var person := crowd.make_known(who)
	person.start_walking(spot)
	person.stare(car.global_position, 14.0)
	person.say_silently(["My car! Look at my car!", "Did you even look?!", "I JUST washed it!", "My insurance is going to love this.", "Is everybody okay? ... Good. Now, MY CAR!"].pick_random())


## The closest point of our own outline to something, at bumper height.
func _get_touch(where: Vector3) -> Vector3:
	var half := get_half(_vehicle)
	var spot := _vehicle.global_transform.affine_inverse() * where
	return _vehicle.global_transform * Vector3(clampf(spot.x, -half.x, half.x), 0.55, clampf(spot.z, -half.y, half.y))


static func get_paint(body: Node) -> Color:
	var paint: Variant = body.get("paint")
	return Color(paint, 0.8) if paint is Color else Color(0, 0, 0, 0)


# ---------- During the crash ----------

func _feel(now: Vector3) -> void:
	var state := PhysicsServer3D.body_get_direct_state(_vehicle.get_rid())
	if state == null or state.get_contact_count() == 0:
		return
	var change := now - _before
	change.y *= 0.5 # Landing hard hurts, but curbs don't.
	var middle := Vector3.ZERO
	var inward := Vector3.ZERO
	var slide := Vector3.ZERO
	var other: Object = null
	var count := 0
	var points: Array[Vector3] = []
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		if normal.y > 0.75:
			continue # The ground.
		var point := state.get_contact_local_position(i)
		points.append(point)
		middle += point
		inward += normal
		var past := state.get_contact_collider_velocity_at_position(i) - _before
		slide += past - normal * past.dot(normal)
		count += 1
		if other == null or state.get_contact_collider_object(i) is Vehicle:
			other = state.get_contact_collider_object(i)
	if count == 0:
		return
	middle /= count
	slide /= count
	var wide := 0.0
	for point in points:
		wide = maxf(wide, point.distance_to(middle))
	var force := change.length()
	var paint := get_paint(other) if other else Color(0, 0, 0, 0)
	if force > HARD and _quiet <= 0.0:
		_quiet = QUIET
		var way := inward if inward.length() > 0.1 else change
		_bang(force, middle, way, paint, true, slide, minf(wide, 0.8))
		if other is TrafficCar:
			Damage.of(other as TrafficCar).hit(middle, -way, force * 0.6, -slide, get_paint(_vehicle))
	elif slide.length() > 2.0 and not other is LooseThing:
		Damage.of(_vehicle).scrape(middle, slide, paint)
		if _grind <= 0.0:
			_grind = 0.16
			CrashBits.sparks(_vehicle, middle, slide, 10)
			Sounds.play("crash", _vehicle, middle, -17.0, 30.0, 1.7)


## Something hit us here. Everything you hear, see and feel of it.
func _bang(force: float, where: Vector3, way: Vector3, paint: Color, has_sound_of_wall: bool, slide := Vector3.ZERO, wide := 0.0) -> void:
	# What we drive into pushes back, against the way we came.
	var inward := way if has_sound_of_wall else -way
	Damage.of(_vehicle).hit(where, inward, force, slide, paint, wide)
	Sounds.play("crash", _vehicle, where, linear_to_db(clampf(force / 9.0, 0.1, 1.0)), 70.0, clampf(1.25 - force * 0.03, 0.75, 1.2))
	if force > 2.5:
		CrashBits.sparks(_vehicle, where, inward, int(clampf(force * 4.0, 8.0, 50.0)))
	if force > 5.0:
		Sounds.play("glass", _vehicle, where, -4.0, 40.0)
		CrashBits.glass(_vehicle, where, int(clampf(force * 4.0, 12.0, 60.0)))
		CrashBits.litter(_vehicle, where)
		_throw_bits(force, where, inward)
	if _vehicle.driver:
		var rig := _vehicle.driver.get_node_or_null("CameraRig") as CameraRig
		if rig:
			rig.shake(clampf(force * 0.014, 0.02, 0.20))
		_vehicle.driver.get_model().hands.flinch(clampf(force * 0.06, 0.1, 0.8), randf_range(-0.2, 0.2))
		if force > 4.0:
			var crowd := _vehicle.get_tree().get_first_node_in_group("crowd") as Crowd
			if crowd:
				crowd.alarm(where)
	_vehicle.feel_crash(force, where, inward)


func _throw_bits(force: float, where: Vector3, inward: Vector3) -> void:
	if _vehicle is Helicopter:
		return
	var spot := _vehicle.global_transform.affine_inverse() * where
	var half := get_half(_vehicle)
	var push := -inward.normalized() * 1.5 + Vector3.UP * 2.0 + _vehicle.linear_velocity * 0.5
	var paint: Variant = _vehicle.get("paint")
	CrashBits.piece(_vehicle, "trim", where + Vector3.UP * 0.1, push, paint if paint is Color else Color.DIM_GRAY)
	if _vehicle is Bike:
		return
	if spot.z > half.y * 0.7:
		CrashBits.piece(_vehicle, "grille", where + Vector3.UP * 0.15, push + _vehicle.global_basis.x)
	if absf(spot.x) > half.x * 0.6 and force > 6.0:
		CrashBits.piece(_vehicle, "hubcap", where, push + _vehicle.global_basis.z * 2.0)


## The neighborhood minds, but it says so only once per crash.
func _tell(what: String) -> void:
	var clock := Time.get_ticks_msec() / 1000.0
	if _vehicle.driver == null or clock - _said_at < 20.0:
		return
	var life := _vehicle.get_tree().get_first_node_in_group("street_life") as StreetLife
	if life:
		_said_at = clock
		life.lose_ripple(what)
