extends Node
## Counts how many people and moving cars you can really see, not just how many exist.
##
##   godot --headless --fixed-fps 60 res://tests/liveliness_probe.tscn -- winter
## Words after "--": a season, "night", "low" or "high", "--phone",
## and a place (without the spaces) to look at only that one.

const CITY := preload("res://scenes/city.tscn")
const PLACES := {
	"start": Vector3(-3.3, 0.1, -17.2),
	"north": Vector3(60, 0.1, -250),
	"west side street": Vector3(-300, 0.1, -60),
	"far corner": Vector3(430, 0.1, 400),
}

var _city: Node3D
var _player: Player
var _crowd: Crowd
var _traffic: Traffic
var _rig: CameraRig
var _walkways: Walkways


func _ready() -> void:
	var words := OS.get_cmdline_user_args()
	seed(7)
	_city = CITY.instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_crowd = _city.get_node("Crowd")
	_traffic = _city.get_node("Traffic")
	_walkways = _city.get_node("Walkways")
	_rig = _player.get_node("CameraRig")
	var graphics: Graphics = _city.get_node("Graphics")
	graphics.level = 0 if "low" in words else 2 if "high" in words else 1
	if "winter" in words:
		Seasons.find(self).turn_to("winter", 0.0)
	if "night" in words:
		DayTime.find(self).set_hour(23.0)
	_player.set_physics_process(false)
	for place: String in PLACES:
		if PLACES.keys().any(func(one: String) -> bool: return one.replace(" ", "") in words) and place.replace(" ", "") not in words:
			continue
		var spot := _walkways.get_nearest(PLACES[place])
		_player.global_position = PLACES[place]
		await _wait(3.0)
		spot = _walkways.get_nearest(PLACES[place])
		_player.global_position = spot
		await _watch(place + ", standing", 0.0)
		await _watch(place + ", walking", 2.0)
		await _watch(place + ", running", 6.0)
		await _watch(place + ", driving", 12.0)
	get_tree().quit()


func _watch(what: String, speed: float) -> void:
	var path := PackedVector3Array()
	var next := 0
	var seen := 0.0
	var seen_cars := 0.0
	var close := 0.0
	var empty := 0
	var looks := 0
	var work := 0.0
	var worst := 0.0
	for frame in 60 * 8:
		if speed > 0.0:
			if next >= path.size():
				var goal := _walkways.find_spot(_player.global_position, 90.0, 170.0)
				path = _walkways.find_path(_player.global_position, goal) if goal.is_finite() else path
				next = 1
			if next < path.size():
				var way := path[next] - _player.global_position
				if way.length() > 0.5:
					_rig.yaw = lerp_angle(_rig.yaw, atan2(-way.x, -way.z), 0.08)
				_player.global_position = _player.global_position.move_toward(path[next], speed / 60.0)
				if _player.global_position.distance_to(path[next]) < 0.1:
					next += 1
		await get_tree().physics_frame
		var took := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		work += took / 480.0
		worst = maxf(worst, took)
		if frame % 30 == 0:
			looks += 1
			if speed == 0.0:
				_rig.yaw = TAU * frame / 480.0
			var people := 0
			for person in _crowd.people:
				var distance := person.global_position.distance_to(_player.global_position)
				if distance < 30.0:
					close += 1
				if distance < 60.0 and _can_see(person.global_position + Vector3.UP * 1.5):
					people += 1
			if _crowd.get("far"):
				for walker: Variant in _crowd.far.walkers:
					var place: Vector3 = _crowd.far.get_place(walker)
					var distance := place.distance_to(_player.global_position)
					close += int(distance < 30.0)
					if distance < 60.0 and _can_see(place + Vector3.UP * 1.5):
						people += 1
			seen += people
			empty += int(people < 3)
			for car in _traffic.cars:
				if car.global_position.distance_to(_player.global_position) < 100.0 and _can_see(car.global_position + Vector3.UP * 1.8):
					seen_cars += 1
	print("%-28s in view: %4.1f people %4.1f cars | within 30 m: %4.1f | fewer than 3 people: %3d%% | exist: %d people %d cars %d scenes | work %4.1f ms, worst %3.0f ms" % [
		what, seen / looks, seen_cars / looks, close / looks, 100 * empty / looks, _crowd.people.size(), _traffic.cars.size(),
		(_city.get_node("StreetLife") as StreetLife).acts.size(), work, worst])


func _can_see(spot: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if not camera.is_position_in_frustum(spot):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, spot, CityBuilder.LAYER_WORLD)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or (hit.position as Vector3).distance_to(spot) < 2.5


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().physics_frame
