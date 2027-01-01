class_name DetailStream
extends Node3D
## Makes the small things around you, and throws them away again once you are far off.
##
## The whole city has far too many mailboxes and flower boxes to keep them all in a phone's
## memory. So the map is cut into squares, and only the close ones exist. Another processor
## core builds them, one square at a time, so the picture never stops.

## How much farther or closer things are drawn, for low, medium and high graphics.
const FARTHER: Array[float] = [0.55, 1.0, 1.2]
const AHEAD := 30.0            ## Meters. Squares are ready this long before you could see them.
const KEEP := 45.0             ## And they stay this much longer, so walking back costs nothing.
const LOOK_AGAIN := 0.25       ## Seconds.

var level := 1                 ## The graphics level. 0 is low.

var _layers: Array[Layer] = []
var _wait := 0.0
var _task := -1
var _made := {}                ## What the other core has just built.
var _making: Layer
var _making_key: Vector2i
var _when_done := Callable()
var _changes: Array[Array] = [] ## [layer, square, what to do first]. See change().


## One kind of detail, with its own squares.
class Layer:
	var chunk_size: float
	var visible_to: float
	var keys: Array            ## Every square that has something.
	## Takes a square and returns {nodes = [...], boxes = {size: [places]}}.
	var make: Callable
	var ready := {}            ## Square: the node that holds its things.


func _ready() -> void:
	var graphics := get_tree().get_first_node_in_group("graphics") as Graphics
	if graphics:
		level = graphics.level
		graphics.changed.connect(func(_level_name: String) -> void: _change_level(graphics.level))


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for node: Node in _made.get("nodes", []):
			node.free()


func add_layer(chunk_size: float, visible_to: float, keys: Array, make: Callable) -> void:
	var layer := Layer.new()
	layer.chunk_size = chunk_size
	layer.visible_to = visible_to
	layer.keys = keys
	layer.make = make
	_layers.append(layer)


func add_batch(batch: DetailBatch) -> void:
	add_layer(batch.chunk_size, batch.visible_to, batch.get_squares(), func(key: Vector2i) -> Dictionary: return {nodes = batch.make(key)})
	batch.changed.connect(_change.bind(_layers.back()))


## Something in this square broke, or was repaired. "work" changes the list of what stands
## there. It has to wait until the other processor core isn't reading that list.
func _change(key: Vector2i, work: Callable, layer: Layer) -> void:
	_changes.append([layer, key, work])


## Runs "work" on another processor core before anything else, and then "done" on this one.
func begin_with(work: Callable, done: Callable) -> void:
	_when_done = done
	_task = WorkerThreadPool.add_task(work, false, "Plan the small things")


## True once everything that can be seen from here exists.
func is_settled() -> bool:
	return _task == -1 and not _when_done.is_valid() and _find_next() == null


func _process(delta: float) -> void:
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _when_done.is_valid():
			_when_done.call()
			_when_done = Callable()
		else:
			_show_made()
		_wait = 0.0
	if not _changes.is_empty():
		var change: Array = _changes.pop_front()
		(change[2] as Callable).call()
		if change[0].ready.has(change[1]):
			# The old one stays in sight until the new one is there.
			_making = change[0]
			_making_key = change[1]
			_task = WorkerThreadPool.add_task(_make.bind(_making, _making_key), true, "Change small things")
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK_AGAIN
	_forget_far()
	_making = _find_next()
	if _making:
		_task = WorkerThreadPool.add_task(_make.bind(_making, _making_key), false, "Make small things")


func _make(layer: Layer, key: Vector2i) -> void:
	_made = layer.make.call(key)


func _show_made() -> void:
	var holder := Node3D.new()
	holder.name = "Square_%d_%d_%d" % [_layers.find(_making), _making_key.x, _making_key.y]
	for node: GeometryInstance3D in _made.nodes:
		_apply_level(node)
		holder.add_child(node)
	var boxes: Dictionary = _made.get("boxes", {})
	for size: Vector3 in boxes:
		holder.add_child(make_boxes("Solid", size, boxes[size]))
	add_child(holder)
	if _making.ready.has(_making_key):
		_making.ready[_making_key].queue_free()
	_making.ready[_making_key] = holder
	_made = {}


## The closest square that should be there and isn't. Leaves its key in _making_key.
func _find_next() -> Layer:
	var eye := _get_eye()
	var best: Layer = null
	var nearest := INF
	for layer in _layers:
		var reach := layer.visible_to * FARTHER[level] + AHEAD
		for key: Vector2i in layer.keys:
			var distance := _measure(layer, key, eye)
			if distance < reach and distance < nearest and not layer.ready.has(key):
				nearest = distance
				best = layer
				_making_key = key
	return best


func _forget_far(keep := KEEP) -> void:
	var eye := _get_eye()
	for layer in _layers:
		for key: Vector2i in layer.ready.keys():
			if _measure(layer, key, eye) > layer.visible_to * FARTHER[level] + AHEAD + keep:
				layer.ready[key].queue_free()
				layer.ready.erase(key)


## From your eyes to the closest edge of a square.
func _measure(layer: Layer, key: Vector2i, eye: Vector2) -> float:
	var low := Vector2(key) * layer.chunk_size
	return eye.distance_to(eye.clamp(low, low + Vector2.ONE * layer.chunk_size))


func _get_eye() -> Vector2:
	var camera := get_viewport().get_camera_3d()
	return Vector2(camera.global_position.x, camera.global_position.z) if camera else Vector2.ZERO


func _change_level(new_level: int) -> void:
	level = new_level
	_forget_far(0.0) # Lower graphics give their memory back at once.
	for layer in _layers:
		for holder: Node in layer.ready.values():
			for node in holder.get_children():
				if node is GeometryInstance3D:
					_apply_level(node)


func _apply_level(node: GeometryInstance3D) -> void:
	node.visibility_range_end = node.get_meta("visible_to") * FARTHER[level]
	var has_shadow: bool = node.get_meta("has_shadow") and level > 0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if has_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## One body with many solid boxes.
static func make_boxes(node_name: String, size: Vector3, places: Array[Transform3D]) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var body := StaticBody3D.new()
	body.name = node_name
	for place in places:
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = place
		body.add_child(collision)
	return body
