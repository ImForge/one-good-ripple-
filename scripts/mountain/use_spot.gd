class_name UseSpot
extends Interactable
## Something simple to use with E: it has words, and calls whatever you give it.

var words := "Use"
var what := Callable()
var is_ready := Callable()     ## Optional: can it be used right now?


static func make(new_words: String, new_what: Callable, height := 1.0) -> UseSpot:
	var spot := UseSpot.new()
	spot.words = new_words
	spot.what = new_what
	spot.focus = Vector3(0.0, height, 0.0)
	return spot


func get_prompt() -> String:
	return words


func can_use(player: Player) -> bool:
	return player.vehicle == null and (not is_ready.is_valid() or is_ready.call())


func use(player: Player) -> void:
	what.call(player)
