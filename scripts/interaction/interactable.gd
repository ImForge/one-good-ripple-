class_name Interactable
extends Node3D
## Anything the player can use: a door, a fridge and, later, a person.
##
## Every one answers three questions, so the player's code never needs to know
## what kind of thing it is:
##   the prompt     what the screen says       get_prompt()
##   the condition  can it be used right now?  can_use()
##   the effect     what happens               use()

const GROUP := "interactable"

## The spot the player must be near. Often not the node's own position.
var focus := Vector3.ZERO


func _ready() -> void:
	add_to_group(GROUP)


func get_focus() -> Vector3:
	return global_transform * focus


func get_prompt() -> String:
	return "Use"


func can_use(_player: Player) -> bool:
	return true


func use(_player: Player) -> void:
	pass
