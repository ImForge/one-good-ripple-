extends Act
## Somebody you met needs one small thing, and waits for you to bring it.

var _person: Person
var _wish := ""
var _is_done := false


func set_up() -> void:
	must_stay = true
	duration = 900.0


## The person you talked to now belongs to this scene, until you are back.
func promise_to(person: Person, wish: String) -> void:
	_person = person
	_wish = wish
	person.act = self
	actors.append(person)
	life.crowd.leave_bench(person)
	person.start_standing(person.position, person.get_model().rotation.y, ["idle", "look_around", "wait", "phone"])
	person.say_silently("You're the best! I'll wait right here.")


func get_goal() -> Dictionary:
	if _is_done or not is_instance_valid(_person):
		return {}
	var item := (Goods.ALL[_wish].name as String).to_lower()
	return {text = "%s is waiting" % _get_name() if player.wallet.has(_wish) else "%s needs: %s" % [_get_name(), item], spot = _person.global_position}


func get_prompt(_someone: Person) -> String:
	if _is_done:
		return ""
	return "Give %s the %s" % [_get_name(), (Goods.ALL[_wish].name as String).to_lower()] if player.wallet.has(_wish) else "Ask what they needed"


func use(person: Person, who: Player) -> void:
	person.keep_facing(who)
	if not who.wallet.take(_wish):
		person.say_silently("Just a %s. The shops around here should have one." % (Goods.ALL[_wish].name as String).to_lower())
		return
	_is_done = true
	must_stay = false
	duration = age + 14.0
	who.get_model().hands.reach_once("right_hand", person.global_position + Vector3.UP * 1.2)
	var thanks := snappedf(Goods.get_price(_wish) * 1.5 + 3.0, 0.5)
	who.wallet.earn(thanks)
	Sounds.play("coins", self, person.global_position + Vector3.UP, -5.0, 12.0)
	person.get_talk().mood += 3
	person.say_silently("You actually came back! Here, take this. I insist.")
	person.set_moves(["talk_excited", "greet", "talk_relaxed"])
	life.make_ripple("You kept your word. %s will tell everyone." % _get_name())


func is_over() -> bool:
	return super() or (not _is_done and not is_instance_valid(_person)) or (_person and _person.state == Person.State.TROUBLE)


func get_middle() -> Vector3:
	return _person.global_position if is_instance_valid(_person) else global_position


func _get_name() -> String:
	return _person.get_talk().name
