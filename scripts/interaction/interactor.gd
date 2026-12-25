class_name Interactor
extends Node
## Finds the thing the player would use right now, and uses it when E is pressed.

const REACH := 2.0

var target: Interactable

@onready var _player: Player = get_parent()


func _physics_process(_delta: float) -> void:
	if _player.vehicle:
		var handle := _player.vehicle.get_handle()
		target = handle if handle.can_use(_player) else null
	elif _player.station:
		target = _player.station
	else:
		target = _find_target()
	# Look at who you could talk to.
	var model := _player.get_node("Model") as CharacterModel
	model.face.target = target.person if target is Greeting else null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and is_instance_valid(target):
		target.use(_player)


## Prefers things that are close and in the middle of your view.
func _find_target() -> Interactable:
	var chest := _player.global_position + Vector3.UP * 1.1
	var view := _player.get_view_direction()
	var best: Interactable = null
	var best_score := INF
	for thing: Interactable in get_tree().get_nodes_in_group(Interactable.GROUP):
		var offset := thing.get_focus() - chest
		var distance := offset.length()
		if distance > REACH or not thing.can_use(_player):
			continue
		var facing := Vector3(offset.x, 0.0, offset.z).normalized().dot(view)
		if facing < 0.1 and distance > 0.7:
			continue # Behind you.
		var score := distance - facing
		if score < best_score:
			best_score = score
			best = thing
	return best
