class_name Action
extends Interactable
## The simplest thing you can use: some words, and something that happens.

var words := "Use"
var effect: Callable
var is_open := true


func get_prompt() -> String:
	return words


func can_use(_player: Player) -> bool:
	return is_open


func use(player: Player) -> void:
	effect.call(player)
