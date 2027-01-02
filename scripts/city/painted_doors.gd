class_name PaintedDoors
extends Interactable
## The doors that are only painted on a wall. You can knock on them, and hear where
## the closest door is that does open.
##
## There are thousands, so this is a single thing to use that moves to whichever
## painted door is next to you.

const CLOSE := 3.0
const SQUARE := 12.0
const ANSWERS: Array[String] = [
	"Nobody home.", "\"We have enough cookies, thank you!\"", "A dog barks. It sounds small.",
	"\"Wrong house, dear!\"", "Somebody turns the television down and waits for you to leave.",
]

var _spots := {}               ## Square of the map: the middle of each painted door, on the ground.
var _is_near := false
var _knocks := 0
var _wait := 0.0


func setup(city: Dictionary, shop_spots: Dictionary) -> void:
	focus = Vector3(0.0, 1.0, 0.0)
	for number in city.buildings.size():
		var building: Dictionary = city.buildings[number]
		var luck := roundi(building.seed * 255.0)
		if building.entrance or luck / 255.0 > 0.45:
			continue # Real doors, and shopfronts.
		for r in building.rings.size():
			var ring: Dictionary = building.rings[r]
			for i in ring.walls.size():
				if int(ring.walls[i]) == 2:
					_find_doors(ring, i, luck, shop_spots.get("%d %d %d" % [number, r, i], []))


## The same sum as in shaders/facade.gdshader.
func _find_doors(ring: Dictionary, i: int, luck: int, shop: Array) -> void:
	var from := Vector3(ring.points[i * 2], CityBuilder.CURB_HEIGHT, ring.points[i * 2 + 1])
	var to := Vector3(ring.points[i * 2 + 2], CityBuilder.CURB_HEIGHT, ring.points[i * 2 + 3])
	var columns := floori(from.distance_to(to) / CityBuilder.WINDOW_SPACING + 0.3)
	for k in columns:
		if k % 4 != luck % 3 or (not shop.is_empty() and k >= shop[0] and k < shop[0] + shop[1]):
			continue
		var spot := from.lerp(to, (k + 0.5) / columns)
		_spots.get_or_add(Vector2i(floori(spot.x / SQUARE), floori(spot.z / SQUARE)), []).append(spot)


## How many there are. For the test.
func get_all() -> Array:
	var all := []
	for square: Vector2i in _spots:
		all.append_array(_spots[square])
	return all


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.15
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	var here := player.global_position
	var square := Vector2i(floori(here.x / SQUARE), floori(here.z / SQUARE))
	var nearest := CLOSE
	_is_near = false
	for x in range(-1, 2):
		for z in range(-1, 2):
			for spot: Vector3 in _spots.get(square + Vector2i(x, z), []):
				if spot.distance_to(here) < nearest:
					nearest = spot.distance_to(here)
					global_position = spot
					_is_near = true


func can_use(player: Player) -> bool:
	return _is_near and not player.is_indoors


func get_prompt() -> String:
	return "Knock (only yellow doors open)"


func use(_player: Player) -> void:
	for i in 3:
		get_tree().create_timer(i * 0.17).timeout.connect(func() -> void: Sounds.play("hit_box", self, get_focus(), -9.0, 18.0))
	var words := ANSWERS[_knocks % ANSWERS.size()]
	_knocks += 1
	var finder := get_parent() as WayFinder
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if finder:
			finder.show_nearest()
		var hud := Hud.find(self)
		if hud:
			hud.announce("%s  The sign shows a door that opens." % words))
