extends Act
## Somebody sells everything they no longer need, right on the sidewalk. The prices
## are half of what a shop asks, and you can haggle once. It can also go wrong.

const THINGS: Array[String] = ["record", "novel", "poems", "cookbook", "comic", "toy_car", "camera", "scarf", "sunglasses",
	"backpack", "umbrella", "tshirt", "beanie", "headphones", "brass_key", "pocket_watch", "succulent", "phone_charger"]
const CALLS: Array[String] = ["Everything must go! My wife said so!", "Half price! It's all still good!", "That one has a story. Ask me!", "I'm moving to a smaller place. Help me out!"]
const MOVES: Array[String] = ["idle", "talk_relaxed", "look_around", "wait"]

## item: the thing on the table.
var wares := {}
var discount := 0.5
var has_haggled := false

var _seller: Person


func set_up() -> void:
	duration = 900.0
	var kit := MeshKit.new()
	kit.box("plain", Vector3(0, 0.73, 0), Vector3(1.80, 0.03, 0.72), Color(0.90, 0.89, 0.85))
	kit.box("cloth", Vector3(0, 0.747, 0), Vector3(1.84, 0.006, 0.76), Color(0.33, 0.42, 0.58))
	kit.box("cloth", Vector3(0, 0.66, -0.382), Vector3(1.84, 0.18, 0.006), Color(0.30, 0.38, 0.54))
	for x: float in [-0.8, 0.8]:
		kit.bar("metal", Vector3(x, 0, -0.28), Vector3(x, 0.73, 0.20), 0.014, 0.014, 6, Color(0.5, 0.5, 0.52))
		kit.bar("metal", Vector3(x, 0, 0.28), Vector3(x, 0.73, -0.20), 0.014, 0.014, 6, Color(0.5, 0.5, 0.52))
	# A floor lamp, and boxes that are still full.
	kit.bar("painted_metal", Vector3(1.25, 0, 0.1), Vector3(1.25, 0.03, 0.1), 0.14, 0.13, 16, Color(0.25, 0.22, 0.20))
	kit.bar("painted_metal", Vector3(1.25, 0.03, 0.1), Vector3(1.25, 1.35, 0.1), 0.012, 0.012, 8, Color(0.70, 0.55, 0.28))
	kit.bar("cloth", Vector3(1.25, 1.28, 0.1), Vector3(1.25, 1.56, 0.1), 0.20, 0.12, 20, Color(0.86, 0.72, 0.52))
	for box: Array in [[Vector3(-1.25, 0, 0.05), 0.0, 0.34], [Vector3(-1.22, 0.34, 0.08), 0.3, 0.26]]:
		kit.place = Transform3D(Basis(Vector3.UP, box[1]), box[0])
		kit.block("cloth", Vector3.ZERO, Vector3(0.46, box[2], 0.38), Color(0.66, 0.49, 0.31))
		kit.box("plain", Vector3(0, box[2] + 0.001, 0), Vector3(0.46, 0.002, 0.05), Color(0.78, 0.68, 0.48))
	kit.place = Transform3D.IDENTITY
	kit.box("cloth", Vector3(-1.25, 0.20, -0.16), Vector3(0.44, 0.30, 0.01), Color(0.94, 0.90, 0.80), Basis(Vector3.RIGHT, 0.1))
	add_mesh(kit, Vector3.ZERO, Vector3(1.84, 0.75, 0.74))
	add_sign("STOOP\nSALE", Vector3(-1.25, 0.20, -0.172), 0.10, Color(0.70, 0.10, 0.10), 0.1)
	var pool := THINGS.duplicate()
	pool.shuffle()
	for i in 6:
		var thing := ShopFittings.make_item(pool[i])
		thing.position = Vector3(0.72 - i * 0.288, 0.752, -0.06 + 0.14 * (i % 2))
		thing.rotation.y = PI + randf_range(-0.4, 0.4)
		thing.visibility_range_end = 40.0
		add_child(thing)
		wares[pool[i]] = thing
	_seller = cast(["female_adult_09", "male_adult_13", "female_adult_08"].pick_random(), Vector3(0, 0, 0.75), Vector3(0, 0, -2), MOVES)


func beat(number: int) -> float:
	if get_player_distance() < 13.0 and not wares.is_empty():
		_seller.say_silently(CALLS.pick_random())
	if number % 2 == 0:
		invite(1, 1.5, ["think", "look_around", "nod"], 18.0)
	return randf_range(10.0, 18.0)


func get_prompt(_someone: Person) -> String:
	return "Look through the things" if not wares.is_empty() else ""


func use(_someone: Person, who: Player) -> void:
	var hud := Hud.find(self)
	_seller.keep_facing(who)
	if hud:
		_show(who, hud)


func get_price(item: String) -> float:
	return maxf(snappedf(Goods.get_price(item) * discount, 0.5), 0.5)


func _show(who: Player, hud: Hud) -> void:
	var lines: Array[Array] = []
	for item: String in wares:
		lines.append([item, Goods.ALL[item].name, Goods.write_price(get_price(item))])
	if lines.is_empty():
		hud.panel.close()
		_seller.say_silently("That was the last thing! Now I can go home.")
		duration = age + 20.0
		return
	if not has_haggled:
		lines.append(["haggle", "\"Can you do better?\"", ""])
	hud.panel.open("STOOP SALE", lines, "Number: buy    E: close", _seller, _choose.bind(who, hud))


func _choose(item: String, who: Player, hud: Hud) -> void:
	if item == "haggle":
		haggle(randf())
	elif who.wallet.pay(get_price(item)):
		who.wallet.add(item)
		(wares[item] as Node3D).queue_free()
		wares.erase(item)
		Sounds.play("coins", self, to_global(Vector3.UP), -5.0, 14.0)
		_seller.say_silently(["Take good care of it.", "My aunt loved that one.", "It finds a new home!"].pick_random())
	else:
		_seller.say_silently("Hmm, you need a little more than that.")
	_show(who, hud)


## Half the time it works. Sometimes you insult somebody's grandmother.
func haggle(luck: float) -> void:
	has_haggled = true
	if luck < 0.5:
		discount = 0.35
		_seller.say_silently("Ahh, fine. You have an honest face.")
		_seller.set_moves(["laugh", "nod"])
	elif luck < 0.85:
		_seller.say_silently("It's already half price! What do you want from me?")
		_seller.set_moves(["shrug"])
	else:
		discount = 0.6
		_seller.say_silently("That belonged to my GRANDMOTHER. Now it costs more.")
		_seller.set_moves(["annoyed"])
