class_name LightLoad
extends Node
## Makes the same city lighter for a phone. On a computer this removes itself.
##
## Nothing is taken out of the game. Small things disappear a little closer to you,
## fewer strangers walk around at once, and the picture gets a bit less sharp whenever
## the phone can't keep up, and sharp again when it can.

const NEARER := 0.6            ## Things are drawn up to this part of their usual distance.
const SMALLEST := 18.0         ## What is only seen from closer than this stays as it is.
const DETAIL_ENDS := 130.0     ## For window sills and trees, which have no limit of their own.

## How tall the 3D picture is, in pixels, for low, medium and high graphics.
## The words and buttons on top are always sharp.
const TALL: Array[float] = [600.0, 720.0, 1000.0]
const LOWEST := 400.0
const WANTED_FPS := 40.0       ## Less sharp below this...
const PLENTY_FPS := 54.0       ## ...and sharper again above this.
## Keeping everybody's clothes and faces ready takes about 200 MB. Phones with less
## memory than this (in bytes) only load people when they turn up.
const ENOUGH_MEMORY := 3.5e9

var _graphics: Graphics
var _sharpness := 1.0
var _wait := 4.0               ## The first seconds are always slow.
var _waiting: Array[GeometryInstance3D] = []


func _enter_tree() -> void:
	# Before anything else is built, so we see every part of the city arrive.
	if Handheld.is_on():
		get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _ready() -> void:
	if not Handheld.is_on():
		queue_free()
		return
	var city := get_parent()
	_graphics = city.get_node("Graphics")
	_set_amounts(city.get_node_or_null("Crowd"), "amounts", [18, 26, 40])
	_set_amounts(city.get_node_or_null("Crowd"), "far_amounts", [70, 110, 170])
	_set_amounts(city.get_node_or_null("Traffic"), "amounts", [12, 16, 22])
	_set_amounts(city.get_node_or_null("Weather"), "drops", [500, 900, 1600])
	_set_amounts(city.get_node_or_null("DayTime"), "lamp_amounts", [5, 8, 12])
	var memory: int = OS.get_memory_info().get("physical", -1)
	var preloader := city.get_node_or_null("Preloader")
	if preloader and memory > 0 and memory < ENOUGH_MEMORY:
		preloader.queue_free()
	_graphics.changed.connect(func(_name: String) -> void:
		_sharpness = 1.0
		_sharpen())
	_sharpen()


func _set_amounts(node: Node, what: String, amounts: Array[int]) -> void:
	if node:
		node.set(what, amounts)


func _process(delta: float) -> void:
	for node in _waiting:
		if is_instance_valid(node):
			_bring_closer(node)
	_waiting.clear()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.5
	adjust(Engine.get_frames_per_second())


## Changes the sharpness a little, depending on how fast the phone is.
func adjust(fps: float) -> void:
	var before := _sharpness
	if fps < WANTED_FPS:
		_sharpness = maxf(_sharpness - (0.16 if fps < WANTED_FPS * 0.6 else 0.08), LOWEST / TALL[_graphics.level])
	elif fps > PLENTY_FPS:
		_sharpness = minf(_sharpness + 0.04, 1.0)
	if _sharpness != before:
		_sharpen()


func _sharpen() -> void:
	var screen := float(maxi(get_window().size.y, 1))
	get_viewport().scaling_3d_scale = clampf(TALL[_graphics.level] * _sharpness / screen, 0.25, 1.0)


## Whoever adds something often sets its distance right after, so we look a moment later.
func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D:
		_waiting.append(node)


func _bring_closer(node: GeometryInstance3D) -> void:
	if node.has_meta("is_nearer"):
		return
	node.set_meta("is_nearer", true)
	if node.visibility_range_end > SMALLEST:
		node.visibility_range_end *= NEARER
		node.visibility_range_begin *= NEARER
	elif node.visibility_range_end == 0.0 and (node.name.begins_with("Trees_") or node.name.begins_with("BuildingDetail")):
		node.visibility_range_end = DETAIL_ENDS
