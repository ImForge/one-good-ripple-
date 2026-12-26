class_name Baller
extends RefCounted
## One player in a game of basketball: somebody from the neighborhood, or you.

const TOP_SPEED := 4.9

var team := 0
var person: Person             ## Null when it is you.
var you: Player
var mark: Baller               ## Who they guard.
var goal := Vector3.ZERO       ## Where they want to be, on the court.
var speed := 0.0
var skill := randf_range(0.40, 0.62)
var hurry := 1.0
var next_idea := 0.0
var velocity := Vector3.ZERO

var _busy := 0.0               ## Seconds left of a shot, pass or cheer.
var _facing := 0.0
var _band: Node3D


func get_spot() -> Vector3:
	return you.global_position if you else person.global_position


func get_model() -> CharacterModel:
	return you.get_model() if you else person.get_model()


func get_velocity() -> Vector3:
	return you.velocity if you else velocity


func is_busy() -> bool:
	return _busy > 0.0


func is_alive() -> bool:
	return is_instance_valid(you) if you else is_instance_valid(person) and person.state == Person.State.TRAINING


## The colored headband shows who plays with whom.
func put_on_band(color: Color) -> void:
	var kit := MeshKit.new()
	for i in 16:
		var a := TAU * i / 16.0
		var b := TAU * (i + 1) / 16.0
		var radius := Vector2(0.102, 0.083)
		var from := Vector3(0.0, sin(a) * radius.x + 0.012, cos(a) * radius.y)
		var to := Vector3(0.0, sin(b) * radius.x + 0.012, cos(b) * radius.y)
		var up := Vector3(0.034, 0.0, 0.0)
		kit.corners("cloth", from, to, to + up, from + up, color)
		kit.corners("cloth", from + up, to + up, to, from, color)
	_band = kit.make_node("Band")
	_band.position = Vector3(0.158, -0.006, 0.0)
	get_model().give(_band, "Bip01 Head")


func take_off_band() -> void:
	if is_instance_valid(_band):
		_band.get_parent().queue_free()


## Does one thing, and stands still for it.
func do(move: String, move_speed: float, look_at: Vector3) -> void:
	var model := get_model()
	model.do(move, move_speed, 0.12)
	_busy = model.get_length(move) / move_speed * 0.72
	var way := look_at - get_spot()
	_facing = atan2(-way.x, -way.z)
	if you:
		model.rotation.y = _facing


func cheer(move: String, seconds: float) -> void:
	if you == null:
		_busy = seconds
		get_model().show_move(move)


## Runs to the goal. "look_at" is what they keep their eyes on when going slowly.
func move(delta: float, has_ball: bool, look_at: Vector3, others: Array[Baller]) -> void:
	_busy -= delta
	if you or _busy > 0.0:
		speed = 0.0
		velocity = Vector3.ZERO
		if person:
			_turn(delta)
		return
	var offset := goal - person.global_position
	offset.y = 0.0
	var wanted := offset.limit_length(1.0) * TOP_SPEED * hurry if offset.length() > 0.2 else Vector3.ZERO
	for other in others:
		var gap := person.global_position - other.get_spot()
		gap.y = 0.0
		if other != self and gap.length() < 0.75:
			wanted += gap.normalized() * (0.75 - gap.length()) * 9.0
	velocity = velocity.move_toward(wanted, 13.0 * delta)
	speed = velocity.length()
	person.position += velocity * delta
	var model := person.get_model()
	if speed > 1.9 or (has_ball and speed > 0.6):
		_facing = atan2(-velocity.x, -velocity.z)
	else:
		var way := look_at - person.global_position
		_facing = atan2(-way.x, -way.z)
	_turn(delta)
	if has_ball:
		model.show_move("pace_dribble" if speed > 0.5 else "dribble", clampf(speed / 1.9, 0.7, 2.0) if speed > 0.5 else 1.0)
	elif speed < 1.9:
		model.show_move("defend", 0.6 + speed * 0.4)
	else:
		model.animate(speed, true, delta)


func _turn(delta: float) -> void:
	var model := person.get_model()
	model.rotation.y = lerp_angle(model.rotation.y, _facing, 1.0 - exp(-10.0 * delta))
