class_name CrashBits
## The small things that fly around in a crash: sparks, bits of glass, a hubcap, pieces of
## trim, and the smoke from a broken engine.

const BITS_LAST := 45.0        ## Seconds.
const MOST_BITS := 24
const MOST_PATCHES := 12

static var _bits: Array = []
static var _patches: Array = []
static var _meshes := {}
static var _is_warm := false


static func is_light() -> bool:
	return Handheld.is_on() or MountainLook.is_simple()


## The graphics card translates a shader the first time it draws it, and that makes the
## picture stop for a moment. So both are drawn once, as small as a grain of dust, when you
## first drive off, and not in the middle of your first crash.
static func warm_up(camera: Camera3D) -> void:
	if _is_warm or camera == null:
		return
	_is_warm = true
	for shader: Shader in [Damage.SCRATCHES, Damage.CRACKS]:
		var look := ShaderMaterial.new()
		look.shader = shader
		look.set_shader_parameter("mark_count", 1)
		var grain := QuadMesh.new()
		grain.size = Vector2.ONE * 0.002
		grain.material = look
		var drawn := MeshInstance3D.new()
		drawn.mesh = grain
		drawn.position = Vector3(0.0, 0.0, -0.6)
		camera.add_child(drawn)
		camera.get_tree().create_timer(0.5).timeout.connect(drawn.queue_free)


static func sparks(from: Node3D, where: Vector3, way: Vector3, amount: int) -> void:
	_burst(from, Bursts.make_sparks(amount / 2 if is_light() else amount, way), where)


## Little cubes of safety glass.
static func glass(from: Node3D, where: Vector3, amount: int) -> void:
	var shower := Bursts.make_sparks(amount / 2 if is_light() else amount, Vector3.UP)
	shower.lifetime = 0.9
	var move: ParticleProcessMaterial = shower.process_material
	move.spread = 75.0
	move.initial_velocity_min = 1.0
	move.initial_velocity_max = 4.0
	move.scale_min = 0.5
	move.scale_max = 1.4
	move.color_ramp = null
	var chip := QuadMesh.new()
	chip.size = Vector2(0.022, 0.026)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.80, 0.92, 0.92, 0.75)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.1
	chip.material = look
	shower.draw_pass_1 = chip
	_burst(from, shower, where)


## What is left on the road for a while: a patch of glitter.
static func litter(from: Node3D, where: Vector3) -> void:
	var space := from.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(where + Vector3.UP * 0.3, where + Vector3.DOWN * 2.5, CityBuilder.LAYER_WORLD)
	down.exclude = [(from as CollisionObject3D).get_rid()] if from is CollisionObject3D else []
	var ground := space.intersect_ray(down)
	if ground.is_empty() or ground.normal.y < 0.8 or not ground.collider is StaticBody3D:
		return
	if not _meshes.has("litter"):
		var kit := MeshKit.new()
		var dice := RandomNumberGenerator.new()
		dice.seed = 4
		for i in 70:
			var far := dice.randf() * dice.randf() * 1.5
			var spot := Vector3(far, 0.0, 0.0).rotated(Vector3.UP, dice.randf() * TAU) + Vector3.UP * dice.randf_range(0.006, 0.014)
			var turn := Basis(Vector3.UP, dice.randf() * TAU)
			var size := dice.randf_range(0.008, 0.024)
			var tilt := Vector3.UP * size * dice.randf_range(-0.4, 0.4)
			kit.quad("shard" if i % 4 else "car_red", spot, turn.x * size + tilt, -turn.z * size * 0.8)
		_meshes.litter = kit.make_mesh()
	var patch := MeshInstance3D.new()
	patch.mesh = _meshes.litter
	patch.visibility_range_end = 40.0
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_get_home(from).add_child(patch)
	patch.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), ground.position)
	_patches.append(patch)
	_keep(_patches, MOST_PATCHES)


## Throws a piece of the car away. "kind" is hubcap, trim or grille.
static func piece(from: Node3D, kind: String, where: Vector3, push: Vector3, paint := Color.WHITE) -> LooseThing:
	var key := "%s %s" % [kind, paint]
	if not _meshes.has(key):
		_meshes[key] = _make_piece(kind, paint)
	var size := (_meshes[key] as Mesh).get_aabb().size
	return loose(from, _meshes[key], size, Transform3D(Basis.from_euler(Vector3(randf(), randf() * TAU, randf())), where), push)


## Turns any mesh into something that lies around for a while. "place" is in the world.
static func loose(from: Node3D, mesh: Mesh, size: Vector3, place: Transform3D, push: Vector3, weight := 1.5) -> LooseThing:
	var body := LooseThing.new()
	body.sound = "weights"
	body.mass = weight
	body.collision_layer = CityBuilder.LAYER_LOOSE
	body.collision_mask = CityBuilder.LAYER_WORLD | CityBuilder.LAYER_MAP_EDGE
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.position = -mesh.get_aabb().get_center()
	look.visibility_range_end = 60.0
	body.add_child(look)
	var shape := BoxShape3D.new()
	shape.size = (size * 0.9).max(Vector3.ONE * 0.03)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	if from is PhysicsBody3D:
		body.add_collision_exception_with(from)
	_get_home(from).add_child(body)
	body.global_transform = place.translated_local(mesh.get_aabb().get_center())
	body.linear_velocity = push
	body.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))
	body.reset_physics_interpolation()
	_bits.append(body)
	_keep(_bits, MOST_BITS)
	return body


static func _make_piece(kind: String, paint: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	match kind:
		"hubcap":
			kit.bar("car_chrome", Vector3(0, 0, -0.008), Vector3(0, 0, 0.008), 0.21, 0.19, 18)
			for i in 5:
				var a := TAU * i / 5.0
				kit.box("car_dark", Vector3(cos(a) * 0.12, sin(a) * 0.12, 0.0), Vector3(0.05, 0.05, 0.022), Color.WHITE, Basis(Vector3.BACK, a))
		"trim":
			kit.box("car_paint", Vector3(-0.14, 0, 0), Vector3(0.30, 0.09, 0.015), paint, Basis(Vector3.UP, 0.18))
			kit.box("car_paint", Vector3(0.13, 0.006, 0), Vector3(0.26, 0.08, 0.015), paint, Basis(Vector3.UP, -0.22))
		"grille":
			for i in 4:
				kit.box("car_dark", Vector3(0, i * 0.03, 0), Vector3(0.34 - i * 0.05, 0.010, 0.02), Color.WHITE, Basis(Vector3.BACK, i * 0.05))
			for i in 3:
				kit.box("car_dark", Vector3((i - 1) * 0.10, 0.045, 0), Vector3(0.012, 0.10, 0.02))
	return kit.make_mesh()


static func make_engine_smoke() -> GPUParticles3D:
	var smoke := GPUParticles3D.new()
	smoke.amount = 9 if is_light() else 26
	smoke.lifetime = 2.4
	smoke.local_coords = false
	smoke.emitting = false
	smoke.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 7, 8))
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(0.45, 0.05, 0.25)
	move.direction = Vector3.UP
	move.spread = 16.0
	move.initial_velocity_min = 0.7
	move.initial_velocity_max = 1.5
	move.gravity = Vector3(0.25, 0.35, 0.1)
	move.scale_min = 0.5
	move.scale_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	var growing := CurveTexture.new()
	growing.curve = grow
	move.scale_curve = growing
	smoke.process_material = move
	smoke.draw_pass_1 = HelicopterParts.make_puff(1.1)
	return smoke


static func color_engine_smoke(smoke: GPUParticles3D, is_black: bool) -> void:
	var color := Color(0.07, 0.07, 0.075) if is_black else Color(0.86, 0.88, 0.90)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.55 if is_black else 0.34), Color(color, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	(smoke.process_material as ParticleProcessMaterial).color_ramp = ramp


static func _burst(from: Node3D, particles: GPUParticles3D, where: Vector3) -> void:
	_get_home(from).add_child(particles)
	particles.global_position = where
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


## Bits stay behind when the car drives on, so they belong to the place and not to the car.
static func _get_home(from: Node3D) -> Node:
	return from.get_parent()


static func _keep(list: Array, most: int) -> void:
	# Untyped, because some may be gone already.
	for thing: Variant in list.duplicate():
		if not is_instance_valid(thing) or thing.is_queued_for_deletion():
			list.erase(thing)
	while list.size() > most:
		list.pop_front().queue_free()
	var number: int = list.back().get_instance_id()
	(list.back() as Node).get_tree().create_timer(BITS_LAST).timeout.connect(_sweep.bind(number))


## What you picked up and carry stays yours.
static func _sweep(number: int) -> void:
	var thing := instance_from_id(number) as Node
	if thing and not (thing is RigidBody3D and (thing as RigidBody3D).freeze):
		thing.queue_free()
