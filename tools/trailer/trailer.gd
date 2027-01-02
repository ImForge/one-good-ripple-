extends Node
## Films the trailer inside the real game. Each function named _shot_... is one shot.
## First look at three pictures of a shot, which is quick:
##   godot --path . --fixed-fps 24 res://tools/trailer/trailer.tscn -- stills /tmp/out arch rink
## Then film it, with the sound of the game:
##   godot --path . --fixed-fps 24 --write-movie /tmp/arch.avi res://tools/trailer/trailer.tscn -- arch
## The movie also holds the seconds of getting ready. The line "CUT arch 210 360" tells
## which pictures of it are the shot. tools/trailer/edit.py does all this and cuts the trailer.

const FPS := 24.0 ## Like a movie. Give Godot the same number with --fixed-fps.
## From the fountain through the arch and up Fifth Avenue, and to the right of that.
const ARCH := Vector3(17.0, 0.0, -49.0)
const AHEAD := Vector3(0.527, 0.0, -0.85)
const RIGHT := Vector3(0.85, 0.0, 0.527)

var _stills := ""
var _shot := ""
var _city: Node3D
var _mountain: Mountain
var _player: Player
var _crowd: Crowd
var _traffic: Traffic
var _parked: ParkedCars
var _day: DayTime
var _weather: Weather
var _seasons: Seasons
var _camera := Camera3D.new()


func _ready() -> void:
	var words := Array(OS.get_cmdline_user_args()).filter(func(word: String) -> bool: return not word.begins_with("--"))
	if words[0] == "stills":
		words.pop_front()
		_stills = words.pop_front()
	seed(7)
	RenderingServer.render_loop_enabled = false
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	for word: String in words:
		_shot = word
		_camera.fov = 50.0
		if not (word.begins_with("pass") and _mountain):
			await _open(word.begins_with("pass"))
		_camera.current = true
		await call("_shot_" + word)
		for key: String in ["move_forward", "move_back", "move_left", "move_right", "jump", "run"]:
			Input.action_release(key)
		Engine.time_scale = 1.0
	get_tree().quit()


func _open(mountain: bool) -> void:
	for old: Node in [_city, _mountain]:
		if old:
			old.free()
	_city = null
	_mountain = null
	if mountain:
		_mountain = (load("res://scenes/mountain.tscn") as PackedScene).instantiate()
		add_child(_mountain)
		_player = _mountain.get_node("Player")
		_day = _mountain.get_node("DayTime")
	else:
		_city = (load("res://scenes/city.tscn") as PackedScene).instantiate()
		add_child(_city)
		_player = _city.get_node("Player")
		_crowd = _city.get_node("Crowd")
		_traffic = _city.get_node("Traffic")
		_parked = _city.get_node("Neighborhood/ParkedCars")
		_day = _city.get_node("DayTime")
		_weather = _city.get_node("Weather")
		_seasons = _city.get_node("Seasons")
		_weather.stays = Vector2(1e6, 1e6)
		_weather._left = 1e6
		_weather.turn_to("sunny", 0.0, false)
	_day.minutes_per_day = 1e6
	(_player.get_node("CameraRig") as CameraRig).set_process_unhandled_input(false)
	_camera.make_current()
	await _wait(0.3)


# ---------- The shots ----------

## The park in the evening sun, and the arch from high up.
func _shot_arch() -> void:
	_day.set_hour(17.9)
	_stand(ARCH - AHEAD * 34.0, AHEAD)
	_aim(ARCH - AHEAD * 40.0 + Vector3.UP * 2.0, ARCH + Vector3.UP * 8.0)
	await _wait(5.0)
	Input.action_press("move_forward")
	await _film(4.20, func(t: float) -> void:
		var at := ARCH - AHEAD * lerpf(44.0, 30.0, t) + RIGHT * lerpf(-7.0, 2.0, t)
		_aim(at + Vector3.UP * lerpf(1.3, 21.0, smoothstep(0.0, 1.0, t)), ARCH + AHEAD * lerpf(0.0, 60.0, t) + Vector3.UP * lerpf(7.0, 9.0, t)))


## Walking through the crowd, seen from the front.
func _shot_walk() -> void:
	_day.set_hour(16.9)
	_stand(ARCH + AHEAD * 4.0, -AHEAD)
	_aim(ARCH - AHEAD * 4.0 + Vector3.UP * 1.6, ARCH + Vector3.UP * 1.5)
	await _wait(5.0)
	Input.action_press("move_forward")
	await _wait(1.0)
	_camera.fov = 38.0
	await _film(3.20, func(t: float) -> void:
		var you := _where()
		_aim(you - AHEAD * 4.2 + RIGHT * lerpf(1.6, -0.9, t) + Vector3.UP * lerpf(1.0, 1.5, t), you + Vector3.UP * 1.25))


## Low over the traffic of Fifth Avenue.
func _shot_avenue() -> void:
	_day.set_hour(17.9)
	var from := ARCH + AHEAD * 60.0
	_stand(from, AHEAD)
	_player.visible = false
	_aim(from + Vector3.UP * 12.0, from + AHEAD * 60.0)
	await _wait(8.0)
	_player.set_physics_process(false)
	await _film(3.20, func(t: float) -> void:
		var at := from + AHEAD * 62.0 * t
		_player.global_position = at
		_aim(at + Vector3.UP * lerpf(4.0, 16.0, t), at + AHEAD * 40.0 + Vector3.UP * lerpf(4.0, 9.0, t)))


## The yellow door opens, and you walk in.
func _shot_door() -> void:
	_day.set_hour(15.0)
	var home := _get_tower()
	var door: Vector3 = WayFinder.get_door_spot(home)
	var out := home.global_basis.z
	_stand(door + out * 4.2, -out)
	_aim(door + out * 8.0 + Vector3.UP * 1.7, door + Vector3.UP * 1.5)
	await _wait(3.0)
	_camera.fov = 52.0
	var side := home.global_basis.x
	Input.action_press("move_forward")
	var opened := [false]
	await _film(3.20, func(t: float) -> void:
		if t > 0.16 and not opened[0]:
			opened[0] = true
			home.front_door.use(_player)
		if t > 0.16 and t < 0.38:
			Input.action_release("move_forward")
		elif t >= 0.38:
			Input.action_press("move_forward")
		_aim(door + out * lerpf(8.0, 5.2, t) + side * lerpf(2.6, 0.6, t) + Vector3.UP * 1.6, door + Vector3.UP * lerpf(2.1, 1.5, t)))


## On the roof of a tower at sunset.
func _shot_roof() -> void:
	_day.set_hour(18.6)
	var home := _get_tower()
	var top := home.global_position + Vector3.UP * (home.height + 0.3)
	_stand(top + home.global_basis.z * (home.depth / 2.0 - 1.6), home.global_basis.z)
	_aim(top + Vector3.UP * 3.0, top + home.global_basis.z * 30.0)
	await _wait(6.0)
	await _film(2.20, func(t: float) -> void:
		var you := _where()
		var turn := lerpf(-0.55, 0.45, t)
		var away := home.global_basis.z.rotated(Vector3.UP, turn)
		_aim(you - away * lerpf(3.2, 6.0, t) + Vector3.UP * lerpf(1.9, 3.1, t), you + away * 8.0 + Vector3.UP * lerpf(1.3, -0.5, t)))


## Inside the clothes shop.
func _shot_shop() -> void:
	_day.set_hour(15.0)
	var shop: ShopRoom = _player.pockets.find_shops()["clothes"]
	_stand(shop.global_transform * Vector3(0.1, 0.1, -shop.depth + 3.9), -shop.global_basis.z)
	await _wait(2.0)
	_camera.fov = 62.0
	Input.action_press("move_forward")
	await _film(2.2, func(t: float) -> void:
		if t > 0.45:
			Input.action_release("move_forward")
		_aim(shop.global_transform * Vector3(-shop.width / 2.0 + lerpf(1.0, 0.6, t), 1.75, -2.0), shop.global_transform * Vector3(lerpf(0.9, 0.5, t), 1.05, -shop.depth + 1.6)))


## Lighting up in the evening, and sharing with a friend.
func _shot_smoke() -> void:
	_day.set_hour(18.5)
	var spot := ARCH - AHEAD * 14.0
	_stand(spot, RIGHT)
	_crowd.amounts = [12, 12, 12] as Array[int]
	_player.wallet.items.merge({"cigarette": 10, "lighter": 1}, true)
	var friend := _crowd.make_actor("male_adult_04", null)
	friend.start_standing(spot + RIGHT * 1.35, atan2(RIGHT.x, RIGHT.z), ["idle"])
	await _wait(2.5)
	_player.pockets.use_item("cigarette")
	await _wait(0.5)
	var smoking: Smoking = _player.pockets.smoking
	smoking.light()
	await _wait(2.6)
	smoking.drag()
	_make_room(spot, friend)
	_camera.fov = 30.0
	await _film(3.2, func(t: float) -> void:
		_aim(spot - AHEAD * lerpf(2.6, 2.9, t) + RIGHT * lerpf(1.7, 2.3, t) + Vector3.UP * 1.6, spot + RIGHT * lerpf(0.12, 0.45, t) + Vector3.UP * 1.5), 20)


## Around the supercar, while its hood opens.
func _shot_supercar() -> void:
	_day.set_hour(17.6)
	var place := _find_road()
	var car := _make_car("hypercar", place.translated_local(Vector3(0, 0, 12)))
	_stand(car.global_transform * Vector3(3.0, 0.1, -1.0), -car.global_basis.x)
	_aim(car.global_transform * Vector3(4, 1, 5), car.global_position)
	await _wait(2.5)
	_player.visible = false
	_camera.fov = 40.0
	var opened := [false]
	await _film(3.20, func(t: float) -> void:
		if t > 0.5 and not opened[0]:
			opened[0] = true
			car.open_trunk(true)
		var turn := lerpf(-0.5, 0.95, smoothstep(0.0, 1.0, t))
		_aim(car.global_transform * (Vector3(sin(turn) * 5.0, lerpf(0.55, 1.6, t), cos(turn) * 5.0)), car.global_transform * Vector3(0, 0.55, 0.3)))


## Fast through the city, close to the ground.
func _shot_drive() -> void:
	_day.set_hour(17.9)
	_traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var car := await _drive_off("supercar", 16.0)
	_camera.fov = 58.0
	await _film(3.20, func(t: float) -> void:
		var place := car.get_global_transform_interpolated()
		_aim(place * Vector3(lerpf(1.9, 0.3, t), lerpf(0.5, 1.5, t), lerpf(4.3, -6.0, smoothstep(0.25, 0.75, t)) if t > 1.0 else lerpf(-4.6, -6.2, t)), place * Vector3(0, 0.75, 6.0)))


## The same from the front.
func _shot_front() -> void:
	_day.set_hour(17.9)
	_traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var car := await _drive_off("hypercar", 17.0)
	_camera.fov = 45.0
	await _film(2.20, func(t: float) -> void:
		var place := car.get_global_transform_interpolated()
		_aim(place * Vector3(lerpf(2.9, 1.2, t), 0.55, lerpf(4.6, 6.0, t)), place * Vector3(0, 0.6, 0.0)))


## From behind the wheel.
func _shot_cabin() -> void:
	_day.set_hour(17.2)
	_traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var car := await _drive_off("supercar", 14.0)
	_camera.fov = 68.0
	await _film(2.20, func(t: float) -> void:
		var place := car.get_global_transform_interpolated()
		_aim(place * Vector3(0.02, 1.08, lerpf(-0.55, -0.35, t)), place * Vector3(0.1, 0.88, 1.2)))


## A car hits a motorcycle.
func _shot_crash() -> void:
	_day.set_hour(16.5)
	_traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var road := _find_road()
	var bike := Bike.new()
	bike.setup("motorcycle", Color(0.75, 0.04, 0.03))
	_city.add_child(bike)
	bike.global_transform = road.translated_local(Vector3(0.3, 0.0, 12.5)).rotated_local(Vector3.UP, 1.2)
	bike.reset_physics_interpolation()
	var car := _make_car("muscle", road)
	await _get_in(car)
	var at := bike.global_position
	_camera.fov = 46.0
	_aim(at - road.basis.x * 4.0 + Vector3.UP, at)
	car.linear_velocity = road.basis.z * 14.0
	Engine.time_scale = 0.45
	await _film(3.20, func(t: float) -> void:
		var flying := at.lerp(bike.get_global_transform_interpolated().origin, 0.75)
		_aim(at + road.basis.x * lerpf(-3.4, -4.6, t) + road.basis.z * lerpf(5.0, 8.0, t) + Vector3.UP * lerpf(0.6, 1.5, t), flying + road.basis.z * lerpf(-1.6, -0.6, t) + Vector3.UP * 0.5))


## A supercar hits a parked car, and what is left of it.
func _shot_wreck() -> void:
	_day.set_hour(16.5)
	_traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var spot := _parked.spots[0]
	for other in _parked.spots:
		if _is_free(other.place * Transform3D(Basis.IDENTITY, Vector3(0, 0, 8.0)), 9.0):
			spot = other
			break
	var place := spot.place
	var road := Transform3D(place.basis, place * Vector3(0.35, 0.1, 10.5)).rotated_local(Vector3.UP, PI)
	var car := _make_car("supercar", road)
	await _get_in(car)
	car.linear_velocity = road.basis.z * 15.0
	_camera.fov = 46.0
	Engine.time_scale = 0.5
	var side := 1.0 if _is_free(Transform3D(place.basis, place * Vector3(4.0, 0.0, 3.0)), 3.0) else -1.0
	await _film(2.70, func(t: float) -> void:
		_aim(place * Vector3(side * lerpf(5.6, 3.8, t), lerpf(0.7, 1.5, t), lerpf(5.0, 1.6, t)), place * Vector3(0.1, 0.55, lerpf(2.9, 2.2, t))))


## A fight, and what it does to both of you.
func _shot_fight() -> void:
	_day.set_hour(17.4)
	var spot := ARCH - AHEAD * 17.0
	_stand(spot, RIGHT)
	_crowd.amounts = [0, 0, 0] as Array[int]
	var other := _crowd.make_actor("male_adult_09", null)
	other.start_standing(spot + RIGHT * 1.3, atan2(RIGHT.x, RIGHT.z), ["idle"])
	_aim(spot - AHEAD * 4.0 + Vector3.UP * 1.5, spot + Vector3.UP * 1.2)
	await _wait(2.0)
	other.get_trouble().health = 75.0
	other.get_trouble().nerve = 1.0
	_make_room(spot, other)
	_camera.fov = 44.0
	var next := [0.05]
	await _film(3.20, func(t: float) -> void:
		if t > next[0]:
			if next[0] > 0.72:
				_player.fighter.strike("kick")
				next[0] = 2.0
			else:
				_player.fighter.punch()
				next[0] += 0.11
		var middle := (_where() + other.get_global_transform_interpolated().origin) / 2.0
		_aim(middle - AHEAD.rotated(Vector3.UP, lerpf(-0.45, 0.35, t)) * lerpf(3.3, 2.9, t) + Vector3.UP * 1.45, middle + Vector3.UP * 1.25))


## Five outfits in three seconds.
func _shot_clothes() -> void:
	_day.set_hour(15.5)
	var spot := ARCH - AHEAD * 20.0
	_stand(spot, -AHEAD)
	_crowd.amounts = [18, 18, 18] as Array[int]
	await _wait(3.0)
	var wardrobe := _player.wardrobe
	var outfits: Array[String] = ["", "black_suit", "track_suit", "denim_jacket", "basketball_kit", "rain_work_suit"]
	for outfit in outfits.slice(1): # Loaded before, so that nothing waits.
		wardrobe._change_now(outfit)
		await _wait(0.3)
	wardrobe._change_now("")
	_make_room(spot, null)
	_make_room(spot - AHEAD * 4.3, null)
	var now := [0]
	_camera.fov = 36.0
	await _film(3.20, func(t: float) -> void:
		var number := mini(int(t * outfits.size()), outfits.size() - 1)
		if number != now[0]:
			now[0] = number
			wardrobe._change_now(outfits[number])
		_aim(spot - AHEAD * 4.3 + RIGHT * lerpf(-0.9, 0.9, t) + Vector3.UP * 1.25, spot + Vector3.UP * 0.98))


## The same spot in spring, summer, autumn and winter.
func _shot_seasons() -> void:
	_day.set_hour(14.5)
	_stand(ARCH - AHEAD * 38.0, AHEAD)
	_player.visible = false
	var from := ARCH - AHEAD * 46.0 - RIGHT * 5.0 + Vector3.UP * 2.6
	_aim(from, ARCH + Vector3.UP * 7.0)
	await _wait(4.0)
	var kinds: Array[String] = ["spring", "summer", "autumn", "winter"]
	for i in kinds.size():
		_seasons.turn_to(kinds[i], 0.0)
		if kinds[i] == "winter":
			_weather.turn_to("snow", 0.0, false)
			_seasons.cover = 1.0
		await _wait(2.0)
		await _film(1.10, func(t: float) -> void:
			var along := (i + t) / 4.0
			_aim(from + AHEAD * along * 9.0 + Vector3.UP * along * 1.5, ARCH + Vector3.UP * 7.0), 24, "_" + kinds[i])


## The ice rink on a winter evening.
func _shot_rink() -> void:
	_day.set_hour(19.6)
	_seasons.turn_to("winter", 0.0)
	_weather.turn_to("snow", 0.0, false)
	_seasons.cover = 1.0
	_stand(Vector3(-24.0, 0.3, -40.0), Vector3.FORWARD)
	_player.visible = false
	var park: ParkScenes = _city.get_node("ParkScenes")
	_aim(Vector3(-24.0, 3.0, -40.0), Vector3(-26.5, 1.0, -54.5))
	await _wait(8.0)
	var rink: Act = park.open.get(0)
	await _film(3.20, func(t: float) -> void:
		_aim(rink.to_global(Vector3(lerpf(-9.5, 5.0, t), lerpf(1.5, 3.4, t), -11.5)), rink.to_global(Vector3(0, 0.9, 0))), 40)


## A mountain car throws up snow.
func _shot_pass_drive() -> void:
	_day.set_hour(16.0)
	var car := _mountain.cars[1]
	_put_on_road(car, Vector3(-150.0, 0.0, 40.0), Vector3.RIGHT)
	await _get_in(car)
	car.linear_velocity = car.get_front() * 13.0
	await _steer(car, 1.2)
	_camera.fov = 52.0
	await _film(3.20, func(t: float) -> void:
		_hold_road(car, 17.0)
		var place := car.get_global_transform_interpolated()
		var way := Vector3(place.basis.z.x, 0, place.basis.z.z).normalized()
		var side := way.cross(Vector3.UP)
		_aim(place.origin + side * lerpf(4.0, 2.0, t) - way * lerpf(-4.5, 7.0, smoothstep(0.1, 0.95, t)) + Vector3.UP * lerpf(1.0, 2.4, t), place.origin + way * lerpf(0.0, 4.0, t) + Vector3.UP * 0.8), 20)


## The old bridge falls behind the car.
func _shot_pass_bridge() -> void:
	_day.set_hour(16.6)
	var car := _mountain.cars[0]
	_put_on_road(car, Vector3(-60.0, 0.0, 40.0), Vector3.RIGHT)
	await _get_in(car)
	_aim(Vector3(10.0, 70.0, 90.0), Vector3(0.0, 58.0, 40.0))
	car.linear_velocity = car.get_front() * 14.0
	while car.global_position.x < 10.0:
		_hold_road(car, 17.0)
		await get_tree().physics_frame
	_camera.fov = 50.0
	await _film(5.20, func(t: float) -> void:
		_hold_road(car, 17.0)
		_aim(Vector3(lerpf(6.0, 16.0, t), lerpf(66.0, 72.0, t), lerpf(88.0, 92.0, t)), Vector3(lerpf(-4.0, 8.0, t), lerpf(59.0, 52.0, t), 40.0)), 20)


## The steam train.
func _shot_pass_train() -> void:
	_day.set_hour(17.6)
	var train := _mountain.train
	train._left = 0.0
	await _wait(0.2)
	train.speed = 8.5
	train.travelled = fposmod(_find_viaduct(train) - 34.0, train.get_length())
	await _wait(1.0)
	_camera.fov = 48.0
	var start := train._get_spot(train.travelled + 34.0)
	var way := (train._get_spot(train.travelled + 50.0) - start).normalized()
	var side := way.cross(Vector3.UP)
	if start.z < 40.0:
		side = side if side.z > 0.0 else -side
	_player.set_physics_process(false)
	_player.global_position = start + side * 10.0
	_player.visible = false # Or he would float over the gorge.
	await _film(3.20, func(t: float) -> void:
		var engine: Vector3 = train._bodies[0].get_global_transform_interpolated().origin
		_aim(start + side * lerpf(24.0, 17.0, t) + way * lerpf(4.0, 16.0, t) + Vector3.UP * lerpf(3.0, 6.0, t), engine - way * 6.0 + Vector3.UP * 1.5), 40)


## Night, and the lights on the arch. The title stands over this one.
func _shot_night() -> void:
	_day.set_hour(20.6)
	_stand(ARCH - AHEAD * 27.0, AHEAD)
	_aim(ARCH - AHEAD * 36.0 + Vector3.UP * 2.0, ARCH + Vector3.UP * 8.0)
	await _wait(5.0)
	await _film(7.20, func(t: float) -> void:
		_aim(ARCH - AHEAD * lerpf(30.5, 38.0, t) + Vector3.UP * lerpf(1.5, 2.6, t), ARCH + Vector3.UP * lerpf(5.5, 9.0, t)))


# ---------- Helpers ----------

## Films for this many seconds. "move" gets a number from 0 to 1. "lead" are pictures before
## the shot starts, because smoke, snow and light in the air need a moment to fill the picture.
func _film(seconds: float, move: Callable, lead := 8, part := "") -> void:
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var count := roundi(seconds * FPS)
	var wanted: Array[int] = [int(count * 0.08), count / 2, count - 2]
	RenderingServer.render_loop_enabled = _stills.is_empty()
	if _weather and is_instance_valid(_weather) and _weather.snow > 0.1:
		move.call(0.0)
		await get_tree().process_frame
		_weather._flakes.request_particles_process(6.0) # As if it had been snowing for a while.
	for i in lead:
		move.call(0.0)
		await get_tree().process_frame
	var first := Engine.get_process_frames()
	var start := Time.get_ticks_msec()
	for i in count:
		move.call(i / float(count - 1))
		if not _stills.is_empty():
			RenderingServer.render_loop_enabled = wanted.any(func(one: int) -> bool: return i > one - 4 and i <= one)
			if i in wanted:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/%s%s_%d.jpg" % [_stills, _shot, part, wanted.find(i)], 0.9)
				continue
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	print("CUT %s%s %d %d" % [_shot, part, first, Engine.get_process_frames()], "  seconds of work: ", (Time.get_ticks_msec() - start) / 1000)


func _aim(from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)


func _where() -> Vector3:
	return _player.get_global_transform_interpolated().origin


func _stand(where: Vector3, way: Vector3) -> void:
	var facing := atan2(-way.x, -way.z)
	_player.global_position = where + Vector3.UP * 0.15
	_player.velocity = Vector3.ZERO
	_player.get_model().rotation.y = facing
	(_player.get_node("CameraRig") as CameraRig).yaw = facing
	_player.reset_physics_interpolation()


## Nobody walks between the camera and the people in the shot.
func _make_room(spot: Vector3, but: Person) -> void:
	for person: Person in _crowd.people.duplicate():
		if person != but and person.global_position.distance_to(spot) < 7.0:
			_crowd.remove(person)


func _get_tower() -> EnterableBuilding:
	var best: EnterableBuilding
	for home in (_city.get_node("Neighborhood") as CityBuilder).enterable:
		if home is TowerBuilding and (best == null or home.global_position.distance_to(ARCH) < best.global_position.distance_to(ARCH)):
			best = home
	return best


func _make_car(type: String, place: Transform3D) -> Car:
	var car := Car.new()
	car.setup(CarShape.TYPES[type].get("show_paint", Color(0.10, 0.20, 0.55)), type)
	car.steps_in = [0.02, 0.05, 0.08]
	_city.add_child(car)
	car.global_transform = place.translated_local(Vector3.UP * 0.08)
	car.reset_physics_interpolation()
	return car


func _get_in(vehicle: Vehicle) -> void:
	vehicle.steps_in = [0.02, 0.05, 0.08]
	_player.global_position = vehicle.global_transform * Vector3(1.6, 0.1, 0.0)
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	await _wait(0.1)
	vehicle.enter(_player)
	await _wait(0.5)
	_camera.current = true


func _drive_off(type: String, speed: float) -> Car:
	var best: Traffic.Lane
	for lane: Traffic.Lane in _traffic.lanes:
		if lane.points[0].length() < 260.0 and (best == null or lane.length > best.length):
			best = lane
	for car: TrafficCar in _traffic.cars.duplicate():
		if car.global_position.distance_to(best.points[0]) < 200.0:
			_traffic.remove(car)
	var way := (best.points[-1] - best.points[0]).normalized()
	var place := Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), best.points[0] + way * 4.0)
	_stand(place.origin + way.cross(Vector3.UP) * 6.0, way)
	await _wait(3.0) # The street around it has to load.
	var car := _make_car(type, place)
	await _get_in(car)
	car.linear_velocity = car.get_front() * speed
	Input.action_press("move_forward")
	await _wait(0.4)
	return car


func _find_road() -> Transform3D:
	for spot in _parked.spots:
		for side: float in [3.4, -3.4]:
			var place := spot.place * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0, side))
			if _is_free(place.translated_local(Vector3(0, 0, 16.0)), 42.0):
				return place
	return Transform3D.IDENTITY


func _is_free(place: Transform3D, reach: float) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 0.9, reach)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 3
	query.transform = place.translated_local(Vector3(0, 0.75, 0))
	return _player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _put_on_road(car: MountainCar, near: Vector3, way: Vector3) -> void:
	var road := _mountain.map.road
	var i := LandMap.find_nearest(road, near)
	var along := (road[(i + 1) % road.size()] - road[i - 1]).normalized()
	if along.dot(way) < 0.0:
		along = -along
	var basis := Basis.looking_at(-along, Vector3.UP)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(basis, road[i] - basis.x * 1.95 + Vector3.UP * 0.3)
	car.reset_physics_interpolation()


func _steer(car: MountainCar, seconds: float) -> void:
	for tick in int(seconds * 60.0):
		_hold_road(car, 17.0)
		await get_tree().physics_frame


## Keeps to the right side of the mountain road.
func _hold_road(car: MountainCar, speed: float) -> void:
	var road := _mountain.map.road
	var here := LandMap.find_nearest(road, car.global_position)
	var step := 1 if (road[(here + 3) % road.size()] - road[here]).dot(car.get_front()) > 0.0 else -1
	var ahead := 4 + int(car.get_forward_speed() * 0.35)
	var aim := road[posmod(here + step * ahead, road.size())]
	var next := road[posmod(here + step * (ahead + 1), road.size())]
	var to := car.global_transform.affine_inverse() * (aim + (next - aim).cross(Vector3.UP).normalized() * 1.9)
	var turn := atan2(to.x, to.z)
	_press("move_left", turn > 0.035)
	_press("move_right", turn < -0.035)
	_press("move_forward", car.get_forward_speed() < speed)


func _press(key: String, is_down: bool) -> void:
	if is_down:
		Input.action_press(key)
	else:
		Input.action_release(key)


## Where the railway crosses the gorge.
func _find_viaduct(train: MountainTrain) -> float:
	var best := 0.0
	var closest := INF
	for meters in range(0, int(train.get_length()), 2):
		var spot := train._get_spot(meters)
		if absf(spot.x) < closest:
			closest = absf(spot.x)
			best = meters
	return best


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame
