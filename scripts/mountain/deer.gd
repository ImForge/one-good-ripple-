class_name Deer
extends Node3D
## A deer that looks for grass under the snow. Come too close and it runs, with the
## others, and comes back when you are gone.

const AFRAID := 17.0
const RUNS := 9.5
const CALM := 45.0             ## It comes back once you are this far from its place.

var has_antlers := false
var is_running := false

var _map: LandMap
var _player: Node3D
var _home := Vector2.ZERO
var _goal := Vector2.ZERO
var _speed := 0.0
var _step := 0.0
var _pause := 0.0
var _legs: Array[Node3D] = []
var _neck := Node3D.new()
var _nod := 0.0

static var _parts := {}


func live_at(map: LandMap, place: Vector2, player: Node3D) -> void:
	_map = map
	_player = player
	_home = place
	_goal = place
	_pause = randf_range(1.0, 7.0)
	rotation.y = randf() * TAU
	position = Vector3(place.x, map.get_height(place.x, place.y), place.y)
	_build()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	var here := Vector2(position.x, position.z)
	var you := Vector2(_player.global_position.x, _player.global_position.z)
	var away := here.distance_to(you)
	if away > 260.0:
		return # Nobody can see it.
	if away < AFRAID and not is_running:
		is_running = true
		# Away from you, but each one a little differently.
		_goal = here + (here - you).normalized().rotated(randf_range(-0.5, 0.5)) * 50.0
	var left := _goal - here
	if left.length() < 1.0:
		is_running = is_running and away < AFRAID * 1.5
		_pause -= delta
		if _pause <= 0.0:
			_pause = randf_range(4.0, 12.0)
			if _home.distance_to(you) > CALM or here.distance_to(_home) < 12.0:
				_goal = _home + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 6.0)
	var wanted := 0.0 if left.length() < 1.0 else RUNS if is_running else 1.1
	_speed = move_toward(_speed, wanted, delta * 9.0)
	if _speed > 0.05 and left.length() > 0.1:
		var way := left.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.y), 5.0 * delta)
		here += way * _speed * delta
		_step += delta * (_speed * 1.1 + 2.0)
	# In a gallop both front legs swing together, and in a walk they take turns.
	var swing := clampf(_speed * 0.14, 0.0, 0.85)
	for i in 4:
		var turn := (0.0 if i < 2 else PI * 0.85) + (i % 2) * (0.35 if is_running else PI)
		_legs[i].rotation.x = sin(_step * 1.9 + turn) * swing
	var hop := absf(sin(_step * 0.95)) * 0.42 if is_running and _speed > 4.0 else 0.0
	position = Vector3(here.x, _map.get_height(here.x, here.y) + hop - 0.08, here.y)
	# Head down while it eats, and up as soon as it sees you.
	_nod = lerpf(_nod, 1.0 if _speed < 0.1 and away > AFRAID * 1.7 and _pause > 2.0 else 0.0, 2.5 * delta)
	_neck.rotation.x = -_nod * 1.75


func _build() -> void:
	if _parts.is_empty():
		_make_parts()
	var body := MeshInstance3D.new()
	body.mesh = _parts.body
	add_child(body)
	_neck.position = Vector3(0, 1.16, -0.50)
	var head := MeshInstance3D.new()
	head.mesh = _parts.head
	_neck.add_child(head)
	if has_antlers:
		var antlers := MeshInstance3D.new()
		antlers.mesh = _parts.antlers
		_neck.add_child(antlers)
	add_child(_neck)
	for i in 4:
		var leg := MeshInstance3D.new()
		leg.mesh = _parts.leg
		leg.position = Vector3(-0.13 if i % 2 else 0.13, 0.92, -0.42 if i < 2 else 0.48)
		add_child(leg)
		_legs.append(leg)
	for node: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		node.visibility_range_end = 240.0


static func _make_parts() -> void:
	var fur := Color(0.43, 0.29, 0.18)
	var kit := MeshKit.new()
	# Each ring: where along the back, and how wide and tall the body is there.
	kit.skin("plain", [[Vector3(0, 1.10, -0.66), 0.05, 0.08], [Vector3(0, 1.07, -0.56), 0.16, 0.22], [Vector3(0, 1.02, -0.30), 0.21, 0.27],
		[Vector3(0, 1.03, 0.10), 0.20, 0.24], [Vector3(0, 1.06, 0.45), 0.20, 0.24], [Vector3(0, 1.08, 0.66), 0.13, 0.17], [Vector3(0, 1.10, 0.74), 0.03, 0.05]], 12, fur)
	kit.box("plain", Vector3(0, 1.10, 0.76), Vector3(0.09, 0.17, 0.05), Color(0.90, 0.87, 0.80), Basis(Vector3.RIGHT, 0.3))
	_parts.body = kit.make_mesh()
	kit = MeshKit.new()
	kit.bar("plain", Vector3(0, -0.10, 0.10), Vector3(0, 0.52, -0.26), 0.150, 0.075, 10, fur)
	kit.bar("plain", Vector3(0, 0.55, -0.18), Vector3(0, 0.46, -0.46), 0.088, 0.045, 9, fur.lightened(0.05))
	kit.bar("plain", Vector3(0, 0.462, -0.455), Vector3(0, 0.455, -0.485), 0.040, 0.030, 8, Color(0.05, 0.04, 0.04))
	for side: float in [-1.0, 1.0]:
		kit.bar("plain", Vector3(side * 0.06, 0.60, -0.17), Vector3(side * 0.20, 0.70, -0.13), 0.035, 0.006, 6, fur.darkened(0.15))
		kit.bar("plain", Vector3(side * 0.066, 0.55, -0.28), Vector3(side * 0.080, 0.552, -0.285), 0.016, 0.012, 6, Color(0.02, 0.02, 0.02))
	_parts.head = kit.make_mesh()
	kit = MeshKit.new()
	for side: float in [-1.0, 1.0]:
		var bone := Color(0.72, 0.62, 0.48)
		var root := Vector3(side * 0.04, 0.61, -0.19)
		var bend := Vector3(side * 0.24, 0.86, -0.06)
		var tip := Vector3(side * 0.30, 1.16, -0.22)
		kit.bar("plain", root, bend, 0.018, 0.015, 6, bone)
		kit.bar("plain", bend, tip, 0.015, 0.005, 6, bone)
		kit.bar("plain", root.lerp(bend, 0.5), root.lerp(bend, 0.5) + Vector3(side * 0.02, 0.17, -0.12), 0.012, 0.004, 5, bone)
		kit.bar("plain", bend.lerp(tip, 0.4), bend.lerp(tip, 0.4) + Vector3(side * 0.14, 0.15, 0.03), 0.011, 0.004, 5, bone)
	_parts.antlers = kit.make_mesh()
	kit = MeshKit.new()
	kit.bar("plain", Vector3(0, 0.06, 0), Vector3(0, -0.42, 0.03), 0.085, 0.036, 8, fur)
	kit.bar("plain", Vector3(0, -0.42, 0.03), Vector3(0, -0.84, 0.0), 0.034, 0.022, 7, fur.darkened(0.25))
	kit.bar("plain", Vector3(0, -0.84, 0.0), Vector3(0, -0.92, -0.02), 0.030, 0.034, 7, Color(0.08, 0.06, 0.05))
	_parts.leg = kit.make_mesh()
