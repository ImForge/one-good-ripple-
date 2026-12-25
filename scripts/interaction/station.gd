class_name Station
extends Interactable
## Something that holds you in one place while you use it: a machine or a seat.

## You, while you are using it.
var player: Player


## What the screen says meanwhile.
func get_status() -> String:
	return ""


## How E is described meanwhile.
func get_leave_prompt() -> String:
	return "Stop"
