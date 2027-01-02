extends Node3D
## Draws people up close, from behind, from the front and their face and hair, in daylight.
##
##   godot res://tools/people/portrait.tscn -- OUT.png player male_adult_06 ...

var _frames := 0
var _out := ""


func _ready() -> void:
	var looks: Array[String] = []
	for word in OS.get_cmdline_user_args():
		if word.ends_with(".png"):
			_out = word
		else:
			looks.append(word)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(2400, 600 * looks.size())
	for row in looks.size():
		for k in 4:
			var box := SubViewportContainer.new()
			box.position = Vector2(k * 600, row * 600)
			add_child(box)
			var view := SubViewport.new()
			view.size = Vector2i(600, 600)
			view.own_world_3d = true
			view.msaa_3d = Viewport.MSAA_4X
			box.add_child(view)
			_fill(view, looks[row], k)


func _fill(view: SubViewport, look: String, k: int) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = ProceduralSkyMaterial.new()
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	var world := WorldEnvironment.new()
	world.environment = environment
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 40, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	view.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(30, 30)
	view.add_child(ground)
	var person := CharacterModel.new()
	person.person = load("res://assets/people/%s.glb" % look)
	person.is_woman = "female" in look
	view.add_child(person)
	person.rotation.y = [0.35, PI - 0.5, PI - 0.45, 0.5][k]
	var camera := Camera3D.new()
	camera.fov = [45.0, 45.0, 24.0, 30.0][k]
	view.add_child(camera)
	camera.look_at_from_position([Vector3(0, 1.5, 2.5), Vector3(0, 1.3, 2.5), Vector3(0, 1.66, 1.25), Vector3(0, 1.85, 1.35)][k], [Vector3(0, 0.95, 0), Vector3(0, 0.95, 0), Vector3(0, 1.63, 0), Vector3(0, 1.56, 0)][k])


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()
