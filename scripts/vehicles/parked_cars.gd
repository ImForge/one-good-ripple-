class_name ParkedCars
extends Interactable
## Every parked car in the neighborhood. People here share: the keys are inside, and
## anyone may borrow one.
##
## 600 real cars would be far too slow. So parked cars are only drawn, all at once,
## and the one you get into is swapped for a real Car at the same spot.

const LOOK_AGAIN := 6 ## Checks which car is nearest ten times a second.

## One parked car.
class Spot:
	var place: Transform3D
	var paint: Color
	var is_taxi: bool
	var type: String
	var drawn_by: Array[MultiMesh] = [] ## Up close, and from far away.
	var number: int
	var shape: CollisionShape3D

var spots: Array[Spot] = []

var _nearest: Spot
var _nearby := Nearby.new()
var _numbered: Array[Spot] = [] ## Every car there ever was. Taken ones have no shape.
var _wait := 0
var _box := BoxShape3D.new()


func make_solid() -> void:
	_box.size = Vector3(4.45, 1.3, 1.74)
	var body := StaticBody3D.new()
	body.name = "CarsBody"
	for spot in spots:
		_make_shape(spot)
		body.add_child(spot.shape)
		_nearby.add(_numbered.size(), spot.place.origin)
		_numbered.append(spot)
	add_child(body)


func _physics_process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0 or Engine.is_editor_hint():
		return
	_wait = LOOK_AGAIN
	var player := get_tree().get_first_node_in_group("player") as Player
	_nearest = find_nearest(player.global_position, 4.0) if player and not player.vehicle else null


func find_nearest(where: Vector3, farthest := INF) -> Spot:
	var best: Spot = null
	var best_distance := farthest
	var choices := spots
	if farthest < INF:
		choices = []
		for number in _nearby.find(where, farthest + 2.0):
			if _numbered[number].shape:
				choices.append(_numbered[number])
	for spot in choices:
		var distance := _get_door(spot).distance_to(where)
		if distance < best_distance:
			best_distance = distance
			best = spot
	return best


func get_near(where: Vector3, distance: float) -> Array[Spot]:
	var found: Array[Spot] = []
	for number in _nearby.find(where, distance):
		if _numbered[number].shape and _numbered[number].place.origin.distance_squared_to(where) < distance * distance:
			found.append(_numbered[number])
	return found


func get_focus() -> Vector3:
	return _get_door(_nearest) + Vector3.UP * 0.9 if _nearest else Vector3.INF


func get_prompt() -> String:
	return "Borrow this %s" % ("taxi" if _nearest.is_taxi else _nearest.type.replace("suv", "SUV"))


func can_use(player: Player) -> bool:
	return _nearest != null and player.fighter.carried == null


func use(player: Player) -> void:
	take(_nearest).enter(player)


## Swaps a parked car for a real one.
func take(spot: Spot) -> Car:
	return _make_real(spot, Car.new())


## Somebody drove into it. It turns into a real car, just in time to be pushed away. When you
## are far gone, it stands in its place again, as good as new.
func knock(spot: Spot) -> Car:
	var car := _make_real(spot, KnockedCar.new())
	Wrecks.of(self).add(car, _put_back.bind(spot))
	return car


func _put_back(spot: Spot) -> void:
	for drawing in spot.drawn_by:
		drawing.set_instance_transform(spot.number, spot.place)
	_make_shape(spot)
	get_node("CarsBody").add_child(spot.shape)
	spots.append(spot)


func _make_shape(spot: Spot) -> void:
	spot.shape = CollisionShape3D.new()
	spot.shape.shape = _box
	spot.shape.transform = spot.place.translated_local(Vector3.UP * 0.75)


func _make_real(spot: Spot, car: Car) -> Car:
	spots.erase(spot)
	if _nearest == spot:
		_nearest = null
	for drawing in spot.drawn_by:
		drawing.set_instance_transform(spot.number, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	spot.shape.queue_free()
	spot.shape = null
	car.setup(spot.paint, spot.type, spot.is_taxi)
	car.fuel = randf_range(0.35, 1.0)
	# Parked cars are drawn facing +X, and real ones face +Z.
	car.transform = spot.place * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.UP * 0.05)
	get_tree().current_scene.add_child(car) if get_tree().current_scene else add_child(car)
	car.reset_physics_interpolation()
	return car


## The driver's side is on the left. Either side of the car will do for getting in.
func _get_door(spot: Spot) -> Vector3:
	return spot.place * Vector3(-0.1, 0.0, -0.75)
