extends Node
## Buys, sells, steals, pays back, fills up a car, delivers an order and wears a scarf.
##
##   godot --headless --fixed-fps 60 res://tests/shop_test.tscn

var _failures := 0
var _city: Node
var _player: Player
var _builder: CityBuilder
var _life: StreetLife


func _ready() -> void:
	_city = (load("res://scenes/city.tscn") as PackedScene).instantiate()
	add_child(_city)
	_player = _city.get_node("Player")
	_builder = _city.get_node("Neighborhood")
	_life = _city.get_node("StreetLife")
	_life.amounts = [0, 0, 0] as Array[int]
	(_city.get_node("Crowd") as Crowd).amounts = [0, 0, 0] as Array[int]
	await _wait(1.0)
	await _test_shops()
	await _test_buying()
	await _test_selling()
	await _test_gas()
	await _test_errand()
	await _test_pockets()
	await _test_borrowing()
	print("ALL PASSED" if _failures == 0 else "%d CHECK(S) FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_shops() -> void:
	var shops := get_tree().get_nodes_in_group(ShopRoom.GROUP)
	_check("there are many shops", shops.size() >= 20, shops.size())
	var kinds := {}
	var bad: Array[String] = []
	for shop: ShopRoom in shops:
		kinds[shop.kind] = kinds.get(shop.kind, 0) + 1
		_player.global_position = shop.get_door_spot() + Vector3.UP * 0.1
		_player.velocity = Vector3.ZERO
		await _wait(0.7)
		var on_street := _player.global_position.distance_to(shop.get_door_spot()) < 0.6
		var goods := {}
		for shelf: ShopShelf in shop.find_children("*", "ShopShelf", true, false):
			goods[shelf.item] = true
		if not on_street or shop.keeper == null or not is_instance_valid(shop.keeper.person) or goods.size() < shop.get_info().sells.size():
			bad.append("%s %s street %s goods %d of %d" % [shop.name, shop.kind, on_street, goods.size(), shop.get_info().sells.size()])
		# Walk in through the door, all the way to the counter.
		shop._door.set_open(true)
		await _wait(0.6)
		_player.get_node("CameraRig").yaw = shop.global_rotation.y
		Input.action_press("move_forward")
		await _wait((shop.depth - 1.0) / 2.0 + 0.6)
		Input.action_release("move_forward")
		if not shop.contains(_player.global_position) or not shop.keeper or _player.global_position.distance_to(shop.keeper.get_focus()) > 2.6:
			bad.append("%s %s: can't reach the counter %s" % [shop.name, shop.kind, shop.global_transform.affine_inverse() * _player.global_position])
	_check("every shop has a door, a keeper and full shelves", bad.is_empty(), "\n   ".join(bad))
	_check("of every kind", kinds.size() == Goods.SHOPS.size(), kinds)


func _find_shop(kind: String) -> ShopRoom:
	for shop: ShopRoom in get_tree().get_nodes_in_group(ShopRoom.GROUP):
		if shop.kind == kind:
			return shop
	return null


func _go_inside(kind: String) -> ShopRoom:
	var shop := _find_shop(kind)
	_player.global_position = shop.global_transform * Vector3(-0.2, 0.1, -shop.depth + 3.0)
	_player.reset_physics_interpolation()
	await _wait(1.0)
	return shop


func _test_buying() -> void:
	var shop: ShopRoom = await _go_inside("deli")
	_check("you are indoors", _player.is_indoors)
	var wallet := _player.wallet
	var before := wallet.cash
	var shelf: ShopShelf = shop.find_children("*", "ShopShelf", true, false).filter(func(s: ShopShelf) -> bool: return s.item == "sandwich")[0]
	var stock := shelf.stock
	shelf.use(_player)
	_check("one less on the shelf", shelf.stock == stock - 1)
	_check("you haven't paid yet", wallet.cash == before and shop.basket.size() == 1)
	shop.keeper.use(_player)
	_check("the cashier takes your money", is_equal_approx(wallet.cash, before - 8.5), wallet.cash)
	_check("and it is yours", wallet.has("sandwich"), wallet.items)
	_player.fighter.health = 40.0
	_player.pockets.use_item("sandwich")
	_check("eating heals", _player.fighter.health == 85.0 and not wallet.has("sandwich"), _player.fighter.health)
	wallet.cash = 1.0
	_check("no money, no coffee", not shop.keeper.buy(_player, "coffee") and wallet.cash == 1.0)
	# Leaving without paying.
	wallet.cash = 50.0
	_life.ripples = 2
	shelf.use(_player)
	_player.global_position = shop.get_door_spot() + Vector3.UP * 0.1
	await _wait(0.6)
	_check("they notice when you don't pay", _life.ripples == 1 and wallet.has("sandwich"), _life.ripples)
	_player.global_position = shop.global_transform * Vector3(-0.2, 0.1, -shop.depth + 3.0)
	await _wait(0.5)
	shop.keeper._settle_debt(_player, Shopkeeper._debts[shop.name])
	_check("you can make it right", is_equal_approx(wallet.cash, 41.5) and not Shopkeeper._debts.has(shop.name), wallet.cash)


func _test_selling() -> void:
	var finds := _city.get_node("Finds") as Finds
	_check("things lie around in the city", finds.places.size() == Finds.AMOUNT, finds.places.size())
	var find: Dictionary = finds.places[0]
	_player.global_position = find.spot + Vector3(0.5, 0.1, 0.0)
	await _wait(0.4)
	var had := _player.wallet.items.duplicate()
	if finds.can_use(_player):
		finds.use(_player)
	_check("you can pick them up", _player.wallet.items != had, _player.wallet.items)
	_player.wallet.add("old_coin")
	var shop: ShopRoom = await _go_inside("thrift")
	var before := _player.wallet.cash
	_check("the thrift shop buys them", shop.keeper.sell(_player, "old_coin") and _player.wallet.cash > before + 10.0, _player.wallet.cash - before)
	_check("the pizza shop doesn't", Goods.get_offer("pizza", "old_coin") == 0.0)


func _test_gas() -> void:
	for station in _builder.gas_stations:
		var car := Car.new()
		car.setup(Color.BLUE, "sedan")
		car.fuel = 0.2
		var pump := station.pumps[0]
		car.transform = station.global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0), pump.position + Vector3(0.0, 0.15, 2.1))
		_city.add_child(car)
		_player.global_position = pump.global_transform * Vector3(0.5, 0.05, 0.9)
		_player.wallet.cash = 100.0
		await _wait(1.0)
		_check("the car fits next to the pump", car.global_basis.y.y > 0.99 and pump.find_vehicle() == car, car.global_position)
		pump.use(_player)
		await _wait(8.0)
		_check("the tank fills", car.fuel > 0.5, car.fuel)
		_check("and you pay for it", is_equal_approx(_player.wallet.cash, 100.0 - pump.paid) and pump.paid > 10.0, pump.paid)
		await _wait(12.0)
		_check("it stops when full", car.fuel > 0.99 and not pump.is_filling(), car.fuel)
		# Drive out over the ramp.
		car.enter(_player)
		await _wait(1.8)
		car.global_transform = station.global_transform * Transform3D(Basis.IDENTITY, Vector3(station.width * 0.3, 0.1, station.depth / 2.0 - 4.0))
		await _wait(0.3)
		var from := car.global_position
		Input.action_press("move_forward")
		await _wait(3.0)
		Input.action_release("move_forward")
		_check("cars can drive in and out", car.global_position.distance_to(from) > 8.0 and car.global_position.y < 0.12, car.global_position.distance_to(from))
		Input.action_press("jump")
		await _wait(2.0)
		Input.action_release("jump")
		car.leave()
		await _wait(1.6)
		car.queue_free()


func _test_errand() -> void:
	_player.wallet.cash = 5.0
	var spot := _life.find_spot(_player.global_position, 10.0, 60.0)
	var act: Act = _life.start("errand", spot)
	act.take_order(10.0, "deli", "a bag of groceries")
	_check("the screen shows the way", act.get_goal().spot.distance_to(spot) < 0.5)
	_player.global_position = spot + Vector3(1.0, 0.1, 0.0)
	await _wait(0.5)
	act.use(act.actors[0], _player)
	_check("a delivery pays, with a tip", _player.wallet.cash == 19.0, _player.wallet.cash)
	_check("and it is over", act.get_goal().is_empty())


func _test_pockets() -> void:
	for item: String in ["scarf", "sunglasses", "backpack", "headphones", "umbrella"]:
		_player.wallet.add(item)
		_player.pockets.use_item(item)
	_check("you can wear things", _player.pockets.worn.size() == 5)
	_player.pockets.wear("scarf")
	_check("and take them off", not _player.pockets.is_wearing("scarf"))
	_player.pockets.open()
	_check("the list opens", Hud.find(self).panel.visible)
	_player.pockets.open()
	_check("and closes", not Hud.find(self).panel.visible)


func _test_borrowing() -> void:
	var traffic: Traffic = _city.get_node("Traffic")
	var car: TrafficCar = null
	for i in 200:
		var lane: Traffic.Lane = traffic.lanes.pick_random()
		if lane.length > 40.0:
			car = traffic.add(lane, 20.0)
			if car:
				break
	car.speed = 0.0
	car.limit = 0.0
	_player.global_position = car.global_transform * Vector3(1.6, 0.2, 0.0)
	await _wait(0.3)
	var handle: TrafficHandle = car.find_children("*", "TrafficHandle", true, false)[0]
	_check("you can ask a driver", handle.can_use(_player))
	for i in 2:
		if _player.vehicle == null:
			handle.use(_player)
	await _wait(1.8)
	_check("and drive away", _player.vehicle != null and _player.vehicle.is_driven())
	Input.action_press("move_forward")
	await _wait(1.5)
	Input.action_release("move_forward")
	_check("in a car that works", _player.vehicle.get_forward_speed() > 2.0, _player.vehicle.get_forward_speed())


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


func _check(what: String, passed: bool, value: Variant = "") -> void:
	print("%s  %s  (%s)" % ["ok   " if passed else "FAIL ", what, value])
	if not passed:
		_failures += 1
