class_name Seat
extends Station
## A place to sit down: E sits, and E or walking stands up again.
## The node is the ground under the seat, and you look toward -Z.

signal sat_down
signal stood_up

const MOVES: Array[String] = ["sit", "sit_look", "sit", "sit_think"]

## Where you stand after getting up.
var exit := Vector3(0.0, 0.05, -0.65)
var is_open := true            ## Someone may say "not now".

var _time_left := 0.0


func _init() -> void:
	focus = Vector3(0.0, 0.6, 0.0)


func get_prompt() -> String:
	return "Stand up" if player else "Sit down"


func get_leave_prompt() -> String:
	return "Stand up"


func get_status() -> String:
	var day := DayTime.find(self)
	return "%s   Hold Space: watch the day go by" % DayTime.get_clock(self) if day else ""


func can_use(_who: Player) -> bool:
	return is_open


func use(who: Player) -> void:
	if player:
		stand_up()
		return
	player = who
	who.use_station(self)
	who.global_position = global_position
	who.get_model().rotation.y = global_rotation.y
	who.reset_physics_interpolation()
	_time_left = 0.0
	sat_down.emit()


func stand_up() -> void:
	var who := player
	player = null
	var day := DayTime.find(self)
	if day:
		day.hurry = false
	who.leave_station(global_transform * exit, global_rotation.y)
	stood_up.emit()


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var day := DayTime.find(self)
	if day:
		day.hurry = Input.is_action_pressed("jump")
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = randf_range(6.0, 12.0)
		player.get_model().show_move(MOVES.pick_random())
	for key: String in ["move_forward", "move_back", "move_left", "move_right"]:
		if Input.is_action_just_pressed(key):
			stand_up()
			return
