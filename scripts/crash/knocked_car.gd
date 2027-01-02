class_name KnockedCar
extends Car
## A parked car, or one from traffic, that somebody drove into. It is a real car in every way,
## and you can still get in and drive it.
##
## Drawing a car from nothing takes about a twentieth of a second on a computer, and more on
## a phone. In the middle of a crash you would feel that. So while you drive, the cars right
## in front of you are drawn ahead of time on another processor core, and kept here.

const KEPT := 10               ## How many kinds and colors are kept.

static var _store := {}        ## "type color taxi": its parts, or null while they are being made.
static var _order: Array[String] = []
static var _lock := Mutex.new()
static var _tasks: Array[int] = []


static func _get_key(car_type: String, color: Color, taxi: bool) -> String:
	return "%s %s %s" % [car_type, color.to_html(), taxi]


## Draws this kind of car in the background, if that hasn't happened yet.
static func prepare(car_type: String, color: Color, taxi: bool) -> void:
	var key := _get_key(car_type, color, taxi)
	_lock.lock()
	var is_known := _store.has(key)
	if not is_known:
		_store[key] = null
		_order.append(key)
		if _order.size() > KEPT:
			var oldest := _order[0]
			if _store[oldest] != null: # Never one that is still being made.
				_order.pop_front()
				_store.erase(oldest)
	_lock.unlock()
	if is_known:
		return
	_tasks = _tasks.filter(func(task: int) -> bool: return not _is_done(task))
	_tasks.append(WorkerThreadPool.add_task(_draw.bind(key, car_type, color, taxi), false, "Draw a car ahead of time"))
	var root := (Engine.get_main_loop() as SceneTree).root
	if not root.tree_exiting.is_connected(_finish):
		root.tree_exiting.connect(_finish)


static func _is_done(task: int) -> bool:
	if not WorkerThreadPool.is_task_completed(task):
		return false
	WorkerThreadPool.wait_for_task_completion(task) # Every task wants this, also a finished one.
	return true


## When the game closes, no car may be half drawn, or the game would hang.
static func _finish() -> void:
	for task in _tasks:
		Workers.wait_for(task)
	_tasks.clear()


static func _draw(key: String, car_type: String, color: Color, taxi: bool) -> void:
	var made := {}
	var parts := {
		body = CarParts.make_body(car_type, color, taxi, true), lid = CarParts.make_lid(car_type, color),
		left = CarParts.make_door(car_type, color, -1.0), right = CarParts.make_door(car_type, color, 1.0),
	}
	for part: String in parts:
		var scene := PackedScene.new()
		var root: Node = parts[part]
		for child: Node in root.find_children("*", "", true, false):
			child.owner = root
		scene.pack(root)
		root.free()
		made[part] = scene
	_lock.lock()
	_store[key] = made
	_lock.unlock()


func _get_part(part: String) -> Node3D:
	_lock.lock()
	var made: Variant = _store.get(_get_key(type, paint, label == "taxi"))
	_lock.unlock()
	return (made[part] as PackedScene).instantiate() if made != null else null


func _make_body() -> Node3D:
	var ready := _get_part("body")
	return ready if ready else super()


func _make_lid() -> Node3D:
	var ready := _get_part("lid")
	return ready if ready else super()


func _make_door(side: float) -> Node3D:
	var ready := _get_part("left" if side < 0.0 else "right")
	return ready if ready else super(side)
