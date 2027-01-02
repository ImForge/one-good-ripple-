class_name TowerBuilding
extends EnterableBuilding
## A big building with many floors: a lobby, offices or flats, a canteen and a roof.
##
## Only the floors around you exist. While the lift takes you somewhere, the floor you
## left is removed and the one you are going to is built, behind closed doors.
##
##   back ┌────────┬────────┬──────┬──────┬────────┬────────┐
##        │  left  │ stairs │ lift │ lift │ toilet │ right  │
##        │  wing  └─  ─────┴─  ───┴─  ───┴──  ────┘ wing   │
##        │                                                 │
##        │              the big room, or flats             │
##  front └──────────────────── doors ──────────────────────┘

const STORY := 3.7
const TOWER_LIFT := Vector2(1.90, 1.80)
const TOWER_LIFT_DOOR := 1.1
const WINDOW := Vector2(1.5, 1.9)
const SPACING := 2.5
const TOILET := 2.3
const ENTRANCE := Vector2(2.0, 2.5)
const NAMES: Array[String] = ["RIPPLE TOWER", "THE ALMA", "LANTERN HOUSE", "THE GOODWIN", "FOUNTAIN PLAZA", "THE MARLOWE", "KINDLY BUILDING", "THE PEARL"]
const COMPANIES: Array[String] = [
	"Ripple & Sons", "Good Egg Studio", "Umbrella Repair Inc.", "Paperclip Partners", "Nine Lives Insurance",
	"Slow Mail Co.", "Bright Side Lighting", "Left Sock Lost & Found", "Second Helping Foods", "Tiny Violin Records",
	"Fair Weather Forecasts", "Elevator Pitch Agency", "Corner Office Supplies", "Small Talk Radio", "Plan B Architects",
]

var core_left: float
var core_right: float
var lift_middles: Array[float] = []
var toilet_left := INF         ## INF when there is no room for one.
var is_flats := false
var title: String

var _all_holes := {}
var _crew: OfficeCrew


func _plan() -> void:
	floors = maxi(3, roundi((height - FLOOR_Y) / STORY))
	story = (height - FLOOR_Y) / floors
	left = -width / 2.0 + WALL
	right = -left
	front = depth / 2.0 - WALL
	back = -front
	stair_back = back
	stair_front = back + FLIGHT + LANDING
	bath_back = back
	title = NAMES[seed_value % NAMES.size()]
	is_flats = front - stair_front < 12.0 and seed_value % 2 == 0

	# The core: everything that goes through all the floors, in the middle of the back.
	var count := 2 if width >= 18.0 else 1
	var has_toilet := width >= 20.0
	var wide := PARTITION * 2.0 + STRIP + count * (TOWER_LIFT.x + PARTITION) + (TOILET + PARTITION if has_toilet else 0.0)
	core_left = -wide / 2.0
	core_right = wide / 2.0
	stair_left = core_left + PARTITION
	strip_right = stair_left + STRIP
	var x := strip_right + PARTITION
	for i in count:
		lift_middles.append(x + TOWER_LIFT.x / 2.0)
		x += TOWER_LIFT.x + PARTITION
	if has_toilet:
		toilet_left = x


func has_lift() -> bool:
	return true


func get_lift_size() -> Vector2:
	return TOWER_LIFT


func get_lift_door() -> float:
	return TOWER_LIFT_DOOR


func get_lift_holes() -> Array[Rect2]:
	var holes: Array[Rect2] = []
	for x in lift_middles:
		holes.append(Rect2(x - TOWER_LIFT.x / 2.0, stair_front - TOWER_LIFT.y, TOWER_LIFT.x, TOWER_LIFT.y))
	return holes


func get_lift_places() -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	for x in lift_middles:
		places.append(Transform3D(Basis.IDENTITY, Vector3(x, FLOOR_Y, stair_front)))
	return places


func get_room_walls(_level: int) -> Array[float]:
	return []


## What a floor is used for.
func get_use(level: int) -> String:
	if level == 0:
		return "lobby"
	if is_flats:
		return "flats"
	return "canteen" if level == floors - 1 else "office"


func get_company(level: int) -> String:
	return COMPANIES[(seed_value + level) % COMPANIES.size()]


# ---------- Windows ----------

func get_holes(side: String) -> Array[Rect2]:
	if not _all_holes.has(side):
		var holes: Array[Rect2] = []
		for level in floors:
			holes.append_array(_make_holes(side, level))
		_all_holes[side] = holes
	return _all_holes[side]


func get_floor_windows(side: String, level: int) -> Array[Rect2]:
	var low := floor_y(level)
	return get_holes(side).filter(func(hole: Rect2) -> bool: return hole.position.y >= low - 0.01 and hole.position.y < low + story - 0.01)


func _make_holes(side: String, level: int) -> Array[Rect2]:
	var holes: Array[Rect2] = []
	if blank.get(side, false):
		return holes
	var length := width if side in ["front", "back"] else depth
	var y := floor_y(level)
	var count := maxi(1, floori((length - 1.0) / SPACING))
	var column := (length - 1.0) / count
	var is_shopfront := side == "front" and level == 0
	if is_shopfront:
		holes.append(Rect2(length / 2.0 - ENTRANCE.x / 2.0, y, ENTRANCE.x, ENTRANCE.y))
	for i in count:
		var x := 0.5 + column * (i + 0.5)
		if is_shopfront:
			if absf(x - length / 2.0) > ENTRANCE.x / 2.0 + column / 2.0 - 0.1:
				holes.append(Rect2(x - column / 2.0 + 0.2, y + 0.25, column - 0.4, 2.45))
			continue
		# The back wall starts at the other end, as seen from outside.
		if side == "back" and width / 2.0 - x > core_left - WINDOW.x / 2.0 - 0.2 and width / 2.0 - x < core_right + WINDOW.x / 2.0 + 0.2:
			continue
		holes.append(Rect2(x - WINDOW.x / 2.0, y + 0.72, WINDOW.x, WINDOW.y))
	return holes


# ---------- Floors that come and go ----------

func unload_interior() -> void:
	_crew = null
	super()


func _build_floor(level: int) -> Node3D:
	return TowerInterior.build_floor(self, _interior, level)


## People only work on the floor you are on.
func _bring_people(level: int) -> void:
	if is_instance_valid(_crew) and _crew.level == level:
		return
	if is_instance_valid(_crew):
		_crew.queue_free()
	_crew = null
	if _floors.has(level):
		_crew = OfficeCrew.new()
		_crew.level = level
		_crew.spots = _floors[level].get_meta("people")
		_floors[level].add_child(_crew)


# ---------- Outside ----------

func _build_outside() -> void:
	var stone := "stone" if height > 24.0 else "brick"
	var trim := Color(0.80, 0.78, 0.73) if seed_value % 3 else Color(0.16, 0.16, 0.17)
	var ledge := color.lightened(0.25)
	var kit := MeshKit.new()
	var frames: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.name = "OutsideBody"
	add_child(body)
	for side: String in ["front", "right", "back", "left"]:
		var info := get_side(side)
		var origin: Vector3 = info[0]
		var along: Vector3 = info[1]
		var out: Vector3 = info[2]
		var length: float = info[3]
		var turn := Basis(along, Vector3.UP, out)
		_add_wall_box(body, side, origin, turn, length)
		for level in floors:
			var from := 0.0 if level == 0 else floor_y(level)
			var to := height + PARAPET if level == floors - 1 else floor_y(level + 1)
			for piece in cut(Rect2(0, from, length, to - from), get_floor_windows(side, level)):
				kit.quad(stone, origin + along * piece.get_center().x + Vector3.UP * piece.get_center().y, along * piece.size.x / 2.0, Vector3.UP * piece.size.y / 2.0, color)
		var top := origin + along * length / 2.0 + Vector3.UP * (height + PARAPET)
		kit.quad(stone, top - out * WALL + Vector3.DOWN * PARAPET / 2.0, -along * length / 2.0, Vector3.UP * PARAPET / 2.0, color.darkened(0.15))
		kit.quad("stone", top - out * WALL / 2.0, along * length / 2.0, -out * WALL / 2.0, ledge)
		if not blank.get(side, false):
			kit.box("plain", top + Vector3.DOWN * 0.18 + out * 0.15, Vector3(length + 0.1, 0.18, 0.30), ledge, turn)
			kit.box("stone", origin + along * length / 2.0 + Vector3.UP * (floor_y(1) - 0.05) + out * 0.06, Vector3(length, 0.22, 0.14), ledge, turn)
		for hole in get_holes(side):
			var middle := origin + along * hole.get_center().x + Vector3.UP * hole.get_center().y
			var half_wide := along * hole.size.x / 2.0
			var half_tall := Vector3.UP * hole.size.y / 2.0
			var inward := -out * WALL / 2.0
			kit.quad(stone, middle - half_wide + inward, inward, half_tall, color)
			kit.quad(stone, middle + half_wide + inward, -inward, half_tall, color)
			kit.quad("stone", middle + half_tall + inward, half_wide, -inward, ledge)
			kit.quad("stone", middle - half_tall + inward, half_wide, inward, ledge)
			if hole.size.y < ENTRANCE.y or hole.size.x != ENTRANCE.x:
				frames.append(Transform3D(turn.scaled_local(Vector3(hole.size.x, hole.size.y, 1.0)), middle))
	_build_roof(kit)
	add_child(kit.make_node("Outside"))
	add_child(kit.make_body("RoofBody"))
	_add_frames(frames, trim)
	_build_panes()
	_build_entrance(trim)


func _add_wall_box(body: StaticBody3D, side: String, origin: Vector3, turn: Basis, length: float) -> void:
	var tall := height + PARAPET
	var parts: Array[Rect2] = [Rect2(0, 0, length, tall)]
	if side == "front":
		parts = cut(parts[0], [get_holes("front")[0]] as Array[Rect2])
	for part in parts:
		var box := BoxShape3D.new()
		box.size = Vector3(part.size.x, part.size.y, WALL)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(turn, origin + turn * Vector3(part.get_center().x, part.get_center().y, -WALL / 2.0))
		body.add_child(shape)


func _add_frames(places: Array[Transform3D], trim: Color) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = StreetProps.window_frame()
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_color(i, trim)
	var node := MultiMeshInstance3D.new()
	node.name = "Frames"
	node.multimesh = many
	node.visibility_range_end = 130.0
	add_child(node)


## The glass is one object per floor, because every floor comes and goes by itself.
func _build_panes() -> void:
	for level in floors:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: String in ["front", "right", "back", "left"]:
			var info := get_side(side)
			var number := 0
			for hole in get_floor_windows(side, level):
				number += 1
				if side == "front" and level == 0 and number == 1:
					continue # The doors.
				var middle: Vector3 = info[0] + info[1] * hole.get_center().x + Vector3.UP * hole.get_center().y - info[2] * 0.12
				tool.set_normal(info[2])
				tool.set_uv2(hole.size)
				tool.set_color(Color8((seed_value + level * 7) % 251, (number * 37 + side.length() * 11) % 251, 0))
				for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
					tool.set_uv(corner * 0.5 + Vector2(0.5, 0.5))
					tool.add_vertex(middle + info[1] * hole.size.x / 2.0 * corner.x + Vector3.UP * hole.size.y / 2.0 * corner.y)
		_add_pane(level, tool.commit())


func _build_entrance(trim: Color) -> void:
	var z := depth / 2.0
	var kit := MeshKit.new()
	kit.box("painted_metal", Vector3(0, 2.95, z + 0.9), Vector3(4.2, 0.16, 1.8), trim.darkened(0.2))
	for x: float in [-1.6, 0.0, 1.6]:
		kit.box("lamp_glow", Vector3(x, 2.865, z + 0.9), Vector3(0.22, 0.02, 0.22))
	for x: float in [-1.04, 1.04]:
		kit.box("car_chrome", Vector3(x, ENTRANCE.y / 2.0 + FLOOR_Y, z - 0.1), Vector3(0.08, ENTRANCE.y, 0.12))
	kit.box("car_chrome", Vector3(0, FLOOR_Y + ENTRANCE.y - 0.06, z - 0.1), Vector3(ENTRANCE.x, 0.12, 0.12))
	kit.box("cloth", Vector3(0, CityBuilder.CURB_HEIGHT + 0.01, z + 0.8), Vector3(1.9, 0.014, 1.3), Color(0.16, 0.13, 0.12))
	for x: float in [-1.16, 1.16]: # A yellow frame around the yellow doors.
		kit.box("painted_metal", Vector3(x, (ENTRANCE.y + FLOOR_Y) / 2.0 + 0.06, z + 0.02), Vector3(0.18, ENTRANCE.y + FLOOR_Y, 0.10), OPENS)
	_add_lift_sign(kit, Vector3(2.45, 3.05, z))
	add_child(kit.make_node("Entrance"))
	var words := Label3D.new()
	words.text = "%d   %s   ▲▼ LIFT" % [house_number, title]
	words.font_size = 110
	words.pixel_size = 0.0026
	words.outline_size = 0
	words.modulate = Color(1.0, 0.92, 0.74)
	words.position = Vector3(0, 3.24, z + 1.82) # On the front edge, so you can read it from below.
	words.visibility_range_end = 90.0
	add_child(words)

	for side: float in [-1.0, 1.0]:
		var door := Door.new()
		door.name = "FrontDoor" if side < 0.0 else "FrontDoorRight"
		# The right half is turned around, so for it inward is the other way.
		door.setup("front door", Vector3(0.99, 2.38, 0.05), OPENS, side > 0.0, true)
		door.position = Vector3(side, FLOOR_Y, z - 0.14)
		door.rotation.y = 0.0 if side < 0.0 else PI
		add_child(door)
		if side < 0.0:
			front_door = door
		else:
			front_door.partner = door
			door.partner = front_door


func _build_roof(kit: MeshKit) -> void:
	kit.collide = true
	for area in get_slab_areas():
		kit.quad("roof", Vector3(area.get_center().x, height, area.get_center().y), Vector3.RIGHT * area.size.x / 2.0, Vector3.FORWARD * area.size.y / 2.0)
	var shade := color.darkened(0.1)
	var thick := PARTITION
	var tall := 2.9
	# The stairs need a little room in front of them, the lifts don't.
	var stair_end := strip_right + thick
	var z1 := stair_front + 1.45
	var z2 := stair_front + thick
	kit.block("brick", Vector3(0, height, back - thick / 2.0), Vector3(core_right - core_left, tall, thick), shade)
	kit.block("brick", Vector3(core_left + thick / 2.0, height, (back + z1) / 2.0), Vector3(thick, tall, z1 - back), shade)
	kit.block("brick", Vector3(stair_end - thick / 2.0, height, (back + z1) / 2.0), Vector3(thick, tall, z1 - back), shade)
	kit.block("brick", Vector3(core_right - thick / 2.0, height, (back + z2) / 2.0), Vector3(thick, tall, z2 - back), shade)
	var door_x := strip_right - 0.65
	for piece in cut(Rect2(core_left, height, stair_end - core_left, tall), [Rect2(door_x - 0.5, height, 1.0, 2.1)] as Array[Rect2]):
		kit.box("brick", Vector3(piece.get_center().x, piece.get_center().y, z1 - thick / 2.0), Vector3(piece.size.x, piece.size.y, thick), shade)
	var doorways: Array[Rect2] = []
	for x in lift_middles:
		doorways.append(Rect2(x - TOWER_LIFT_DOOR / 2.0, height, TOWER_LIFT_DOOR, Lift.DOOR_TALL))
	for piece in cut(Rect2(stair_end, height, core_right - stair_end, tall), doorways):
		kit.box("brick", Vector3(piece.get_center().x, piece.get_center().y, z2 - thick / 2.0), Vector3(piece.size.x, piece.size.y, thick), shade)
	kit.block("roof", Vector3((core_left + stair_end) / 2.0, height + tall, (back + z1) / 2.0), Vector3(stair_end - core_left + 0.2, 0.15, z1 - back + 0.2))
	kit.block("roof", Vector3((stair_end + core_right) / 2.0, height + tall, (back + z2) / 2.0), Vector3(core_right - stair_end + 0.2, 0.14, z2 - back + 0.2))
	kit.box("painted_metal", Vector3(stair_left + FLIGHT_WIDTH / 2.0, height + 0.5, stair_front + 0.05), Vector3(FLIGHT_WIDTH, 1.0, 0.04), Color(0.15, 0.15, 0.16))

	var roof_door := Door.new()
	roof_door.name = "RoofDoor"
	roof_door.setup("roof door", Vector3(1.0, 2.1, 0.05), Color(0.30, 0.33, 0.33), true)
	roof_door.position = Vector3(door_x - 0.5, height, z1 - thick / 2.0)
	add_child(roof_door)
	_roof_landings = add_landings(self, floors)

	# A terrace with planters along the front, and machines on the sides.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 3:
		var x := (i - 1) * width * 0.3
		kit.place = Transform3D(Basis.IDENTITY, Vector3(x, height, front - 0.55))
		kit.block("wood", Vector3.ZERO, Vector3(2.2, 0.50, 0.6))
		kit.place.origin.y += 0.2
		for k in 3:
			kit.place.origin.x = x + (k - 1) * 0.7
			Furniture.plant(kit, rng)
	kit.place = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		var spot := Vector3(side * (right - 1.5), height, back + 2.2)
		if absf(spot.x) - 1.0 > core_right + 0.3:
			kit.block("painted_metal", spot, Vector3(1.8, 1.3, 1.5), Color(0.62, 0.63, 0.62))
			kit.bar("painted_metal", spot + Vector3.UP * 1.3, spot + Vector3.UP * 1.36, 0.55, 0.55, 16, Color(0.18, 0.18, 0.18))
