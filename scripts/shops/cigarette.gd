class_name Cigarette
extends Node3D
## A cigarette or cigar in a hand. It gets shorter, its tip glows, and smoke comes off it.

const STEPS := 6               ## It has this many lengths, which is enough to see it burn.

static var _meshes := {}

var is_lit := false

var _look := MeshInstance3D.new()
var _smoke: GPUParticles3D
var _item := "cigarette"
var _left := 1.0
var _glow_in := -1.0
var _glow_left := 0.0
var _ember := OmniLight3D.new()


## Between two fingers: the filter is on the side of the palm. In a closed hand the
## fingers are bent, so there it sits closer to the wrist.
func setup(item: String, is_closed := false) -> void:
	_item = item
	position = Vector3(0.108 if is_closed else 0.150, 0.056 if is_closed else 0.046, 0.022 if is_closed else 0.012)
	_look.layers = 1 | EnterableBuilding.INDOOR_LAYER
	_look.visibility_range_end = 30.0
	add_child(_look)
	_smoke = Puffs.make(Color(0.80, 0.80, 0.82, 0.34), 0.05, 0.35)
	_smoke.emitting = false
	add_child(_smoke)
	_ember.light_color = Color(1.0, 0.35, 0.10)
	_ember.light_energy = 0.0
	_ember.omni_range = 0.7
	_ember.visible = false
	add_child(_ember)
	show_left(1.0)


func set_lit(lit: bool) -> void:
	is_lit = lit
	_smoke.emitting = lit
	show_left(_left)


## The glowing end, measured from this node.
func get_tip() -> Vector3:
	return Vector3.DOWN * _get_length(ceilf(_left * STEPS) / STEPS)


func show_left(left: float) -> void:
	_left = clampf(left, 0.01, 1.0)
	_look.mesh = _get_mesh(_item, ceili(_left * STEPS), is_lit)
	_smoke.position = get_tip()
	_ember.position = get_tip()


## Burns brighter for a moment, while somebody pulls on it.
func glow(after: float, seconds: float) -> void:
	_glow_in = after
	_glow_left = seconds


func _process(delta: float) -> void:
	_glow_in -= delta
	if _glow_in <= 0.0 and _glow_left > 0.0:
		_glow_left -= delta
	_ember.visible = is_lit and _glow_in <= 0.0 and _glow_left > 0.0
	_ember.light_energy = 0.02


func _get_length(left: float) -> float:
	return 0.045 + 0.090 * left if _item == "cigar" else Smoking.FILTER + 0.006 + (Smoking.PAPER - 0.006) * left


func _get_mesh(item: String, step: int, lit: bool) -> Mesh:
	var key := "%s %d %s" % [item, step, lit]
	if not _meshes.has(key):
		var kit := MeshKit.new()
		var end := Vector3.DOWN * _get_length(float(step) / STEPS)
		var thick := 0.009 if item == "cigar" else 0.0042
		if item == "cigar":
			kit.bar("plain", Vector3.ZERO, end, thick, thick, 10, Goods.ALL[item].color)
			kit.bar("plain", Vector3.DOWN * 0.026, Vector3.DOWN * 0.040, thick * 1.06, thick * 1.06, 10, Color(0.80, 0.62, 0.20), false)
		else:
			kit.bar("plain", Vector3.ZERO, Vector3.DOWN * Smoking.FILTER, thick, thick, 8, Color(0.80, 0.52, 0.25))
			kit.bar("plain", Vector3.DOWN * Smoking.FILTER, end, thick * 0.96, thick * 0.96, 8, Color(0.95, 0.95, 0.93))
		if lit:
			kit.bar("brake_glow", end, end + Vector3.DOWN * 0.004, thick, thick * 0.95, 8)
			kit.bar("plain", end + Vector3.DOWN * 0.004, end + Vector3.DOWN * 0.009, thick * 0.9, thick * 0.55, 8, Color(0.52, 0.52, 0.52))
		_meshes[key] = kit.make_mesh()
	return _meshes[key]
