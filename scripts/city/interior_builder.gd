class_name InteriorBuilder
extends Object
## Builds the inside of an EnterableBuilding, one floor at a time.
##
## Each floor has a hall, stairs, and one apartment behind a door. The building's
## number decides the colors and furniture, so an apartment looks the same every
## time you come back, and the same for every player.

const HALL_COLORS: Array[Color] = [Color(0.72, 0.68, 0.58), Color(0.60, 0.66, 0.60), Color(0.70, 0.60, 0.52)]
const ROOM_COLORS: Array[Color] = [
	Color(0.88, 0.85, 0.78), Color(0.74, 0.79, 0.80), Color(0.82, 0.73, 0.62),
	Color(0.70, 0.76, 0.68), Color(0.86, 0.80, 0.80), Color(0.62, 0.68, 0.76),
]
const SKIRTING := Color(0.90, 0.88, 0.84)


static func build_floor(home: EnterableBuilding, parent: Node3D, level: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = home.seed_value * 31 + level
	var root := Node3D.new()
	root.name = "Floor%d" % (level + 1)
	root.set_meta("level", level)
	parent.add_child(root)

	var kit := MeshKit.new()
	var hall_color := HALL_COLORS[home.seed_value % HALL_COLORS.size()]
	var room_color := ROOM_COLORS[rng.randi() % ROOM_COLORS.size()]

	kit.collide = true
	_add_floor_and_ceiling(home, kit, level)
	_add_outer_walls(home, kit, level, hall_color, room_color)
	_add_inner_walls(home, kit, level, hall_color, room_color)
	_add_stairs(home, kit, level)
	_add_doors(home, root, level, rng)
	home.add_landings(root, level)
	if home.has_gym and level == 0:
		GymBuilder.furnish(home, root, kit)
	else:
		_furnish(home, root, kit, level, rng)
	Curtains.dress_floor(home, root, kit, level)

	var mesh := kit.make_node("Rooms")
	mesh.layers = EnterableBuilding.INDOOR_LAYER
	root.add_child(mesh)
	root.add_child(kit.make_body("RoomsBody"))
	return root


# ---------- Floors, walls and stairs ----------

static func _add_floor_and_ceiling(home: EnterableBuilding, kit: MeshKit, level: int) -> void:
	var y := home.floor_y(level)
	var edge := home.strip_right + EnterableBuilding.PARTITION / 2.0
	# The hall, the bathroom and the apartment each have their own floor.
	_add_floor(kit, "tile", y, home.left, edge, home.stair_front, home.front)
	_add_floor(kit, "tile", y, home.left, edge, home.bath_back, home.stair_back)
	var boards := "rubber" if home.has_gym and level == 0 else "wood"
	for area in EnterableBuilding.cut(Rect2(edge, home.back, home.right - edge, home.front - home.back), home.get_lift_holes()):
		_add_floor(kit, boards, y, area.position.x, area.end.x, area.position.y, area.end.y)
	if home.bath_back > home.back:
		_add_floor(kit, boards, y, home.left, edge, home.back, home.bath_back)
	if level == 0:
		# There is no cellar: close the bottom of the stairwell.
		_add_floor(kit, "tile", y, home.left, edge, home.stair_back, home.stair_front)
		for hole in home.get_lift_holes():
			_add_floor(kit, "tile", 0.02, hole.position.x, hole.end.x, hole.position.y, hole.end.y)

	# The slab above is this floor's ceiling.
	var top := home.floor_y(level + 1)
	for area in home.get_slab_areas():
		var middle := Vector3(area.get_center().x, top - EnterableBuilding.SLAB / 2.0 - 0.005, area.get_center().y)
		kit.box("plaster", middle, Vector3(area.size.x, EnterableBuilding.SLAB - 0.01, area.size.y), Color(0.93, 0.92, 0.89))


static func _add_floor(kit: MeshKit, material: String, y: float, x0: float, x1: float, z0: float, z1: float) -> void:
	kit.quad(material, Vector3((x0 + x1) / 2.0, y, (z0 + z1) / 2.0), Vector3.RIGHT * (x1 - x0) / 2.0, Vector3.FORWARD * (z1 - z0) / 2.0)


## The inner face of the four outside walls, with the same windows cut out.
static func _add_outer_walls(home: EnterableBuilding, kit: MeshKit, level: int, hall_color: Color, room_color: Color) -> void:
	var y := home.floor_y(level)
	var tall := home.story
	var strip_end := EnterableBuilding.WALL + EnterableBuilding.STRIP
	for side: String in ["front", "right", "back", "left"]:
		var info := home.get_side(side)
		var origin: Vector3 = info[0]
		var along: Vector3 = info[1]
		var out: Vector3 = info[2]
		var length: float = info[3]
		var holes := home.get_holes(side)
		# Where the paint changes from the hall's color to the apartment's.
		var parts: Array[Array] = [[0.0, length, room_color]]
		if side == "front":
			parts = [[0.0, strip_end, hall_color], [strip_end, length, room_color]]
		elif side == "left":
			var stairs_from := home.stair_back + home.depth / 2.0
			parts = [[0.0, stairs_from, room_color], [stairs_from, length, hall_color]]
		for part in parts:
			var from: float = part[0]
			var to: float = part[1]
			for piece in EnterableBuilding.cut(Rect2(from, y, to - from, tall), holes):
				var center := origin + along * piece.get_center().x + Vector3.UP * piece.get_center().y - out * EnterableBuilding.WALL
				kit.quad("plaster", center, -along * piece.size.x / 2.0, Vector3.UP * piece.size.y / 2.0, part[2])


static func _add_inner_walls(home: EnterableBuilding, kit: MeshKit, level: int, hall_color: Color, room_color: Color) -> void:
	var y := home.floor_y(level)
	var tall := home.story - EnterableBuilding.SLAB
	var thick := EnterableBuilding.PARTITION
	var x := home.strip_right + thick / 2.0
	var door := EnterableBuilding.DOORWAY

	# Between the hall and stairs on one side and the apartment on the other.
	var holes: Array[Rect2] = [
		Rect2(home.stair_front + 1.3 - door.x / 2.0, y, door.x, door.y),
		Rect2(home.stair_back - 1.3 - door.x / 2.0, y, door.x, door.y),
	]
	var lift_holes := home.get_lift_holes()
	var doorways := holes.duplicate()
	for hole in lift_holes:
		doorways.append(Rect2(hole.get_center().y - home.get_lift_door() / 2.0, y, home.get_lift_door(), Lift.DOOR_TALL))
	for piece in EnterableBuilding.cut(Rect2(home.bath_back, y, home.front - home.bath_back, tall), doorways):
		var center := Vector3(x, piece.get_center().y, piece.get_center().x)
		var half := Vector3.UP * piece.size.y / 2.0
		var side_color := hall_color if piece.get_center().x > home.stair_back else Color(0.80, 0.86, 0.86)
		kit.quad("plaster", center - Vector3.RIGHT * thick / 2.0, Vector3.BACK * piece.size.x / 2.0, half, side_color)
		kit.quad("plaster", center + Vector3.RIGHT * thick / 2.0, Vector3.FORWARD * piece.size.x / 2.0, half, room_color)
	for hole in holes:
		_add_door_frame(kit, Vector3(x, y, hole.get_center().x), Vector3.BACK, door, thick)

	# The lift shaft, as seen from the apartment.
	for hole in lift_holes:
		kit.block("plaster", Vector3(hole.end.x + thick / 2.0, y, hole.get_center().y - thick / 2.0), Vector3(thick, home.story, hole.size.y + thick), room_color)
		kit.block("plaster", Vector3(hole.get_center().x, y, hole.position.y - thick / 2.0), Vector3(hole.size.x, home.story, thick), room_color)

	# Behind the stairs, and behind the bathroom.
	var strip_middle := (home.left + home.strip_right) / 2.0
	kit.block("plaster", Vector3(strip_middle, y, home.stair_back - thick / 2.0), Vector3(EnterableBuilding.STRIP, home.story + 0.02, thick), hall_color)
	if home.bath_back > home.back:
		kit.block("plaster", Vector3(strip_middle + thick / 2.0, y, home.bath_back - thick / 2.0), Vector3(EnterableBuilding.STRIP + thick, tall, thick), room_color)

	# Between the rooms. The doorways line up, as in an old railroad apartment.
	for wall in home.get_room_walls(level):
		var x0 := home.left if wall < home.bath_back else home.strip_right + thick
		var gap := Rect2(home.strip_right + thick + 0.2, y, door.x, door.y)
		for piece in EnterableBuilding.cut(Rect2(x0, y, home.right - x0, tall), [gap] as Array[Rect2]):
			kit.box("plaster", Vector3(piece.get_center().x, piece.get_center().y, wall), Vector3(piece.size.x, piece.size.y, thick), room_color)
		_add_door_frame(kit, Vector3(gap.get_center().x, y, wall), Vector3.RIGHT, door, thick)


static func _add_door_frame(kit: MeshKit, base: Vector3, along: Vector3, door: Vector2, thick: float) -> void:
	var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	kit.collide = false
	for side: float in [-1.0, 1.0]:
		kit.box("painted_metal", base + along * side * (door.x / 2.0 + 0.03) + Vector3.UP * door.y / 2.0, Vector3(0.10, door.y, thick + 0.05), SKIRTING, turn)
	kit.box("painted_metal", base + Vector3.UP * (door.y + 0.05), Vector3(door.x + 0.16, 0.10, thick + 0.05), SKIRTING, turn)
	kit.collide = true


## Two flights with a landing between them, going up to the next floor.
static func _add_stairs(home: EnterableBuilding, kit: MeshKit, level: int) -> void:
	var low := home.floor_y(level)
	var half := home.story / 2.0
	var x_up := home.stair_left + EnterableBuilding.FLIGHT_WIDTH / 2.0
	var x_back := home.stair_left + EnterableBuilding.STRIP - EnterableBuilding.FLIGHT_WIDTH / 2.0
	var turn_z := home.stair_front - EnterableBuilding.FLIGHT

	_add_flight(kit, Vector3(x_up, low, home.stair_front), Vector3(x_up, low + half, turn_z))
	_add_flight(kit, Vector3(x_back, low + half, turn_z), Vector3(x_back, low + home.story, home.stair_front))
	kit.block("wood", Vector3((x_up + x_back) / 2.0, low + half - 0.15, home.stair_back + EnterableBuilding.LANDING / 2.0),
		Vector3(EnterableBuilding.STRIP, 0.15, EnterableBuilding.LANDING), Color(0.8, 0.8, 0.8))


static func _add_flight(kit: MeshKit, from: Vector3, to: Vector3) -> void:
	var wide := EnterableBuilding.FLIGHT_WIDTH
	var steps := maxi(1, roundi((to.y - from.y) / 0.175))
	var direction := signf(to.z - from.z)
	var tread := absf(to.z - from.z) / steps
	var rise := (to.y - from.y) / steps

	# What you see: real steps.
	kit.collide = false
	for i in steps:
		var top := from.y + rise * i
		var z := from.z + direction * tread * (i + 0.5)
		if i > 0: # The first one is level with the floor you came from.
			kit.box("wood", Vector3(from.x, top - 0.02, z), Vector3(wide, 0.04, tread + 0.03), Color(0.85, 0.85, 0.85))
			kit.box("plaster", Vector3(from.x, top - 0.04 - rise / 2.0, z), Vector3(wide, rise, tread), Color(0.86, 0.84, 0.80))
	# What you walk on: a smooth ramp, so climbing doesn't shake the camera.
	var side := Vector3.RIGHT * wide / 2.0
	var drop := Vector3.DOWN * 0.22
	for offset: Vector3 in [Vector3.ZERO, drop]:
		for vertex: Vector3 in [from - side, to - side, to + side, from - side, to + side, from + side]:
			kit.solid.append(vertex + offset)

	# The banister, on the side next to the other flight.
	var iron := Color(0.12, 0.12, 0.13)
	var inner := -signf(direction) * (wide / 2.0 + 0.03)
	var rail_from := from + Vector3.RIGHT * inner
	var rail_to := to + Vector3.RIGHT * inner
	kit.bar("wood", rail_from + Vector3.UP * 0.92, rail_to + Vector3.UP * 0.92, 0.035, 0.035, 8, Color(0.6, 0.5, 0.45))
	for i in steps + 1:
		var foot := rail_from.lerp(rail_to, float(i) / steps)
		kit.bar("painted_metal", foot, foot + Vector3.UP * 0.92, 0.012, 0.012, 4, iron, false)
	var up := Vector3.UP * 0.95
	for vertex: Vector3 in [rail_from, rail_from + up, rail_to + up, rail_from, rail_to + up, rail_to]:
		kit.solid.append(vertex)
	kit.collide = true


static func _add_doors(home: EnterableBuilding, root: Node3D, level: int, rng: RandomNumberGenerator) -> void:
	var y := home.floor_y(level)
	var x := home.strip_right + EnterableBuilding.PARTITION / 2.0
	var paint := Color(0.36, 0.24, 0.16) if rng.randf() < 0.5 else Color(0.20, 0.26, 0.30)
	for place: Array in [["gym door" if home.has_gym and level == 0 else "apartment door", home.stair_front + 0.8, paint], ["bathroom door", home.stair_back - 1.8, Color(0.85, 0.84, 0.80)]]:
		var door := Door.new()
		door.setup(place[0], Vector3(1.0, 2.08, 0.045), place[2])
		door.position = Vector3(x, y, place[1])
		door.rotation.y = -PI / 2.0 # Turns the door's +X to point along +Z.
		door.open_angle = deg_to_rad(95.0)
		root.add_child(door)

	var number := Label3D.new()
	number.text = "%d" % (level + 1)
	number.font_size = 96
	number.pixel_size = 0.0018
	number.outline_size = 0
	number.modulate = Color(0.85, 0.72, 0.42)
	number.position = Vector3(home.strip_right - 0.012, y + 2.42, home.stair_front + 1.3)
	number.rotation.y = -PI / 2.0
	number.layers = EnterableBuilding.INDOOR_LAYER
	root.add_child(number)


# ---------- Furniture ----------

static func _furnish(home: EnterableBuilding, root: Node3D, kit: MeshKit, level: int, rng: RandomNumberGenerator) -> void:
	var y := home.floor_y(level)
	var walls := home.get_room_walls(level)
	var x0 := home.strip_right + EnterableBuilding.PARTITION
	var ceiling := home.story - EnterableBuilding.SLAB

	add_hall_and_bathroom(home, root, kit, level)

	# The living room, with a kitchen along its back wall.
	var living_back := walls[-1] + EnterableBuilding.PARTITION / 2.0
	var living := Rect2(x0, living_back, home.right - x0, home.front - living_back)
	add_lamp(root, kit, Vector3(living.get_center().x, y + ceiling, living.end.y - 2.2), 1.1, 7.0)
	add_lamp(root, kit, Vector3(living.get_center().x, y + ceiling, living.position.y + 1.6), 0.9, 6.0)
	var sofa_z := living.end.y - 1.9
	place(kit, living.end.x, y, sofa_z, Vector3.LEFT)
	Furniture.sofa(kit, rng)
	if living.size.x > 3.4:
		place(kit, living.end.x - 1.45, y, sofa_z, Vector3.LEFT)
		Furniture.coffee_table(kit, rng)
	place(kit, living.end.x - 1.3, y, sofa_z, Vector3.LEFT)
	Furniture.rug(kit, rng)
	# The apartment door is on the left wall, so the television goes in front of it.
	if home.has_lift():
		var shaft := home.get_lift_holes()[0]
		place(kit, shaft.end.x + EnterableBuilding.PARTITION, y, shaft.get_center().y, Vector3.RIGHT)
		Furniture.wall_television(kit)
	else:
		place(kit, x0, y, living.end.y - 0.75, Vector3.RIGHT)
		Furniture.television(kit)
	place(kit, living.end.x, y, living.end.y - 3.75, Vector3.LEFT)
	Furniture.bookshelf(kit, rng)
	place(kit, living.end.x - 0.35, y, living.end.y - 0.4, Vector3.LEFT)
	Furniture.plant(kit, rng)

	var fridge_x := living.end.x - 0.42
	var counter_from := x0 + 1.45
	place(kit, (counter_from + fridge_x - 0.4) / 2.0, y, living.position.y, Vector3.BACK)
	Furniture.kitchen(kit, fridge_x - 0.4 - counter_from)
	_add_fridge(root, kit, Vector3(fridge_x, y, living.position.y))
	if living.size.y > 6.4:
		place(kit, living.end.x - 0.95, y, living.position.y + 2.35, Vector3.BACK)
		Furniture.dining_table(kit, rng)

	# One or two bedrooms.
	for i in walls.size():
		var z0 := home.back if i == 0 else walls[i - 1] + EnterableBuilding.PARTITION / 2.0
		var z1 := walls[i] - EnterableBuilding.PARTITION / 2.0
		var bed_x0 := home.left if z1 < home.bath_back else x0
		add_lamp(root, kit, Vector3((x0 + home.right) / 2.0, y + ceiling, (z0 + z1) / 2.0), 0.9, 6.0)
		place(kit, home.right, y, minf(z0 + 1.35, (z0 + z1) / 2.0), Vector3.LEFT)
		Furniture.bed(kit, rng)
		if z1 - z0 > 3.1:
			place(kit, home.right, y, z1 - 0.65, Vector3.LEFT)
			Furniture.wardrobe(kit, rng)
		if home.right - bed_x0 > 5.0:
			if i == 0:
				place(kit, bed_x0, y, z0 + 1.2, Vector3.RIGHT)
			else:
				# People walk through this room along the left wall. Keep it free.
				place(kit, bed_x0 + (2.6 if bed_x0 == x0 else 1.2), y, z1, Vector3.FORWARD)
			Furniture.desk(kit, rng)

	kit.place = Transform3D.IDENTITY


## Every floor has these, whatever the rest of it is used for.
static func add_hall_and_bathroom(home: EnterableBuilding, root: Node3D, kit: MeshKit, level: int) -> void:
	var y := home.floor_y(level)
	var ceiling := home.story - EnterableBuilding.SLAB
	# The hall.
	add_lamp(root, kit, Vector3((home.left + home.strip_right) / 2.0, y + ceiling, home.stair_front + 1.5), 0.9, 6.0)
	if level == 0:
		place(kit, home.left, y, home.stair_front + 1.7, Vector3.RIGHT)
		Furniture.mailboxes(kit)

	# The bathroom.
	add_lamp(root, kit, Vector3((home.left + home.strip_right) / 2.0, y + ceiling, home.stair_back - 1.4), 0.7, 4.0)
	place(kit, home.left, y, home.stair_back - 1.1, Vector3.RIGHT)
	Furniture.bathtub(kit)
	place(kit, home.left + 0.5, y, home.bath_back, Vector3.BACK)
	Furniture.toilet(kit)
	place(kit, home.left + 1.35, y, home.bath_back, Vector3.BACK)
	Furniture.sink(kit)
	kit.place = Transform3D.IDENTITY


## Points the kit at a spot against a wall. Furniture has its back at z = 0 and
## faces +Z, so "facing" is the direction into the room.
static func place(kit: MeshKit, x: float, y: float, z: float, facing: Vector3) -> void:
	kit.place = Transform3D(Basis(Vector3.UP, atan2(facing.x, facing.z)), Vector3(x, y, z))


static func add_lamp(root: Node3D, kit: MeshKit, ceiling: Vector3, energy: float, reach: float) -> void:
	kit.place = Transform3D.IDENTITY
	kit.collide = false
	kit.bar("painted_metal", ceiling, ceiling + Vector3.DOWN * 0.05, 0.17, 0.17, 14, Color(0.7, 0.62, 0.42))
	kit.bar("lamp_glow", ceiling + Vector3.DOWN * 0.05, ceiling + Vector3.DOWN * 0.15, 0.15, 0.08, 14)
	kit.collide = true
	var light := OmniLight3D.new()
	light.position = ceiling + Vector3.DOWN * 0.45
	light.light_color = Color(1.0, 0.86, 0.68)
	light.light_energy = energy * 1.6
	light.omni_attenuation = 0.8
	light.light_specular = 0.3
	light.omni_range = reach
	light.light_cull_mask = EnterableBuilding.INDOOR_LAYER | Mirror.ONLY_MIRRORS
	light.shadow_enabled = false
	light.name = "Lamp"
	root.add_child(light, true)


static func _add_fridge(root: Node3D, kit: MeshKit, back: Vector3) -> void:
	kit.place = Transform3D(Basis.IDENTITY, back)
	Furniture.fridge(kit)
	var door := Door.new()
	door.setup("fridge", Vector3(0.68, 1.62, 0.06), Color(0.86, 0.87, 0.87))
	door.position = back + Vector3(-0.34, 0.08, 0.68)
	door.open_angle = -deg_to_rad(105.0)
	root.add_child(door)
