class_name LiftLanding
extends Interactable
## One floor's side of a lift: the steel doors in the wall, the button that calls it
## and the little display above. It stands in the doorway, and +Z points into the hall.

const BUTTON_Y := 1.12

var lift: Lift
var stop: int

var _shutters: Array[Node3D] = []
var _gate: CollisionShape3D
var _display: Label3D
var _lamp: MeshInstance3D


## "wall" is how thick the wall around the doorway is.
func setup(stop_number: int, door_wide: float, wall: float) -> void:
	stop = stop_number
	var button := Vector3(door_wide / 2.0 + 0.20, BUTTON_Y, wall + 0.012)
	focus = button
	var tall := Lift.DOOR_TALL
	var steel := Color(0.55, 0.56, 0.58)
	var kit := MeshKit.new()
	# The sill you step over, and the frame around the doorway.
	kit.box("metal", Vector3(0, -0.015, -0.035), Vector3(door_wide, 0.03, 0.07), steel)
	for x: float in [-1.0, 1.0]:
		kit.box("painted_metal", Vector3(x * (door_wide / 2.0 + 0.03), tall / 2.0, wall / 2.0), Vector3(0.06, tall, wall + 0.04), steel)
	kit.box("painted_metal", Vector3(0, tall + 0.03, wall / 2.0), Vector3(door_wide + 0.12, 0.06, wall + 0.04), steel)
	kit.box("metal", button, Vector3(0.09, 0.20, 0.014), Color(0.74, 0.74, 0.76))
	kit.box("car_dark", Vector3(0, tall + 0.15, wall + 0.008), Vector3(0.30, 0.12, 0.016))
	# A lit sign over the doors, and a second one that sticks out into the hall for when
	# you walk along this wall.
	var sign_y := tall + 0.38
	kit.box("car_dark", Vector3(0, sign_y, wall + 0.02), Vector3(0.66, 0.24, 0.04))
	kit.box("lamp_glow", Vector3(0, sign_y - 0.135, wall + 0.02), Vector3(0.66, 0.03, 0.05))
	_add_word(Vector3(0, sign_y, wall + 0.042), 0.0)
	var blade := Vector3(-door_wide / 2.0 - 0.17, sign_y, wall + 0.24)
	kit.box("car_dark", blade, Vector3(0.04, 0.24, 0.46))
	kit.box("lamp_glow", blade + Vector3(0, -0.135, 0), Vector3(0.05, 0.03, 0.46))
	for side: float in [-1.0, 1.0]:
		_add_word(blade + Vector3(side * 0.022, 0, 0), side * PI / 2.0, 0.0017)
	var look := kit.make_node("Look")
	look.layers = EnterableBuilding.INDOOR_LAYER | 1
	add_child(look)
	_shutters = Lift.make_shutters(self, door_wide, -0.045)

	_lamp = LiftPanel.make_button(0.026)
	_lamp.position = button + Vector3(0, 0, 0.010)
	add_child(_lamp)

	_display = Label3D.new()
	_display.font_size = 64
	_display.pixel_size = 0.0019
	_display.outline_size = 0
	_display.modulate = Color(1.0, 0.45, 0.16)
	_display.position = Vector3(0, tall + 0.15, wall + 0.018)
	_display.layers = EnterableBuilding.INDOOR_LAYER | 1
	_display.visibility_range_end = 25.0
	add_child(_display)

	var box := BoxShape3D.new()
	box.size = Vector3(door_wide, tall, 0.05)
	_gate = CollisionShape3D.new()
	_gate.shape = box
	_gate.position = Vector3(0, tall / 2.0, -0.045)
	var body := StaticBody3D.new()
	body.add_child(_gate)
	add_child(body)
	show_open(0.0)


func _add_word(spot: Vector3, turn: float, size := 0.0024) -> void:
	var word := Label3D.new()
	word.text = "LIFT"
	word.font_size = 96
	word.pixel_size = size
	word.outline_size = 0
	word.modulate = Color(1.0, 0.80, 0.25)
	word.double_sided = false
	word.position = spot
	word.rotation.y = turn
	word.layers = EnterableBuilding.INDOOR_LAYER | 1
	word.visibility_range_end = 30.0
	add_child(word)


func _exit_tree() -> void:
	if is_instance_valid(lift) and lift.landings.get(stop) == self:
		lift.remove_landing(stop)


func get_prompt() -> String:
	if lift.is_here(stop):
		return "Open the lift"
	return "The lift is coming" if stop in lift.wanted else "Call the lift"


func can_use(player: Player) -> bool:
	if not is_instance_valid(lift) or lift.is_open_at(stop) or lift.is_aboard(player):
		return false
	return to_local(player.global_position).z > 0.0


func use(_player: Player) -> void:
	Sounds.play("click", self, get_focus(), -8.0, 12.0)
	lift.call_to(stop)


func show_open(amount: float) -> void:
	Lift.slide_shutters(_shutters, (_gate.shape as BoxShape3D).size.x, amount)
	_gate.disabled = amount > 0.0


func show_text(text: String) -> void:
	_display.text = text


func show_called(is_called: bool) -> void:
	LiftPanel.light_button(_lamp, is_called)
