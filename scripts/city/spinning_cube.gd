class_name SpinningCube
extends Interactable
## The black steel cube that balances on one corner on Astor Place. New Yorkers know
## its secret: push it, and it turns.

const SIDE := 2.44             ## Meters. Eight feet, like the real one.
const BASE := 0.30
const REACH_OUT := 1.25        ## How far from the middle your hands touch it.
const PUSH := 0.75             ## Radians per second for every push.
const FASTEST := 2.0
const FRICTION := 0.16

var spin := 0.0

var _cube := AnimatableBody3D.new()
var _player: Player


func _ready() -> void:
	super()
	var steel := Color(0.055, 0.055, 0.06)
	var foot := MeshKit.new()
	foot.bar("painted_metal", Vector3.ZERO, Vector3.UP * BASE, 0.55, 0.45, 20, steel)
	foot.bar("painted_metal", Vector3.UP * BASE, Vector3.UP * (BASE + 0.45), 0.13, 0.13, 12, steel)
	add_child(foot.make_node("Foot"))
	# Stood on a corner: the line from that corner to the opposite one points up.
	var tilt := Basis(Quaternion(Vector3.ONE.normalized(), Vector3.UP))
	var kit := MeshKit.new()
	kit.box("car_dark", Vector3.ZERO, Vector3.ONE * SIDE, steel, tilt)
	# Every face has a few shallow plates.
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out: Vector3 = tilt[axis] * side
			var across: Vector3 = tilt[(axis + 1) % 3]
			var up: Vector3 = tilt[(axis + 2) % 3]
			var middle := out * SIDE / 2.0
			for plate: Array in [[-0.55, -0.45, 0.8, 1.0], [0.5, 0.55, 1.0, 0.75], [0.62, -0.6, 0.65, 0.65]]:
				var size := Vector3.ZERO
				size[axis] = 0.06
				size[(axis + 1) % 3] = plate[2]
				size[(axis + 2) % 3] = plate[3]
				kit.box("car_dark", middle + across * plate[0] + up * plate[1], size, steel, tilt)
	_cube.position.y = BASE + SIDE * sqrt(3.0) / 2.0
	_cube.add_child(kit.make_node("Look"))
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * SIDE
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.basis = tilt
	_cube.add_child(collision)
	add_child(_cube)


func _physics_process(delta: float) -> void:
	if spin == 0.0:
		return
	_cube.rotate_y(spin * delta)
	spin = move_toward(spin, 0.0, FRICTION * delta)


func get_focus() -> Vector3:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
	if _player == null:
		return Vector3.INF
	var way := _player.global_position - global_position
	way.y = 0.0
	return global_position + way.limit_length(REACH_OUT) + Vector3.UP * 1.3


func get_prompt() -> String:
	return "Push the cube" if spin == 0.0 else "Push it again"


func can_use(player: Player) -> bool:
	return player.vehicle == null and player.fighter.carried == null and spin < FASTEST - 0.2


func use(player: Player) -> void:
	spin = minf(spin + PUSH, FASTEST)
	player.get_model().hands.reach_once("right_hand", get_focus())
	Sounds.play("door_close", self, get_focus(), -6.0, 22.0, 0.45)
