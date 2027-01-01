class_name TrainSeat
extends Seat
## A bench on the train. It takes you along, and only lets you off at the halt.

var train: MountainTrain


func _init() -> void:
	super()
	focus = Vector3(0.0, 0.3, 0.0)


func get_prompt() -> String:
	return "Stand up" if player else "Take a seat on the train"


func get_status() -> String:
	return "%s   Hold Space: watch the day go by" % DayTime.get_clock(self)


func get_leave_prompt() -> String:
	return "Get off" if train.is_waiting else "Ride on. You can get off at the halt"


func can_use(_who: Player) -> bool:
	return train.is_waiting and train.seats.all(func(seat: TrainSeat) -> bool: return seat.player == null)


func stand_up() -> void:
	if not train.is_waiting:
		return
	exit = global_transform.affine_inverse() * train.get_platform_spot(global_position)
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	if player:
		player.global_position = global_position
		player.get_model().rotation.y = global_rotation.y
