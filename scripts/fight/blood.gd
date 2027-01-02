class_name Blood
extends MultiMeshInstance3D
## Drops that fly when a hit lands, and the spots they leave on the ground.
##
## Like the footprints in the snow there is a fixed number of spots, and the oldest one
## is always used again. They never get more and never slow the game down.

const AMOUNT := 60
const LASTS := 100.0           ## Seconds until a spot has faded.
const MOST_BURSTS := 4

static var _bursts := 0
static var _drop_mesh: SphereMesh

var stamped := 0

var _next := 0
var _clock := 0.0
var _look := ShaderMaterial.new()


## "way" is where the hit pushes. Small hits give a few drops, and hard ones more.
static func spray(who: Node3D, way: Vector3, damage: float) -> void:
	if damage < 6.0 or not who.is_inside_tree():
		return
	var world := who.get_parent()
	var mouth := who.global_position + Vector3.UP * 1.56
	if _bursts < MOST_BURSTS:
		_bursts += 1
		var drops := _make_drops(clampi(roundi(damage * 0.7), 6, 22), way)
		drops.tree_exited.connect(func() -> void: _bursts -= 1)
		world.add_child(drops)
		drops.global_position = mouth + way.normalized() * 0.1
		drops.finished.connect(drops.queue_free)
		drops.emitting = true
	if damage < 9.0 and randf() < 0.5:
		return
	var spot := mouth + Vector3(way.x, 0.0, way.z).normalized() * randf_range(0.2, 0.8) + Vector3(randf_range(-0.25, 0.25), 0.0, randf_range(-0.25, 0.25))
	var query := PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * 3.0, CityBuilder.LAYER_WORLD)
	var ground := who.get_world_3d().direct_space_state.intersect_ray(query)
	if ground and ground.normal.y > 0.8:
		_find(world).stamp(ground.position, 0.20 + damage * 0.009)


static func _find(world: Node) -> Blood:
	var marks := world.get_node_or_null("BloodMarks") as Blood
	if marks == null:
		marks = Blood.new()
		marks.name = "BloodMarks"
		world.add_child(marks)
	return marks


func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_look.shader = preload("res://shaders/blood_mark.gdshader")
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
	top_level = true
	custom_aabb = AABB(Vector3(-2000, -60, -2000), Vector3(4000, 400, 4000))
	layers = 1 | EnterableBuilding.INDOOR_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	_clock += delta * (1.0 + Weather.get_rain(self) * 7.0 + Weather.get_snow(self) * 3.0)
	_look.set_shader_parameter("now", _clock)


func stamp(where: Vector3, size: float) -> void:
	stamped += 1
	var turn := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * minf(size, 0.55))
	# A hair higher each time, or two spots on one place would flicker.
	multimesh.set_instance_transform(_next, Transform3D(turn, where + Vector3.UP * (0.012 + 0.0001 * _next)))
	multimesh.set_instance_custom_data(_next, Color(_clock, randf(), randf()))
	_next = (_next + 1) % AMOUNT


static func _make_drops(amount: int, way: Vector3) -> GPUParticles3D:
	var drops := Bursts._make(amount, 0.6)
	var move: ParticleProcessMaterial = drops.process_material
	move.direction = (way.normalized() + Vector3.UP * 0.45).normalized()
	move.spread = 32.0
	move.initial_velocity_min = 0.8
	move.initial_velocity_max = 3.4
	move.gravity = Vector3.DOWN * 9.8
	move.scale_min = 0.4
	move.scale_max = 1.3
	move.particle_flag_align_y = true
	drops.visibility_range_end = 30.0
	if _drop_mesh == null:
		_drop_mesh = SphereMesh.new() # Stretched to a drop, with very few corners.
		_drop_mesh.radius = 0.006
		_drop_mesh.height = 0.026
		_drop_mesh.radial_segments = 6
		_drop_mesh.rings = 3
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(0.36, 0.015, 0.015)
		look.roughness = 0.2
		_drop_mesh.material = look
	drops.draw_pass_1 = _drop_mesh
	return drops
