class_name CityAir
extends Node3D
## Air you can see: volumetric light.
##
## On a computer the streets are filled with thin fog, and the sun, the trees and the lamps
## shine into it, so you get real beams. Phones can't do that. They get soft sheets
## of light that lean toward the sun between the trees, and a cone under every lamp close
## to you. Indoors, dust floats in the light.

const BEAMS := 9
const CONES := 10
const TREES_SEEN := 46.0

var _sun: DirectionalLight3D
var _environment: Environment
var _graphics: Graphics
var _player: Player
var _day: DayTime
var _weather: Weather
var _beams: Array[MeshInstance3D] = []
var _beam_look := ShaderMaterial.new()
var _cones: MultiMeshInstance3D
var _cone_look := ShaderMaterial.new()
var _trees := Nearby.new()
var _tree_places: Array[Vector3] = []
var _dust: GPUParticles3D
var _wait := 0.0


func _ready() -> void:
	var city := get_tree().get_first_node_in_group("graphics").get_parent()
	_sun = city.get_node("Sun")
	_environment = (city.get_node("WorldEnvironment") as WorldEnvironment).environment
	_graphics = city.get_node("Graphics")
	_player = city.get_node("Player")
	_day = DayTime.find(self)
	_weather = Weather.find(self)
	var builder := get_tree().get_first_node_in_group("city_builder") as CityBuilder
	for tree: Array in builder.tree_places:
		var place: Transform3D = tree[0]
		_trees.add(_tree_places.size(), place.origin)
		_tree_places.append(place * Vector3(0.0, 4.5, 0.0))
	_make_beams()
	_make_cones()
	_make_dust()
	_graphics.changed.connect(func(_name: String) -> void: _set_fog.call_deferred())
	_set_fog()


## Does the graphics card fill the air by itself?
func has_fog() -> bool:
	return _environment.volumetric_fog_enabled and not MountainLook.is_simple()


## "High" always had thin fog. Medium gets it now as well, over a shorter distance.
func _set_fog() -> void:
	_environment.volumetric_fog_enabled = _graphics.level >= 1 and not MountainLook.is_simple() and not Handheld.is_on()
	_environment.volumetric_fog_length = 130.0 if _graphics.level == 1 else 180.0
	_environment.volumetric_fog_anisotropy = 0.6
	_environment.volumetric_fog_ambient_inject = 0.05


func _make_beams() -> void:
	_beam_look.shader = preload("res://shaders/craft/street_beam.gdshader")
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.6, 11.0)
	for i in BEAMS:
		var beam := MeshInstance3D.new()
		beam.mesh = sheet
		beam.material_override = _beam_look
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		add_child(beam)
		_beams.append(beam)


func _make_cones() -> void:
	_cone_look.shader = preload("res://shaders/craft/lamp_cone.gdshader")
	# An open cone, 5.5 m tall, hanging from y = 0.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + corner.x) / 14.0)
			tool.set_normal(out)
			tool.set_uv(Vector2((i + corner.x) / 14.0, corner.y))
			tool.add_vertex(out * lerpf(0.16, 2.5, corner.y) + Vector3.DOWN * 5.4 * corner.y)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = tool.commit()
	many.instance_count = CONES
	many.visible_instance_count = 0
	many.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	_cones = MultiMeshInstance3D.new()
	_cones.name = "LampCones"
	_cones.multimesh = many
	_cones.material_override = _cone_look
	_cones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cones)


## Specks that drift through a room when the sun is up.
func _make_dust() -> void:
	_dust = GPUParticles3D.new()
	_dust.name = "Dust"
	_dust.amount = 36 if MountainLook.is_simple() else 110
	_dust.lifetime = 9.0
	_dust.preprocess = 6.0
	_dust.local_coords = false
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.visibility_aabb = AABB(Vector3(-5, -3, -5), Vector3(10, 6, 10))
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(3.2, 1.3, 3.2)
	move.direction = Vector3(0.4, 0.2, 0.3)
	move.spread = 180.0
	move.initial_velocity_min = 0.02
	move.initial_velocity_max = 0.09
	move.gravity = Vector3.ZERO
	move.color_ramp = Bursts._fade([Color(1, 0.96, 0.86, 0.0), Color(1, 0.96, 0.86, 0.5), Color(1, 0.96, 0.86, 0.0)])
	_dust.process_material = move
	_dust.draw_pass_1 = HelicopterParts.make_puff(0.011)
	_dust.emitting = false
	_dust.visible = false
	add_child(_dust)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.3
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var low := 1.0 - smoothstep(0.35, 0.85, _sun.global_basis.z.y) # Morning and evening air is thicker.
	var gloom := _weather.gloom if _weather else 0.0
	if has_fog():
		_environment.volumetric_fog_density = lerpf(0.0014, 0.0032, low * (1.0 - gloom * 0.6)) + (_weather.fog if _weather else 0.0) * 0.010
	_place_beams(camera, low, gloom)
	_place_cones(gloom)
	var is_dusty := _player.is_indoors and _day.night < 0.5
	_dust.visible = is_dusty
	_dust.emitting = is_dusty
	if is_dusty:
		_dust.global_position = camera.global_position - camera.global_basis.z * 1.5


## The sun falls through the gaps between the trees in front of you.
func _place_beams(camera: Camera3D, low: float, gloom: float) -> void:
	var to_sun := _sun.global_basis.z
	var strength := clampf(_sun.light_energy, 0.0, 1.3) * (1.0 - gloom) * (1.0 - _day.night) * smoothstep(0.05, 0.22, to_sun.y) * lerpf(0.10, 0.20, low)
	var is_on := not has_fog() and strength > 0.004 and not _player.is_indoors
	var places := []
	if is_on:
		for number in _trees.find(camera.global_position, TREES_SEEN):
			var place := _tree_places[number]
			var far := place.distance_to(camera.global_position)
			if far > 8.0 and far < TREES_SEEN and camera.is_position_in_frustum(place):
				places.append(place)
		places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(camera.global_position) < b.distance_squared_to(camera.global_position))
	_beam_look.set_shader_parameter("light", _sun.light_color)
	_beam_look.set_shader_parameter("strength", strength)
	to_sun.y = maxf(to_sun.y, 0.42)
	to_sun = to_sun.normalized()
	for i in _beams.size():
		_beams[i].visible = i < places.size()
		if i >= places.size():
			continue
		var place: Vector3 = places[i]
		# Where it starts depends on the tree, so it stays there while you walk.
		var shift := Vector3(sin(place.x * 3.1), 0.0, cos(place.z * 2.3)) * 1.9
		var side := to_sun.cross(camera.global_position - place).normalized()
		_beams[i].global_transform = Transform3D(Basis(side, to_sun, side.cross(to_sun)), place + shift)


func _place_cones(gloom: float) -> void:
	var many := _cones.multimesh
	var number := 0
	if not has_fog():
		for lamp in _day.get_shining():
			if number < CONES:
				many.set_instance_transform(number, Transform3D(Basis.IDENTITY, lamp.global_position + Vector3.UP * 0.15))
				number += 1
	many.visible_instance_count = number
	_cone_look.set_shader_parameter("strength", lerpf(0.075, 0.19, clampf(gloom, 0.0, 1.0)) * _day.night)
