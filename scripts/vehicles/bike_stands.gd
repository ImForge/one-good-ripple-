class_name BikeStands
extends Node3D
## Puts motorcycles along the curb and shared bicycles at their racks.

const BICYCLES := Color(0.08, 0.42, 0.45)
const PAINTS: Array[Color] = [
	Color(0.55, 0.05, 0.05), Color(0.05, 0.05, 0.06), Color(0.10, 0.18, 0.38), Color(0.75, 0.45, 0.08), Color(0.10, 0.26, 0.16),
]
const RACK_SIZE := 3
const SHOW_DISTANCE := 90.0
const HIDE_DISTANCE := 130.0

var bikes: Array[Bike] = []

var _waiting: Array[Dictionary] = [] ## Bikes nobody is near enough to see.
var _wait := 0.0
var _spot_of := {}             ## bike: where it came from.
var _check := 0


func _init(motorcycles: Array, racks: Array) -> void:
	name = "BikeStands"
	for i in range(0, motorcycles.size(), 3):
		var place := Transform3D(Basis(Vector3.UP, motorcycles[i + 2] + 0.35), Vector3(motorcycles[i], 0.0, motorcycles[i + 1]))
		_waiting.append({type = "motorcycle", paint = PAINTS[(i / 3) % PAINTS.size()], place = place})
	for i in range(0, racks.size(), 3):
		var rack := Transform3D(Basis(Vector3.UP, racks[i + 2]), Vector3(racks[i], CityBuilder.CURB_HEIGHT, racks[i + 1]))
		for k in RACK_SIZE:
			var place := rack.translated_local(Vector3((k - 1) * 0.85 + 0.22, 0.0, -0.25)).rotated_local(Vector3.UP, 0.12)
			_waiting.append({type = "bicycle", paint = BICYCLES, place = place})


## Three steel hoops you lock a bicycle to.
static func make_rack() -> ArrayMesh:
	var kit := MeshKit.new()
	for k in RACK_SIZE:
		var x := (k - 1) * 0.85
		var last := Vector3(x, 0.0, -0.40)
		for i in range(0, 9):
			var a := PI * i / 8.0
			var next := Vector3(x, 0.55 + sin(a) * 0.28, -cos(a) * 0.40)
			kit.bar("metal", last, next, 0.025, 0.025, 8, Color(0.45, 0.47, 0.50), false)
			last = next
		kit.bar("metal", last, Vector3(x, 0.0, 0.40), 0.025, 0.025, 8, Color(0.45, 0.47, 0.50), false)
		for z: float in [-0.40, 0.40]:
			kit.bar("metal", Vector3(x, 0.0, z), Vector3(x, 0.012, z), 0.06, 0.06, 10, Color(0.38, 0.40, 0.42))
	return kit.make_mesh()


## Real bikes are only made when you come close, a few at a time.
func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.1
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	_put_back(player.global_position)
	for spot in _waiting:
		if (spot.place as Transform3D).origin.distance_to(player.global_position) < SHOW_DISTANCE:
			_waiting.erase(spot)
			var bike := Bike.new()
			bike.setup(spot.type, spot.paint)
			bike.transform = spot.place
			add_child(bike)
			bikes.append(bike)
			_spot_of[bike] = spot
			return


## Looks at one bike each time. If it is far behind you and nobody has touched it, it
## goes back on the list, so a long walk doesn't leave a thousand bikes behind.
func _put_back(here: Vector3) -> void:
	if bikes.is_empty():
		return
	_check = (_check + 1) % bikes.size()
	var bike: Variant = bikes[_check] # Untyped, because it may be gone already.
	if not is_instance_valid(bike):
		bikes.remove_at(_check)
		_spot_of.erase(bike)
		return
	var spot: Dictionary = _spot_of[bike]
	var home: Vector3 = (spot.place as Transform3D).origin
	if bike.driver or bike.global_position.distance_to(here) < HIDE_DISTANCE or bike.global_position.distance_to(home) > 1.0:
		return
	bikes.remove_at(_check)
	_spot_of.erase(bike)
	_waiting.append(spot)
	bike.queue_free()
