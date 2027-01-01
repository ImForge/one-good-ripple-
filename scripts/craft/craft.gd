class_name Craft
extends Node3D
## Brings the graphics techniques of the mountain drive to the whole city. Every one of
## them only works around you, because the city is big and phones are small.
## scripts/craft/README.md explains them one by one.

var shade := ContactShade.new()
var iron := Ironwork.new()
var air := CityAir.new()
var smoke := CitySmoke.new()

var _player: Player
var _seasons: Seasons
var _lawns: Lawns
var _wait := 0.0


func _ready() -> void:
	# Nothing here moves in steps with the physics, so nothing has to be smoothed.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player = get_parent().get_node("Player")
	_seasons = get_parent().get_node_or_null("Seasons")
	_lawns = (get_parent().get_node("Neighborhood/StreetDetails") as StreetDetails).lawns
	for part: Array in [["ContactShade", shade], ["Ironwork", iron], ["CityAir", air], ["CitySmoke", smoke]]:
		part[1].name = part[0]
		add_child(part[1])


func _process(delta: float) -> void:
	_lawns.follow(_player.global_position, delta)


## Cars leave tracks in the snow too, one under every wheel.
func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _seasons == null or _seasons.cover < 0.1:
		return
	_wait = 0.06
	for vehicle: Vehicle in get_tree().get_nodes_in_group(Vehicle.GROUP):
		if vehicle.linear_velocity.length_squared() > 0.5 and vehicle.global_position.distance_squared_to(_player.global_position) < 900.0:
			for wheel: Vector3 in [Vector3(0.8, 0, 1.4), Vector3(-0.8, 0, 1.4), Vector3(0.8, 0, -1.4), Vector3(-0.8, 0, -1.4)]:
				Lawns.press(vehicle.global_transform * wheel, 0.24, 1.0)
