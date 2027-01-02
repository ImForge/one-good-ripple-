class_name SharedSmoke
extends Node
## Somebody you gave a cigarette to. They smoke it for a while, whatever else they do.

const LASTS := 70.0

var _person: Person
var _stick := Cigarette.new()
var _left := LASTS
var _next := 3.0


static func give_to(person: Person) -> SharedSmoke:
	var shared := SharedSmoke.new()
	shared.name = "SharedSmoke"
	shared._person = person
	person.add_child(shared)
	return shared


static func has_one(person: Person) -> bool:
	return person.has_node("SharedSmoke")


func _ready() -> void:
	var model := _person.get_model()
	model.no_things = true # No cup or phone in the same hand.
	_stick.setup("cigarette")
	model.give(_stick)
	_stick.set_lit(true)


func _process(delta: float) -> void:
	_left -= delta
	_stick.show_left(_left / LASTS)
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(6.0, 10.0)
		var way := -_person.get_model().global_basis.z
		Puffs.breathe(_person.get_parent(), _person.global_position + Vector3.UP * 1.58 + way * 0.22, way)
	if _left <= 0.0:
		_person.get_model().no_things = false
		_stick.get_parent().queue_free()
		queue_free()
