extends Node
## Is there life in the streets, in the park and on the pass?
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/alive_test.tscn
## "-- streets", "-- winter", "-- summer" or "-- pass" runs only that part.

const PARTS: Array[String] = ["streets", "winter", "summer", "pass"]

var _failures := 0
var _city: Node3D
var _player: Player
var _crowd: Crowd
var _seasons: Seasons
var _park: ParkScenes


func _ready() -> void:
	var asked := PARTS.filter(func(part: String) -> bool: return part in OS.get_cmdline_user_args())
	for part: String in asked if not asked.is_empty() else PARTS:
		if part != "pass":
			_city = (load("res://scenes/city.tscn") as PackedScene).instantiate()
			add_child(_city)
			_player = _city.get_node("Player")
			_crowd = _city.get_node("Crowd")
			_seasons = _city.get_node("Seasons")
			_park = _city.get_node("ParkScenes")
			var weather: Weather = _city.get_node("Weather")
			weather.stays = Vector2(1e6, 1e6)
			weather._left = 1e6
			await _wait(1.0)
		await call("_test_" + part)
		if part != "pass":
			_city.free()
			await _wait(0.1)
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


# ---------- The streets ----------

func _test_streets() -> void:
	var far := _crowd.far
	await _wait(5.0)
	var wanted := _crowd._get_far_amount()
	_check("the distance is full of people", far.walkers.size() >= wanted * 0.85, "%d of %d" % [far.walkers.size(), wanted])

	# You drive down Fifth Avenue as fast as a car. The street ahead must not be empty.
	var walkways: Walkways = _crowd._walkways
	var start := walkways.get_nearest(Vector3(0, 0, 60))
	var path := walkways.find_path(start, walkways.get_nearest(Vector3(40, 0, -330)))
	_player.set_physics_process(false)
	_player.global_position = start
	await _wait(3.0)
	var empty := 0
	var looks := 0
	var became_real := 0
	var was_far := {}
	var next := 0
	for i in 60 * 20:
		if next >= path.size():
			break
		var before := _player.global_position
		_player.global_position = before.move_toward(path[next], 12.0 / 60.0)
		if _player.global_position.distance_to(path[next]) < 0.1:
			next += 1
		await get_tree().physics_frame
		if i % 30 == 0:
			looks += 1
			var near := 0
			for walker in far.walkers:
				near += int(far.get_place(walker).distance_to(_player.global_position) < 60.0)
			for person in _crowd.people:
				near += int(person.global_position.distance_to(_player.global_position) < 60.0)
				if not was_far.has(person.get_instance_id()):
					was_far[person.get_instance_id()] = true
					became_real += 1
			empty += int(near < 8)
	_check("wherever you drive, somebody is already there", empty <= looks / 10, "%d of %d looks were empty" % [empty, looks])
	_check("far people turn into real ones when you come", became_real > _crowd.amounts[0] / 2, became_real)
	_check("there are never too many real ones", _crowd.people.size() <= _crowd.amounts[2] + 12, _crowd.people.size())

	# And everybody is on the ground, on a sidewalk or on a crossing.
	var odd := 0
	for walker in far.walkers:
		var spot := far.get_place(walker)
		odd += int(spot.y < -0.3 or spot.y > 1.2 or not spot.is_finite())
	_check("nobody in the distance floats or sinks", odd == 0, odd)
	var inside := 0
	var space := _player.get_world_3d().direct_space_state
	for walker in far.walkers:
		var spot := far.get_place(walker)
		if spot.distance_to(_player.global_position) < 100.0:
			var query := PhysicsPointQueryParameters3D.new()
			query.position = spot + Vector3.UP * 1.2
			query.collision_mask = CityBuilder.LAYER_WORLD
			inside += int(not space.intersect_point(query, 1).is_empty())
	_check("nobody in the distance stands in a wall", inside <= 1, inside)
	_check("they hear a crash: everybody can be asked where they are", far.walkers.all(func(one: FarCrowd.Walker) -> bool: return one.speed >= 0.0))

	# A test or a cutscene that wants to be alone is alone.
	_crowd.amounts = [0, 0, 0] as Array[int]
	await _wait(4.0)
	_check("the distance empties when nobody is wanted", far.walkers.is_empty(), far.walkers.size())


# ---------- The park ----------

func _test_winter() -> void:
	_seasons.turn_to("winter", 0.0)
	_player.global_position = Vector3(-24.0, 0.4, -40.0)
	await _wait(6.0)
	_check_places(true)
	_check("there are lights in the trees", (_park.get_node("TreeLights") as TreeLights).visible)
	_check("snowmen stand on the lawns", _seasons.snowmen.size() >= 3, _seasons.snowmen.size())

	var rink: Act = _park.open.get(0)
	_check("the ice rink is open", rink != null)
	if rink == null:
		return
	var moved: Array[Vector3] = []
	for skater in rink.actors:
		moved.append(skater.global_position)
	await _wait(1.5)
	var skating := 0
	for i in rink.actors.size():
		skating += int(rink.actors[i].global_position.distance_to(moved[i]) > 1.0)
	_check("people skate on it", skating >= 4, skating)

	# In through the gate, on your own feet.
	var grip := _player.ground_acceleration
	_player.global_position = rink.to_global(Vector3(0, 0.3, -9.0))
	_player.velocity = Vector3.ZERO
	var rig: CameraRig = _player.get_node("CameraRig")
	var into := rink.global_basis.z
	rig.yaw = atan2(-into.x, -into.z)
	await _wait(0.3)
	Input.action_press("move_forward")
	var got_on := await _until(func() -> bool: return rink.is_on_ice, 6.0)
	_check("you can walk in through the gate", got_on, rink.to_local(_player.global_position))
	await _wait(0.4)
	Input.action_release("move_forward")
	_check("the ice is slippery", _player.ground_acceleration < grip * 0.5, _player.ground_acceleration)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	await _wait(0.25)
	var after := Vector2(_player.velocity.x, _player.velocity.z).length()
	_check("you glide on when you let go", speed > 0.8 and after > speed * 0.35, "%.1f, then %.1f m/s" % [speed, after])
	# One lap. The test moves you along, like a very patient friend.
	_player.set_physics_process(false)
	for i in 130:
		var angle := -PI / 2.0 + TAU * 1.06 * i / 129.0
		_player.global_position = rink.to_global(Vector3(cos(angle) * 3.4, 0.36, sin(angle) * 2.8))
		await get_tree().physics_frame
	_player.set_physics_process(true)
	_check("a lap counts", rink.laps == 1, rink.laps)
	_player.global_position = rink.to_global(Vector3(0, 0.3, -11.0))
	await _wait(0.6)
	_check("outside your shoes hold again", not rink.is_on_ice and is_equal_approx(_player.ground_acceleration, grip), _player.ground_acceleration)

	await _test_shopping(_park.open.get(1))

	_seasons.turn_to("summer", 0.0)
	_player.global_position = Vector3(0.0, 0.4, 130.0)
	await _wait(4.0)
	_check("when the snow is gone, the rink is gone", not _park.open.has(0) and not _park.open.has(1), _park.open.keys())


func _test_summer() -> void:
	_player.global_position = Vector3(-24.0, 0.4, -40.0)
	await _wait(6.0)
	_check_places(false)
	await _test_shopping(_park.open.get(3))


func _test_shopping(market: Act) -> void:
	_check("the market is open", market != null)
	if market == null:
		return
	_check("three people sell something", market._sellers.size() == 3)
	_player.wallet.cash = 50.0
	var before := _player.wallet.cash
	for i in 3:
		var seller: Person = market._sellers[i]
		_check("%s: you can ask for it" % market.stalls[i].name, market.get_prompt(seller) == "Buy something")
		_check("%s: everything on the list exists" % market.stalls[i].name, (market.stalls[i].sells as Array).all(func(item: String) -> bool: return Goods.ALL.has(item)))
		# You must be able to stand at the counter.
		var spot := seller.global_position - (seller.global_position - market.global_position).normalized() * 1.9
		var query := PhysicsPointQueryParameters3D.new()
		query.position = spot + Vector3.UP
		query.collision_mask = CityBuilder.LAYER_WORLD
		_check("%s: there is room at the counter" % market.stalls[i].name, _player.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty())
	var hud := Hud.find(_player)
	market.use(market._sellers[0], _player)
	var item: String = market.stalls[0].sells[0]
	market._sell(item, 0, _player, hud)
	_check("you pay, and it is in your pocket", _player.wallet.cash < before and _player.wallet.has(item), _player.wallet.cash)
	hud.panel.close()


## Every place needs a flat lawn: no tree, bench or path may stick out of the ice.
func _check_places(is_winter: bool) -> void:
	for i in ParkScenes.PLACES.size():
		var place: Dictionary = ParkScenes.PLACES[i]
		if place.winter != is_winter:
			continue
		var room: float = {ice_rink = 6.2, market = 4.6, picnic = 2.2}[place.act]
		var middle := Vector3(place.spot.x, CityBuilder.CURB_HEIGHT, place.spot.y)
		var ball := SphereShape3D.new()
		ball.radius = 0.5
		var hits: Array[String] = []
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = ball
		query.collision_mask = CityBuilder.LAYER_WORLD
		for step in 24:
			var flat := Vector2.from_angle(step * TAU / 12.0) * room * (1.0 if step < 12 else 0.5)
			query.transform.origin = middle + Vector3(flat.x, 1.1, flat.y)
			for hit in _player.get_world_3d().direct_space_state.intersect_shape(query, 2):
				hits.append(str((hit.collider as Node).name))
		_check("%s at %s has room" % [place.act, place.spot], hits.is_empty(), hits)


# ---------- The pass ----------

func _test_pass() -> void:
	var mountain: Mountain = (load("res://scenes/mountain.tscn") as PackedScene).instantiate()
	add_child(mountain)
	_player = mountain.get_node("Player")
	await _wait(1.0)
	var life: MountainLife = mountain.get_node("Life")
	var was: Array[Vector3] = []
	for hiker in life.hikers:
		was.append(hiker.model.global_position)
	await _wait(4.0)
	var walked := 0
	var off := 0.0
	for i in life.hikers.size():
		var spot: Vector3 = life.hikers[i].model.global_position
		walked += int(spot.distance_to(was[i]) > 3.0)
		off = maxf(off, absf(spot.y - mountain.map.get_height(spot.x, spot.z)))
	_check("hikers walk along the road", walked == life.hikers.size(), walked)
	_check("with their feet on the snow", off < 0.1, off)

	# Everybody on the hill gets down, and back up.
	var down := {}
	var up := {}
	for i in 90:
		await _wait(0.5)
		for k in life.sledders.size():
			if not life.sledders[k].is_up and life.sledders[k].part > 0.5:
				down[k] = true
			elif life.sledders[k].is_up:
				up[k] = true
	_check("sleds go down the hill", down.size() == life.sledders.size(), down.size())
	_check("and are pulled up again", up.size() == life.sledders.size(), up.size())

	# Your own ride.
	_player.global_position = life.ride.global_position + Vector3(0.9, 0.6, 0.5)
	await _wait(0.5)
	_check("a sled waits for you at the top", life.ride.can_use(_player))
	var top := _player.global_position
	life.ride.use(_player)
	var fastest := 0.0
	var seconds := 0.0
	while life.ride.player and seconds < 40.0:
		await _wait(0.1)
		seconds += 0.1
		fastest = maxf(fastest, life.ride.speed)
	_check("it takes you down the hill", top.distance_to(_player.global_position) > 35.0 and seconds < 25.0, "%.0f m in %.0f s, %.0f km/h" % [top.distance_to(_player.global_position), seconds, fastest * 3.6])
	await _wait(1.5)
	_check("you stand on your feet at the bottom", _player.station == null and _player.is_on_floor(), _player.global_position)
	await _wait(8.0)
	_check("the sled is back at the top", life.ride.can_use(_player))

	# Deer.
	var one := life.deer[0]
	_check("the deer are calm", not life.deer.any(func(deer: Deer) -> bool: return deer.is_running))
	_player.global_position = one.global_position + Vector3(6.0, 1.0, 0.0)
	await _wait(3.0)
	_check("they run when you come close", one.global_position.distance_to(_player.global_position) > 15.0, one.global_position.distance_to(_player.global_position))

	# The fire is good for you.
	var seat: Seat = life.get_node("Campfire").get_children().filter(func(child: Node) -> bool: return child is Seat)[0]
	_player.global_position = seat.global_position + Vector3(0, 0.6, 0)
	_player.fighter.health = 50.0
	await _wait(0.3)
	seat.use(_player)
	await _wait(1.0)
	_check("sitting at the fire makes you feel better", _player.fighter.health > 70.0, _player.fighter.health)
	seat.stand_up()
	await _wait(1.0)
	_check("you can get up again", _player.station == null and _player.is_on_floor(), _player.global_position)
	mountain.free()


# ---------- Help ----------

func _until(is_true: Callable, seconds: float) -> bool:
	for i in roundi(seconds * 10.0):
		if is_true.call():
			return true
		await _wait(0.1)
	return is_true.call()


func _check(what: String, is_good: bool, details: Variant = null) -> void:
	print(("ok    " if is_good else "FAIL  ") + what + ("" if details == null else "  (%s)" % [details]))
	if not is_good:
		_failures += 1


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
