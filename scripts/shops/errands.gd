class_name Errands
## Small paid jobs from shopkeepers: bring this order to someone nearby.

const ORDERS := {
	"deli": "a bag of groceries", "coffee": "four hot coffees", "pizza": "a hot pizza", "flowers": "a birthday bouquet",
	"books": "a wrapped novel", "clothes": "a repaired coat", "hardware": "a box of screws", "thrift": "an old lamp", "smokes": "a bag of snacks", "gas": "a car battery",
}


static func offer(keeper: Shopkeeper, player: Player, hud: Hud) -> void:
	var life := player.get_tree().get_first_node_in_group("street_life") as StreetLife
	if life.acts.any(func(act: Act) -> bool: return act.get_meta("act") == "errand" and not act.is_over()):
		keeper.person.say_silently("You already carry an order. Bring that one first!")
		return
	var spot := Vector3.INF
	for attempt in 60:
		spot = life.find_spot(player.global_position, 60.0, 190.0)
		if spot.is_finite() and life._has_room(spot, 1.0):
			break
	if not spot.is_finite():
		keeper.person.say_silently("Not right now. Ask me again later?")
		return
	var pay := snappedf(9.0 + spot.distance_to(player.global_position) * 0.09, 0.5)
	keeper.person.say_silently("Actually, yes! Someone ordered %s." % ORDERS[keeper.room.kind])
	hud.ask(["I'll bring it (%s, more if you're quick)" % Goods.write_price(pay), "Not today"] as Array[String], func(answer: int) -> void:
		if answer != 0 or not is_instance_valid(keeper):
			return
		var act := life.start("errand", spot)
		if act:
			act.take_order(pay, keeper.room.kind, ORDERS[keeper.room.kind])
			keeper.person.say_silently("You're a lifesaver. Thank you!"), keeper.person)
