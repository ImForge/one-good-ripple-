class_name Greeting
extends Interactable
## Lets the player talk to a person with E.

var person: Person


func _ready() -> void:
	super()
	focus = Vector3(0.0, 1.2, 0.0)


func get_prompt() -> String:
	# Someone in the middle of something may have more to offer than a hello.
	var special := person.act.get_prompt(person) if person.act else ""
	if special:
		return special
	if person.act:
		return "Say hello"
	return "Talk to %s" % person.get_talk().name if person.get_talk().knows_name else "Talk"


func can_use(_player: Player) -> bool:
	return person.can_talk() and not (person.act and person.is_speaking())


func use(player: Player) -> void:
	if person.act and person.act.get_prompt(person):
		person.act.use(person, player)
		return
	person.talk()
	var hud := Hud.find(self)
	if person.act == null and hud:
		person.get_talk().begin(player, hud)
