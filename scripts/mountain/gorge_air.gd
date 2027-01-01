class_name GorgeAir
extends Node3D
## Light you can see in the air of the gorge.
##
## On a computer the gorge is filled with real volumetric fog: thin air that the sun
## shines through and that the cliffs throw shadows into. Phones can't do that, so there
## a row of soft sheets leans toward the sun instead.

const BEAMS := 11

var _sun: DirectionalLight3D
var _environment: Environment
var _graphics: Graphics
var _weather: MountainWeather
var _beams: Array[MeshInstance3D] = []
var _beam_look: ShaderMaterial
var _mist: Array[FogVolume] = []


func build(mountain: Node3D) -> void:
	_sun = mountain.get_node("Sun")
	_environment = (mountain.get_node("WorldEnvironment") as WorldEnvironment).environment
	_graphics = mountain.get_node("Graphics")
	_weather = mountain.get_node("Weather")
	if MountainLook.is_simple():
		_make_beams()
		return
	_make_mist()
	_graphics.changed.connect(func(_name: String) -> void: _set_fog())
	_set_fog()


## Graphics only switches volumetric fog on at "high", for the city. Here it is what the
## gorge is about, so "medium" gets it too.
func _set_fog() -> void:
	_environment.volumetric_fog_enabled = _graphics.level >= 1
	_environment.volumetric_fog_density = 0.0009
	_environment.volumetric_fog_length = 260.0
	_environment.volumetric_fog_anisotropy = 0.55
	_environment.volumetric_fog_ambient_inject = 0.25
	_environment.volumetric_fog_detail_spread = 1.6
	_environment.volumetric_fog_temporal_reprojection_enabled = true


func _make_mist() -> void:
	var wisps := FogMaterial.new()
	wisps.density = 0.030
	wisps.albedo = Color(0.90, 0.94, 1.0)
	wisps.height_falloff = 0.035
	wisps.edge_fade = 0.25
	wisps.density_texture = LandMap.get_smoke_block()
	for i in 7:
		var z := 300.0 - i * 90.0
		var mist := FogVolume.new()
		mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		mist.size = Vector3(84.0, 62.0, 104.0)
		mist.position = Vector3(LandMap.get_gorge_x(z), LandMap.ICE + 26.0, z)
		mist.material = wisps
		add_child(mist)
		_mist.append(mist)


func _make_beams() -> void:
	_beam_look = ShaderMaterial.new()
	_beam_look.shader = preload("res://shaders/mountain/sunbeam.gdshader")
	var sheet := QuadMesh.new()
	sheet.size = Vector2(16.0, 74.0)
	for i in BEAMS:
		var beam := MeshInstance3D.new()
		beam.mesh = sheet
		beam.material_override = _beam_look
		var z := 170.0 - i * 36.0
		beam.position = Vector3(LandMap.get_gorge_x(z) + sin(i * 2.4) * 9.0, LandMap.ICE + 34.0, z)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visibility_range_end = 260.0
		beam.set_meta("turn", i * 0.9)
		add_child(beam)
		_beams.append(beam)


func _process(_delta: float) -> void:
	if _beams.is_empty() or Engine.get_process_frames() % 15 != 0:
		return
	var to_sun := _sun.global_basis.z
	# Low sun doesn't reach into the gorge.
	var strength := clampf(_sun.light_energy, 0.0, 1.2) * smoothstep(0.08, 0.45, to_sun.y) * 0.13
	_beam_look.set_shader_parameter("light", _sun.light_color)
	_beam_look.set_shader_parameter("strength", strength)
	to_sun.y = maxf(to_sun.y, 0.35)
	to_sun = to_sun.normalized()
	for beam in _beams:
		beam.visible = strength > 0.003
		var side := to_sun.cross(Vector3.FORWARD.rotated(Vector3.UP, beam.get_meta("turn"))).normalized()
		beam.basis = Basis(side, to_sun, side.cross(to_sun))
