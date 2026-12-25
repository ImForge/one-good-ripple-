extends Node
## Checks the clock, the sun, the street lamps and how busy the streets are.
##
##   godot --headless --fixed-fps 60 res://tests/day_test.tscn

const CITY := preload("res://scenes/city.tscn")

var _failures := 0


func _ready() -> void:
	var city: Node3D = CITY.instantiate()
	add_child(city)
	var day: DayTime = city.get_node("DayTime")
	var sun: DirectionalLight3D = city.get_node("Sun")
	var crowd: Crowd = city.get_node("Crowd")
	var player: Player = city.get_node("Player")
	await _wait(1.0)
	_check("the clock reads right", DayTime.get_clock(day).begins_with("10:3") and DayTime.get_clock(day).ends_with("AM"), DayTime.get_clock(day))
	var before := day.hour
	await _wait(4.0)
	_check("time passes", is_equal_approx(snappedf((day.hour - before) * 120.0, 0.1), 4.0), (day.hour - before) * 120.0)
	for hour in 48:
		day.set_hour(hour / 2.0)
		if not sun.global_basis.is_finite() or sun.global_basis.z.y < 0.0:
			_check("the light comes from above at %s" % DayTime.get_clock(day), false, sun.global_basis.z)
	day.set_hour(7.0)
	_check("the sun rises in the east", sun.global_basis.z.x > 0.5)
	day.set_hour(18.5)
	_check("and sets in the west", sun.global_basis.z.x < -0.5)
	day.set_hour(12.5)
	_check("no lamps by day", not day._lights.any(func(light: SpotLight3D) -> bool: return light.visible))
	var many := crowd.people.size()
	day.set_hour(22.0)
	await _wait(2.0)
	var shining := day._lights.filter(func(light: SpotLight3D) -> bool: return light.visible and light.light_energy > 5.0).size()
	_check("lamps shine at night", shining == day.lamp_amounts[(city.get_node("Graphics") as Graphics).level], shining)
	player.global_position = Vector3(60.0, 0.3, 40.0)
	await _wait(3.0)
	var closest := INF
	for light in day._lights:
		if light.visible:
			closest = minf(closest, light.global_position.distance_to(player.global_position))
	_check("they follow you around", closest < 25.0, closest)
	_check("no lamp is used twice", day._light_of.values().size() == shining)
	day.set_hour(4.0)
	player.global_position = Vector3(-150.0, 0.3, 150.0)
	await _wait(8.0)
	_check("few people at four in the morning", crowd.people.size() < many * 0.6, [many, crowd.people.size()])
	day.set_hour(23.99)
	day.hurry = true
	await _wait(3.0)
	_check("midnight is no problem", day.hour < 6.0, DayTime.get_clock(day))
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _check(what: String, is_good: bool, details: Variant = null) -> void:
	print(("ok    " if is_good else "FAIL  ") + what + ("" if details == null else "  (%s)" % [details]))
	if not is_good:
		_failures += 1


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
