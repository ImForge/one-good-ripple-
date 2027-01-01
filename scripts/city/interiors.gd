class_name Interiors
extends Node
## Decides which buildings have their insides loaded, a few times a second.

const LOAD_DISTANCE := 12.0
const UNLOAD_DISTANCE := 20.0
## At most this many at once. The nearest ones win.
const LIMIT := 3

var buildings: Array[EnterableBuilding] = []
var _wait := 0.0


func _ready() -> void:
	buildings = (get_parent().get_node("Neighborhood") as CityBuilder).enterable


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.2
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	var here := player.global_position
	# Most buildings are far away, so leave those out before measuring precisely.
	var nearest: Array[EnterableBuilding] = []
	for building in buildings:
		var reach := UNLOAD_DISTANCE + (building.width + building.depth) / 2.0
		if absf(building.position.x - here.x) < reach and absf(building.position.z - here.z) < reach:
			nearest.append(building)
		else:
			building.unload_interior()
	player.is_indoors = nearest.any(func(building: EnterableBuilding) -> bool: return building.contains(here)) \
		or get_tree().get_nodes_in_group(ShopRoom.GROUP).any(func(shop: ShopRoom) -> bool: return shop.contains(here))
	nearest.sort_custom(func(a: EnterableBuilding, b: EnterableBuilding) -> bool:
		return a.distance_to(here) < b.distance_to(here))
	var has_built := false
	for i in nearest.size():
		var distance: float = nearest[i].distance_to(here)
		if i < LIMIT and distance < LOAD_DISTANCE:
			nearest[i].load_interior()
			# One floor at a time in the whole street, and the nearest building first.
			if not has_built:
				has_built = nearest[i].update_floors(here.y)
		elif distance > UNLOAD_DISTANCE or i >= LIMIT:
			nearest[i].unload_interior()
