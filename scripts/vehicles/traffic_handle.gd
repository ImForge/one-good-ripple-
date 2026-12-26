class_name TrafficHandle
extends Interactable
## Lets you ask the driver of a car that stands still, like at a red light. Most people
## around here share. Some don't, and then taking it anyway costs you a ripple.

const YES: Array[String] = ["Sure, take it. I'll walk from here.", "Go ahead! Just bring it back in one piece.", "You look like you need it more than me."]
const NO: Array[String] = ["What? No! Get your own ride.", "Not a chance, buddy.", "I'm late already. Sorry!"]
const ANGRY: Array[String] = ["Hey! That's my car!", "Are you serious right now?", "Somebody stop them!"]

var car: TrafficCar

var _said_no := false


func _ready() -> void:
	super()
	focus = Vector3(0.35 if car.is_bike() else 0.95, 0.95, 0.0)


func get_prompt() -> String:
	return "Take it anyway" if _said_no else "Ask to borrow this %s" % ("taxi" if car.is_taxi else car.type if car.is_bike() else "car")


func can_use(player: Player) -> bool:
	return car.speed < 1.2 and player.vehicle == null and player.fighter.carried == null and not car.is_queued_for_deletion()


func use(player: Player) -> void:
	if not _said_no and randf() < 0.3:
		_said_no = true
		_step_out_or_speak(NO.pick_random())
		return
	var crowd := get_tree().get_first_node_in_group("crowd") as Crowd
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	var owner_person := crowd.make_known(car.who)
	var side := car.global_transform * Vector3(-1.7, 0.0, 0.2)
	owner_person.start_walking(life.get_sidewalk(side) if life else side)
	owner_person.say_silently((ANGRY if _said_no else YES).pick_random())
	if _said_no:
		owner_person.get_model().show_move("annoyed")
		if life:
			life.lose_ripple("That belonged to someone.")
	car.traffic.hand_over(car).enter(player)


## The driver only talks, through the open window.
func _step_out_or_speak(text: String) -> void:
	var words := Label3D.new()
	words.text = text
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.font_size = 34
	words.outline_size = 10
	words.pixel_size = 0.004
	words.position = Vector3(0.4, 1.95, 0.0)
	car.add_child(words)
	get_tree().create_timer(3.0).timeout.connect(words.queue_free)
	Sounds.play("horn", car, car.global_position, -12.0, 30.0)
