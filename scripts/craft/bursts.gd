class_name Bursts
## Particles that the graphics card moves by itself: sparks from iron, dust from broken
## wood and earth, and the water from a broken hydrant.

static func make_sparks(amount: int, way: Vector3) -> GPUParticles3D:
	var sparks := _make(amount, 0.55)
	var move: ParticleProcessMaterial = sparks.process_material
	move.direction = (way.normalized() + Vector3.UP * 0.8).normalized() if way else Vector3.UP
	move.spread = 50.0
	move.initial_velocity_min = 2.0
	move.initial_velocity_max = 7.5
	move.gravity = Vector3.DOWN * 12.0
	move.particle_flag_align_y = true
	move.color_ramp = _fade([Color(1.0, 0.95, 0.75), Color(1.0, 0.55, 0.12), Color(0.8, 0.15, 0.02, 0.0)])
	var streak := QuadMesh.new()
	streak.size = Vector2(0.012, 0.11)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(2.0, 2.0, 2.0)
	streak.material = look
	sparks.draw_pass_1 = streak
	return sparks


static func make_dust(amount: int, color: Color) -> GPUParticles3D:
	var dust := _make(amount, 1.5)
	var move: ParticleProcessMaterial = dust.process_material
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	move.emission_sphere_radius = 0.35
	move.direction = Vector3.UP
	move.spread = 80.0
	move.initial_velocity_min = 0.3
	move.initial_velocity_max = 1.6
	move.damping_min = 1.0
	move.damping_max = 1.6
	move.gravity = Vector3.UP * 0.1
	move.scale_min = 0.6
	move.scale_max = 1.6
	move.color_ramp = _fade([Color(color, 0.55), Color(color, 0.30), Color(color, 0.0)])
	dust.draw_pass_1 = HelicopterParts.make_puff(0.7)
	return dust


## Water straight up out of the ground, as high as a house door is wide open: about 7 m.
static func make_jet(amount: int) -> GPUParticles3D:
	var jet := _make(amount, 2.3)
	jet.one_shot = false
	jet.explosiveness = 0.0
	jet.visibility_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 10, 10))
	jet.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var move: ParticleProcessMaterial = jet.process_material
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	move.emission_sphere_radius = 0.07
	move.direction = Vector3.UP
	move.spread = 7.0
	move.initial_velocity_min = 8.0
	move.initial_velocity_max = 10.8
	move.gravity = Vector3.DOWN * 9.0
	move.scale_min = 0.5
	move.scale_max = 1.5
	move.color_ramp = _fade([Color(0.86, 0.93, 0.98, 0.75), Color(0.80, 0.90, 0.97, 0.5), Color(0.8, 0.9, 1.0, 0.0)])
	var drop := HelicopterParts.make_puff(0.34)
	drop.size = Vector2(0.17, 0.62)
	(drop.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	jet.draw_pass_1 = drop
	return jet


static func _make(amount: int, lifetime: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = maxi(amount, 3)
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.emitting = false
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 7, 8))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.process_material = ParticleProcessMaterial.new()
	return particles


static func _fade(colors: Array[Color]) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray(colors)
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	return ramp
