class_name OfficeCrew
extends Act
## The people on one floor of a tower: someone at the front desk, or a few at work.

const WORKERS: Array[String] = [
	"business_male_05", "business_female_01", "business_female_02", "male_adult_13", "female_adult_08", "male_adult_09", "female_adult_12",
]

var level := 0
## Each is [the ground under them, where they look, whether they sit].
var spots: Array = []


func _ready() -> void:
	life = get_tree().get_first_node_in_group("street_life") as StreetLife
	player = get_tree().get_first_node_in_group("player") as Player
	if life == null:
		return # Some tests run without people.
	duration = INF
	var files := WORKERS.duplicate()
	files.shuffle()
	for spot: Array in spots:
		if files.is_empty():
			break
		if spot[2]:
			cast_sitting(files.pop_back(), spot[0], spot[1], ["sit", "sit_look", "sit_think"])
		else:
			cast(files.pop_back(), spot[0], spot[1], ["idle", "look_around", "idle", "talk"])


func beat(_number: int) -> float:
	return 5.0


func get_middle() -> Vector3:
	return actors[0].global_position if not actors.is_empty() and is_instance_valid(actors[0]) else global_position


func _exit_tree() -> void:
	for person in actors:
		if is_instance_valid(person):
			life.crowd.people.erase(person)
			person.queue_free()
