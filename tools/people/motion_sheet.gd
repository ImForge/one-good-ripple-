extends Node3D
## Draws one picture of a movement: the same person many times, a moment further each time.
##
##   godot res://tools/people/motion_sheet.tscn -- OUT.png [look=player] [try=FILE.res] MOVE MOVE ...
##
## "try" shows movements from a file that build_motions.gd made for trying out.
## Every movement gets one row seen from the side and one row seen from the front.

const COUNT := 10
const WIDE := 1.25
const TALL := 2.15

var _frames := 0
var _out := ""


func _ready() -> void:
	var moves: Array[String] = []
	var look := "player"
	var extra: AnimationLibrary
	for word in OS.get_cmdline_user_args():
		if word.ends_with(".png"):
			_out = word
		elif word.begins_with("look="):
			look = word.trim_prefix("look=")
		elif word.begins_with("try="):
			extra = load(word.trim_prefix("try="))
		else:
			moves.append(word)
	var rows := moves.size() * 2
	get_window().size = Vector2i(COUNT * 170, int(rows * 170 * TALL / WIDE))
	var sky := ProceduralSkyMaterial.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.55, 0.6, 0.66)
	environment.sky = Sky.new()
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = rows * TALL
	camera.position = Vector3((COUNT - 1) * WIDE / 2.0, -rows * TALL / 2.0 + TALL - 0.1, 20)
	add_child(camera)
	for i in moves.size():
		for side in 2:
			var y := -(i * 2 + side) * TALL
			var line := MeshInstance3D.new()
			line.mesh = BoxMesh.new()
			(line.mesh as BoxMesh).size = Vector3(COUNT * WIDE, 0.02, 1)
			line.position = Vector3((COUNT - 1) * WIDE / 2.0, y - 0.01, 0)
			add_child(line)
			for k in COUNT:
				var person := CharacterModel.new()
				person.person = load("res://assets/people/%s.glb" % look)
				person.is_woman = "female" in look
				add_child(person)
				person.set_process(false)
				person.face.active = false
				person.position = Vector3(k * WIDE, y, 0)
				person.rotation.y = -PI / 2.0 if side == 0 else PI
				person.no_things = true
				var animator: AnimationPlayer = person._player
				if extra:
					animator.add_animation_library("try", extra)
				animator.play(("try/" if extra else "") + moves[i], 0.0)
				var part := float(k) / COUNT if animator.current_animation_length == 1.0 else float(k) / (COUNT - 1) * 0.999
				animator.seek(part * animator.current_animation_length, true)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 4:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()
