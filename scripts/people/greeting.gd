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
	return special if special else "Say hello"


func can_use(_player: Player) -> bool:
	return person.can_talk() and not (person.act and person.is_speaking())


func use(player: Player) -> void:
	if person.act and person.act.get_prompt(person):
		person.act.use(person, player)
	else:
		person.talk()
