extends Act
## A delivery: a hand truck full of boxes that go to a door one by one.

const BOXES := 4
const CARDBOARD := Color(0.66, 0.50, 0.33)

var _person: Person
var _stack: Array[MeshInstance3D] = []
var _carried: MeshInstance3D
var _door := Vector3.ZERO
var _delivered := 0


func set_up() -> void:
	var kit := MeshKit.new()
	var red := Color(0.70, 0.12, 0.08)
	for x: float in [-0.2, 0.2]:
		kit.bar("painted_metal", Vector3(x, 0.12, 0.30), Vector3(x, 1.25, 0.42), 0.014, 0.014, 6, red)
		kit.bar("car_dark", Vector3(x * 1.25 - 0.03, 0.12, 0.36), Vector3(x * 1.25 + 0.03, 0.12, 0.36), 0.12, 0.12, 14)
	for y: float in [0.35, 0.7, 1.05]:
		kit.bar("painted_metal", Vector3(-0.2, y, 0.33 + y * 0.08), Vector3(0.2, y, 0.33 + y * 0.08), 0.010, 0.010, 6, red)
	kit.box("metal", Vector3(0.0, 0.03, 0.10), Vector3(0.44, 0.012, 0.36), Color(0.6, 0.6, 0.62))
	add_mesh(kit, Vector3.ZERO, Vector3(0.6, 1.2, 0.7))
	for i in BOXES:
		var box := add_mesh(_make_box())
		box.position = Vector3(randf_range(-0.02, 0.02), 0.04 + i * 0.265, 0.08)
		box.rotation.y = randf_range(-0.08, 0.08)
		_stack.append(box)
	_door = life.find_spot(global_position, 7.0, 16.0)
	_person = cast("delivery_male_01", Vector3(0.0, 0.0, -0.75), Vector3.ZERO, ["idle", "look_around"])
	_person.walk_speed = 1.3


static func _make_box() -> MeshKit:
	var kit := MeshKit.new()
	kit.block("cloth", Vector3.ZERO, Vector3(0.40, 0.26, 0.32), CARDBOARD)
	kit.box("plain", Vector3(0.0, 0.2605, 0.0), Vector3(0.402, 0.002, 0.05), Color(0.80, 0.70, 0.50))
	kit.box("plain", Vector3(0.10, 0.17, -0.1605), Vector3(0.11, 0.07, 0.001), Color(0.95, 0.95, 0.93))
	for i in 7:
		kit.box("plain", Vector3(0.063 + i * 0.012, 0.165, -0.1615), Vector3(0.004 + 0.003 * (i % 2), 0.035, 0.001), Color(0.05, 0.05, 0.05))
	return kit


## Even beats: pick one up and carry it off. Odd beats: put it down and come back.
func beat(number: int) -> float:
	if not _door.is_finite() or (_stack.is_empty() and _carried == null):
		_person.set_moves(["text", "look_around"])
		return 10.0
	if number % 2 == 0:
		_carried = _stack.pop_back()
		var hold := _person.get_model()
		_carried.reparent(hold)
		_carried.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.98, -0.40))
		hold.hands.hold("left_hand", _carried, Vector3(-0.21, 0.10, 0.02))
		hold.hands.hold("right_hand", _carried, Vector3(0.21, 0.10, 0.02))
		Sounds.play("hit_box", self, _person.global_position, -14.0, 12.0)
		_person.go_to(_door, _put_down)
		if get_player_distance() < 12.0:
			_person.say("package")
	else:
		_person.go_to(to_global(Vector3(0.0, 0.0, -0.75)), func() -> void:
			_person.start_standing(_person.position, _angle(Vector3.FORWARD, Vector3.ZERO), ["idle"]))
	return _person.position.distance_to(_door) / _person.walk_speed + 5.0


func _put_down() -> void:
	_person.start_standing(_person.position, randf() * TAU, ["look_around", "text"])
	if not is_instance_valid(_carried):
		return
	_person.get_model().hands.let_go()
	_carried.reparent(self)
	_carried.global_position = _door + Vector3(0.0, _delivered * 0.262, 0.0) + Vector3.RIGHT * 0.45
	_carried = null
	_delivered += 1
	Sounds.play("hit_box", self, _door, -10.0, 16.0)
