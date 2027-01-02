class_name Pockets
extends Node
## What you carry: I opens the list, and a number eats, wears or uses something.

var worn := {}                 ## item: the node on your body.

@onready var _player: Player = get_parent()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_I:
		open()


func open() -> void:
	var hud := Hud.find(self)
	if hud == null:
		return
	if hud.panel.visible:
		hud.panel.close()
		return
	var lines: Array[Array] = []
	for item: String in _player.wallet.items:
		var count: int = _player.wallet.items[item]
		lines.append([item, "%s%s" % [Goods.ALL[item].name, "  x%d" % count if count > 1 else ""], _get_word(item)])
	if lines.is_empty():
		hud.announce("Your pockets are empty.")
		return
	hud.panel.open("POCKETS   %s" % Goods.write_price(_player.wallet.cash), lines, "Number: use    Tab: more    E: close", null, func(item: String) -> void:
		use_item(item)
		hud.panel.close())


func _get_word(item: String) -> String:
	var goods: Dictionary = Goods.ALL[item]
	if goods.has("outfit"):
		return "take off" if _player.wardrobe.wearing == goods.outfit else "change"
	if item == "suitcase":
		return "put down"
	if item == "wet_wipes":
		return "clean"
	if goods.has("heal"):
		return "drink" if goods.look in ["cup", "bottle", "can"] else "use" if item == "first_aid" else "eat"
	if goods.has("wear"):
		return "take off" if worn.has(item) else "put on"
	if goods.has("gas"):
		return "pour"
	return "gift" if goods.has("gift") else "sell"


## Returns true when something happened.
func use_item(item: String) -> bool:
	var goods: Dictionary = Goods.ALL[item]
	var hud := Hud.find(self)
	if goods.has("outfit"):
		return _player.wardrobe.use_outfit(item)
	if item == "suitcase":
		_player.wardrobe.put_down()
		return true
	if item == "wet_wipes":
		return _player.wardrobe.wipe_clean() and _player.wallet.take(item)
	if goods.has("wear"):
		wear(item)
		return true
	if goods.has("heal"):
		if not _player.wallet.take(item):
			return false
		var is_drink: bool = goods.look in ["cup", "bottle", "can"]
		Sounds.play("gulp" if is_drink else "shelf" if item == "first_aid" else "bite", _player, _player.global_position + Vector3.UP * 1.5, -6.0, 10.0)
		_player.fighter.heal(goods.heal)
		if item == "first_aid":
			_player.get_model().garments.patch_up()
		_player.energy = maxf(_player.energy, goods.get("energy", 0.0))
		if is_drink and _player.vehicle == null and _player.station == null and _player.is_on_floor():
			_player.perform("drink", 2.6)
		if hud:
			hud.announce("%s. %s" % [goods.name, "You feel faster." if goods.get("energy", 0) >= 25 else "That was good."])
		return true
	if goods.has("gas"):
		return _pour(item, goods.gas, hud)
	if hud:
		hud.announce("That would make a nice present. Talk to someone." if goods.has("gift") else "A shop might buy that.")
	return false


func _pour(item: String, amount: float, hud: Hud) -> bool:
	var best: Vehicle = _player.vehicle
	var distance := 4.0
	for vehicle: Vehicle in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var gap := vehicle.global_position.distance_to(_player.global_position)
		if best == null and vehicle.has_tank and gap < distance:
			best = vehicle
	if best == null or not best.has_tank:
		hud.announce("Stand next to a car or motorcycle to pour the gas in.")
		return false
	_player.wallet.take(item)
	best.refuel(amount)
	Sounds.play("gulp", _player, best.global_position + Vector3.UP, -2.0, 15.0, 0.6)
	hud.announce("The tank is at %d%%." % roundi(best.fuel * 100.0))
	return true


func wear(item: String) -> void:
	if worn.has(item):
		var thing := worn[item] as Node3D
		(thing if thing is Umbrella else thing.get_parent()).queue_free()
		worn.erase(item)
		return
	if item == "umbrella":
		worn[item] = Umbrella.give_to(_player.get_model(), Goods.ALL[item].color)
		return
	var bone := {"backpack": "Bip01 Spine2", "scarf": "Bip01 Neck"}.get(item, "Bip01 Head") as String
	worn[item] = _player.get_model().give(HandThings.make(Goods.ALL[item].wear), bone)


func is_wearing(item: String) -> bool:
	return worn.has(item)


## Nobody holds an umbrella in a car, in a shop or in a fight.
func _process(_delta: float) -> void:
	if worn.has("umbrella"):
		var busy := _player.vehicle != null or _player.station != null or _player.is_indoors or _player.is_down or _player.fighter.carried != null
		(worn["umbrella"] as Umbrella).is_away = busy or _player.get_model().is_doing()
