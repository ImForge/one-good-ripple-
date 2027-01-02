extends Node
## Takes pictures of cars and bikes in the real city, while someone drives them:
##   godot --path . --fixed-fps 60 res://tools/cars/street.tscn -- /tmp/out supercar:chase sedan:cabin motorcycle:corner
## "parked" shows the cars near the start: first:parked

const KEYS: Array[String] = ["move_forward", "move_left", "move_right"]


func _ready() -> void:
	var words := Array(OS.get_cmdline_user_args()).filter(func(word: String) -> bool: return not word.begins_with("--"))
	var folder: String = words.pop_front()
	RenderingServer.render_loop_enabled = false # Nobody sees it load and drive off. Needs --fixed-fps.
	var city := (load("res://scenes/city.tscn") as PackedScene).instantiate()
	for busy: String in ["Crowd", "LooseThings", "StreetLife", "Flocks"]: # Loads and runs much faster.
		city.get_node(busy).free()
	add_child(city)
	(city.get_node("Traffic") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var player: Player = city.get_node("Player")
	var rig: CameraRig = player.get_node("CameraRig")
	await _wait(0.2)
	for word: String in words:
		var parts := word.split(":")
		var camera: Camera3D
		var vehicle: Vehicle
		if parts[1] == "parked":
			var parked: ParkedCars = city.get_node("Neighborhood/ParkedCars")
			for spot in parked.spots:
				if spot.type == parts[0] and spot.place.origin.distance_to(player.global_position) < 200.0:
					camera = Camera3D.new()
					city.add_child(camera)
					player.global_position = spot.place * Vector3(6.0, 0.1, 5.0)
					camera.look_at_from_position(spot.place * Vector3(4.6, 1.35, 3.4), spot.place * Vector3(0.0, 0.55, 0.0))
					camera.fov = 50.0
					break
		else:
			if Bike.TYPES.has(parts[0]):
				vehicle = Bike.new()
				(vehicle as Bike).setup(parts[0], Color(0.60, 0.02, 0.02))
			else:
				vehicle = Car.new()
				(vehicle as Car).setup(CarShape.TYPES[parts[0]].get("show_paint", Color(0.12, 0.17, 0.30)), parts[0])
			vehicle.transform = _find_road(city).translated_local(Vector3.UP * 0.1)
			city.add_child(vehicle)
			rig.first_person = parts[1] == "cabin"
			vehicle.steps_in = [0.02, 0.05, 0.08] # No time to walk to the door.
			vehicle.enter(player)
			await _wait(0.3)
			vehicle.linear_velocity = vehicle.get_front() * (7.5 if parts[0] == "bicycle" else 17.0)
			rig.yaw = atan2(-vehicle.get_front().x, -vehicle.get_front().z)
			rig.pitch = deg_to_rad(-9.0)
			Input.action_press("move_forward")
			await _wait(0.4)
			if parts[1] == "corner":
				Input.action_press("move_left")
				await _wait(0.5)
		if camera:
			camera.current = true
			for layer: CanvasLayer in city.find_children("*", "CanvasLayer", true, false):
				layer.visible = false
		await _wait(0.3)
		RenderingServer.render_loop_enabled = true
		for i in 5:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [folder, parts[0], parts[1]])
		print(word, " draw calls: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), ", triangles: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " speed ", vehicle.get_forward_speed() if vehicle else 0.0)
		RenderingServer.render_loop_enabled = false
		for key in KEYS:
			Input.action_release(key)
		if vehicle:
			player.step_out(vehicle.global_position + Vector3(3, 0, 0), 0.0)
			vehicle.driver = null
			vehicle.queue_free()
			await _wait(0.2)
		if camera:
			camera.queue_free()
	get_tree().quit()


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


## The start of the longest straight lane in the neighborhood.
func _find_road(city: Node) -> Transform3D:
	var best: Traffic.Lane
	for lane: Traffic.Lane in (city.get_node("Traffic") as Traffic).lanes:
		if lane.points[0].length() < 260.0 and (best == null or lane.length > best.length):
			best = lane
	var way := (best.points[-1] - best.points[0]).normalized()
	return Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), best.points[0] + way * 4.0)
