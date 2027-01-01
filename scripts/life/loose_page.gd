class_name LoosePage
extends Node3D
## A sheet of paper the wind plays with. It trembles on the ground, and a gust
## carries it somewhere else, tumbling all the way.

const SPEED := 6.0             ## Meters per second in the air.

## How many times the wind still takes it away when you come close.
var gusts := 0
var number := 0
var is_flying := false

var _from := Vector3.ZERO
var _goal := Vector3.ZERO
var _way := 0.0                ## 0 is the start of a flight and 1 is the landing.
var _seconds := 1.0
var _time := randf() * 10.0    ## So no two pages tremble together.
var _turn := randf() * TAU

static var _mesh: ArrayMesh


func _ready() -> void:
	var sheet := make_sheet()
	sheet.visibility_range_end = 60.0
	add_child(sheet)


## All pages share one shape, so the phone only has to remember it once.
static func make_sheet() -> MeshInstance3D:
	if _mesh == null:
		var kit := MeshKit.new()
		var paper := Color(0.96, 0.95, 0.90)
		# Three strips at different angles look like one curled sheet.
		for strip: Array in [[-0.125, 0.022, 0.35], [0.0, 0.0, 0.0], [0.125, 0.022, -0.35]]:
			kit.box("plain", Vector3(0.0, strip[1], strip[0]), Vector3(0.28, 0.003, 0.13), paper, Basis(Vector3.RIGHT, strip[2]))
		for line in 4:
			kit.box("plain", Vector3(-0.02, 0.002, -0.045 + line * 0.03), Vector3(0.18, 0.002, 0.008), Color(0.22, 0.22, 0.28))
		_mesh = kit.make_mesh()
	var sheet := MeshInstance3D.new()
	sheet.mesh = _mesh
	return sheet


func fly_to(where: Vector3) -> void:
	_from = global_position
	_goal = where
	_way = 0.0
	_seconds = maxf(_from.distance_to(_goal) / SPEED, 0.9)
	is_flying = true


func _process(delta: float) -> void:
	_time += delta
	if not is_flying:
		# The wind lifts one edge, and lets it go again.
		rotation = Vector3(maxf(sin(_time * 7.0), 0.0) * 0.16, _turn, sin(_time * 11.0) * 0.07)
		return
	_way = minf(_way + delta / _seconds, 1.0)
	var height := sin(_way * PI) * minf(0.8 + _from.distance_to(_goal) * 0.14, 3.5)
	var sway := (_goal - _from).cross(Vector3.UP).normalized() * sin(_way * TAU * 1.5) * 0.7 * (1.0 - _way)
	global_position = _from.lerp(_goal, smoothstep(0.0, 1.0, _way)) + Vector3.UP * height + sway
	var spin := 1.0 - _way * _way # It calms down before it lands.
	rotation = Vector3(sin(_time * 8.0) * 1.3 * spin, _turn + _time * 2.0 * spin, sin(_time * 5.0) * spin)
	if _way >= 1.0:
		is_flying = false
		_turn = rotation.y
