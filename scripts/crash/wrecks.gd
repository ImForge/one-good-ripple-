class_name Wrecks
extends Node
## Remembers the cars you crashed into, and clears them away when you are far gone. Without
## it, a wild drive would leave the streets full of real cars, and the game would get slow.

const FAR := 120.0
const MOST := 14

var _cars: Array[Array] = []   ## [the car, what to do when it is gone]
var _wait := 1.0


## The one of this city. It is made when the first crash happens.
static func of(from: Node) -> Wrecks:
	var home := from.get_parent()
	while home.get_node_or_null("Player") == null and home.get_parent() and home.get_parent() != from.get_tree().root:
		home = home.get_parent()
	var found := home.get_node_or_null("Wrecks") as Wrecks
	if found == null:
		found = Wrecks.new()
		found.name = "Wrecks"
		home.add_child(found)
	return found


func add(car: Vehicle, then := Callable()) -> void:
	_cars.append([car, then])


func count() -> int:
	return _cars.size()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	for entry: Array in _cars.duplicate():
		if not is_instance_valid(entry[0]):
			_cars.erase(entry)
			continue
		var car: Vehicle = entry[0]
		if car.driver:
			_cars.erase(entry) # You took it, so it is yours to park.
			continue
		var limit := FAR if _cars.size() <= MOST else FAR * 0.45
		var is_in_view := get_viewport().get_camera_3d() and get_viewport().get_camera_3d().is_position_in_frustum(car.global_position)
		if car.global_position.distance_to(player.global_position) < limit or (is_in_view and limit < FAR):
			continue
		_cars.erase(entry)
		car.queue_free()
		if (entry[1] as Callable).is_valid():
			(entry[1] as Callable).call()
