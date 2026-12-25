class_name Greeting
extends Interactable
## Lets the player talk to a person with E.

var person: Person


func _ready() -> void:
	super()
	focus = Vector3(0.0, 1.2, 0.0)


func get_prompt() -> String:
	return "Say hello"


func can_use(_player: Player) -> bool:
	return person.can_talk()


func use(_player: Player) -> void:
	person.talk()
