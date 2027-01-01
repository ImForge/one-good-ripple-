class_name SnowTracks
extends MultiMeshInstance3D
## Footprints in the snow. There is a fixed number of them, and the oldest one is
## always used again, so they never get more and never slow the game down.

const AMOUNT := 400
const LASTS := 90.0            ## Seconds until new snow has filled one.
const SOLE := Vector2(0.13, 0.32)

## All the steps so far.
var stamped := 0

var _next := 0
var _clock := 0.0
var _is_left := false
var _look := ShaderMaterial.new()


func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = SOLE
	_look.shader = preload("res://shaders/footprint.gdshader")
	_look.set_shader_parameter("lasts", LASTS)
	quad.material = _look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = AMOUNT
	for i in AMOUNT:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.DOWN * 50.0))
		multimesh.set_instance_custom_data(i, Color(-1000.0, 0, 0))
	custom_aabb = AABB(Vector3(-2000, -60, -2000), Vector3(4000, 200, 4000))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	_clock += delta
	_look.set_shader_parameter("now", _clock)


## One step. Left and right feet take turns.
func stamp(where: Vector3, facing: float) -> void:
	_is_left = not _is_left
	stamped += 1
	var turn := Basis(Vector3.UP, facing)
	var spot := where + turn * Vector3(-0.10 if _is_left else 0.10, 0.018, 0.0)
	multimesh.set_instance_transform(_next, Transform3D(turn, spot))
	multimesh.set_instance_custom_data(_next, Color(_clock, 0, 0))
	_next = (_next + 1) % AMOUNT

