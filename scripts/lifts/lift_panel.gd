class_name LiftPanel
extends Interactable
## The buttons inside a lift. Look at one and press E, or type the floor's number.

const PITCH := 0.078           ## From one button to the next.
const RADIUS := 0.027
const TYPING_TIME := 0.8       ## How long it waits for a second digit, in seconds.
## These come after the floors.
const EXTRAS: Array[String] = ["< >", "> <", "BELL"]
const EXTRA_WORDS: Array[String] = ["Hold the doors open", "Close the doors", "Ring the alarm bell"]

var lift: Lift

var _spots: Array[Vector2] = []
var _buttons: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _typed := ""
var _typed_left := 0.0

static var _round := {}
static var _dark: StandardMaterial3D
static var _bright: StandardMaterial3D


func setup(new_lift: Lift, wide: float) -> void:
	lift = new_lift
	var count := lift.names.size()
	var columns := clampi(floori(wide / PITCH), 1, maxi(2, ceili(count / 9.0)))
	var rows := ceili(float(count) / columns)
	var middle := (rows - 1) / 2.0
	for i in count:
		# The lowest floor is at the bottom, as it should be.
		_spots.append(Vector2((i % columns - (columns - 1) / 2.0) * PITCH, (i / columns - middle) * PITCH + 0.05))
	var low := -middle * PITCH - 0.06
	for i in EXTRAS.size():
		_spots.append(Vector2((i - 1) * minf(PITCH, wide / 3.0), low))

	var kit := MeshKit.new()
	var tall := rows * PITCH + 0.24
	kit.box("metal", Vector3(0, 0.02, -0.004), Vector3(wide, tall, 0.008), Color(0.80, 0.80, 0.82))
	var plate := kit.make_node("Plate")
	plate.layers = EnterableBuilding.INDOOR_LAYER
	add_child(plate)
	for i in _spots.size():
		var button := make_button(RADIUS if i < count else RADIUS * 0.8)
		button.position = Vector3(_spots[i].x, _spots[i].y, 0.004)
		add_child(button)
		_buttons.append(button)
		var word := Label3D.new()
		word.text = lift.names[i] if i < count else EXTRAS[i - count]
		word.font_size = 48
		word.pixel_size = 0.00062 if word.text.length() < 3 else 0.00036
		word.outline_size = 0
		word.modulate = Color(0.06, 0.06, 0.07)
		word.position = Vector3(_spots[i].x, _spots[i].y, 0.0105)
		word.layers = EnterableBuilding.INDOOR_LAYER
		word.visibility_range_end = 4.0
		add_child(word)
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS + 0.001
	ring.outer_radius = RADIUS + 0.006
	ring.material = _get_bright()
	_ring = MeshInstance3D.new()
	_ring.mesh = ring
	_ring.rotation.x = PI / 2.0
	_ring.layers = EnterableBuilding.INDOOR_LAYER
	_ring.visible = false
	add_child(_ring)


static func make_button(radius: float) -> MeshInstance3D:
	if not _round.has(radius):
		var disc := CylinderMesh.new()
		disc.top_radius = radius
		disc.bottom_radius = radius
		disc.height = 0.012
		disc.radial_segments = 20
		disc.rings = 0
		_round[radius] = disc
	var button := MeshInstance3D.new()
	button.mesh = _round[radius]
	button.rotation.x = PI / 2.0
	button.layers = EnterableBuilding.INDOOR_LAYER | 1
	light_button(button, false)
	return button


static func light_button(button: MeshInstance3D, is_lit: bool) -> void:
	button.material_override = _get_bright() if is_lit else _get_dark()


func light(stop: int, is_lit: bool) -> void:
	light_button(_buttons[stop], is_lit)


# ---------- Using it ----------

func can_use(player: Player) -> bool:
	return lift.is_aboard(player)


## Inside a lift there is nothing else to use, so wherever you look, this is closest.
func get_focus() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and lift.is_aboard(player):
		return player.global_position + Vector3.UP * 1.1 + player.get_view_direction() * 0.05
	return global_position


func get_prompt() -> String:
	if _typed:
		return "Floor %s..." % _typed
	var aimed := find_aimed()
	if aimed < 0 and DisplayServer.is_touchscreen_available():
		return "Choose a floor"
	if aimed < 0:
		var last := lift.names.size() - 1
		var has_roof := lift.names[last] == "R"
		return "Turn to the buttons, or type a floor: %s to %s%s" % [lift.names[0], lift.names[last - 1 if has_roof else last], ", 0 for the roof" if has_roof else ""]
	if aimed >= lift.names.size():
		return EXTRA_WORDS[aimed - lift.names.size()]
	return "Go to the roof" if lift.names[aimed] == "R" else "Go to floor %s" % lift.names[aimed]


func use(player: Player) -> void:
	var aimed := find_aimed()
	if aimed < 0 and DisplayServer.is_touchscreen_available():
		show_list()
	elif aimed < 0:
		_turn_to_me(player)
	else:
		press(aimed)


## On a phone the real buttons are too small for a finger, so they become a list.
func show_list() -> void:
	var hud := Hud.find(self)
	if hud == null:
		return
	var lines: Array[Array] = []
	for i in lift.names.size():
		lines.append([i, "The roof" if lift.names[i] == "R" else "Floor %s" % lift.names[i], "you are here" if lift.is_here(i) else ""])
	for i in EXTRAS.size():
		lines.append([lift.names.size() + i, EXTRA_WORDS[i], ""])
	hud.panel.open("Where to?", lines, "Tab: more   E: close", self, func(number: int) -> void:
		hud.panel.close()
		press(number))


func press(number: int) -> void:
	Sounds.play("click", self, global_position, -8.0, 12.0)
	var count := lift.names.size()
	if number < count:
		lift.call_to(number)
	elif number == count:
		lift.open_doors()
	elif number == count + 1:
		lift.close_doors()
	else:
		Sounds.play("bike_bell", self, global_position, -2.0, 30.0)
	var button := _buttons[number]
	var push := create_tween()
	push.tween_property(button, "position:z", 0.0, 0.06)
	push.tween_property(button, "position:z", 0.004, 0.12)


## Which button is in the middle of your view, or -1.
func find_aimed() -> int:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return -1
	var eye := to_local(camera.global_position)
	var sight := global_basis.inverse() * -camera.global_basis.z
	if sight.z > -0.05 or eye.z < 0.0:
		return -1
	var hit := eye + sight * (eye.z / -sight.z)
	var best := -1
	var best_far := PITCH * 0.75
	for i in _spots.size():
		var far := _spots[i].distance_to(Vector2(hit.x, hit.y))
		if far < best_far:
			best_far = far
			best = i
	return best


func _turn_to_me(player: Player) -> void:
	var rig := player.get_node("CameraRig") as CameraRig
	var offset := global_position - rig.global_position
	var yaw := atan2(-offset.x, -offset.z)
	var turn := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	turn.tween_property(rig, "yaw", rig.yaw + angle_difference(rig.yaw, yaw), 0.35)
	turn.tween_property(rig, "pitch", asin(offset.normalized().y), 0.35)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	var is_inside := lift.is_aboard(player)
	var aimed := find_aimed() if is_inside else -1
	_ring.visible = aimed >= 0
	if aimed >= 0:
		_ring.position = Vector3(_spots[aimed].x, _spots[aimed].y, 0.004)
	if _typed:
		_typed_left -= delta
		if not is_inside:
			_typed = ""
		elif _typed_left <= 0.0:
			_finish_typing()


## The number keys. Above floor 9 it waits a moment for a second digit.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo or key.physical_keycode < KEY_0 or key.physical_keycode > KEY_9:
		return
	var hud := Hud.find(self)
	if not lift.is_aboard(get_tree().get_first_node_in_group("player") as Player) or (hud and hud.is_asking()):
		return
	_typed += str(key.physical_keycode - KEY_0)
	_typed_left = TYPING_TIME
	var could_continue := lift.names.any(func(text: String) -> bool: return text.length() > _typed.length() and text.begins_with(_typed))
	if not could_continue:
		_finish_typing()
	get_viewport().set_input_as_handled()


func _finish_typing() -> void:
	var number := lift.names.find("R" if _typed == "0" else _typed)
	_typed = ""
	if number >= 0:
		press(number)
	else:
		Sounds.play("beep", self, global_position, -10.0, 12.0, 0.6)


static func _get_dark() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color(0.93, 0.92, 0.88)
		_dark.roughness = 0.4
	return _dark


static func _get_bright() -> StandardMaterial3D:
	if _bright == null:
		_bright = StandardMaterial3D.new()
		_bright.albedo_color = Color(1.0, 0.72, 0.30)
		_bright.emission_enabled = true
		_bright.emission = Color(1.0, 0.55, 0.14)
		_bright.emission_energy_multiplier = 2.2
	return _bright
