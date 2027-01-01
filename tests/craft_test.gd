extends Node
## Checks the eleven graphics techniques in the city: that each one is really there, close
## to you, and that it costs no more than it should.
##
## Run it from a terminal in the project folder, and with --phone for the phone version:
##   godot --headless --fixed-fps 60 res://tests/craft_test.tscn
##   godot --headless --fixed-fps 60 res://tests/craft_test.tscn -- --phone

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _city: Node3D
var _player: Player
var _craft: Craft
var _breakables: Breakables
var _details: StreetDetails


func _ready() -> void:
	_city = CITY.instantiate()
	for busy in ["Crowd", "StreetLife", "Flocks", "Traffic"]:
		_city.get_node(busy).free()
	add_child(_city)
	_player = _city.get_node("Player")
	_craft = _city.get_node("Craft")
	_details = _city.get_node("Neighborhood/StreetDetails")
	_breakables = Breakables.find(self)
	await _wait_until(func() -> bool: return _details.stream.is_settled() and _breakables.is_ready_to_break(), 60.0)
	await _test_iron()
	await _test_shade()
	await _test_light()
	await _test_smoke()
	await _test_snow()
	await _test_breaking()
	await _test_driving()
	await _test_glass()
	await _test_repairs()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _wait_until(is_done: Callable, seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while not is_done.call() and Time.get_ticks_msec() - start < seconds * 1000.0:
		await get_tree().process_frame


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _find(kind: String, number := 0) -> Breakables.Thing:
	var some := _breakables.things.filter(func(thing: Breakables.Thing) -> bool: return thing.kind == kind and thing.broken_at < 0.0)
	some.sort_custom(func(a: Breakables.Thing, b: Breakables.Thing) -> bool: return a.place.origin.length_squared() < b.place.origin.length_squared())
	return some[number] if number < some.size() else null


func _go_to(where: Vector3) -> void:
	_player.global_position = where
	_player.velocity = Vector3.ZERO
	await _frames(50)


## 1, 3 and 4: bolt by bolt, all in one job, and made of iron.
func _test_iron() -> void:
	var lamp := _find("lamp")
	await _go_to(lamp.place * Vector3(0.0, 0.3, -1.6))
	var bolts: MultiMeshInstance3D = _craft.iron.get_node("Bolts")
	_check("bolts appear on the iron around you", _craft.iron.count() > 10, _craft.iron.count())
	_check("there are never too many", bolts.multimesh.instance_count <= (350 if Handheld.is_on() or MountainLook.is_simple() else 900))
	var plans: int = 0
	for thing in _breakables.things:
		plans += _craft.iron._plans.get(thing.kind, []).size()
	_check("the whole city has tens of thousands", plans > 30000, plans)
	var iron := Surfaces.find("iron") as ShaderMaterial
	_check("iron is a metal that rusts", iron.get_shader_parameter("metal") > 0.5 and iron.get_shader_parameter("rust") > 0.0)
	_check("a lamp is made of it", lamp.mesh.surface_get_material(0) == iron)


## 5: nothing floats.
func _test_shade() -> void:
	_check("there is shade under you and the street's things", _craft.shade.count() >= 3, _craft.shade.count())
	var feet := _craft.shade._get_shade(_player)
	_check("it lies under your feet", feet.origin.distance_to(_player.global_position) < 0.05)


## 6 and 8: the sky's picture lights the shade, and the air glows.
func _test_light() -> void:
	var day := DayTime.find(self)
	var world := (_city.get_node("WorldEnvironment") as WorldEnvironment).environment
	day.set_hour(13.0)
	var noon := world.ambient_light_sky_contribution
	day.set_hour(23.0)
	_check("by day the sky itself lights the shade", noon > 0.6 and world.ambient_light_sky_contribution < 0.45, noon)
	await _frames(90)
	var cones: int = _craft.air._cones.multimesh.visible_instance_count
	_check("lamps light up the air at night", _craft.air.has_fog() or cones > 0, cones)
	day.set_hour(13.0)
	await _frames(40)
	_check("and not at noon", _craft.air._cones.multimesh.visible_instance_count == 0)
	_check("a phone has no volumetric fog", not (Handheld.is_on() and world.volumetric_fog_enabled))


## 9: ray marching.
func _test_smoke() -> void:
	var steams := get_tree().get_nodes_in_group("manhole_steam")
	_check("some manholes steam", steams.size() > 20, steams.size())
	var steam: Node3D = steams[0]
	await _go_to(steam.global_position + Vector3(5.0, 0.3, 0.0))
	await _wait_until(func() -> bool: return not steam.visible, 5.0)
	await _frames(60)
	_check("the closest one gets real smoke", not steam.visible and _craft.smoke.count() > 0, _craft.smoke.count())
	_check("only a few at once", _craft.smoke._chimneys.size() + _craft.smoke._steams.size() <= (2 if Handheld.is_on() else 5))
	await _wait_until(func() -> bool: return not _details.houses.chimneys.is_empty(), 10.0)
	_check("chimneys are known", not _details.houses.chimneys.is_empty(), _details.houses.chimneys.size())
	await _go_to(steam.global_position + Vector3(90.0, 0.3, 0.0))
	await _frames(120)
	_check("the flat steam is back when you leave", steam.visible)


## 2, 7 and 10: drifts, snow on flat things, and the blizzard.
func _test_snow() -> void:
	var seasons := Seasons.find(self)
	var weather := Weather.find(self)
	seasons.turn_to("winter", 0.0)
	seasons.cover = 1.0
	for key: String in ["iron", "enamel", "stone", "brick", "slats", "awning", "grass", "roof"]:
		_check("snow rests on %s" % key, (Surfaces.find(key) as ShaderMaterial).get_shader_parameter("gets_snow") > 0.5)
	_check("but not on a kitchen counter", Surfaces.find("dry_stone").get_shader_parameter("gets_snow") == null)
	var lawn := seasons.find_lawn(Vector3(20, 0, 20), 0.0, 60.0, 4.0)
	for attempt in 50: # It looks in 40 random places, which isn't always enough.
		if not lawn.is_finite():
			lawn = seasons.find_lawn(Vector3(20, 0, 20), 0.0, 60.0, 4.0)
	await _go_to(lawn + Vector3.UP * 0.3)
	await _wait_until(func() -> bool: return _details.stream.is_settled(), 20.0)
	var nets := _details.stream.find_children("Lawn_*", "MeshInstance3D", true, false)
	_check("nets lie over the lawns near you", nets.size() > 0 and nets.size() < 60, nets.size())
	_check("nobody was here yet", Lawns.get_pressed(lawn) == 0.0)
	_check("a step presses the snow down", Lawns.press(lawn, 0.2, 0.9) and Lawns.get_pressed(lawn) > 0.6, Lawns.get_pressed(lawn))
	_player.global_position += Vector3(14.0, 0.0, 0.0)
	await _frames(20)
	_check("the track stays when you walk on", Lawns.get_pressed(lawn) > 0.6, Lawns.get_pressed(lawn))
	var road: Array = (_city.get_node("Neighborhood") as CityBuilder).city.hydrants
	_check("a sidewalk is no lawn", not Lawns.press(Vector3(road[0], 0.1, road[1]), 0.2, 0.9))
	weather.turn_to("blizzard", 0.0)
	await _frames(5)
	_check("a blizzard blows", weather._gale.emitting and not weather._flakes.emitting)
	weather.turn_to("snow", 0.0)
	await _frames(5)
	_check("ordinary snow falls quietly", not weather._gale.emitting and weather._flakes.emitting)
	seasons.turn_to("summer", 0.0)
	_check("no blizzard in summer", weather._get_chance("blizzard") == 0.0)
	weather.turn_to("sunny", 0.0)


## 11: things break into pieces of themselves.
func _test_breaking() -> void:
	for kind: String in Breakables.KINDS:
		_check("the city has a %s" % kind, _find(kind) != null)
	var bench := _find("bench")
	var body: StaticBody3D = _city.get_node("Neighborhood/BenchesBody")
	await _go_to(bench.place * Vector3(0.0, 0.3, 1.2))
	var at := bench.place * Vector3(0.0, 0.9, 1.2)
	_check("one punch doesn't break a bench", _breakables.strike(at, -bench.place.basis.z, 1.35, 20.0) and bench.broken_at < 0.0)
	_breakables.strike(at, -bench.place.basis.z, 1.35, 90.0)
	_check("a few do", bench.broken_at >= 0.0)
	_check("it falls into pieces", _breakables.pieces.size() >= 5, _breakables.pieces.size())
	await _frames(3)
	var gone := 0
	for number in body.get_shape_owners():
		gone += 1 if body.is_shape_owner_disabled(number) else 0
	_check("you can walk where it stood", gone == 1, gone)
	await _frames(150)
	var lying: int = _breakables.pieces.filter(func(piece: LooseThing) -> bool: return piece.global_position.y > -0.2 and piece.global_position.y < 1.2).size()
	_check("the pieces come to rest on the ground", lying == _breakables.pieces.size(), lying)
	# A mailbox is drawn together with everything else on its square.
	var mailbox := _find("mailbox")
	await _go_to(mailbox.place * Vector3(0.0, 0.3, -1.5))
	await _wait_until(func() -> bool: return _details.stream.is_settled(), 20.0)
	var batch := _details._curbside
	var square := batch._find_square(mailbox.place.origin)
	var before: int = batch._places[square]["mailbox"].size()
	_breakables.smash(mailbox, Vector3.FORWARD * 5.0)
	await _wait_until(func() -> bool: return _details.stream._changes.is_empty() and _details.stream._task == -1, 10.0)
	_check("a mailbox disappears from its square", batch._places[square]["mailbox"].size() == before - 1)
	_breakables.repair(mailbox)
	await _wait_until(func() -> bool: return _details.stream._changes.is_empty() and _details.stream._task == -1, 10.0)
	_check("and comes back", batch._places[square]["mailbox"].size() == before)


## A real car against a hydrant and a lamp.
func _test_driving() -> void:
	for kind: String in ["hydrant", "lamp"]:
		var thing := _find(kind, 3)
		await _go_to(thing.place * Vector3(6.0, 0.3, 0.0))
		var car := Car.new()
		car.setup(Color.RED, "sedan", false)
		_city.add_child(car)
		var way := thing.place.basis.z * -1.0 # From the road.
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), thing.place.origin - way * 5.5 + Vector3.UP * 0.4)
		car.reset_physics_interpolation()
		await _frames(20)
		_check("a car standing in front of a %s breaks nothing" % kind, thing.broken_at < 0.0)
		for i in 60:
			car.linear_velocity = way * 11.0 # Without a driver the handbrake is on.
			await get_tree().physics_frame
			if thing.broken_at >= 0.0:
				break
		_check("driving into a %s breaks it" % kind, thing.broken_at >= 0.0)
		await _frames(4)
		_check("and the car keeps going, slower", car.linear_velocity.length() > 3.0 and car.linear_velocity.length() < 10.9, car.linear_velocity.length())
		if kind == "hydrant":
			_check("water shoots out", _breakables._jets.size() == 1)
		else:
			_check("its light is out", DayTime.find(self)._out.size() == 1)
		car.queue_free()
		await _frames(3)


func _test_glass() -> void:
	var window := _find("glass")
	await _go_to(window.place * Vector3(0.0, 0.0, 2.0))
	var before := _breakables.pieces.size()
	var bag := LooseThing.new()
	_breakables.hit(window.place * Vector3(0.0, 1.0, 0.1), -window.place.basis.z * 6.0, 30.0)
	bag.free()
	_check("something thrown breaks a shop window", window.broken_at >= 0.0 and _breakables.pieces.size() > before, _breakables.pieces.size() - before)
	for i in 8:
		var bench := _find("bench", i + 4)
		_breakables.smash(bench, Vector3.RIGHT * 4.0)
	_check("old pieces make room for new ones", _breakables.pieces.size() <= (24 if Handheld.is_on() or MountainLook.is_simple() else 60), _breakables.pieces.size())


func _test_repairs() -> void:
	var down := _breakables._down.size()
	_check("many things are broken now", down > 8, down)
	_breakables._clock += Breakables.REPAIR_AFTER + 1.0
	await _go_to(Vector3(-400, 0.3, -400))
	await _frames(40)
	_check("the city repairs everything once you are gone", _breakables._down.is_empty(), _breakables._down.size())
	_check("the lamp shines again", DayTime.find(self)._out.is_empty())


func _check(what: String, passed: bool, detail: Variant = "") -> void:
	if not passed:
		_failures += 1
	print("%s  %s  %s" % ["ok  " if passed else "FAIL", what, detail])
