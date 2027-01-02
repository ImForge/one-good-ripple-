class_name CarParts
## The pieces of a car you can drive: a body with see-through windows, seats and a
## dashboard, wheels that turn, and lights. car_shape.gd draws the outside.


static var _insides := {}
static var _outsides := {}     ## MeshKits that are ready for another color.
## knocked_car.gd draws cars on another processor core. Only one core at a time may use the list.
static var _lock := Mutex.new()


## "is_live" is for the car you drive: its doors, its trunk lid and its screens are
## separate, moving parts. The inside is a mesh of its own, shared by every car of a type.
static func make_body(type: String, paint: Color, is_taxi: bool, is_live := false) -> Node3D:
	var key := "%s %s %s" % [type, is_taxi, is_live]
	var kit: MeshKit = null if is_live else _outsides.get(key) # Live ones may be drawn on another core.
	if kit == null:
		kit = MeshKit.new()
		var shape := CarShape.new(kit, type, paint)
		shape.doors = CarShape.Draw.REST if is_live else CarShape.Draw.ALL
		shape.draw_body(true)
		if is_taxi:
			StreetProps.add_taxi_sign(kit, shape)
		if not is_live:
			_outsides[key] = kit
	kit.repaint("car_paint", paint) # Drawing the same car in another color is this easy.
	var body := kit.make_node("Body")
	body.layers = 1 | EnterableBuilding.INDOOR_LAYER
	var inside := MeshInstance3D.new()
	inside.name = "Inside"
	inside.mesh = get_inside(type, is_live)
	inside.layers = body.layers
	inside.visibility_range_end = 60.0
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if not is_live else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(inside)
	return body


## Those drawings are only needed while the game loads.
static func forget_outsides() -> void:
	_outsides.clear()


static func get_inside(type: String, is_live: bool) -> ArrayMesh:
	_lock.lock()
	var key := "%s %s" % [type, is_live]
	if not _insides.has(key):
		var kit := MeshKit.new()
		kit.place = Transform3D(Basis.IDENTITY, Vector3.UP * CarShape.TYPES[type].seat_lift)
		_add_inside(kit, CarShape.new(kit, type, Color.WHITE), is_live)
		_insides[key] = kit.make_mesh()
	var inside: ArrayMesh = _insides[key]
	_lock.unlock()
	return inside


## One front door, turning around its hinges. "side" is -1 for the driver's.
static func make_door(type: String, paint: Color, side: float) -> Node3D:
	var kit := MeshKit.new()
	var shape := CarShape.new(kit, type, paint)
	var hinge := Vector3(shape.get_hinge(), 0.0, side * 0.86)
	kit.place = Transform3D(Basis.IDENTITY, -hinge)
	shape.doors = CarShape.Draw.DOOR
	shape.door_side = side
	shape.draw_body(true)
	kit.place = Transform3D(Basis.IDENTITY, -hinge + Vector3.UP * shape.type.seat_lift)
	CarInside.draw_door_panel(kit, shape, side, shape.type.pillars[0] + 0.03, shape.get_hinge() - 0.02, true)
	var door := Node3D.new()
	door.position = hinge
	var look := kit.make_node("Door")
	look.layers = 1 | EnterableBuilding.INDOOR_LAYER
	door.add_child(look)
	return door


## The lid of the trunk, turning around its hinge. For hatchbacks the window is part of it.
static func make_lid(type: String, paint: Color) -> Node3D:
	var kit := MeshKit.new()
	var shape := CarShape.new(kit, type, paint)
	var hinge: Vector3 = shape.get_lid_hinge()[0]
	kit.place = Transform3D(Basis.IDENTITY, -hinge)
	shape.doors = CarShape.Draw.LID
	shape.draw_body(true)
	CarTrunk.draw_lid_inside(kit, shape)
	var lid := Node3D.new()
	lid.position = hinge
	var look := kit.make_node("Trunk")
	look.layers = 1 | EnterableBuilding.INDOOR_LAYER
	lid.add_child(look)
	return lid


# The mountain car has a body of its own, and takes its seats from here.

static func _add_inside(kit: MeshKit, shape: CarShape, is_live: bool) -> void:
	CarInside.draw(kit, shape, is_live)


static func _add_door_panel(kit: MeshKit, side: float, from: float, to: float) -> void:
	CarInside.draw_door_panel(kit, CarShape.new(kit, "suv", Color.WHITE), side, from, to, true)


static func make_wheel(side: float, radius: float, type := "sedan") -> MeshInstance3D:
	_lock.lock()
	var key := "wheel %s %s %s" % [side, radius, type]
	if not _insides.has(key):
		var kit := MeshKit.new()
		CarShape.draw_wheel(kit, Vector3.ZERO, side, radius, true, CarShape.read_type(type, "rim"), CarShape.read_type(type, "tire"))
		_insides[key] = kit.make_mesh()
	var wheel := MeshInstance3D.new()
	wheel.name = "Look"
	wheel.mesh = _insides[key]
	_lock.unlock()
	wheel.rotation.y = -PI / 2.0
	return wheel


static func make_steering_wheel(type := "sedan") -> Node3D:
	var tilted := Node3D.new()
	tilted.position = Vector3(0.38, 0.85, 0.36)
	tilted.rotation.x = deg_to_rad(22.0)
	var turning := Node3D.new()
	turning.add_child(CarInside.make_steering_wheel(type))
	tilted.add_child(turning)
	return tilted


## The same patches as the red lamps, only brighter.
static func make_brake_lights(type: String) -> MeshInstance3D:
	var kit := MeshKit.new()
	var shape := CarShape.new(kit, type, Color.WHITE)
	for lamp in CarTrim.get_tail_lamps(shape):
		CarTrim._draw_patch(shape, "brake_glow", lamp, 0.005, Color.WHITE, true, 0.85)
	return kit.make_node("BrakeLights")


## The orange turn signals: the left pair and the right pair.
static func make_signals(type: String) -> Array[Node3D]:
	var pairs: Array[Node3D] = []
	for side: float in [-1.0, 1.0]: # The left of the car is -Z on its drawing.
		var kit := MeshKit.new()
		var shape := CarShape.new(kit, type, Color.WHITE)
		var up := 0.74 if shape.type.low == 0.0 else 0.80
		CarTrim._draw_patch(shape, "amber_glow", CarTrim.flank(side, shape.front - 0.02, shape.front - 0.22, up, up + 0.05, 0.02), 0.012)
		CarTrim._draw_patch(shape, "amber_glow", CarTrim.face(-1.0, side * 0.80, side * 0.98, up, up + 0.05), 0.008)
		CarTrim._draw_patch(shape, "amber_glow", CarTrim.flank(side, shape.back + 0.01, shape.back + 0.12, up, up + 0.05), 0.008)
		var lamp := kit.make_node("Signal")
		lamp.rotation.y = -PI / 2.0
		lamp.visible = false
		pairs.append(lamp)
	return pairs


## Real light on the road ahead, for driving through the shade.
static func make_headlights(type: String) -> Node3D:
	var lights := Node3D.new()
	var top: Array = CarShape.TYPES[type].top
	for side: float in [-0.55, 0.55]:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(side, top[-1][1] - 0.05, top[-1][0] + 0.05)
		lamp.rotation = Vector3(deg_to_rad(-6.0), PI, 0.0)
		lamp.spot_range = 26.0
		lamp.spot_angle = 32.0
		lamp.light_energy = 5.0
		lamp.light_color = Color(1.0, 0.95, 0.86)
		lights.add_child(lamp)
	return lights
