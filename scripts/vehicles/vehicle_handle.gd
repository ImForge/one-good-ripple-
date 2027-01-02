class_name VehicleHandle
extends Interactable
## The part of a car or helicopter you use with E, to get in and out.

var vehicle: Vehicle


func get_focus() -> Vector3:
	return vehicle.global_transform * (vehicle.seat + Vector3(signf(vehicle.seat.x) * 0.7, 0.9, 0.0))


func get_prompt() -> String:
	if vehicle.driver:
		return "Get off" if vehicle is Bike else "Get out"
	if vehicle is Bike and (vehicle as Bike).is_fallen:
		return "Pick up the %s" % vehicle.label
	return "%s the %s" % ["Ride" if vehicle is Bike else "Fly" if vehicle is Helicopter else "Drive", vehicle.label]


func can_use(player: Player) -> bool:
	if vehicle.driver:
		return vehicle.driver == player and vehicle.can_leave()
	return vehicle.visible and not vehicle.is_taken and player.fighter.carried == null


func use(player: Player) -> void:
	if vehicle is Bike and (vehicle as Bike).is_fallen:
		(vehicle as Bike).pick_up()
	elif vehicle.driver == null:
		vehicle.enter(player)
	else:
		vehicle.leave()
