class_name Confetti
## One burst of colored paper. It cleans up after itself.

const COLORS: Array[Color] = [
	Color(0.95, 0.26, 0.36), Color(0.99, 0.78, 0.18), Color(0.20, 0.66, 0.90),
	Color(0.35, 0.78, 0.42), Color(0.70, 0.42, 0.88),
]


static func burst(parent: Node3D, where: Vector3, amount := 70) -> void:
	var paper := GPUParticles3D.new()
	paper.amount = amount
	paper.lifetime = 2.8
	paper.one_shot = true
	paper.explosiveness = 0.95
	paper.local_coords = false
	paper.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 7, 8))
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var move := ParticleProcessMaterial.new()
	move.direction = Vector3.UP
	move.spread = 38.0
	move.initial_velocity_min = 2.5
	move.initial_velocity_max = 5.5
	move.gravity = Vector3(0.3, -3.2, 0.1) # Paper falls slowly.
	move.damping_min = 0.6
	move.damping_max = 1.4
	move.angle_min = -180.0
	move.angle_max = 180.0
	move.angular_velocity_min = -400.0
	move.angular_velocity_max = 400.0
	move.color_initial_ramp = _make_colors()
	paper.process_material = move

	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.roughness = 0.9
	var piece := QuadMesh.new()
	piece.size = Vector2(0.05, 0.03)
	piece.material = look
	paper.draw_pass_1 = piece

	parent.add_child(paper)
	paper.global_position = where
	paper.finished.connect(paper.queue_free)
	paper.emitting = true


static func _make_colors() -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var starts := PackedFloat32Array()
	for i in COLORS.size():
		starts.append(float(i) / COLORS.size())
	gradient.offsets = starts
	gradient.colors = PackedColorArray(COLORS)
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture
