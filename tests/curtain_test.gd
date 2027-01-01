extends Node
## Checks that every window you can look out of has curtains, that E draws them, and
## that you can't reach them through the glass.
##
## It sends the "interact" action instead of the E key itself, so a button on a phone's
## screen that sends the same action works too.
##
## Run it from a terminal in the project folder:
##   godot --headless --fixed-fps 60 res://tests/curtain_test.tscn

const CITY := preload("res://scenes/city.tscn")

var _failures := 0
var _player: Player


func _ready() -> void:
	var scene := CITY.instantiate()
	for busy: String in ["Crowd", "LooseThings", "StreetLife", "Flocks", "Traffic"]: # Not needed here, and much faster without.
		scene.get_node(busy).free()
	add_child(scene)
	_player = scene.get_node("Player")
	var homes := (scene.get_node("Neighborhood") as CityBuilder).enterable
	await _wait(0.3)
	for home: EnterableBuilding in [homes[0], homes.filter(func(one: EnterableBuilding) -> bool: return one.has_gym)[0]]:
		await _visit(home)
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _visit(home: EnterableBuilding) -> void:
	var title := "number %d%s" % [home.house_number, " with a gym" if home.has_gym else ""]
	_stand(home.global_transform * Vector3(-home.width / 2.0 + 1.5, 0.2, home.depth / 2.0 + 1.3), home.global_basis.z)
	while not home.is_loaded:
		await get_tree().physics_frame
	await _wait(0.6)
	var all := home.find_children("Curtains*", "Curtains", true, false)
	var wanted := 0
	for side: String in ["front", "right", "back"]:
		for hole in home.get_holes(side):
			# Only the floors around you exist.
			if not home.has_floor(floori(hole.position.y / CityBuilder.FLOOR_HEIGHT + 0.01)):
				continue
			if hole.position.y > home.floor_y(1) or (not home.has_gym and hole.size.y < 2.0):
				wanted += 1
	_check("%s: curtains in every window but the gym's" % title, all.size() == wanted, "%d of %d" % [all.size(), wanted])

	var used := 0
	var tried := 0
	for curtains: Curtains in all.slice(0, 6):
		var into_room := curtains.global_basis.z
		var feet := curtains.get_focus() + Vector3.DOWN * 1.1
		_stand(feet - into_room * 1.0, into_room)
		_expect("%s: out of reach from outside" % title, not curtains.can_use(_player))
		_stand(feet + into_room * 1.0, -into_room)
		_expect("%s: within reach from the room" % title, curtains.can_use(_player))
		tried += 1
		var before := curtains.is_closed
		var prompt := curtains.get_prompt()
		await _wait(0.1)
		_expect("%s: the screen offers them" % title, (_player.get_node("Interactor") as Interactor).target == curtains)
		var press := InputEventAction.new()
		press.action = "interact"
		press.pressed = true
		Input.parse_input_event(press)
		await _wait(3.0)
		var as_asked := curtains.is_closed != before and is_equal_approx(curtains.get_drawn(), 1.0 if curtains.is_closed else 0.0)
		if as_asked and curtains.get_prompt() != prompt:
			used += 1
	_check("%s: E opens and closes them" % title, used == tried and tried > 0, "%d of %d" % [used, tried])


func _stand(feet: Vector3, view: Vector3) -> void:
	_player.global_position = feet
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	(_player.get_node("CameraRig") as CameraRig).yaw = atan2(-view.x, -view.z)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().physics_frame


## Like _check, but silent when all is well.
func _expect(what: String, passed: bool) -> void:
	if not passed:
		_check(what, false, "")


func _check(what: String, passed: bool, measured: Variant) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, measured])
	if not passed:
		_failures += 1
