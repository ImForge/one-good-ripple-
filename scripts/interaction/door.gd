class_name Door
extends Interactable
## A door that swings open and shut. The node sits at the hinge, on the floor, and
## the door reaches along +X. Also used for the fridge.

var label := "door"
var size := Vector3(1.0, 2.1, 0.05)
var open_angle := deg_to_rad(100.0)
var is_open := false
## The other half of a double door, which moves along.
var partner: Door

var _panel: Node3D
var _collision: CollisionShape3D
var _tween: Tween


## Call this before adding the door to the scene.
func setup(door_label: String, door_size: Vector3, color: Color, swings_out := false, has_window := false) -> void:
	label = door_label
	size = door_size
	if swings_out:
		open_angle = -open_angle
	focus = Vector3(size.x / 2.0, minf(1.0, size.y / 2.0), 0.0)

	_panel = Node3D.new()
	add_child(_panel)
	_panel.add_child(_make_look(color, has_window))

	var shape := BoxShape3D.new()
	shape.size = size
	_collision = CollisionShape3D.new()
	_collision.shape = shape
	_collision.position = Vector3(size.x / 2.0, size.y / 2.0, 0.0)
	var body := AnimatableBody3D.new()
	body.add_child(_collision)
	_panel.add_child(body)


func get_prompt() -> String:
	return "%s %s" % ["Close" if is_open else "Open", label]


func use(_player: Player) -> void:
	set_open(not is_open)
	if partner:
		partner.set_open(is_open)


func set_open(open: bool) -> void:
	if open != is_open:
		Sounds.play("door_open" if open else "door_close", self, get_focus(), -5.0 if open else -8.0, 22.0)
	is_open = open
	# An open or moving door never blocks anyone, so nobody gets stuck behind it.
	_collision.set_deferred("disabled", true)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_panel, "rotation:y", open_angle if open else 0.0, 0.5)
	if not open:
		_tween.tween_callback(func() -> void: _collision.disabled = false)


func _make_look(color: Color, has_window: bool) -> MeshInstance3D:
	var kit := MeshKit.new()
	var middle := Vector3(size.x / 2.0, size.y / 2.0, 0.0)
	kit.box("painted_metal", middle, size, color)
	for side: float in [-1.0, 1.0]:
		var face := side * size.z / 2.0
		if size.y > 1.8:
			var rows: Array[Vector2] = [Vector2(0.12, 0.40), Vector2(0.48, 0.92)] # Bottom and top of each panel.
			for row in rows:
				var low := row.x * size.y
				var high := row.y * size.y
				var glass := has_window and row.x > 0.4
				var center := Vector3(middle.x, (low + high) / 2.0, face)
				var half := Vector2(size.x * 0.36, (high - low) / 2.0)
				if glass:
					kit.box("car_glass", center, Vector3(half.x * 2.0, half.y * 2.0, 0.012))
				# A thin raised border makes it look like a panel.
				for x: float in [-half.x, half.x]:
					kit.box("painted_metal", center + Vector3(x, 0, 0), Vector3(0.03, half.y * 2.0 + 0.03, 0.02), color.darkened(0.25))
				for y: float in [-half.y, half.y]:
					kit.box("painted_metal", center + Vector3(0, y, 0), Vector3(half.x * 2.0, 0.03, 0.02), color.darkened(0.25))
			kit.box("metal", Vector3(size.x - 0.07, 1.0, face), Vector3(0.05, 0.18, 0.02), Color(0.75, 0.62, 0.35))
			kit.box("metal", Vector3(size.x - 0.11, 1.02, face + side * 0.05), Vector3(0.12, 0.025, 0.025), Color(0.75, 0.62, 0.35))
		else:
			kit.box("metal", Vector3(size.x - 0.06, middle.y, face + side * 0.03), Vector3(0.025, size.y * 0.5, 0.025), Color(0.7, 0.7, 0.72))
	return kit.make_node("Look")
