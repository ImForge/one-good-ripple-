class_name Breakables
extends Node3D
## Everything on the street that can break: benches, bins, hydrants, lamps, mailboxes,
## newspaper boxes, parking meters, planters, trash and shop windows.
##
## Drive into it, punch it or throw something at it. The thing disappears, and the pieces
## that shatter.gd cut from its own shape fly away. The city repairs it when you are gone.
##
## The things themselves are drawn elsewhere, many at a time. Whoever draws them calls
## add() and says how to hide one.

const GROUP := "breakables"
## tough: how many points of damage it takes. A punch is 13 to 34, a kick 27.
## stops: how much of its speed a car loses. push: how hard a car has to hit, in
## kilograms times meters per second.
const KINDS := {
	"bench": {pieces = 10, tough = 85.0, push = 5200.0, stops = 0.16, weight = 9.0, sound = "crash", pitch = 1.25, dust = Color(0.55, 0.46, 0.36)},
	"bin": {pieces = 5, tough = 45.0, push = 2200.0, stops = 0.05, weight = 4.0, sound = "weights", pitch = 1.2, sparks = true},
	"hydrant": {pieces = 4, tough = 1e9, push = 7000.0, stops = 0.30, weight = 22.0, sound = "crash", pitch = 0.8, sparks = true, water = true},
	"lamp": {pieces = 1, tough = 1e9, push = 8500.0, stops = 0.34, weight = 120.0, sound = "crash", pitch = 0.72, sparks = true, light = true},
	"park_lamp": {pieces = 2, tough = 1e9, push = 5200.0, stops = 0.18, weight = 40.0, sound = "crash", pitch = 0.9, sparks = true, light = true},
	"mailbox": {pieces = 5, tough = 130.0, push = 5200.0, stops = 0.20, weight = 16.0, sound = "crash", pitch = 1.0, sparks = true},
	"news_boxes": {pieces = 6, tough = 70.0, push = 3500.0, stops = 0.12, weight = 9.0, sound = "crash", pitch = 1.3, sparks = true},
	"parking_meter": {pieces = 4, tough = 100.0, push = 4200.0, stops = 0.10, weight = 9.0, sound = "crash", pitch = 1.4, sparks = true},
	"planter": {pieces = 7, tough = 60.0, push = 4200.0, stops = 0.16, weight = 12.0, sound = "hit_box", pitch = 0.7, dust = Color(0.30, 0.24, 0.18)},
	"glass": {pieces = 16, tough = 12.0, push = 1500.0, stops = 0.06, weight = 0.8, sound = "glass", pitch = 1.0},
}
const REPAIR_AFTER := 45.0     ## Seconds, and only when you are far away.
const REPAIR_FAR := 105.0
const PIECES_LAST := 50.0
const JET_LASTS := 40.0
const CHECK_CARS := 9.0        ## Meters around a car that are looked at.

## One thing that can break.
class Thing:
	var kind: String
	var place: Transform3D     ## It stands on this spot.
	var size: Vector3          ## Its solid box, standing on the same spot.
	var mesh: Mesh             ## Its whole shape. Glass has none.
	var hide: Callable         ## Called with true when it breaks, and false when it is repaired.
	var left: float            ## Damage it can still take.
	var broken_at := -1.0


## How many things you broke so far.
var broken := 0
var things: Array[Thing] = []
## Pieces that lie around right now.
var pieces: Array[LooseThing] = []

var _nearby := Nearby.new()
var _down: Array[Thing] = []
var _cut := {}                 ## Mesh: its pieces.
var _waiting: Array[Mesh] = []
var _task := -1
var _clock := 0.0
var _said_at := -100.0
var _jets: Array[GPUParticles3D] = []
var _dice := RandomNumberGenerator.new()
var _is_light := MountainLook.is_simple() or Handheld.is_on()


static func find(from: Node) -> Breakables:
	return from.get_tree().get_first_node_in_group(GROUP) as Breakables


func _init() -> void:
	name = "Breakables"


func _ready() -> void:
	add_to_group(GROUP)


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func add(kind: String, mesh: Mesh, place: Transform3D, size: Vector3, hide: Callable) -> Thing:
	var thing := Thing.new()
	thing.kind = kind
	thing.mesh = mesh
	thing.place = place
	thing.size = size
	thing.hide = hide
	thing.left = KINDS[kind].tough
	_nearby.add(things.size(), place.origin)
	things.append(thing)
	if mesh and not _cut.has(mesh) and not _waiting.has(mesh):
		_waiting.append(mesh)
		_cut[mesh] = null
	return thing


## Whatever isn't broken and stands within this distance. Used for the shade under it too.
func get_near(where: Vector3, distance: float) -> Array[Thing]:
	var found: Array[Thing] = []
	for number in _nearby.find(where, distance):
		var thing := things[number]
		if thing.broken_at < 0.0 and thing.place.origin.distance_squared_to(where) < distance * distance:
			found.append(thing)
	return found


func is_ready_to_break() -> bool:
	return _task == -1 and _waiting.is_empty()


# ---------- What breaks things ----------

func _physics_process(delta: float) -> void:
	_clock += delta
	_prepare()
	for vehicle: Vehicle in get_tree().get_nodes_in_group(Vehicle.GROUP):
		if vehicle.linear_velocity.length_squared() > 9.0:
			_drive_into(vehicle, delta)
	if Engine.get_physics_frames() % 30 == 0:
		_clean_up()


## Looks at where the car will be in a moment, so it goes through instead of bouncing off.
func _drive_into(vehicle: Vehicle, delta: float) -> void:
	var speed := vehicle.linear_velocity.length()
	var back := vehicle.global_transform.affine_inverse()
	var way := vehicle.linear_velocity / speed
	var ahead := speed * delta * 2.0 + 0.15
	for thing in get_near(vehicle.global_position, CHECK_CARS):
		if vehicle.mass * speed < KINDS[thing.kind].push:
			continue
		if not _is_in_the_way(thing, vehicle, back * thing.place.origin, way, ahead):
			continue
		smash(thing, vehicle.linear_velocity * 0.75, vehicle.driver != null)
		if thing.kind != "glass":
			vehicle.get_crash_sense().hit_thing(thing.place.origin, thing.size, speed * (0.15 + KINDS[thing.kind].stops))
		vehicle.linear_velocity *= 1.0 - KINDS[thing.kind].stops


## "spot" is where the thing stands, seen from the car.
func _is_in_the_way(thing: Thing, vehicle: Vehicle, spot: Vector3, way: Vector3, ahead: float) -> bool:
	if thing.kind == "glass":
		# A window is wide and thin, so it is easier to ask where the car is, seen from it.
		var window := thing.place.affine_inverse()
		var car := window * vehicle.global_position
		var toward := (window.basis * way).z * signf(car.z) < -0.3
		return toward and absf(car.x) < thing.size.x / 2.0 + 0.8 and absf(car.z) < 2.5 + ahead
	# Only what it drives toward, or backs into.
	if (thing.place.origin - vehicle.global_position).dot(way) < -0.5 or spot.y > 1.6 or spot.y < -2.0:
		return false
	var reach := Vector2(thing.size.x, thing.size.z).length() * 0.42
	return absf(spot.x) < 0.92 + reach and absf(spot.z) < 2.35 + reach + ahead


## A punch or a kick. True if something was there.
func strike(from: Vector3, way: Vector3, reach: float, damage: float) -> bool:
	var best: Thing = null
	var nearest := reach
	for thing in get_near(from, reach + 3.0):
		if absf(from.y - thing.place.origin.y) > 2.5:
			continue
		var offset := _get_closest(thing, from) - from
		offset.y = 0.0
		if offset.length() < nearest and (offset.length() < 0.05 or offset.normalized().dot(way) > 0.5):
			nearest = offset.length()
			best = thing
	if best == null:
		return false
	hurt(best, damage, way * 3.0 + Vector3.UP * 1.2, from + way * nearest)
	return true


## Something thrown lands here.
func hit(where: Vector3, velocity: Vector3, damage: float) -> void:
	for thing in get_near(where, 4.0):
		if _get_closest(thing, where).distance_to(where) < 0.45:
			hurt(thing, damage, velocity * 0.5, where)
			return


func hurt(thing: Thing, damage: float, push: Vector3, where: Vector3) -> void:
	thing.left -= damage
	if thing.left <= 0.0:
		smash(thing, push, true)
		return
	var about: Dictionary = KINDS[thing.kind]
	Sounds.play("glass" if thing.kind == "glass" else "weights" if about.has("sparks") else "hit_box", self, where, -9.0, 25.0, 1.2)
	if about.has("sparks"):
		_throw_sparks(where, push, 8)


## The closest point of its solid box.
func _get_closest(thing: Thing, to: Vector3) -> Vector3:
	var half := thing.size / 2.0
	var spot := thing.place.affine_inverse() * to
	return thing.place * spot.clamp(Vector3(-half.x, 0.0, -half.z), Vector3(half.x, thing.size.y, half.z))


# ---------- Breaking ----------

func smash(thing: Thing, push: Vector3, by_player := false) -> void:
	if thing.broken_at >= 0.0:
		return
	thing.broken_at = _clock
	_down.append(thing)
	thing.hide.call(true)
	var about: Dictionary = KINDS[thing.kind]
	var middle := thing.place * Vector3(0.0, thing.size.y * 0.4, 0.0)
	Sounds.play(about.sound, self, middle, 0.0, 60.0, about.pitch)
	if thing.kind == "glass":
		_drop_shards(thing, push)
	else:
		for piece: Shatter.Piece in _get_pieces(thing):
			_throw(piece, thing, push)
	if about.has("sparks"):
		_throw_sparks(middle, push, 26)
	if about.has("dust"):
		_throw_dust(middle, about.dust)
	if about.has("water"):
		_open_jet(thing)
	if about.has("light"):
		var day := DayTime.find(self)
		if day:
			day.put_out(thing.place.origin, true)
	if by_player:
		broken += 1
		_tell(thing)


func _tell(thing: Thing) -> void:
	var crowd := get_tree().get_first_node_in_group("crowd") as Crowd
	if crowd:
		crowd.alarm(thing.place.origin)
	# The neighborhood minds, but not for every single piece of one crash.
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if life and _clock - _said_at > 20.0:
		_said_at = _clock
		life.lose_ripple("That was everybody's. People saw it.")


func _get_pieces(thing: Thing) -> Array:
	if _cut.get(thing.mesh) == null:
		return [] # Broken in the first second of the game.
	return _cut[thing.mesh]


func _throw(piece: Shatter.Piece, thing: Thing, push: Vector3) -> void:
	var body := _make_piece(piece.mesh, piece.size, KINDS[thing.kind].weight)
	body.transform = thing.place.translated_local(piece.middle)
	add_child(body)
	var away := (body.position - thing.place.origin).normalized() * Vector3(1.0, 0.5, 1.0)
	# What was hit low is pulled away from under the rest, so tall things topple.
	var high := clampf(piece.middle.y / 1.2, 0.0, 1.0)
	body.linear_velocity = push * _dice.randf_range(0.5, 1.0) * lerpf(1.0, 0.7, high) + away * push.length() * 0.22 + Vector3.UP * _dice.randf_range(0.5, 2.0)
	var roll := push.cross(Vector3.UP).normalized() * -push.length()
	body.angular_velocity = (roll * 0.10 if piece.size.y > 2.5 else roll * 0.5 + Vector3(_dice.randf_range(-4, 4), _dice.randf_range(-4, 4), _dice.randf_range(-4, 4)))


func _make_piece(mesh: Mesh, size: Vector3, weight: float) -> LooseThing:
	var body := LooseThing.new()
	body.sound = "hit_box"
	body.mass = weight
	body.collision_layer = CityBuilder.LAYER_LOOSE
	body.collision_mask = CityBuilder.LAYER_WORLD | CityBuilder.LAYER_MAP_EDGE
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.visibility_range_end = 75.0
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _is_light else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(look)
	var shape := BoxShape3D.new()
	shape.size = (size * 0.86).max(Vector3.ONE * 0.05)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	pieces.append(body)
	while pieces.size() > (24 if _is_light else 60):
		_forget(pieces.pop_front())
	body.set_meta("since", _clock)
	return body


## A window breaks flat, like the concrete of the bridge in the mountains.
func _drop_shards(thing: Thing, push: Vector3) -> void:
	var shapes := Fracture.split(Vector2(thing.size.x, thing.size.y), 9 if _is_light else KINDS.glass.pieces, _dice)
	# Fracture works on a slab that lies down. This stands it up.
	var stand := thing.place * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.UP * thing.size.y / 2.0)
	for shape in shapes:
		if Fracture.get_area(shape) < 0.01:
			continue
		var kit := MeshKit.new()
		Fracture.draw(kit, shape, 0.012, "shard", "shard")
		var low := shape[0]
		var high := shape[0]
		for point in shape:
			low = low.min(point)
			high = high.max(point)
		var body := _make_piece(kit.make_mesh(), Vector3(high.x - low.x, 0.03, high.y - low.y), KINDS.glass.weight)
		body.sound = "glass"
		var middle := Fracture.get_middle(shape)
		body.transform = stand * Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.0, middle.y))
		add_child(body)
		body.linear_velocity = push * _dice.randf_range(0.1, 0.6)
		body.angular_velocity = Vector3(_dice.randf_range(-3, 3), _dice.randf_range(-2, 2), _dice.randf_range(-3, 3))


func _forget(body: Variant) -> void:
	# Untyped, because it may be gone. What you carry stays yours.
	if is_instance_valid(body) and not body.freeze:
		body.queue_free()


# ---------- Sparks, dust and water ----------

func _throw_sparks(where: Vector3, way: Vector3, amount: int) -> void:
	_burst(Bursts.make_sparks(amount / 2 if _is_light else amount, way), where)


func _throw_dust(where: Vector3, color: Color) -> void:
	_burst(Bursts.make_dust(8 if _is_light else 18, color), where)


func _burst(particles: GPUParticles3D, where: Vector3) -> void:
	add_child(particles)
	particles.global_position = where
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


func _open_jet(thing: Thing) -> void:
	if _jets.size() >= 2:
		_close_jet(_jets.front())
	var jet := Bursts.make_jet(90 if _is_light else 260)
	add_child(jet)
	jet.global_position = thing.place.origin + Vector3.UP * 0.1
	jet.set_meta("since", _clock)
	var sound := AudioStreamPlayer3D.new()
	sound.stream = Sounds.get_loop("fountain")
	sound.bus = &"Effects"
	sound.max_distance = 45.0
	sound.unit_size = 5.0
	jet.add_child(sound)
	sound.play()
	jet.emitting = true
	_jets.append(jet)


func _close_jet(jet: GPUParticles3D) -> void:
	_jets.erase(jet)
	jet.emitting = false
	get_tree().create_timer(2.0).timeout.connect(jet.queue_free)


# ---------- Cutting and repairing ----------

## Cuts one kind of thing after another into pieces, on another processor core.
func _prepare() -> void:
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_waiting.pop_front()
	if _task == -1 and not _waiting.is_empty():
		var mesh := _waiting[0]
		var count := 4
		for thing in things:
			if thing.mesh == mesh:
				count = KINDS[thing.kind].pieces
				break
		_task = WorkerThreadPool.add_task(_cut_up.bind(mesh, Shatter.read(mesh), count), false, "Cut things into pieces")


func _cut_up(mesh: Mesh, parts: Array, count: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11 + count
	_cut[mesh] = Shatter.cut(parts, count, dice)


func _clean_up() -> void:
	for jet: GPUParticles3D in _jets.duplicate():
		if _clock - jet.get_meta("since") > JET_LASTS:
			_close_jet(jet)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	for body: Variant in pieces.duplicate():
		if not is_instance_valid(body):
			pieces.erase(body)
		elif _clock - body.get_meta("since") > PIECES_LAST and body.global_position.distance_to(player.global_position) > 15.0:
			pieces.erase(body)
			_forget(body)
	for thing: Thing in _down.duplicate():
		if _clock - thing.broken_at > REPAIR_AFTER and thing.place.origin.distance_to(player.global_position) > REPAIR_FAR:
			repair(thing)


func repair(thing: Thing) -> void:
	_down.erase(thing)
	thing.broken_at = -1.0
	thing.left = KINDS[thing.kind].tough
	thing.hide.call(false)
	if KINDS[thing.kind].has("light") and DayTime.find(self):
		DayTime.find(self).put_out(thing.place.origin, false)
