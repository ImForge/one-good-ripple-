class_name CarAlarm
extends Node
## The sound of New York at night: somebody bumped a parked car. The horn beeps, all the turn
## signals blink, and after a while it gives up. Getting in turns it off.

const LASTS := 9.0
const BEEP := 0.42

var _car: Car
var _time := 0.0
var _is_on := false


static func start(car: Car) -> void:
	if car.has_node("CarAlarm"):
		return
	var alarm := CarAlarm.new()
	alarm.name = "CarAlarm"
	alarm._car = car
	car.add_child(alarm)


func _physics_process(delta: float) -> void:
	_time += delta
	if _time > LASTS or _car.driver:
		_show(false)
		queue_free()
		return
	var is_on := fmod(_time, BEEP * 2.0) < BEEP
	if is_on == _is_on:
		return
	_is_on = is_on
	_show(is_on)
	if is_on:
		Sounds.play("horn", _car, _car.global_position + Vector3.UP, -9.0, 55.0, 1.28)


func _show(is_on: bool) -> void:
	for lamp: Node3D in _car._signals:
		lamp.visible = is_on
