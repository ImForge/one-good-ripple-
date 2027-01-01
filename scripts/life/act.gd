class_name Act
extends Node3D
## One little scene on the street: a date, a streamer, a man arguing with a pigeon.
##
## A scene is its own small script in scripts/life/acts. It overrides:
##   set_up()       who and what is there
##   beat(number)   what happens next, and returns the seconds until the beat after
##   get_prompt()   what the player can do, if anything
##   use()          what happens when they do
## Everything else, like finding a spot and cleaning up, is done by street_life.gd.

var life: StreetLife
var player: Player
var actors: Array[Person] = []
var age := 0.0
## Quests set this once you have said yes: they wait, even if you go far away.
var must_stay := false
## Someone texted you to come here, so the way to it shows from the start.
var is_expected := false
## Longer than this and it is over, as soon as nobody is looking.
var duration := 240.0
## Nobody does this in the rain, so it ends when the rain starts.
var needs_dry := false

var _beat := 0
var _next_beat := 1.0
var _watchers := 0


func set_up() -> void:
	pass


func beat(_number: int) -> float:
	return 5.0


## Empty means just "Say hello".
func get_prompt(_person: Person) -> String:
	return ""


func use(_person: Person, _player: Player) -> void:
	pass


func _physics_process(delta: float) -> void:
	age += delta
	_next_beat -= delta
	if _next_beat <= 0.0:
		_next_beat = beat(_beat)
		_beat += 1


## Where you should go next, as {text, spot}. Empty means there is nothing to show.
func get_goal() -> Dictionary:
	return {}


## True once it is over early, like a quest that is done.
func is_over() -> bool:
	return not must_stay and (age > duration or (needs_dry and Weather.get_rain(self) > 0.3))


## Where the scene is now. Some scenes walk around.
func get_middle() -> Vector3:
	return global_position


# ---------- Things a scene can use ----------

## Adds a person. Places are measured from the middle of the scene, and they look
## toward "facing", another such place.
func cast(file: String, where: Vector3, facing: Vector3, moves: Array) -> Person:
	var person := life.crowd.make_actor(file, self)
	person.start_standing(to_global(where), _angle(where, facing), moves)
	actors.append(person)
	return person


## Adds a person on a chair. The place is the ground under the seat.
func cast_sitting(file: String, where: Vector3, facing: Vector3, moves: Array) -> Person:
	var person := life.crowd.make_actor(file, self)
	person.start_sitting(Transform3D(Basis(Vector3.UP, _angle(where, facing) + PI), to_global(where)))
	person.get_model().start_anywhere(moves.pick_random())
	actors.append(person)
	return person


## Still here and not busy with something else, like being shoved or talking to you.
func is_ready(person: Person) -> bool:
	return is_instance_valid(person) and person.state in [Person.State.STANDING, Person.State.SITTING]


## Something good you can do only once in this scene.
func make_ripple_once(why: String) -> void:
	if not has_meta("helped"):
		set_meta("helped", true)
		life.make_ripple(why)


## Words on a sign, readable from the -Z side.
func add_sign(words: String, where: Vector3, size: float, color: Color, tilt := 0.0) -> Label3D:
	var text := Label3D.new()
	text.text = words
	text.font_size = 48
	text.outline_size = 0
	text.pixel_size = size / 48.0
	text.modulate = color
	text.position = where
	text.rotation = Vector3(-tilt, PI, 0.0)
	text.visibility_range_end = 30.0
	add_child(text)
	return text


## Asks people who happen to walk by to come and watch, in a half circle.
func invite(amount: int, distance: float, moves: Array, seconds: float, what: Node3D = null) -> void:
	for person in life.crowd.people:
		if amount <= 0:
			return
		if person.act or person.state != Person.State.WALKING:
			continue
		if person.position.distance_to(get_middle()) > 26.0:
			continue
		# Every next one stands a bit farther along: 0, 1, -1, 2, -2 and so on.
		var step := (_watchers + 1) / 2 * (1 if _watchers % 2 else -1)
		var angle := step * 0.95 / distance + randf_range(-0.05, 0.05)
		var spot := get_middle() + global_basis * (Vector3.FORWARD.rotated(Vector3.UP, angle) * (distance + randf_range(-0.2, 0.3)))
		if life.is_walkable(spot):
			person.watch(spot, what if what else self, moves, seconds * randf_range(0.7, 1.3))
			amount -= 1
		_watchers = (_watchers + 1) % 9


func add_mesh(kit: MeshKit, where := Vector3.ZERO, blocks := Vector3.ZERO) -> MeshInstance3D:
	var node := kit.make_node("Prop")
	node.position = where
	node.visibility_range_end = 130.0
	add_child(node)
	if blocks != Vector3.ZERO:
		var shape := BoxShape3D.new()
		shape.size = blocks
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position.y = blocks.y / 2.0
		var body := StaticBody3D.new()
		body.collision_layer = CityBuilder.LAYER_PEOPLE
		body.add_child(collision)
		node.add_child(body)
	return node


func add_music(what: String, where: Vector3, volume: float, reach: float) -> AudioStreamPlayer3D:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = Sounds.get_loop(what)
	speaker.bus = &"Outdoors"
	speaker.volume_db = volume
	speaker.max_db = volume
	speaker.unit_size = 5.0
	speaker.max_distance = reach
	speaker.position = where
	add_child(speaker)
	speaker.play()
	return speaker


## A place on the sidewalk this far from a point. Unlike StreetLife.find_spot, which
## tries the whole city, it also finds places very close by.
func find_place(from: Vector3, closest: float, farthest: float) -> Vector3:
	var best := life.get_sidewalk(from)
	for attempt in 24:
		var spot := from + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(closest, farthest)
		if life.is_walkable(spot):
			return life.get_sidewalk(spot)
		var near := life.get_sidewalk(spot)
		if near.distance_to(from) > best.distance_to(from) and near.distance_to(from) < farthest:
			best = near
	return best


## The flash and click of someone taking a photo.
func take_photo(person: Person) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.93, 0.96, 1.0)
	lamp.light_energy = 5.0
	lamp.omni_range = 5.0
	add_child(lamp)
	lamp.global_position = person.global_position + Vector3.UP * 1.6 - person.get_model().global_basis.z * 0.5
	create_tween().tween_property(lamp, "light_energy", 0.0, 0.16)
	get_tree().create_timer(0.2).timeout.connect(lamp.queue_free)
	Sounds.play("shutter", self, lamp.global_position, -8.0, 18.0)


## How close the player is to the scene, in meters.
func get_player_distance() -> float:
	return player.global_position.distance_to(get_middle())


func _angle(from: Vector3, to: Vector3) -> float:
	var offset := global_basis * (to - from)
	return atan2(-offset.x, -offset.z)
