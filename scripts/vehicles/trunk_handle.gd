class_name TrunkHandle
extends Interactable
## Opens the trunk of a car with E. When something useful lies inside, you can take it.
## It works on parked cars too: the one you open becomes a real car at the same spot.

const TOO_FAR := 7.0

## The car it belongs to, or null for the one that serves all parked cars.
var car: Car

var _spot: ParkedCars.Spot
var _wait := 0.0


## Where you stand to open it: behind the car, or in front of a supercar. Measured on the
## car's drawing, whose front is +X.
static func get_place(type: String) -> Vector3:
	var shape := CarShape.new(null, type, Color.WHITE)
	return Vector3(shape.front + 0.05, 0.75, 0.0) if shape.type.lid == "frunk" else Vector3(shape.back - 0.05, 0.85, 0.0)


func get_focus() -> Vector3:
	if car:
		# Vehicles go toward +Z, and drawings toward +X.
		return car.global_transform * (Basis(Vector3.UP, -PI / 2.0) * get_place(car.type))
	return _spot.place * get_place(_spot.type) if _spot else Vector3.INF


func get_prompt() -> String:
	if car and car.is_trunk_open():
		return "Look in the trunk" if not car.trunk.items.is_empty() else "Close the trunk"
	return "Open the tailgate" if (car.type if car else _spot.type) == "pickup" else "Open the trunk"


func can_use(player: Player) -> bool:
	if player.vehicle or player.fighter.carried:
		return false
	if car:
		return car.has_trunk() and car.driver == null and car.linear_velocity.length() < 0.5
	return _spot != null and _spot.shape != null


func use(player: Player) -> void:
	if car == null:
		var parked := get_parent() as ParkedCars
		var taken := parked.take(_spot)
		_spot = null
		taken.open_trunk(true)
		return
	if not car.is_trunk_open():
		car.open_trunk(true)
		return
	var hud := Hud.find(self)
	if car.trunk.items.is_empty() or hud == null:
		car.open_trunk(false)
		return
	var choices: Array[String] = []
	for found in car.trunk.items:
		choices.append("Take the %s" % (Goods.ALL[found.item].name as String).to_lower())
	choices.append("Close the trunk")
	hud.ask(choices, func(answer: int) -> void:
		if answer >= car.trunk.items.size():
			car.open_trunk(false)
			return
		var item: String = car.trunk.items[answer].item
		car.trunk.take(answer, player)
		hud.announce("%s. It's in your pockets now." % Goods.ALL[item].name), self)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.15
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	if car:
		# Nobody leaves it open forever.
		if car.is_trunk_open() and (car.driver or player.global_position.distance_to(car.global_position) > TOO_FAR * 3.0):
			car.open_trunk(false)
		return
	_spot = null
	if player.vehicle:
		return
	var best := 2.0
	for spot in (get_parent() as ParkedCars).get_near(player.global_position, 5.0):
		var away := (spot.place * get_place(spot.type)).distance_to(player.global_position + Vector3.UP)
		if away < best:
			best = away
			_spot = spot
