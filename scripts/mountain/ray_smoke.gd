class_name RaySmoke
extends MeshInstance3D
## Smoke that is really made of air: shaders/mountain/smoke.gdshader walks a ray through
## this box for every pixel. Put it where the smoke comes out.

var flow := Vector3.BACK       ## The way the wind takes it, on this node.
var speed := 2.0               ## Meters per second.
var thickness := 0.0
var climb := 1.2               ## How fast the swirls rise.

var _material := ShaderMaterial.new()
var _moved := Vector3.ZERO
var _sun: DirectionalLight3D


## A trail from a chimney. "reach" is how many meters it goes, and "width" the chimney's.
static func make_trail(reach: float, width: float, rise: float, tint: Color) -> RaySmoke:
	var smoke := RaySmoke.new()
	var tall := rise * sqrt(reach) + reach * 0.17 + 0.5
	var wide := width + reach * 0.17
	# The box starts just before the chimney.
	smoke._set_box(Vector3(wide, tall / 2.0 + 0.5, reach / 2.0 + width), Vector3(0.0, tall / 2.0 - 0.3, reach / 2.0))
	smoke._material.set_shader_parameter("reach", reach)
	smoke._material.set_shader_parameter("rise", rise)
	smoke._material.set_shader_parameter("from_width", width)
	smoke._material.set_shader_parameter("noise_size", 1.2 + reach * 0.13)
	smoke._material.set_shader_parameter("tint", tint)
	smoke.visibility_range_end = 320.0
	return smoke


## A cloud that hangs in the air.
static func make_cloud(half: Vector3, thickness: float, tint: Color) -> RaySmoke:
	var smoke := RaySmoke.new()
	smoke._set_box(half, Vector3.ZERO)
	smoke._material.set_shader_parameter("is_cloud", true)
	smoke._material.set_shader_parameter("thickness", thickness)
	smoke._material.set_shader_parameter("noise_size", 11.0)
	smoke._material.set_shader_parameter("tint", tint)
	return smoke


func _init() -> void:
	_material.shader = preload("res://shaders/mountain/smoke.gdshader")
	_material.set_shader_parameter("noise", LandMap.get_smoke_block())
	# A phone takes fewer, longer steps. The smoke gets grainier, but it stays the same smoke.
	_material.set_shader_parameter("steps", 10 if MountainLook.is_phone() else 28)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _set_box(half: Vector3, middle: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = half * 2.0
	mesh = box
	# The ray starts from the middle of the box, so the chimney is at minus its offset.
	set_meta("offset", middle)
	_material.set_shader_parameter("half_size", half)
	_material.set_shader_parameter("mouth", -middle)


## Where the chimney's opening is, on the parent.
func put(mouth: Vector3) -> void:
	position = mouth + basis * (get_meta("offset") as Vector3)


func set_thickness(amount: float) -> void:
	thickness = amount
	_material.set_shader_parameter("thickness", amount)
	visible = amount > 0.01


func _ready() -> void:
	var place := get_tree().get_first_node_in_group("mountain") # The city has its own sun.
	if place == null:
		place = DayTime.find(self).get_parent()
	_sun = place.get_node("Sun")


func _process(delta: float) -> void:
	_moved += (flow * speed + Vector3.UP * climb) * delta
	# The noise repeats, so this can start over without anybody seeing it.
	_material.set_shader_parameter("moved", _moved)
	_material.set_shader_parameter("sun_way", _sun.global_basis.z)
	_material.set_shader_parameter("sun_light", _sun.light_color * minf(_sun.light_energy, 1.6) * 0.62)
	var night := DayTime.get_night(self)
	_material.set_shader_parameter("sky_light", Color(0.56, 0.64, 0.76).lerp(Color(0.05, 0.06, 0.10), night))
