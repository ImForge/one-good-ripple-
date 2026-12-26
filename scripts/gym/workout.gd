class_name Workout
extends Node3D
## Moves someone's body through an exercise, for you and for everyone else in the gym.
##
## There are no recorded movements for this. We place the hands, feet and hips, and
## hands.gd bends the elbows and knees to match. Everything is measured from the spot
## where the person stands, looking toward -Z.

const NAMES := {
	"curl": "Biceps curls", "squat": "Squats", "bench": "Bench press",
	"pull_up": "Pull-ups", "run": "Treadmill", "punch": "Heavy bag",
}

var exercise := "curl"
var body: Node3D               ## The person or player.
var model: CharacterModel
## 0 is the start of a repetition, 1 the hard part. It goes up and down again.
var lift := 0.0
var tired := 0.0               ## Makes the arms shake a little near the end.
var run_speed := 2.4

var _left: Node3D
var _right: Node3D
var _bar: Node3D
var _dumbbells: Array[Node3D] = []
var _time := 0.0


func setup(what: String, bar: Node3D) -> void:
	exercise = what
	_bar = bar
	_left = Node3D.new()
	_right = Node3D.new()
	add_child(_left)
	add_child(_right)


func begin(new_body: Node3D, new_model: CharacterModel) -> void:
	body = new_body
	model = new_model
	model.show_move("pace_jog" if exercise == "run" else "idle")
	if exercise == "curl":
		for hand: String in ["Bip01 L Hand", "Bip01 R Hand"]:
			_dumbbells.append(model.give(HandThings.make("dumbbell"), hand))
	if exercise != "run":
		model.hands.hold("left_hand", _left, Vector3.ZERO)
		model.hands.hold("right_hand", _right, Vector3.ZERO)
	if exercise in ["squat", "bench"]:
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(side * 0.17, 0.10, 0.02) if exercise == "squat" else Vector3(side * 0.30, 0.10, -0.62)
			# People face +Z in their own skeleton, and knees go forward and a bit out.
			model.hands.hold("left_foot" if side < 0.0 else "right_foot", self, foot, 1.0, Vector3(-side * 0.35, 0.0, 1.0))
	pose(0.0)


func end() -> void:
	if is_instance_valid(model):
		model.hands.let_go()
		model.hands.bend = 0.0
		for dumbbell in _dumbbells:
			dumbbell.get_parent().queue_free()
	_dumbbells.clear()
	model = null
	body = null
	if _bar:
		_bar.transform = Transform3D(Basis.IDENTITY, _get_bar_rest())


func pose(delta: float) -> void:
	if model == null or not is_instance_valid(body):
		return
	_time += delta
	var shake := Vector3(sin(_time * 37.0), sin(_time * 43.0), 0.0) * 0.006 * tired * lift
	var place := Transform3D.IDENTITY
	match exercise:
		"curl":
			# The hand goes around the elbow on a quarter circle and a bit.
			var angle := lerpf(-1.45, 0.85, lift)
			for side: float in [-1.0, 1.0]:
				(_left if side < 0.0 else _right).position = Vector3(side * 0.25, 1.09 + sin(angle) * 0.26, -0.03 - cos(angle) * 0.26) + shake
			model.hands.bend = -0.05 * lift
		"squat":
			place.origin = Vector3(0.0, -0.40 * lift, 0.20 * lift)
			model.hands.bend = 0.10 + 0.50 * lift
			_bar.position = Vector3(0.0, 1.47 - 0.45 * lift, 0.09 + 0.02 * lift) + shake
			_grip(0.40)
		"bench":
			# On your back: the head points to +Z and the chest to the ceiling.
			place = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.58, -1.10))
			_bar.position = Vector3(0.0, lerpf(1.18, 0.82, lift), 0.24) + shake
			_grip(0.38)
		"pull_up":
			var sway := sin(_time * 1.7) * 0.02
			place.origin = Vector3(0.0, lerpf(0.33, 0.74, lift), sway) + shake
			_left.position = Vector3(-0.36, 2.27, -0.02)
			_right.position = Vector3(0.36, 2.27, -0.02)
			model.hands.bend = -0.12 * lift
		"run":
			place.origin = Vector3(0.0, 0.17, 0.0)
			var move := "pace_jog" if run_speed < 2.9 else "pace_run" if run_speed < 4.4 else "pace_sprint"
			model.show_move(move, run_speed / {"pace_jog": 1.93, "pace_run": 2.15, "pace_sprint": 2.8}[move])
		"punch":
			# lift below 0 is a left jab, above 0 a right cross.
			_left.position = Vector3(-0.13, 1.42, -0.30).lerp(Vector3(-0.04, 1.40, -0.62), maxf(-lift, 0.0))
			_right.position = Vector3(0.15, 1.38, -0.24).lerp(Vector3(0.05, 1.40, -0.64), maxf(lift, 0.0))
			place = Transform3D(Basis(Vector3.UP, lift * 0.45), Vector3(sin(_time * 3.1) * 0.03, 0.0, 0.0))
			model.hands.bend = 0.12
	# The node of a body never leans, but the model inside it can.
	model.global_transform = global_transform * place


func _grip(half_width: float) -> void:
	_left.position = _bar.position + Vector3.LEFT * half_width
	_right.position = _bar.position + Vector3.RIGHT * half_width


func _get_bar_rest() -> Vector3:
	return Vector3(0.0, 1.47, -0.22) if exercise == "squat" else Vector3(0.0, 1.10, 0.52)


func rest_bar() -> void:
	if _bar:
		_bar.position = _get_bar_rest()
