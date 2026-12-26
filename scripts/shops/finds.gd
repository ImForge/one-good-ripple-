class_name Finds
extends Interactable
## Things people lost: a coin next to a bench, a bag of cans by a bin. You can pick
## them up and sell them. New ones turn up after a while, somewhere else.

const AMOUNT := 34
const COMES_BACK := 240.0
const CHANCES := {"cans": 12, "comic": 4, "brass_key": 4, "old_coin": 4, "toy_car": 3, "record": 2, "umbrella": 2, "pocket_watch": 1, "camera": 1}

var places: Array[Dictionary] = [] ## {item, spot, node}

var _spots := PackedVector3Array()
var _nearest := -1
var _wait := 0.0
var _returns: Array[float] = []


func _ready() -> void:
	super()
	var city: Dictionary = (get_parent().get_node("Neighborhood") as CityBuilder).city
	for list: Array in [city.benches, city.bins]:
		for i in range(0, list.size(), 3):
			var side := Vector3(0.62 if list == city.bins else 1.15, 0, 0.35).rotated(Vector3.UP, list[i + 2])
			_spots.append(Vector3(list[i], CityBuilder.CURB_HEIGHT, list[i + 1]) + side)
	for i in AMOUNT:
		_add()


func _add() -> void:
	var total := 0
	for item: String in CHANCES:
		total += CHANCES[item]
	var pick := randi() % total
	for item: String in CHANCES:
		pick -= CHANCES[item]
		if pick < 0:
			add_find(item, _spots[randi() % _spots.size()])
			return


func add_find(item: String, spot: Vector3) -> void:
	var node := ShopFittings.make_item(item)
	node.visibility_range_end = 45.0
	node.position = spot
	node.rotation.y = randf() * TAU
	if Goods.ALL[item].look in ["record", "book"]: # These lie flat.
		node.rotation.x = -PI / 2.0
		node.position.y += 0.02
	elif item == "umbrella":
		node.rotation.x = PI / 2.0 - 0.05
		node.position.y += 0.03
	add_child(node)
	places.append({item = item, spot = spot, node = node})


func _physics_process(delta: float) -> void:
	for i in range(_returns.size() - 1, -1, -1):
		_returns[i] -= delta
		if _returns[i] <= 0.0:
			_returns.remove_at(i)
			_add()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.15
	_nearest = -1
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.vehicle:
		return
	var best := 2.2
	for i in places.size():
		var distance := (places[i].spot as Vector3).distance_to(player.global_position)
		if distance < best:
			best = distance
			_nearest = i


func get_focus() -> Vector3:
	return places[_nearest].spot + Vector3.UP * 0.35 if _nearest >= 0 else Vector3.INF


func get_prompt() -> String:
	return "Pick up   %s" % Goods.ALL[places[_nearest].item].name if _nearest >= 0 else ""


func can_use(player: Player) -> bool:
	return _nearest >= 0 and player.fighter.carried == null


func use(player: Player) -> void:
	var find: Dictionary = places[_nearest]
	places.remove_at(_nearest)
	_nearest = -1
	(find.node as Node3D).queue_free()
	player.wallet.add(find.item)
	player.get_model().hands.reach_once("right_hand", find.spot)
	Sounds.play("coins" if Goods.ALL[find.item].look == "coin" else "shelf", self, find.spot, -6.0, 10.0)
	Hud.find(self).announce("%s. The thrift shop would pay %s." % [Goods.ALL[find.item].name, Goods.write_price(Goods.get_offer("thrift", find.item))])
	_returns.append(COMES_BACK * randf_range(0.7, 1.4))
