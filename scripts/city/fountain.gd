@tool
class_name Fountain
extends Node3D
## The big fountain: stone, moving water, jets, drops, and its sound.
##
## The water reacts to you. Everything that steps or falls in makes ripples, which
## this script starts and shaders/water.gdshader draws. Balls float.

const WATER_LEVEL := 0.25        ## Above the ground, in meters.
const JETS := 12
const MOST_RIPPLES := 24         ## The same number as in the shader.
const RIPPLE_EVERY := 0.42       ## Meters walked between two ripples.
const GRAVITY := 9.8

var radius := 11.0

var _now := 0.0
var _water: ShaderMaterial
var _jet_look: ShaderMaterial
var _ripples := PackedVector4Array()
var _next_ripple := 0
## Where each thing in the water made its last ripple.
var _inside := {}


## Call this before adding it to the scene.
func setup(fountain: Dictionary) -> void:
	position = Vector3(fountain.x, CityBuilder.CURB_HEIGHT, fountain.z)
	radius = fountain.radius
	_ripples.resize(MOST_RIPPLES)

	var noise := _make_noise()
	_water = ShaderMaterial.new()
	_water.shader = load("res://shaders/water.gdshader")
	_water.set_shader_parameter("noise", noise)
	_jet_look = ShaderMaterial.new()
	_jet_look.shader = load("res://shaders/jet.gdshader")
	_jet_look.set_shader_parameter("noise", noise)
	_jet_look.render_priority = 1 # Drawn after the water, so it is on top.

	_build_stone()
	_build_water()
	_build_jets()
	_add_reflection()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = Sounds.get_loop("fountain")
	speaker.bus = &"Outdoors"
	speaker.unit_size = 7.0
	speaker.volume_db = -3.0
	speaker.max_db = -3.0
	speaker.max_distance = 60.0
	speaker.position.y = 1.0
	add_child(speaker)
	speaker.play()


func _process(delta: float) -> void:
	_now += delta
	_water.set_shader_parameter("now", _now)
	_jet_look.set_shader_parameter("now", _now)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.in_water = _follow(player, player.velocity)
	for thing: LooseThing in get_tree().get_nodes_in_group(LooseThing.GROUP):
		if thing.sleeping and not _inside.has(thing):
			continue
		if _follow(thing, thing.linear_velocity):
			_float(thing)


func is_in_water(point: Vector3) -> bool:
	var local := point - global_position
	return Vector2(local.x, local.z).length() < radius - 0.5 and local.y < WATER_LEVEL


## strength 1 is someone jumping in. A footstep is about 0.4.
func add_ripple(where: Vector3, strength: float) -> void:
	_ripples[_next_ripple] = Vector4(where.x - global_position.x, where.z - global_position.z, _now, strength)
	_next_ripple = (_next_ripple + 1) % MOST_RIPPLES
	_water.set_shader_parameter("ripples", _ripples)


# ---------- Things in the water ----------

## Makes ripples and splashes for one body. Returns whether it is in the water.
func _follow(body: Node3D, speed: Vector3) -> bool:
	var here := body.global_position
	if not is_in_water(here):
		_inside.erase(body)
		return false
	if not _inside.has(body):
		# It just got in. Falling faster means a bigger splash.
		var force := clampf(speed.length() / 5.0, 0.25, 1.0)
		var size := 1.0 if body is Player else 0.5
		add_ripple(here, force * size)
		_splash(here, force * size)
		Sounds.play("splash", self, here, linear_to_db(force * size) - 4.0, 35.0)
		_inside[body] = here
	elif here.distance_to(_inside[body]) > RIPPLE_EVERY:
		add_ripple(here, 0.45 if body is Player else 0.2)
		_inside[body] = here
	return true


## Water pushes up as hard as the weight of the water that was pushed away.
func _float(thing: LooseThing) -> void:
	var depth := clampf((global_position.y + WATER_LEVEL - thing.global_position.y) / 0.12 + 0.5, 0.0, 1.0)
	thing.apply_central_force(Vector3.UP * thing.mass * GRAVITY * thing.floats * depth)
	# Water slows things down, most of all when they bob up and down.
	thing.apply_central_force(-thing.linear_velocity * Vector3(0.6, 3.0, 0.6) * thing.mass * depth)


## A crown of drops that flies up and falls back.
func _splash(where: Vector3, strength: float) -> void:
	var drops := _make_drops(int(50 * strength) + 12, 0.7)
	var motion: ParticleProcessMaterial = drops.process_material
	motion.direction = Vector3.UP
	motion.spread = 38.0
	motion.initial_velocity_min = 1.2 * strength + 0.5
	motion.initial_velocity_max = 3.4 * strength + 0.6
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 0.22
	drops.one_shot = true
	drops.explosiveness = 0.95
	drops.finished.connect(drops.queue_free)
	add_child(drops)
	drops.global_position = Vector3(where.x, global_position.y + WATER_LEVEL, where.z)
	drops.emitting = true


# ---------- Building it ----------

func _build_stone() -> void:
	const SIDES := 64
	var granite := Color(0.80, 0.78, 0.74)
	var kit := MeshKit.new()
	kit.collide = true
	for i in SIDES:
		var turn := Basis(Vector3.UP, TAU * i / SIDES)
		var long := TAU * radius / SIDES + 0.03
		kit.box("stone", turn * Vector3(0, 0.22, radius - 0.3), Vector3(long, 0.44, 0.45), granite, turn)
		kit.box("stone", turn * Vector3(0, 0.47, radius - 0.3), Vector3(long + 0.02, 0.10, 0.65), granite, turn)
	kit.bar("stone", Vector3.ZERO, Vector3.UP * 0.8, 1.2, 0.9, 24, granite)
	# A small stone cap around each nozzle.
	for i in JETS:
		var nozzle := _get_nozzle(i)
		kit.bar("stone", nozzle * Vector3(1, 0, 1), nozzle, 0.16, 0.10, 10, granite)
	add_child(kit.make_node("Stone"))
	add_child(kit.make_body("StoneBody"))


func _build_water() -> void:
	const SIDES := 64
	var edge := radius - 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for i in SIDES:
		for angle: float in [-1.0, TAU * (i + 1) / SIDES, TAU * i / SIDES]:
			surface.add_vertex(Vector3.ZERO if angle < 0.0 else Vector3(sin(angle), 0.0, cos(angle)) * edge)
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = surface.commit()
	water.material_override = _water
	water.position.y = WATER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	_water.set_shader_parameter("radius", edge)
	_water.set_shader_parameter("jets", float(JETS))


func _build_jets() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var landing := 0.0
	for i in JETS:
		var inward := -(_get_nozzle(i) * Vector3(1, 0, 1)).normalized()
		var end := _add_arc(surface, _get_nozzle(i), Vector3.UP * 5.2 + inward * 3.4, 0.035, 0.17, i * 0.37)
		landing = Vector2(end.x, end.z).length()
	# The tall one in the middle is a bundle that falls apart in every direction.
	for i in 11:
		var out := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * (0.10 + 0.045 * i)
		_add_arc(surface, Vector3.UP * 0.8 + out * 0.25, Vector3.UP * (8.9 - 0.13 * i) + out, 0.06, 0.26, i * 0.61)
	var jets := MeshInstance3D.new()
	jets.name = "Jets"
	jets.mesh = surface.commit()
	jets.material_override = _jet_look
	jets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(jets)
	_water.set_shader_parameter("landing", landing)

	# Loose drops around the arcs, and spray where they come down.
	_add_spray(260, Vector3.UP * 0.9, 0.12, 0.12, 8.9, 3.0, 1.9)
	_add_spray(150, Vector3.UP * WATER_LEVEL, 0.2, 1.3, 1.9, 30.0, 0.45)
	_add_spray(420, Vector3.UP * WATER_LEVEL, landing - 0.25, landing + 0.25, 1.7, 30.0, 0.4)


func _get_nozzle(number: int) -> Vector3:
	return Basis(Vector3.UP, TAU * number / JETS) * Vector3(0, 0.36, radius - 1.2)


## A tube that follows the path of thrown water. Returns where it lands.
func _add_arc(surface: SurfaceTool, from: Vector3, speed: Vector3, thin: float, wide: float, seed_value: float) -> Vector3:
	const RINGS := 22
	const SIDES := 7
	# School physics again: solve height = 0 for the time in the air.
	var drop := from.y - WATER_LEVEL
	var air_time := (speed.y + sqrt(speed.y * speed.y + 2.0 * GRAVITY * drop)) / GRAVITY
	var side := speed.cross(Vector3.UP).normalized()
	var get_corner := func(ring: int, k: int) -> void:
		var t := air_time * ring / RINGS
		var center := from + speed * t + Vector3.DOWN * GRAVITY * t * t / 2.0
		var direction := (speed + Vector3.DOWN * GRAVITY * t).normalized()
		var up := side.cross(direction).normalized()
		var out := side.rotated(direction, TAU * k / SIDES) if up.is_zero_approx() else side * cos(TAU * k / SIDES) + up * sin(TAU * k / SIDES)
		surface.set_uv(Vector2(float(k) / SIDES, t))
		surface.set_color(Color(float(ring) / RINGS, fposmod(seed_value, 1.0), 0.0))
		surface.set_normal(out)
		surface.add_vertex(center + out * lerpf(thin, wide, float(ring) / RINGS))
	for ring in RINGS:
		for k in SIDES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				get_corner.call(ring + corner.x, k + corner.y)
	return from + speed * air_time


func _add_spray(amount: int, where: Vector3, inner: float, outer: float, speed: float, spread: float, life: float) -> void:
	var drops := _make_drops(amount, life)
	var motion: ParticleProcessMaterial = drops.process_material
	motion.direction = Vector3.UP
	motion.spread = spread
	motion.initial_velocity_min = speed * 0.5 if spread > 10.0 else speed * 0.93
	motion.initial_velocity_max = speed
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	motion.emission_ring_axis = Vector3.UP
	motion.emission_ring_height = 0.0
	motion.emission_ring_inner_radius = inner
	motion.emission_ring_radius = outer
	drops.position = where
	drops.preprocess = life
	drops.visibility_aabb = AABB(Vector3(-outer - 1, -1, -outer - 1), Vector3(outer * 2 + 2, 6, outer * 2 + 2))
	add_child(drops)


func _make_drops(amount: int, life: float) -> GPUParticles3D:
	var drop := SphereMesh.new()
	drop.radius = 0.010
	drop.height = 0.034
	drop.radial_segments = 5
	drop.rings = 2
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.90, 0.95, 0.98, 0.6)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 0.1
	look.backlight_enabled = true
	look.backlight = Color(0.6, 0.6, 0.6)
	look.render_priority = 1
	drop.material = look
	var motion := ParticleProcessMaterial.new()
	motion.gravity = Vector3.DOWN * GRAVITY
	motion.particle_flag_align_y = true # Stretched along the way they fly.
	motion.scale_min = 0.5
	motion.scale_max = 1.5
	var drops := GPUParticles3D.new()
	drops.amount = amount
	drops.lifetime = life
	drops.process_material = motion
	drops.draw_pass_1 = drop
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.visibility_range_end = 90.0
	return drops


## Takes one picture of the surroundings, so the water mirrors the Arch and the trees.
func _add_reflection() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(radius * 2.0, 3.0, radius * 2.0)
	probe.position.y = 1.2
	probe.origin_offset = Vector3(0.0, 0.9, radius * 0.55)
	probe.max_distance = 160.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	add_child(probe)


func _make_noise() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018
	noise.fractal_octaves = 3
	var picture := NoiseTexture2D.new()
	picture.width = 256
	picture.height = 256
	picture.seamless = true
	picture.generate_mipmaps = true
	picture.noise = noise
	return picture
