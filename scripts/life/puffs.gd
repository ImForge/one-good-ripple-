class_name Puffs
## Smoke from a cigarette, and the breath after it.

## A thin, steady trail. "size" is in meters and "speed" in meters per second.
static func make(color: Color, size: float, speed: float) -> GPUParticles3D:
	var puffs := GPUParticles3D.new()
	puffs.amount = 14
	puffs.lifetime = 1.8
	puffs.local_coords = false
	puffs.visibility_range_end = 25.0
	puffs.visibility_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 3, 2))
	var move := ParticleProcessMaterial.new()
	move.direction = Vector3.UP
	move.spread = 9.0
	move.gravity = Vector3(0.05, 0.12, 0.03)
	move.initial_velocity_min = speed * 0.4
	move.initial_velocity_max = speed * 0.7
	move.scale_curve = _grow()
	move.color = color
	move.color_ramp = _fade()
	puffs.process_material = move
	puffs.draw_pass_1 = HelicopterParts.make_puff(size)
	return puffs


## One breath out, in front of a face.
static func breathe(parent: Node3D, where: Vector3, way: Vector3) -> void:
	var puffs := make(Color(0.85, 0.85, 0.87, 0.42), 0.16, 0.6)
	puffs.one_shot = true
	puffs.explosiveness = 0.55
	puffs.amount = 16
	var move: ParticleProcessMaterial = puffs.process_material
	move.direction = (way + Vector3.UP * 0.25).normalized()
	move.spread = 13.0
	parent.add_child(puffs)
	puffs.global_position = where
	puffs.finished.connect(puffs.queue_free)
	puffs.emitting = true


static func _grow() -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = 3.0
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(1.0, 3.0))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


static func _fade() -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.9))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture
