extends Act
## An order from a shop, and someone who waits for it.

const WHO: Array[String] = ["female_adult_05", "male_adult_09", "business_female_01", "male_adult_18", "female_adult_08", "medical_male_01"]

var pay := 10.0
var time_left := 100.0
var is_done := false

var _customer: Person
var _package: Node3D
var _what := ""


func set_up() -> void:
	must_stay = true
	duration = 900.0
	_customer = cast(WHO.pick_random(), Vector3.ZERO, Vector3.FORWARD, ["idle", "look_around", "phone"])


func take_order(new_pay: float, _shop: String, what: String) -> void:
	pay = new_pay
	_what = what
	time_left = 25.0 + player.global_position.distance_to(global_position) / 2.6
	var kit := MeshKit.new()
	kit.box("plain", Vector3(0.10, 0.10, 0.0), Vector3(0.24, 0.16, 0.20), Color(0.72, 0.54, 0.35))
	kit.box("plain", Vector3(0.10, 0.182, 0.0), Vector3(0.245, 0.004, 0.05), Color(0.90, 0.85, 0.72))
	_package = kit.make_node("Package")
	_package.layers = 1 | EnterableBuilding.INDOOR_LAYER
	player.get_model().give(_package, "Bip01 L Hand")


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_done:
		time_left -= delta


func get_goal() -> Dictionary:
	if is_done or not is_instance_valid(_customer):
		return {}
	return {text = "Bring %s%s" % [_what, "\n%d s for the full tip" % time_left if time_left > 0.0 else ""], spot = _customer.global_position}


func get_prompt(_person: Person) -> String:
	return "" if is_done else "Hand over the order"


func use(_person: Person, who: Player) -> void:
	is_done = true
	must_stay = false
	duration = age + 25.0
	_drop_package()
	var tip := snappedf(pay * 0.4, 0.25) if time_left > 0.0 else 0.0
	who.wallet.earn(pay + tip)
	Sounds.play("coins", self, who.global_position + Vector3.UP, -5.0, 12.0)
	_customer.keep_facing(who)
	_customer.say_silently("Wow, that was fast! Keep the change." if tip > 0.0 else "Ah, there it is. Thank you!")
	_customer.set_moves(["greet", "talk_relaxed", "idle"])
	if tip > 0.0:
		life.make_ripple("A quick delivery. That made someone's day.")


func is_over() -> bool:
	return super()


func _drop_package() -> void:
	if is_instance_valid(_package):
		_package.get_parent().queue_free()


func _exit_tree() -> void:
	_drop_package()
