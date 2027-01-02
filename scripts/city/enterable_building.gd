class_name EnterableBuilding
extends Node3D
## A building you can walk into, from the front door up to the roof.
##
## The outside is always there. Inside, only the floors around the player exist. They
## are built one at a time and thrown away again behind you (see interiors.gd), so a
## phone never has to hold a whole building.
##
## Everything is measured from the middle of the building at street level.
## +Z points out of the front door, and "left" is the left as you face the front.
##
##   back ┌───────────┬─────────────┐
##        │           │   bedroom   │
##        │ bathroom  ├── ─────────-┤
##        ├───────────┤             │
##        │  stairs   │ living room │
##        │  up/down  │ and kitchen │
##        │           │             │
##        │  hall      door         │
##        │            [lift]       │
##  front └── door ───┴── windows ──┘

const WALL := 0.25            ## How thick the outside walls are.
const PARTITION := 0.12       ## How thick the inside walls are.
const FLOOR_Y := 0.16         ## The ground floor, just above the sidewalk.
const SLAB := 0.25            ## How thick the floors are.
const HALL := 3.6             ## From the front wall to the stairs.
const STRIP := 2.5            ## Width of the hall and stairs.
const FLIGHT := 2.8           ## Length of one flight, seen from above.
const FLIGHT_WIDTH := 1.2
const LANDING := 1.1
const BATHROOM := 3.0
const DOORWAY := Vector2(1.0, 2.1)
const PARAPET := 0.9
## Every door from the street that opens has this color, and no other door does.
const OPENS := Color(0.95, 0.66, 0.08)
const DOORS_SEEN := 110.0      ## The yellow ones are worth seeing from far away.
## The lift shaft, in the corner between the hall and the front wall.
const LIFT_SIZE := Vector2(1.44, 1.56) ## Width and depth, as you see it from the hall.
const LIFT_DOOR := 0.9
const LIFT_FROM := 6.35       ## Narrower buildings have no room for one.

## Lets indoor lamps light only indoor things, and not shine through walls.
const INDOOR_LAYER := 2

var width: float
var depth: float
var height: float
var floors: int
var story: float              ## Height of one floor.
var color: Color
var seed_value: int
var blank: Dictionary
## A gym takes the whole ground floor instead of an apartment.
var has_gym := false
var house_number: int
var front_door: Door
var is_loaded := false
var lifts: Array[Lift] = []

# Handy positions, worked out once in setup().
var left: float
var right: float
var front: float
var back: float
var strip_right: float
var stair_left: float
var stair_front: float
var stair_back: float
var bath_back: float

var _interior: Node3D
var _floors := {}              ## Level: its node, for the floors that exist now.
var _panes: Array[MeshInstance3D] = [] ## The glass of each floor, for when you are near.
var _far_pane: MeshInstance3D ## All of it in one piece, for when you are not.
## The lift doors on the roof are always there, like everything else outside.
var _roof_landings: Array[LiftLanding] = []

static var _far_glass: ShaderMaterial
static var _near_glass: StandardMaterial3D


func setup(building: Dictionary) -> void:
	var entrance: Dictionary = building.entrance
	position = Vector3(entrance.x, 0.0, entrance.z)
	rotation.y = entrance.angle
	width = entrance.width
	depth = entrance.depth
	blank = entrance.blank
	height = building.height
	floors = maxi(2, roundi((height - FLOOR_Y) / 3.35))
	story = (height - FLOOR_Y) / floors
	color = Color(building.color[0], building.color[1], building.color[2])
	seed_value = int(building.bin)
	house_number = 10 + seed_value % 180

	_plan()
	_build_outside()
	_join_panes()
	_hide_small_things()


## A spot on the street, this many meters in front of the door of a building. Takes the
## "entrance" from the map, whose x and z are the middle of the building and not the door.
static func find_front_of_door(entrance: Dictionary, meters: float) -> Vector3:
	var door: float = 0.0 if entrance.get("kind") == "tower" else 1.5 - entrance.width / 2.0
	var turned := Basis(Vector3.UP, entrance.angle)
	return Vector3(entrance.x, 0.0, entrance.z) + turned * Vector3(door, 0.0, entrance.depth / 2.0 + meters)


## Works out where everything goes.
func _plan() -> void:
	left = -width / 2.0 + WALL
	right = -left
	front = depth / 2.0 - WALL
	back = -front
	strip_right = left + STRIP
	stair_left = left
	stair_front = front - HALL
	stair_back = stair_front - FLIGHT - LANDING
	bath_back = stair_back - BATHROOM
	if bath_back < back + 0.6:
		bath_back = back


func floor_y(level: int) -> float:
	return FLOOR_Y + level * story


## How far a point is from the building, seen from above. 0 means inside.
func distance_to(point: Vector3) -> float:
	var local := global_transform.affine_inverse() * point
	var outside := Vector2(absf(local.x) - width / 2.0, absf(local.z) - depth / 2.0).max(Vector2.ZERO)
	return outside.length()


## True inside the walls and under the roof.
func contains(point: Vector3) -> bool:
	return distance_to(point) <= 0.0 and point.y < global_position.y + height - 0.5


# ---------- Lifts ----------

func has_lift() -> bool:
	return width >= LIFT_FROM


## Where the shafts go through the floors, seen from above.
func get_lift_holes() -> Array[Rect2]:
	if not has_lift():
		return []
	return [Rect2(strip_right + PARTITION, front - LIFT_SIZE.x, LIFT_SIZE.y, LIFT_SIZE.x)]


## The middle of each lift's doorway on the ground floor, with +Z into the hall.
func get_lift_places() -> Array[Transform3D]:
	if not has_lift():
		return []
	return [Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(strip_right + PARTITION, FLOOR_Y, front - LIFT_SIZE.x / 2.0))]


func get_lift_size() -> Vector2:
	return LIFT_SIZE


func get_lift_door() -> float:
	return LIFT_DOOR


func _add_lifts() -> void:
	var heights: Array[float] = []
	var names: Array[String] = []
	for level in floors + 1:
		heights.append(floor_y(level) - FLOOR_Y)
		names.append(str(level + 1) if level < floors else "R")
	var places := get_lift_places()
	for i in places.size():
		var lift := Lift.new()
		lift.name = "Lift%d" % (i + 1)
		lift.setup(get_lift_size(), get_lift_door(), heights, names)
		lift.transform = places[i]
		add_child(lift)
		lifts.append(lift)
		lift.add_landing(_roof_landings[i])


## The doors and the call buttons on one floor. Level "floors" is the roof.
func add_landings(parent: Node3D, level: int) -> Array[LiftLanding]:
	var made: Array[LiftLanding] = []
	var places := get_lift_places()
	for i in places.size():
		var landing := LiftLanding.new()
		landing.name = "LiftDoor%d" % (i + 1)
		landing.setup(level, get_lift_door(), PARTITION)
		landing.transform = places[i].translated(Vector3.UP * (floor_y(level) - FLOOR_Y))
		parent.add_child(landing)
		made.append(landing)
		if i < lifts.size():
			lifts[i].add_landing(landing)
	return made


# ---------- Loading and unloading ----------

func load_interior() -> void:
	if is_loaded:
		return
	_interior = Node3D.new()
	_interior.name = "Inside"
	add_child(_interior)
	_add_lifts()
	is_loaded = true
	_show_rooms()


func unload_interior() -> void:
	if not is_loaded:
		return
	_interior.queue_free()
	_interior = null
	_floors.clear()
	for lift in lifts:
		lift.queue_free()
	lifts.clear()
	for landing in _roof_landings:
		landing.show_open(0.0)
	is_loaded = false
	_show_rooms()
	if front_door.is_open:
		front_door.set_open(false)
		if front_door.partner:
			front_door.partner.set_open(false)


func get_level(y: float) -> int:
	return clampi(floori((y - FLOOR_Y + 0.5) / story), 0, floors - 1)


func has_floor(level: int) -> bool:
	return _floors.has(level)


## Called a few times a second while you are near: builds the floor you are on and the
## ones above and below, and removes the rest. While a lift takes you somewhere, only
## the floor you are going to is needed, and it is built behind closed doors.
## Builds one floor at most, and says if it did, so the picture never stops for long.
func update_floors(y: float) -> bool:
	if not is_loaded:
		return false
	var here := get_level(y)
	var wanted: Array[int] = [here, here + 1, here - 1]
	var is_riding := false
	for lift in lifts:
		if lift.is_carrying() and lift.get_next() >= 0:
			here = mini(lift.get_next(), floors - 1)
			wanted = [here]
			is_riding = true
	var has_changed := false
	for level: int in _floors.keys():
		if level not in wanted:
			_floors[level].queue_free()
			_floors.erase(level)
			has_changed = true
	var has_built := false
	for level in wanted:
		if level >= 0 and level < floors and not _floors.has(level):
			_floors[level] = _build_floor(level)
			has_built = true
			break
	if has_changed or has_built:
		_show_rooms()
	# Lamps shine through floors here, so lighting them all would be slow and wrong.
	for level: int in _floors:
		var is_near := is_riding or absf(floor_y(level) + story / 2.0 - (y + 1.0)) < story * _get_lamp_reach()
		for lamp in _floors[level].find_children("Lamp*", "OmniLight3D", false, false):
			(lamp as OmniLight3D).visible = is_near
	_bring_people(here)
	return has_built


func _build_floor(level: int) -> Node3D:
	return InteriorBuilder.build_floor(self, _interior, level)


## How many floors away a lamp still has to be on.
func _get_lamp_reach() -> float:
	return 0.8


func _bring_people(_level: int) -> void:
	pass


## Clear glass where the real rooms are, and painted ones behind it elsewhere.
func _show_rooms() -> void:
	_far_pane.visible = not is_loaded
	for level in floors:
		_panes[level].visible = is_loaded
		_panes[level].material_override = _get_near_glass() if _floors.has(level) else _get_far_glass()


# ---------- Windows and doors ----------

## The holes in one outside wall, as rectangles. x runs from the wall's left end as
## seen from outside, and y is the height above the street.
func get_holes(side: String) -> Array[Rect2]:
	var holes: Array[Rect2] = []
	for level in floors:
		var y := floor_y(level)
		match side:
			"front":
				if level == 0:
					holes.append(Rect2(1.5 - 0.55, y, 1.1, 2.35))
				else:
					holes.append(Rect2(1.5 - 0.45, y + 0.75, 0.9, 1.6))
				_add_window_row(holes, get_windows_from(), width - WALL - 0.3, y)
			"back":
				_add_window_row(holes, WALL + 0.3, width - WALL - STRIP - 0.35, y)
				if bath_back == back:
					holes.append(Rect2(width - 1.5 - 0.3, y + 1.35, 0.6, 0.85))
			"right":
				if not blank.right:
					var walls := get_room_walls(level)
					var z := front - 1.6
					while z > back + 1.2:
						if walls.all(func(wall: float) -> bool: return absf(wall - z) > 0.9):
							holes.append(Rect2(depth / 2.0 - z - 0.5, y + 0.75, 1.0, 1.6))
						z -= 2.7
	return holes


## The first windows at the front start behind the lift.
func get_windows_from() -> float:
	return STRIP + WALL + (PARTITION * 2.0 + LIFT_SIZE.y + 0.15 if has_lift() else 0.35)


func _add_window_row(holes: Array[Rect2], from: float, to: float, y: float) -> void:
	var count := maxi(1, floori((to - from) / 2.0))
	var spacing := (to - from) / count
	for i in count:
		holes.append(Rect2(from + spacing * (i + 0.5) - 0.55, y + 0.75, 1.1, 1.6))


## Where the walls between the rooms stand, from back to front.
func get_room_walls(level: int) -> Array[float]:
	if has_gym and level == 0:
		return []
	var walls: Array[float] = [_keep_clear(back + clampf((front - back) * 0.36, 3.2, 5.0))]
	var last := front - 8.6
	if front - walls[0] > 11.5:
		# Long buildings have more bedrooms, not one endless one.
		var rooms := maxi(1, roundi((last - walls[0]) / 5.0))
		for i in rooms:
			var wall := _keep_clear(lerpf(walls[0], last, (i + 1.0) / rooms))
			if wall - walls[-1] > 2.4:
				walls.append(wall)
	return walls


## Moves a wall that would otherwise end in the middle of the bathroom door.
func _keep_clear(z: float) -> float:
	var door := stair_back - 1.3
	if absf(z - door) < 0.75:
		return door + 0.75
	return z


## One wall's position: [left end, direction to the right, direction outward, length].
func get_side(side: String) -> Array:
	var x := width / 2.0
	var z := depth / 2.0
	match side:
		"front": return [Vector3(-x, 0, z), Vector3.RIGHT, Vector3.BACK, width]
		"right": return [Vector3(x, 0, z), Vector3.FORWARD, Vector3.RIGHT, depth]
		"back": return [Vector3(x, 0, -z), Vector3.LEFT, Vector3.FORWARD, width]
		_: return [Vector3(-x, 0, -z), Vector3.BACK, Vector3.LEFT, depth]


## Cuts "area" into rectangles that leave the holes open.
static func cut(area: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var inside: Array[Rect2] = []
	var heights: Array[float] = [area.position.y, area.end.y]
	for hole in holes:
		var part := area.intersection(hole)
		if part.has_area():
			inside.append(part)
			heights.append(part.position.y)
			heights.append(part.end.y)
	heights.sort()
	var pieces: Array[Rect2] = []
	for i in heights.size() - 1:
		var low := heights[i]
		var high := heights[i + 1]
		if high - low < 0.001:
			continue
		var middle := (low + high) / 2.0
		var row: Array[Rect2] = inside.filter(func(h: Rect2) -> bool: return h.position.y < middle and h.end.y > middle)
		row.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		var x := area.position.x
		for hole in row:
			if hole.position.x - x > 0.001:
				pieces.append(Rect2(x, low, hole.position.x - x, high - low))
			x = maxf(x, hole.end.x)
		if area.end.x - x > 0.001:
			pieces.append(Rect2(x, low, area.end.x - x, high - low))
	return pieces


# ---------- Outside ----------

func _build_outside() -> void:
	var kit := MeshKit.new()
	var glass: Array[SurfaceTool] = []
	for level in floors:
		glass.append(SurfaceTool.new())
		glass[level].begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim := Color(0.80, 0.77, 0.70) if seed_value % 3 else Color(0.20, 0.20, 0.21)
	var ledge := Color(0.72, 0.68, 0.60)

	kit.collide = true
	for side: String in ["front", "right", "back", "left"]:
		var info := get_side(side)
		var origin: Vector3 = info[0]
		var along: Vector3 = info[1]
		var out: Vector3 = info[2]
		var length: float = info[3]
		var holes := get_holes(side)
		for piece in cut(Rect2(0, 0, length, height + PARAPET), holes):
			var center := origin + along * piece.get_center().x + Vector3.UP * piece.get_center().y
			kit.quad("brick", center, along * piece.size.x / 2.0, Vector3.UP * piece.size.y / 2.0, color)
		# The parapet's inner face and top.
		var top := origin + along * length / 2.0 + Vector3.UP * (height + PARAPET / 2.0) - out * WALL
		kit.quad("brick", top, -along * length / 2.0, Vector3.UP * PARAPET / 2.0, color.darkened(0.15))
		kit.quad("stone", origin + along * length / 2.0 + Vector3.UP * (height + PARAPET) - out * WALL / 2.0,
			along * length / 2.0, -out * WALL / 2.0, ledge)
		for i in holes.size():
			_add_opening(kit, glass[get_level(holes[i].position.y)], side, i, holes[i], origin, along, out, trim, ledge)

	_build_roof(kit)
	add_child(kit.make_node("Outside"))
	add_child(kit.make_body("OutsideBody"))
	_build_front_details(trim, ledge)

	for level in floors:
		_add_pane(level, glass[level].commit())


## The glass is one object per floor, because every floor comes and goes by itself.
func _add_pane(level: int, mesh: ArrayMesh) -> void:
	var pane := MeshInstance3D.new()
	pane.name = "Glass%d" % (level + 1)
	pane.mesh = mesh
	pane.material_override = _get_far_glass()
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	_panes.append(pane)


func _join_panes() -> void:
	var all := SurfaceTool.new()
	for pane in _panes:
		if pane.mesh.get_surface_count() > 0:
			all.append_from(pane.mesh, 0, Transform3D.IDENTITY)
	_far_pane = MeshInstance3D.new()
	_far_pane.name = "Glass"
	_far_pane.mesh = all.commit()
	_far_pane.material_override = _get_far_glass()
	_far_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_far_pane)
	_show_rooms()


## Nobody sees a door handle from across the park. With a hundred buildings, not
## drawing those saves a phone a lot of work.
func _hide_small_things() -> void:
	for child in get_children():
		if child is Door or child is LiftLanding:
			for part: GeometryInstance3D in child.find_children("*", "GeometryInstance3D", true, false):
				part.visibility_range_end = DOORS_SEEN if child == front_door or child == front_door.partner else 60.0


## The edges of a hole in the wall and, for windows, the frame and glass.
func _add_opening(kit: MeshKit, glass: SurfaceTool, side: String, index: int, hole: Rect2, origin: Vector3, along: Vector3, out: Vector3, trim: Color, ledge: Color) -> void:
	var middle := origin + along * hole.get_center().x + Vector3.UP * hole.get_center().y
	var half_wide := along * hole.size.x / 2.0
	var half_tall := Vector3.UP * hole.size.y / 2.0
	var inward := -out * WALL / 2.0
	kit.quad("brick", middle - half_wide + inward, inward, half_tall, color)
	kit.quad("brick", middle + half_wide + inward, -inward, half_tall, color)
	kit.quad("stone", middle + half_tall + inward, half_wide, inward * -1.0, ledge)
	kit.quad("stone", middle - half_tall + inward, half_wide, inward, ledge)

	var is_door := side == "front" and index == 0
	var turn := Basis(along, Vector3.UP, out)
	kit.collide = false
	kit.box("stone", middle + half_tall + Vector3.UP * 0.11 + out * 0.03, Vector3(hole.size.x + 0.3, 0.22, 0.12), ledge, turn)
	if not is_door:
		kit.box("stone", middle - half_tall - Vector3.UP * 0.05 + out * 0.06, Vector3(hole.size.x + 0.24, 0.10, 0.20), ledge, turn)
		var pane := middle - out * 0.12
		for x: float in [-1.0, 1.0]:
			kit.box("plain", pane + half_wide * x * 0.96, Vector3(0.06, hole.size.y, 0.07), trim, turn)
		for y: float in [-0.97, 0.0, 0.97]:
			kit.box("plain", pane + half_tall * y, Vector3(hole.size.x, 0.055, 0.07), trim, turn)
		glass.set_normal(out)
		glass.set_uv2(hole.size)
		# Blue and alpha say which curtains to paint while the real ones aren't loaded.
		var curtains := Curtains.pick(self, side, index, hole)
		glass.set_color(Color8(seed_value % 251, (index * 37 + side.length() * 11) % 251,
			0 if curtains.is_empty() else curtains.color + 1, roundi(curtains.get("drawn", 0.0) * 255.0)))
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			glass.set_uv(corner * 0.5 + Vector2(0.5, 0.5))
			glass.add_vertex(pane + half_wide * corner.x + half_tall * corner.y)
	# Windows are solid to walk into, even though you see through them.
	kit.collide = true
	if not is_door:
		for vertex: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			kit.solid.append(middle - out * 0.12 + half_wide * vertex.x + half_tall * vertex.y)


## The floor areas around the stairwell and the lifts, as seen from above.
func get_slab_areas() -> Array[Rect2]:
	return cut(Rect2(left, back, right - left, front - back), get_floor_holes())


func get_floor_holes() -> Array[Rect2]:
	var holes: Array[Rect2] = [Rect2(stair_left, stair_back, STRIP, stair_front - stair_back)]
	holes.append_array(get_lift_holes())
	return holes


func _build_roof(kit: MeshKit) -> void:
	for area in get_slab_areas():
		var middle := Vector3(area.get_center().x, height, area.get_center().y)
		kit.quad("roof", middle, Vector3.RIGHT * area.size.x / 2.0, Vector3.FORWARD * area.size.y / 2.0)

	# The little house on the roof where the stairs come out.
	var x0 := left
	var x1 := strip_right + 0.15
	var z0 := stair_back - 0.15
	var z1 := stair_front + 1.45
	var tall := 2.5
	var shade := color.darkened(0.1)
	var door_x := strip_right - 0.75
	kit.block("brick", Vector3(x0 + 0.075, height, (z0 + z1) / 2.0), Vector3(0.15, tall, z1 - z0), shade)
	kit.block("brick", Vector3(x1 - 0.075, height, (z0 + z1) / 2.0), Vector3(0.15, tall, z1 - z0), shade)
	kit.block("brick", Vector3((x0 + x1) / 2.0, height, z0 + 0.075), Vector3(x1 - x0, tall, 0.15), shade)
	for piece in cut(Rect2(x0, height, x1 - x0, tall), [Rect2(door_x - 0.5, height, 1.0, 2.1)] as Array[Rect2]):
		kit.box("brick", Vector3(piece.get_center().x, piece.get_center().y, z1 - 0.075), Vector3(piece.size.x, piece.size.y, 0.15), shade)
	kit.block("roof", Vector3((x0 + x1) / 2.0, height + tall, (z0 + z1) / 2.0), Vector3(x1 - x0 + 0.3, 0.15, z1 - z0 + 0.3))

	# A railing where the stairwell is open.
	kit.box("painted_metal", Vector3(left + FLIGHT_WIDTH / 2.0, height + 0.5, stair_front + 0.05), Vector3(FLIGHT_WIDTH, 1.0, 0.04), Color(0.15, 0.15, 0.16))

	var roof_door := Door.new()
	roof_door.name = "RoofDoor"
	roof_door.setup("roof door", Vector3(1.0, 2.1, 0.05), Color(0.30, 0.33, 0.33), true)
	roof_door.position = Vector3(door_x - 0.5, height, z1 - 0.075)
	add_child(roof_door)

	if has_lift():
		_build_lift_house(kit, get_lift_holes()[0], shade, tall + 0.2)
	_roof_landings = add_landings(self, floors)

	# Things that live on roofs.
	if width > 7.0:
		kit.block("painted_metal", Vector3(right - 1.2, height, back + 2.2), Vector3(1.1, 0.95, 1.1), Color(0.62, 0.63, 0.62))
		kit.bar("painted_metal", Vector3(right - 1.2, height + 0.95, back + 2.2), Vector3(right - 1.2, height + 1.0, back + 2.2), 0.42, 0.42, 14, Color(0.18, 0.18, 0.18))
	kit.bar("painted_metal", Vector3(right - 0.5, height, 0.0), Vector3(right - 0.5, height + 0.8, 0.0), 0.07, 0.07, 8, Color(0.5, 0.5, 0.5))


## The other little house on the roof, where the lift comes out.
func _build_lift_house(kit: MeshKit, hole: Rect2, shade: Color, tall: float) -> void:
	var thick := PARTITION
	var middle := hole.get_center()
	kit.block("brick", Vector3(hole.end.x + thick / 2.0, height, middle.y), Vector3(thick, tall, hole.size.y + thick * 2.0), shade)
	for z: float in [hole.position.y - thick / 2.0, hole.end.y + thick / 2.0]:
		kit.block("brick", Vector3(middle.x, height, z), Vector3(hole.size.x, tall, thick), shade)
	var doorway := Rect2(middle.y - LIFT_DOOR / 2.0, height, LIFT_DOOR, Lift.DOOR_TALL)
	for piece in cut(Rect2(hole.position.y - thick, height, hole.size.y + thick * 2.0, tall), [doorway] as Array[Rect2]):
		kit.box("brick", Vector3(hole.position.x - thick / 2.0, piece.get_center().y, piece.get_center().x), Vector3(thick, piece.size.y, piece.size.x), shade)
	kit.block("roof", Vector3(middle.x, height + tall, middle.y), Vector3(hole.size.x + 0.5, 0.15, hole.size.y + 0.5))


func _build_front_details(trim: Color, ledge: Color) -> void:
	var kit := MeshKit.new()
	var z := depth / 2.0
	# The cornice: the heavy ledge along the top of old New York fronts.
	var top := height + PARAPET - 0.15
	kit.box("plain", Vector3(0, top, z + 0.22), Vector3(width, 0.16, 0.44), trim)
	kit.box("plain", Vector3(0, top - 0.20, z + 0.12), Vector3(width, 0.26, 0.24), trim.darkened(0.12))
	var brackets := floori(width / 0.9)
	for i in brackets + 1:
		var x := lerpf(-width / 2.0 + 0.15, width / 2.0 - 0.15, float(i) / brackets)
		kit.box("plain", Vector3(x, top - 0.36, z + 0.16), Vector3(0.14, 0.50, 0.32), trim.darkened(0.05))
	kit.box("stone", Vector3(0, floor_y(1) - 0.12, z + 0.05), Vector3(width, 0.18, 0.10), ledge)

	# In front of the lift shaft there is only a window with its blind down, so the
	# front still looks regular from the street.
	if has_lift():
		var blind_x := -width / 2.0 + (STRIP + WALL + get_windows_from()) / 2.0 - 0.05
		for level in floors:
			var middle := Vector3(blind_x, floor_y(level) + 1.55, z)
			kit.box("plain", middle + Vector3(0, 0, 0.005), Vector3(0.90, 1.60, 0.01), Color(0.72, 0.69, 0.62))
			for side: float in [-1.0, 1.0]:
				kit.box("plain", middle + Vector3(side * 0.45, 0, 0.02), Vector3(0.06, 1.6, 0.04), trim)
			for y: float in [-0.78, 0.0, 0.78]:
				kit.box("plain", middle + Vector3(0, y, 0.02), Vector3(0.9, 0.055, 0.04), trim)
			kit.box("stone", middle + Vector3(0, 0.91, 0.03), Vector3(1.2, 0.22, 0.12), ledge)
			kit.box("stone", middle + Vector3(0, -0.85, 0.06), Vector3(1.14, 0.10, 0.20), ledge)

	# A canopy and lamps, so you can tell from the street which doors open.
	var door_x := -width / 2.0 + 1.5
	var canopy := Color(0.10, 0.24, 0.18)
	kit.box("cloth", Vector3(door_x, 2.85, z + 0.65), Vector3(1.7, 0.05, 1.3), canopy, Basis(Vector3.RIGHT, 0.12))
	kit.box("cloth", Vector3(door_x, 2.68, z + 1.29), Vector3(1.7, 0.24, 0.03), canopy)
	kit.box("lamp_glow", Vector3(door_x, 2.56, z + 0.04), Vector3(1.1, 0.05, 0.05))
	kit.box("cloth", Vector3(door_x, CityBuilder.CURB_HEIGHT + 0.012, z + 0.55), Vector3(1.3, 0.014, 0.8), OPENS.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		var lamp := Vector3(door_x + side * 0.72, 2.05, z + 0.10)
		kit.box("painted_metal", lamp, Vector3(0.10, 0.30, 0.10), Color(0.1, 0.1, 0.1))
		kit.box("lamp_glow", lamp + Vector3(0, 0, 0.06), Vector3(0.07, 0.22, 0.03))
	if has_lift():
		_add_lift_sign(kit, Vector3(door_x + 0.98, 3.42, z))
	add_child(kit.make_node("FrontDetails"))
	if has_gym:
		add_child(GymBuilder.make_sign(self))

	var number := Label3D.new()
	number.text = str(house_number)
	number.font_size = 96
	number.pixel_size = 0.0021
	number.outline_size = 0
	number.position = Vector3(door_x, 2.68, z + 1.315)
	number.visibility_range_end = 45.0
	add_child(number)

	front_door = Door.new()
	front_door.name = "FrontDoor"
	front_door.setup("front door", Vector3(1.1, 2.35, 0.06), OPENS, false, true)
	front_door.position = Vector3(door_x - 0.55, FLOOR_Y, z - 0.12)
	add_child(front_door)


## A sign that sticks out over the sidewalk, so you can read it while you walk past.
## "spot" is where it touches the wall.
func _add_lift_sign(kit: MeshKit, spot: Vector3) -> void:
	var middle := spot + Vector3(0, 0, 0.50)
	kit.box("painted_metal", middle, Vector3(0.10, 0.94, 0.70), Color(0.07, 0.08, 0.09))
	for y: float in [-0.49, 0.49]:
		kit.box("lamp_glow", middle + Vector3(0, y, 0), Vector3(0.12, 0.05, 0.74))
		kit.box("painted_metal", spot + Vector3(0, y * 0.7, 0.07), Vector3(0.04, 0.04, 0.16), Color(0.07, 0.08, 0.09))
	for side: float in [-1.0, 1.0]:
		var words := Label3D.new()
		words.text = "▲▼\nLIFT"
		words.font_size = 96
		words.pixel_size = 0.0030
		words.line_spacing = -18.0
		words.outline_size = 0
		words.modulate = Color(1.0, 0.80, 0.25)
		words.double_sided = false
		words.position = middle + Vector3(side * 0.056, 0, 0)
		words.rotation.y = side * PI / 2.0
		words.visibility_range_end = 90.0
		add_child(words)


static func _get_far_glass() -> ShaderMaterial:
	if _far_glass == null:
		_far_glass = ShaderMaterial.new()
		_far_glass.shader = load("res://shaders/window_glass.gdshader")
		_far_glass.set_shader_parameter("cloths", PackedColorArray(Curtains.COLORS))
	return _far_glass


static func _get_near_glass() -> StandardMaterial3D:
	if _near_glass == null:
		_near_glass = StandardMaterial3D.new()
		_near_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_near_glass.albedo_color = Color(0.55, 0.65, 0.68, 0.16)
		_near_glass.roughness = 0.03
		_near_glass.metallic_specular = 0.8
		_near_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _near_glass
