class_name TrafficLight
extends Node3D
## A yellow New York traffic light on a pole, with an arm over the street.

const HIGH := 5.1
const COLORS: Array[String] = ["green_glow", "amber_glow", "brake_glow"]

var lane: Traffic.Lane

var _lit: MeshInstance3D
var _shown := -1

static var _lamps: Array[ArrayMesh] = []


## "direction" is where the cars it is for are going.
func setup(new_lane: Traffic.Lane, spot: Vector3, direction: Vector3) -> void:
	lane = new_lane
	position = spot
	# +Z looks at the cars that arrive, so -X is over their lane.
	rotation.y = atan2(-direction.x, -direction.z)
	var reach := minf(Vector2(spot.x - lane.points[-1].x, spot.z - lane.points[-1].z).length(), 5.0)
	var kit := MeshKit.new()
	var steel := Color(0.30, 0.32, 0.32)
	var yellow := Color(0.86, 0.62, 0.08)
	kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.45, 0), 0.17, 0.13, 8, steel)
	kit.bar("painted_metal", Vector3(0, 0.45, 0), Vector3(0, HIGH + 0.55, 0), 0.085, 0.06, 10, steel)
	kit.bar("painted_metal", Vector3(0, HIGH + 0.35, 0), Vector3(-reach, HIGH + 0.62, 0), 0.045, 0.035, 8, steel)
	kit.bar("painted_metal", Vector3(0, HIGH - 0.6, 0), Vector3(-reach * 0.45, HIGH + 0.46, 0), 0.02, 0.02, 6, steel)
	kit.bar("painted_metal", Vector3(-reach, HIGH + 0.62, 0), Vector3(-reach, HIGH + 0.42, 0), 0.03, 0.03, 6, steel)
	kit.box("painted_metal", Vector3(-reach, HIGH, 0), Vector3(0.34, 0.92, 0.22), yellow)
	for i in 3:
		var y := HIGH + (i - 1) * 0.29
		kit.bar("car_dark", Vector3(-reach, y, 0.10), Vector3(-reach, y, 0.118), 0.108, 0.108, 16)
		# A little roof over each lamp, against the sun.
		for k in 7:
			var a := PI * (k / 6.0)
			kit.box("painted_metal", Vector3(-reach + cos(a) * 0.12, y + sin(a) * 0.12, 0.19), Vector3(0.065, 0.012, 0.18), yellow.darkened(0.15), Basis(Vector3.BACK, a + PI / 2.0))
	var look := kit.make_node("Look")
	look.visibility_range_end = 170.0
	add_child(look)
	_lit = MeshInstance3D.new()
	_lit.position = Vector3(-reach, HIGH, 0.12)
	_lit.visibility_range_end = 170.0
	add_child(_lit)
	if _lamps.is_empty():
		for i in 3:
			var lamp := MeshKit.new()
			lamp.bar(COLORS[i], Vector3(0, (i - 1) * 0.29, 0), Vector3(0, (i - 1) * 0.29, 0.02), 0.10, 0.07, 16)
			_lamps.append(lamp.make_mesh())


func show_light(light: Traffic.Light) -> void:
	if light != _shown:
		_shown = light
		_lit.mesh = _lamps[light]
