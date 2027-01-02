extends Node3D
## Takes pictures of cars on an empty lot, without loading the city. Handy while you
## change how they look:
##   godot --path . res://tools/cars/showroom.tscn -- /tmp/out sedan:front super:seat
## Each picture is "type:view", and the views are listed below. Add ":rest" for a car
## that stands there with its trunk and doors open, and --phone for the phone's simpler materials.

## name: [where the camera is, what it looks at, its angle]. The car's front is +Z.
const VIEWS := {
	"front": [Vector3(3.4, 1.35, 4.6), Vector3(0.0, 0.55, 0.2), 38.0],
	"low": [Vector3(2.5, 0.55, 4.9), Vector3(-0.2, 0.55, 0.2), 38.0],
	"side": [Vector3(6.6, 1.1, 0.0), Vector3(0.0, 0.65, 0.0), 40.0],
	"back": [Vector3(3.2, 1.7, -4.9), Vector3(0.0, 0.55, -0.3), 38.0],
	"top": [Vector3(2.8, 4.4, 3.4), Vector3(0.0, 0.5, 0.0), 42.0],
	"trunk": [Vector3(0.9, 1.9, -4.0), Vector3(0.0, 0.65, -1.9), 40.0],
	"frunk": [Vector3(0.9, 1.8, 3.9), Vector3(0.0, 0.55, 1.7), 40.0],
	"seat": [Vector3(0.38, 1.10, -0.20), Vector3(0.22, 0.86, 1.0), 75.0],
	"cabin": [Vector3(0.0, 1.16, -0.78), Vector3(0.0, 0.84, 0.6), 72.0],
	"dash": [Vector3(0.36, 1.06, 0.02), Vector3(0.32, 0.87, 0.6), 60.0],
	"rear_seat": [Vector3(0.25, 1.18, 0.35), Vector3(-0.15, 0.62, -1.0), 72.0],
	"door": [Vector3(2.3, 1.45, 0.9), Vector3(0.35, 0.72, -0.05), 46.0],
}
const PAINTS := [Color(0.42, 0.06, 0.06), Color(0.12, 0.17, 0.30), Color(0.62, 0.63, 0.65), Color(0.16, 0.22, 0.18)]


func _ready() -> void:
	var city := (load("res://scenes/city.tscn") as PackedScene).instantiate()
	for part: String in ["WorldEnvironment", "Sun"]:
		var node := city.get_node(part)
		city.remove_child(node)
		node.owner = null
		add_child(node)
	city.free()
	var environment := ($WorldEnvironment as WorldEnvironment).environment
	environment.ssao_enabled = not Handheld.is_on()
	environment.glow_enabled = not Handheld.is_on()
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var kit := MeshKit.new()
	kit.quad("road", Vector3.ZERO, Vector3(60, 0, 0), Vector3(0, 0, -60))
	# Some buildings around it, because shiny paint needs something to mirror.
	for i in 9:
		kit.block("brick", Vector3(-48 + i * 12, 0, -34), Vector3(11, 10 + (i * 7) % 9, 8), Color(0.55, 0.35, 0.28))
		kit.block("stone", Vector3(-48 + i * 12, 0, 40), Vector3(11, 9 + (i * 5) % 8, 8), Color(0.75, 0.72, 0.66))
	add_child(kit.make_node("Lot"))
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	var camera := Camera3D.new()
	camera.near = 0.03
	add_child(camera)
	camera.current = true
	var words := Array(OS.get_cmdline_user_args()).filter(func(word: String) -> bool: return not word.begins_with("--"))
	var folder: String = words.pop_front()
	var cars := {}
	for word: String in words:
		var parts := word.split(":")
		var key := parts[0] + str(parts.size() > 2)
		for other: String in cars.keys():
			if other != key: # Only one at a time, or they would stand on each other.
				(cars[other] as Node3D).free()
				cars.erase(other)
		if not cars.has(key):
			var car := Car.new()
			car.setup(CarShape.TYPES[parts[0]].get("show_paint", PAINTS[words.find(word) % PAINTS.size()]), parts[0], false)
			car.position.y = 0.05
			add_child(car)
			cars[key] = car
			if parts.size() > 2:
				car.open_trunk(true)
				for side: float in [1.0, -1.0]:
					car._move_door(side, 1.0)
			# Nobody sees it land on its springs, so those pictures aren't drawn.
			RenderingServer.render_loop_enabled = false
			for i in 90:
				await get_tree().physics_frame
			RenderingServer.render_loop_enabled = true
		var view: Array = VIEWS[parts[1]]
		var car: Car = cars[key]
		var lift := Vector3.UP * (car.seat.y + 0.14 if parts[1] in ["seat", "cabin", "dash", "rear_seat"] else 0.0)
		if parts[1] == "cabin" and not CarShape.read_type(parts[0], "back_seats"):
			view = [Vector3(0.0, 1.10, -0.56), view[1], 84.0]
		camera.look_at_from_position(view[0] + lift, view[1] + lift)
		camera.fov = view[2]
		for i in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [folder, parts[0], parts[1]])
		print(word, " triangles: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
