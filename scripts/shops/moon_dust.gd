class_name MoonDust
extends Node
## Moon powder: throw a pinch in the air, and for a while you jump high and come down
## slowly, with glitter around your feet. It doesn't exist. Too bad.

const JUMP := 2.6              ## Times as high.
const FALL := 0.30             ## Of the usual pull.

var left := 0.0                ## Seconds.

var _player: Player
var _usual := Vector3.ZERO     ## jump_height, rise_gravity and fall_gravity without it.
var _trail: GPUParticles3D


func setup(player: Player) -> void:
	_player = player


func start(seconds: float) -> void:
	if left <= 0.0:
		_usual = Vector3(_player.jump_height, _player.rise_gravity, _player.fall_gravity)
		_player.jump_height *= JUMP
		_player.rise_gravity *= 0.55
		_player.fall_gravity *= FALL
		_trail = make_glitter(44, 1.3, 0.35)
		_trail.position.y = 0.15
		_player.add_child(_trail)
	left = maxf(left, seconds)
	burst(_player.get_parent(), _player.global_position + Vector3.UP * 1.7)
	Sounds.play("bike_bell", _player, _player.global_position + Vector3.UP * 1.5, -12.0, 12.0, 2.2)


func _process(delta: float) -> void:
	if left <= 0.0:
		return
	left -= delta
	# Nobody should drop out of the sky, so it only ends with your feet on the ground.
	if left <= 0.0 and not _player.is_on_floor() and _player.vehicle == null:
		left = 0.05
	elif left <= 0.0:
		_player.jump_height = _usual.x
		_player.rise_gravity = _usual.y
		_player.fall_gravity = _usual.z
		_trail.queue_free()
		Hud.find(self).announce("The moon powder wears off.")


static func burst(parent: Node3D, where: Vector3) -> void:
	var cloud := make_glitter(150, 1.6, 1.3)
	cloud.one_shot = true
	cloud.explosiveness = 0.85
	parent.add_child(cloud)
	cloud.global_position = where
	cloud.finished.connect(cloud.queue_free)
	cloud.emitting = true


static func make_glitter(amount: int, seconds: float, speed: float) -> GPUParticles3D:
	var glitter := GPUParticles3D.new()
	glitter.amount = amount
	glitter.lifetime = seconds
	glitter.local_coords = false
	glitter.visibility_range_end = 40.0
	glitter.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	move.emission_sphere_radius = 0.22
	move.spread = 180.0
	move.gravity = Vector3(0.0, -0.35, 0.0)
	move.initial_velocity_min = speed * 0.4
	move.initial_velocity_max = speed
	move.scale_min = 0.4
	move.color = Color(0.62, 0.76, 1.0)
	move.color_ramp = Puffs._fade()
	glitter.process_material = move
	glitter.draw_pass_1 = HelicopterParts.make_puff(0.075)
	return glitter
