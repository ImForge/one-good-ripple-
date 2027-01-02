class_name Shopkeeper
extends Interactable
## The person behind the counter: says hello, sells, buys, and hands out small jobs.

const HELLOS: Array[String] = ["Hey, come on in!", "Welcome! Take a look around.", "Hi there. Let me know if you need anything.", "Good to see you!"]
const HELLOS_AGAIN: Array[String] = ["Hey, you're back!", "My favorite customer!", "Back already? I love it."]
const BYES: Array[String] = ["Have a good one!", "Take care out there.", "See you soon!"]
const THANKS: Array[String] = ["Thank you! Enjoy.", "Here you go. Have a great day!", "Perfect. You need a bag?"]
const POOR: Array[String] = ["You're a little short, my friend.", "Hmm, that's not enough. Maybe next time?"]
const GRUDGE: Array[String] = ["You still owe me from last time.", "I remember you. Pay up first."]

var room: ShopRoom
var person: Person

static var _visits := {}
static var _debts := {}


func _ready() -> void:
	super()
	focus = Vector3(0.1, 1.1, 1.1)
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if life == null:
		return
	var act := Act.new()
	act.life = life
	act.player = get_tree().get_first_node_in_group("player") as Player
	act.duration = INF
	add_child(act)
	var files: Array = room.get_info().keeper
	person = life.crowd.make_actor(files[absi(hash(room.name)) % files.size()], act)
	act.actors.append(person)
	person.start_standing(global_position, room.global_rotation.y + PI, ["idle", "idle", "look_around", "talk_relaxed"])
	person._greeting.remove_from_group(Interactable.GROUP) # The counter does the talking.


func _exit_tree() -> void:
	if is_instance_valid(person):
		var crowd := person._crowd
		crowd.people.erase(person)
		person.queue_free()


func welcome() -> void:
	if not is_instance_valid(person):
		return
	var visits: int = _visits.get(room.name, 0)
	_visits[room.name] = visits + 1
	person.keep_facing(get_tree().get_first_node_in_group("player") as Node3D)
	if _debts.get(room.name, 0.0) > 0.0:
		person.say_silently(GRUDGE.pick_random())
	else:
		person.say_silently((HELLOS if visits == 0 else HELLOS_AGAIN).pick_random())
		person.set_moves(["greet", "idle", "idle", "talk_relaxed"])


func say_goodbye() -> void:
	if is_instance_valid(person):
		person.keep_facing(null)
		if randf() < 0.6:
			person.say_silently(BYES.pick_random())


func shout_thief() -> void:
	_debts[room.name] = _debts.get(room.name, 0.0) + room.get_total()
	if is_instance_valid(person):
		person.say_silently("Hey! You didn't pay for that!")
		person.set_moves(["annoyed", "idle"])
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if life:
		life.lose_ripple("You left without paying.")


func get_prompt() -> String:
	if not room.basket.is_empty():
		return "Pay   %s" % Goods.write_price(room.get_total())
	return "Buy or sell at %s" % room.get_info().name


func can_use(player: Player) -> bool:
	return is_instance_valid(person) and person.state != Person.State.TROUBLE and player.fighter.carried == null


func use(player: Player) -> void:
	person.keep_facing(player)
	var hud := Hud.find(self)
	if room.basket.is_empty():
		if hud:
			show_menu(player, hud)
		return
	if room.check_out(player):
		person.say_silently(THANKS.pick_random())
		person.set_moves(["greet", "idle", "idle"])
		player.get_model().hands.reach_once("right_hand", get_focus())
	else:
		person.say_silently(POOR.pick_random())
		if hud:
			hud.ask(["Put everything back", "Look around some more"] as Array[String], func(answer: int) -> void:
				if answer == 0: room.empty_basket(), person)


func show_menu(player: Player, hud: Hud) -> void:
	var debt: float = _debts.get(room.name, 0.0)
	var options: Array[String] = ["What do you have?", "I'd like to sell something"]
	if debt > 0.0:
		options.append("Pay what I owe (%s)" % Goods.write_price(debt))
	else:
		options.append("Do you need any help?")
	person.say_silently("What can I do for you?")
	hud.ask(options, _on_answer.bind(player, hud), person)


func _on_answer(answer: int, player: Player, hud: Hud) -> void:
	var debt: float = _debts.get(room.name, 0.0)
	if answer == 0:
		show_goods(player, hud)
	elif answer == 1:
		show_offers(player, hud)
	elif debt > 0.0:
		_settle_debt(player, debt)
	else:
		Errands.offer(self, player, hud)


func _settle_debt(player: Player, debt: float) -> void:
	if player.wallet.pay(debt):
		_debts.erase(room.name)
		Sounds.play("cash", self, global_position + Vector3.UP, -5.0, 20.0)
		person.say_silently("Okay. We're good. Thanks for coming back.")
	else:
		person.say_silently(POOR.pick_random())


## The list of everything they sell. A number buys one right away.
func show_goods(player: Player, hud: Hud) -> void:
	var sells: Array = room.get_info().sells
	var lines: Array[Array] = []
	for item: String in sells:
		lines.append([item, Goods.ALL[item].name, Goods.write_price(Goods.get_price(item))])
	hud.panel.open(room.get_info().name, lines, "You have %s    Number: buy    Tab: more    E: close" % Goods.write_price(player.wallet.cash), self, func(item: String) -> void:
		buy(player, item)
		show_goods(player, hud))


func buy(player: Player, item: String) -> bool:
	if not player.wallet.pay(Goods.get_price(item)):
		person.say_silently(POOR.pick_random())
		return false
	player.wallet.add(item)
	Sounds.play("beep", self, global_position + Vector3.UP, -8.0, 12.0)
	Sounds.play("cash", self, global_position + Vector3.UP, -6.0, 20.0)
	person.say_silently(THANKS.pick_random())
	return true


func show_offers(player: Player, hud: Hud) -> void:
	var lines: Array[Array] = []
	for item: String in player.wallet.items:
		var offer := Goods.get_offer(room.kind, item)
		if offer > 0.0:
			lines.append([item, "%s  x%d" % [Goods.ALL[item].name, player.wallet.items[item]], Goods.write_price(offer)])
	if lines.is_empty():
		hud.panel.close()
		var buys: Array = room.get_info().buys
		person.say_silently("You have nothing I can use. The thrift shop buys almost anything." if buys.is_empty() or "*" not in buys else "Your pockets are empty! Look around on the street, people lose the strangest things.")
		return
	hud.panel.open("SELL", lines, "Number: sell one    Tab: more    E: close", self, func(item: String) -> void:
		sell(player, item)
		show_offers(player, hud))


func sell(player: Player, item: String) -> bool:
	var offer := Goods.get_offer(room.kind, item)
	if offer <= 0.0 or not player.wallet.take(item):
		return false
	player.wallet.earn(offer)
	Sounds.play("coins", self, global_position + Vector3.UP, -5.0, 15.0)
	person.say_silently(["Deal.", "Nice find! Here's your money.", "I'll take it."].pick_random())
	return true
