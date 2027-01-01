class_name TowerInterior
extends Object
## Builds one floor of a TowerBuilding: its walls, the stairs, and what it is used for.
##
## Things that repeat, like desks, are made once and then drawn many times, and a floor
## has six lamps at most. That keeps even the largest floors light enough for a phone.

const WALL_COLORS: Array[Color] = [Color(0.86, 0.85, 0.82), Color(0.76, 0.80, 0.80), Color(0.84, 0.78, 0.70)]
const ACCENTS: Array[Color] = [Color(0.16, 0.34, 0.40), Color(0.52, 0.24, 0.18), Color(0.22, 0.36, 0.24), Color(0.40, 0.30, 0.48), Color(0.66, 0.48, 0.18)]
const PARTITION := EnterableBuilding.PARTITION
const DOORWAY := EnterableBuilding.DOORWAY
const CORRIDOR := 2.1

static var _pod: ArrayMesh
static var _table: ArrayMesh


static func build_floor(tower: TowerBuilding, parent: Node3D, level: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = tower.seed_value * 31 + level
	var root := Node3D.new()
	root.name = "Floor%d" % (level + 1)
	root.set_meta("level", level)
	root.set_meta("people", [])
	parent.add_child(root)

	var kit := MeshKit.new()
	kit.collide = true
	var use := tower.get_use(level)
	var paint := WALL_COLORS[(tower.seed_value + level) % WALL_COLORS.size()]
	var accent := ACCENTS[(tower.seed_value + level) % ACCENTS.size()]
	_add_shell(tower, kit, level, use, paint)
	_add_core(tower, root, kit, level, paint if use != "lobby" else accent)
	InteriorBuilder._add_stairs(tower, kit, level)
	tower.add_landings(root, level)
	_add_lamps(tower, root, kit, level)
	_add_floor_sign(tower, root, level, use)
	match use:
		"lobby": _furnish_lobby(tower, root, kit, accent, rng)
		"flats": _furnish_flats(tower, root, kit, level, paint, rng)
		"canteen": _furnish_canteen(tower, root, kit, level, accent, rng)
		_: _furnish_office(tower, root, kit, level, accent, rng)
	kit.place = Transform3D.IDENTITY

	var mesh := kit.make_node("Rooms")
	mesh.layers = EnterableBuilding.INDOOR_LAYER
	root.add_child(mesh)
	root.add_child(kit.make_body("RoomsBody"))
	return root


# ---------- Floors, walls and the core ----------

static func _add_shell(tower: TowerBuilding, kit: MeshKit, level: int, use: String, paint: Color) -> void:
	var y := tower.floor_y(level)
	var boards := {"lobby": "stone", "office": "cloth", "flats": "wood", "canteen": "wood"}
	var tint: Color = {"lobby": Color(0.86, 0.83, 0.78), "office": Color(0.30, 0.33, 0.37)}.get(use, Color.WHITE)
	for area in tower.get_slab_areas():
		kit.quad(boards[use], Vector3(area.get_center().x, y, area.get_center().y), Vector3.RIGHT * area.size.x / 2.0, Vector3.FORWARD * area.size.y / 2.0, tint)
		kit.box("plaster", Vector3(area.get_center().x, y + tower.story - EnterableBuilding.SLAB / 2.0 - 0.005, area.get_center().y),
			Vector3(area.size.x, EnterableBuilding.SLAB - 0.01, area.size.y), Color(0.93, 0.92, 0.89))
	if level == 0: # There is no cellar.
		for hole in tower.get_floor_holes():
			var low := y if hole.position.x == tower.stair_left else 0.02
			kit.quad("tile", Vector3(hole.get_center().x, low, hole.get_center().y), Vector3.RIGHT * hole.size.x / 2.0, Vector3.FORWARD * hole.size.y / 2.0)
	# The outside walls are solid already. This is only what you see of them.
	kit.collide = false
	for side: String in ["front", "right", "back", "left"]:
		var info := tower.get_side(side)
		for piece in EnterableBuilding.cut(Rect2(0, y, info[3], tower.story), tower.get_floor_windows(side, level)):
			var center: Vector3 = info[0] + info[1] * piece.get_center().x + Vector3.UP * piece.get_center().y - info[2] * EnterableBuilding.WALL
			kit.quad("plaster", center, -info[1] * piece.size.x / 2.0, Vector3.UP * piece.size.y / 2.0, paint)
	kit.collide = true


static func _add_core(tower: TowerBuilding, root: Node3D, kit: MeshKit, level: int, paint: Color) -> void:
	var y := tower.floor_y(level)
	var tall := tower.story + 0.02
	var front := tower.stair_front
	var middle := (tower.back + front) / 2.0
	var deep := front - tower.back
	# Walls that run from the back to the front: beside the stairs, and the far end.
	for x: float in [tower.core_left + PARTITION / 2.0, tower.strip_right + PARTITION / 2.0, tower.core_right - PARTITION / 2.0]:
		kit.block("plaster", Vector3(x, y, middle), Vector3(PARTITION, tall, deep), paint)
	var holes := tower.get_lift_holes()
	for hole in holes:
		kit.block("plaster", Vector3(hole.get_center().x, y, hole.position.y - PARTITION / 2.0), Vector3(hole.size.x + PARTITION * 2.0, tall, PARTITION), paint)
		if hole.end.x < tower.core_right - 0.3:
			kit.block("plaster", Vector3(hole.end.x + PARTITION / 2.0, y, middle), Vector3(PARTITION, tall, deep), paint)
	# The long front wall, with a way through to the stairs, the lifts and the toilet.
	var doors: Array[Rect2] = [Rect2(tower.stair_left + 0.02, y, EnterableBuilding.STRIP - 0.04, 2.5)]
	for hole in holes:
		doors.append(Rect2(hole.get_center().x - tower.get_lift_door() / 2.0, y, tower.get_lift_door(), Lift.DOOR_TALL))
	if tower.toilet_left < INF:
		var door_x := tower.toilet_left + 0.75
		doors.append(Rect2(door_x - DOORWAY.x / 2.0, y, DOORWAY.x, DOORWAY.y))
		InteriorBuilder._add_door_frame(kit, Vector3(door_x, y, front + PARTITION / 2.0), Vector3.RIGHT, DOORWAY, PARTITION)
		_add_door(root, "restroom door", Vector3(door_x - 0.5, y, front + PARTITION / 2.0), 0.0, Color(0.30, 0.34, 0.36))
		var x := tower.toilet_left
		for i in 2:
			InteriorBuilder.place(kit, x + 0.55 + i * 1.15, y, tower.back, Vector3.BACK)
			Furniture.toilet(kit)
		kit.place = Transform3D.IDENTITY
		kit.block("painted_metal", Vector3(x + 1.13, y + 0.15, tower.back + 0.65), Vector3(0.03, 1.8, 1.3), Color(0.35, 0.42, 0.44))
		InteriorBuilder.place(kit, x + TowerBuilding.TOILET, y, front - 1.0, Vector3.LEFT)
		Furniture.sink(kit)
		kit.place = Transform3D.IDENTITY
		kit.collide = false
		kit.quad("tile", Vector3(x + TowerBuilding.TOILET / 2.0, y + 0.004, middle), Vector3.RIGHT * TowerBuilding.TOILET / 2.0, Vector3.FORWARD * deep / 2.0)
		kit.collide = true
	for piece in EnterableBuilding.cut(Rect2(tower.core_left, y, tower.core_right - tower.core_left, tower.story - EnterableBuilding.SLAB), doors):
		kit.box("plaster", Vector3(piece.get_center().x, piece.get_center().y, front + PARTITION / 2.0), Vector3(piece.size.x, piece.size.y, PARTITION), paint)


static func _add_door(root: Node3D, label: String, hinge: Vector3, turn: float, paint: Color, has_window := false) -> Door:
	var door := Door.new()
	door.setup(label, Vector3(1.0, 2.08, 0.045), paint, false, has_window)
	door.position = hinge
	door.rotation.y = turn
	root.add_child(door)
	return door


static func _add_lamps(tower: TowerBuilding, root: Node3D, kit: MeshKit, level: int) -> void:
	var top := tower.floor_y(level) + tower.story - EnterableBuilding.SLAB
	var wide := tower.right - tower.left
	var deep := tower.front - tower.stair_front
	# Long light panels that only glow, in rows over the whole floor...
	kit.collide = false
	if tower.get_use(level) != "flats":
		var columns := maxi(2, roundi(wide / 4.5))
		var rows := maxi(1, roundi(deep / 4.0))
		for i in columns:
			for k in rows:
				var spot := Vector3(tower.left + wide * (i + 0.5) / columns, top - 0.012, tower.stair_front + deep * (k + 0.5) / rows)
				kit.box("lamp_glow", spot, Vector3(1.5, 0.02, 0.28))
	kit.collide = true
	# ...and a few real lamps between them: one at the stairs, the others spread out.
	var across := clampi(roundi(wide / 11.0), 2, 3)
	var along := 1 if deep < 13.0 or across == 3 and wide > deep * 2.0 else 2
	if across * along > 5:
		across = 2
	_add_lamp(root, Vector3(tower.stair_left + EnterableBuilding.STRIP / 2.0, top - 0.3, tower.stair_front + 0.5), 1.0, 7.0)
	for i in across:
		for k in along:
			var reach := maxf(wide / across, deep / along) * 0.5 + 5.0
			_add_lamp(root, Vector3(tower.left + wide * (i + 0.5) / across, top - 0.5, tower.stair_front + deep * (k + 0.5) / along), 1.9, reach)


static func _add_lamp(root: Node3D, spot: Vector3, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = spot
	light.light_color = Color(1.0, 0.94, 0.84)
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 0.7
	light.light_specular = 0.2
	light.light_cull_mask = EnterableBuilding.INDOOR_LAYER | Mirror.ONLY_MIRRORS
	light.name = "Lamp"
	root.add_child(light, true)


static func _add_text(root: Node3D, words: String, spot: Vector3, size: float, color: Color, turn := 0.0) -> Label3D:
	var text := Label3D.new()
	text.text = words
	text.font_size = 72
	text.pixel_size = size / 72.0
	text.outline_size = 0
	text.modulate = color
	text.position = spot
	text.rotation.y = turn
	text.layers = EnterableBuilding.INDOOR_LAYER
	text.visibility_range_end = 30.0
	root.add_child(text)
	return text


## Next to the lifts, so you always know where you are.
static func _add_floor_sign(tower: TowerBuilding, root: Node3D, level: int, use: String) -> void:
	var z := tower.stair_front + PARTITION + 0.012
	var y := tower.floor_y(level)
	var words: String = {"lobby": tower.title, "flats": "Flats %d01 and up" % (level + 1), "canteen": "Canteen"}.get(use, tower.get_company(level))
	_add_text(root, words, Vector3(tower.lift_middles[0], y + 2.75, z), 0.26 if use == "lobby" else 0.19, Color(0.98, 0.90, 0.70) if use == "lobby" else Color(0.14, 0.14, 0.15))
	_add_text(root, str(level + 1), Vector3(tower.strip_right + 0.24, y + 1.9, z), 0.26, Color(0.75, 0.56, 0.22))


# ---------- Things drawn many times ----------

## Draws one mesh at many places, with a solid box around each.
static func _scatter(root: Node3D, node_name: String, mesh: Mesh, spots: Array[Vector3], size: Vector3) -> void:
	if spots.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	var box := BoxShape3D.new()
	box.size = size
	var body := StaticBody3D.new()
	body.name = node_name + "Body"
	var owner := body.create_shape_owner(body)
	for i in spots.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
		var part := owner if i == 0 else body.create_shape_owner(body)
		body.shape_owner_set_transform(part, Transform3D(Basis.IDENTITY, spots[i] + Vector3.UP * size.y / 2.0))
		body.shape_owner_add_shape(part, box)
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = many
	node.layers = EnterableBuilding.INDOOR_LAYER
	root.add_child(node)
	root.add_child(body)


## Two desks back to back, each with a screen, a keyboard and a chair.
static func _get_pod() -> ArrayMesh:
	if _pod:
		return _pod
	var kit := MeshKit.new()
	kit.box("cloth", Vector3(0, 0.95, 0), Vector3(1.6, 0.50, 0.03), Color(0.45, 0.50, 0.54))
	for side: float in [-1.0, 1.0]:
		kit.place = Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3.ZERO)
		kit.box("wood", Vector3(0, 0.73, 0.38), Vector3(1.6, 0.03, 0.72), Color(1.2, 1.15, 1.1))
		for x: float in [-0.76, 0.76]:
			kit.box("painted_metal", Vector3(x, 0.36, 0.38), Vector3(0.04, 0.72, 0.66), Color(0.25, 0.25, 0.27))
		kit.box("plain", Vector3(-0.1, 1.00, 0.16), Vector3(0.56, 0.33, 0.025), Color(0.08, 0.08, 0.09))
		kit.box("screen", Vector3(-0.1, 1.00, 0.174), Vector3(0.53, 0.30, 0.004), Color(0.55, 0.68, 0.80))
		kit.box("plain", Vector3(-0.1, 0.79, 0.15), Vector3(0.06, 0.12, 0.04), Color(0.08, 0.08, 0.09))
		kit.box("plain", Vector3(-0.1, 0.752, 0.44), Vector3(0.42, 0.015, 0.14), Color(0.15, 0.15, 0.16))
		kit.box("plain", Vector3(0.50, 0.765, 0.40), Vector3(0.22, 0.04, 0.30), Color(0.90, 0.89, 0.85))
		kit.bar("plain", Vector3(0.34, 0.745, 0.24), Vector3(0.34, 0.84, 0.24), 0.035, 0.040, 8, Color(0.62, 0.28, 0.20))
		# The chair.
		kit.box("cloth", Vector3(0, 0.46, 0.98), Vector3(0.48, 0.07, 0.46), Color(0.16, 0.17, 0.19))
		kit.box("cloth", Vector3(0, 0.80, 1.21), Vector3(0.44, 0.50, 0.05), Color(0.16, 0.17, 0.19), Basis(Vector3.RIGHT, 0.10))
		kit.bar("painted_metal", Vector3(0, 0.06, 0.98), Vector3(0, 0.43, 0.98), 0.03, 0.03, 6, Color(0.3, 0.3, 0.32))
		kit.box("painted_metal", Vector3(0, 0.05, 0.98), Vector3(0.50, 0.03, 0.06), Color(0.3, 0.3, 0.32))
		kit.box("painted_metal", Vector3(0, 0.05, 0.98), Vector3(0.06, 0.03, 0.50), Color(0.3, 0.3, 0.32))
	_pod = kit.make_mesh()
	return _pod


static func _get_table() -> ArrayMesh:
	if _table == null:
		var kit := MeshKit.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		Furniture.dining_table(kit, rng)
		_table = kit.make_mesh()
	return _table


## Rows of spots inside an area. Nothing is put where "keep_free" is.
static func _make_rows(area: Rect2, step: Vector2, y: float, keep_free: Array[Rect2], size: Vector2) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var columns := maxi(1, floori((area.size.x - size.x) / step.x) + 1)
	var rows := maxi(1, floori((area.size.y - size.y) / step.y) + 1)
	for i in columns:
		for k in rows:
			var x := area.get_center().x + (i - (columns - 1) / 2.0) * step.x
			var z := area.end.y - size.y / 2.0 - k * step.y
			var mine := Rect2(Vector2(x, z) - size / 2.0, size).grow(0.35)
			if not keep_free.any(func(free: Rect2) -> bool: return free.intersects(mine)):
				spots.append(Vector3(x, y, z))
	return spots


## The way from the front to the lifts stays open on every floor.
static func _get_aisle(tower: TowerBuilding) -> Rect2:
	var x := tower.lift_middles[0]
	return Rect2(x - 1.0, tower.stair_front, 2.0, tower.front - tower.stair_front)


# ---------- What the floors are used for ----------

static func _furnish_lobby(tower: TowerBuilding, root: Node3D, kit: MeshKit, accent: Color, rng: RandomNumberGenerator) -> void:
	var y := tower.floor_y(0)
	var front := tower.front
	var middle_z := (tower.stair_front + front) / 2.0
	# A carpet from the doors to the lifts.
	kit.collide = false
	var goal := tower.lift_middles[0]
	kit.box("cloth", Vector3(0, y + 0.006, (front + middle_z) / 2.0), Vector3(2.2, 0.01, front - middle_z), accent)
	kit.box("cloth", Vector3(goal / 2.0, y + 0.007, middle_z), Vector3(absf(goal) + 2.2, 0.01, 1.8), accent)
	kit.box("cloth", Vector3(goal, y + 0.006, (middle_z + tower.stair_front) / 2.0 + 0.1), Vector3(2.2, 0.01, middle_z - tower.stair_front - 0.2), accent)
	kit.collide = true

	# The front desk, on the left as you come in.
	var desk := Vector3(-minf(tower.width * 0.30, 6.5), y, middle_z)
	kit.place = Transform3D(Basis.IDENTITY, desk)
	kit.block("wood", Vector3.ZERO, Vector3(3.0, 1.02, 0.5), Color(0.8, 0.7, 0.62))
	kit.block("wood", Vector3(-1.3, 0, -0.75), Vector3(0.4, 1.02, 1.0), Color(0.8, 0.7, 0.62))
	kit.collide = false
	kit.box("stone", Vector3(0, 1.045, 0.02), Vector3(3.1, 0.05, 0.62), Color(0.25, 0.25, 0.27))
	kit.box("lamp_glow", Vector3(0, 0.06, 0.252), Vector3(2.9, 0.03, 0.01))
	kit.box("plain", Vector3(0.5, 1.22, -0.10), Vector3(0.46, 0.28, 0.02), Color(0.08, 0.08, 0.09))
	kit.collide = true
	kit.place = Transform3D.IDENTITY
	_add_text(root, "WELCOME", desk + Vector3(0, 0.62, 0.262), 0.20, Color(1.0, 0.93, 0.78))
	root.get_meta("people").append([desk + Vector3(0, 0, -0.75), desk + Vector3(0, 0, 3.0), false])

	# Somewhere to wait, on the right, and in large lobbies in more places.
	var side_x := minf(tower.width * 0.32, tower.right - 2.6)
	var lounges: Array[Vector3] = [Vector3(side_x, y, clampf(middle_z, front - 4.5, front - 2.2))]
	if front - tower.stair_front > 15.0 and tower.width > 24.0:
		lounges.append(Vector3(-side_x, y, front - 3.4))
		lounges.append(Vector3(side_x, y, tower.stair_front + 4.0))
	for lounge in lounges:
		_add_lounge(root, kit, lounge, rng)

	# Stone columns, which large rooms need to hold up everything above.
	if tower.width > 20.0 and front - tower.stair_front > 9.0:
		var keep_free: Array[Rect2] = [_get_aisle(tower), Rect2(-1.7, middle_z - 1.5, 3.4, front - middle_z + 1.5), Rect2(desk.x - 2.0, desk.z - 1.8, 4.0, 3.2)]
		for lounge in lounges:
			keep_free.append(Rect2(lounge.x - 3.2, lounge.z - 1.4, 6.4, 2.8))
		var column := MeshKit.new()
		var tall := tower.story - EnterableBuilding.SLAB
		column.block("stone", Vector3.ZERO, Vector3(0.62, tall, 0.62), Color(0.80, 0.77, 0.72))
		column.block("stone", Vector3.ZERO, Vector3(0.78, 0.22, 0.78), Color(0.42, 0.40, 0.38))
		column.block("lamp_glow", Vector3(0, tall - 0.22, 0), Vector3(0.66, 0.05, 0.66))
		var zone := Rect2(tower.left + 2.6, tower.stair_front + 2.6, tower.width - 5.7, front - tower.stair_front - 5.0)
		_scatter(root, "Columns", column.make_mesh(), _make_rows(zone, Vector2(5.4, 5.4), y, keep_free, Vector2(0.8, 0.8)), Vector3(0.62, tall, 0.62))
	for spot: Vector3 in [Vector3(-1.9, y, front - 0.5), Vector3(1.9, y, front - 0.5), Vector3(tower.left + 0.6, y, front - 0.6), Vector3(tower.right - 0.6, y, front - 0.6)]:
		InteriorBuilder.place(kit, spot.x, y, spot.z, Vector3.FORWARD)
		Furniture.plant(kit, rng)
	InteriorBuilder.place(kit, tower.core_left, y, tower.stair_front - 1.2, Vector3.LEFT)
	Furniture.mailboxes(kit)
	kit.place = Transform3D.IDENTITY

	# Who is on which floor.
	var lines: Array[String] = []
	for level in range(tower.floors - 1, -1, -1):
		var use := tower.get_use(level)
		lines.append("%d   %s" % [level + 1, {"lobby": "Lobby", "flats": "Flats", "canteen": "Canteen"}.get(use, tower.get_company(level))])
	lines.push_front("R   Roof terrace")
	var board := _add_text(root, "\n".join(lines), Vector3(tower.core_left + 0.0, y + 1.65, tower.stair_front + PARTITION + 0.03), minf(0.09, 1.9 / lines.size()), Color(0.95, 0.92, 0.84))
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	board.position.x = tower.core_left - 1.05
	if tower.core_left - tower.left > 2.2:
		kit.block("car_dark", Vector3(tower.core_left - 1.05, y, tower.stair_front + 0.06), Vector3(1.9, 2.75, 0.14))
		board.position.z = tower.stair_front + 0.16
	else:
		board.queue_free()


## Two sofas you can sit on, with a table between them.
static func _add_lounge(root: Node3D, kit: MeshKit, lounge: Vector3, rng: RandomNumberGenerator) -> void:
	kit.place = Transform3D(Basis.IDENTITY, lounge)
	Furniture.rug(kit, rng)
	Furniture.coffee_table(kit, rng)
	for side: float in [-1.0, 1.0]:
		InteriorBuilder.place(kit, lounge.x + side * 1.95, lounge.y, lounge.z, Vector3.LEFT * side)
		Furniture.sofa(kit, rng)
		for z: float in [-0.41, 0.41]:
			var seat := Seat.new()
			seat.position = lounge + Vector3(side * 1.40, 0, z)
			seat.rotation.y = PI / 2.0 * side
			seat.exit = Vector3(0.0, 0.05, -0.45)
			root.add_child(seat)
	kit.place = Transform3D.IDENTITY


static func _furnish_office(tower: TowerBuilding, root: Node3D, kit: MeshKit, level: int, accent: Color, rng: RandomNumberGenerator) -> void:
	var y := tower.floor_y(level)
	var keep_free: Array[Rect2] = [_get_aisle(tower)]
	var deep := tower.front - tower.stair_front
	if tower.width >= 24.0 and deep > 6.0:
		keep_free.append(_add_meeting_room(tower, root, kit, y, accent, rng))
	var zone_z := tower.stair_front + 2.3
	var zone := Rect2(tower.left + 0.9, zone_z, tower.right - tower.left - 1.8, tower.front - 0.5 - zone_z)
	var desks := _make_rows(zone, Vector2(2.7, 3.7), y, keep_free, Vector2(1.6, 2.5))
	_scatter(root, "Desks", _get_pod(), desks, Vector3(1.6, 0.78, 1.5))
	for i in mini(4, desks.size()):
		var desk := desks[rng.randi() % desks.size()]
		var side := 1.0 if i % 2 else -1.0
		var people: Array = root.get_meta("people")
		var seat := desk + Vector3(0, 0, side * 0.98)
		if people.all(func(other: Array) -> bool: return other[0].distance_to(seat) > 0.5):
			people.append([seat, desk, true])
	_furnish_wings(tower, root, kit, y, rng)
	_add_text(root, tower.get_company(level).to_upper(), Vector3(tower.right - 0.02, y + 2.2, (tower.front + tower.stair_front) / 2.0), 0.30, accent, -PI / 2.0).visible = tower.blank.get("right", false)


## A room with glass walls in the front left corner. Returns the space it takes.
static func _add_meeting_room(tower: TowerBuilding, root: Node3D, kit: MeshKit, y: float, accent: Color, rng: RandomNumberGenerator) -> Rect2:
	var room := Rect2(tower.left, tower.front - 4.4, 5.0, 4.4)
	var tall := tower.story - EnterableBuilding.SLAB
	var frame := Color(0.16, 0.16, 0.17)
	var door := Rect2(room.end.x - 1.6, y, DOORWAY.x, DOORWAY.y)
	for piece in EnterableBuilding.cut(Rect2(room.position.x, y, room.size.x, tall), [door] as Array[Rect2]):
		kit.box("clear_glass", Vector3(piece.get_center().x, piece.get_center().y, room.position.y), Vector3(piece.size.x, piece.size.y, 0.03))
	kit.box("clear_glass", Vector3(room.end.x, y + tall / 2.0, room.get_center().y), Vector3(0.03, tall, room.size.y))
	kit.collide = false
	for high: float in [0.04, DOORWAY.y + 0.03, tall - 0.04]:
		if high != 0.04:
			kit.box("painted_metal", Vector3(room.get_center().x, y + high, room.position.y), Vector3(room.size.x, 0.06, 0.06), frame)
		kit.box("painted_metal", Vector3(room.end.x, y + high, room.get_center().y), Vector3(0.06, 0.06, room.size.y), frame)
	for x: float in [room.position.x + 1.6, door.position.x - 0.03, door.end.x + 0.03, room.end.x]:
		kit.box("painted_metal", Vector3(x, y + tall / 2.0, room.position.y), Vector3(0.06, tall, 0.06), frame)
	kit.collide = true
	_add_door(root, "meeting room door", Vector3(door.position.x, y, room.position.y), 0.0, frame, true).open_angle *= -1.0

	var middle := Vector3(room.get_center().x - 0.2, y, room.get_center().y + 0.1)
	kit.box("wood", middle + Vector3.UP * 0.73, Vector3(2.6, 0.05, 1.1), Color(0.9, 0.8, 0.7))
	kit.block("painted_metal", middle, Vector3(1.4, 0.70, 0.3), frame)
	kit.collide = false
	kit.box("cloth", middle + Vector3.UP * 0.006, Vector3(3.8, 0.01, 2.8), accent)
	for i in 6:
		var side := 1.0 if i % 2 else -1.0
		var chair := middle + Vector3((i / 2 - 1) * 0.85, 0, side * 0.88)
		kit.box("cloth", chair + Vector3.UP * 0.46, Vector3(0.46, 0.06, 0.44), Color(0.18, 0.19, 0.21))
		kit.box("cloth", chair + Vector3(0, 0.78, side * 0.22), Vector3(0.44, 0.46, 0.05), Color(0.18, 0.19, 0.21))
		kit.block("painted_metal", chair, Vector3(0.05, 0.43, 0.05), frame)
	# The whiteboard, with somebody's big plan.
	var board := Vector3(tower.left + 0.03, y + 1.45, room.get_center().y)
	kit.box("plain", board, Vector3(0.03, 1.1, 1.9), Color(0.95, 0.96, 0.96))
	kit.collide = true
	var plans: Array[String] = ["1. Be kind\n2. ???\n3. Ripple", "THE BIG IDEA:\nmore snacks", "Who took\nmy stapler?", "Sales went up!\n(a little)"]
	_add_text(root, plans[rng.randi() % plans.size()], board + Vector3(0.02, 0, 0), 0.16, Color(0.12, 0.25, 0.55), PI / 2.0)
	root.get_meta("people").append([middle + Vector3(-0.85, 0, -0.88), middle, true])
	return room


## The corners beside the core: a small kitchen on the right, shelves on the left.
static func _furnish_wings(tower: TowerBuilding, root: Node3D, kit: MeshKit, y: float, rng: RandomNumberGenerator) -> void:
	if tower.right - tower.core_right < 2.6:
		return
	InteriorBuilder.place(kit, tower.core_right, y, tower.back + 2.1, Vector3.RIGHT)
	Furniture.kitchen(kit, 2.4)
	InteriorBuilder._add_fridge(root, kit, Vector3(tower.right - 0.5, y, tower.back))
	for i in 3:
		InteriorBuilder.place(kit, tower.core_left, y, tower.back + 0.6 + i * 1.0, Vector3.LEFT)
		Furniture.bookshelf(kit, rng)
	# The copier, which is always out of paper.
	kit.place = Transform3D(Basis.IDENTITY, Vector3(tower.left + 0.5, y, tower.back + 0.5))
	kit.block("painted_metal", Vector3.ZERO, Vector3(0.7, 0.95, 0.6), Color(0.84, 0.85, 0.86))
	kit.collide = false
	kit.box("car_dark", Vector3(0, 0.99, 0), Vector3(0.66, 0.07, 0.54))
	kit.box("amber_glow", Vector3(0.26, 0.90, 0.302), Vector3(0.04, 0.02, 0.005))
	kit.collide = true
	InteriorBuilder.place(kit, tower.left + 0.5, y, tower.stair_front - 0.3, Vector3.RIGHT)
	Furniture.plant(kit, rng)
	kit.place = Transform3D.IDENTITY


static func _furnish_canteen(tower: TowerBuilding, root: Node3D, kit: MeshKit, level: int, accent: Color, rng: RandomNumberGenerator) -> void:
	var y := tower.floor_y(level)
	var zone_z := tower.stair_front + 2.5
	var zone := Rect2(tower.left + 0.9, zone_z, tower.right - tower.left - 1.8, tower.front - 0.6 - zone_z)
	var tables := _make_rows(zone, Vector2(2.5, 2.9), y, [_get_aisle(tower)], Vector2(1.1, 1.7))
	_scatter(root, "Tables", _get_table(), tables, Vector3(1.1, 0.78, 1.6))
	for i in mini(3, tables.size()):
		var table := tables[rng.randi() % tables.size()]
		var people: Array = root.get_meta("people")
		if people.all(func(other: Array) -> bool: return other[1].distance_to(table) > 0.5):
			people.append([table + Vector3(0, 0, 0.55), table, true])
	_furnish_wings(tower, root, kit, y, rng)
	kit.collide = false
	kit.box("plain", Vector3(tower.lift_middles[0], y + 2.75, tower.stair_front + PARTITION + 0.004), Vector3(2.0, 0.34, 0.006), accent.lightened(0.55))
	kit.collide = true


## A corridor in front of the lifts, and a row of small flats along the front.
static func _furnish_flats(tower: TowerBuilding, root: Node3D, kit: MeshKit, level: int, paint: Color, rng: RandomNumberGenerator) -> void:
	var y := tower.floor_y(level)
	var tall := tower.story - EnterableBuilding.SLAB
	var wall_z := tower.stair_front + CORRIDOR
	var total := tower.right - tower.left
	var count := maxi(1, floori(total / 5.6))
	var windows := tower.get_floor_windows("front", level)
	var edges: Array[float] = [tower.left]
	for i in range(1, count):
		edges.append(_miss_windows(tower.left + total * i / count, windows, tower.width / 2.0))
	edges.append(tower.right)
	var doors: Array[Rect2] = []
	for i in count:
		doors.append(Rect2(edges[i] + 0.45, y, DOORWAY.x, DOORWAY.y))
	for piece in EnterableBuilding.cut(Rect2(tower.left, y, total, tall), doors):
		kit.box("plaster", Vector3(piece.get_center().x, piece.get_center().y, wall_z), Vector3(piece.size.x, piece.size.y, PARTITION), paint)
	for i in count:
		var hinge := Vector3(doors[i].position.x, y, wall_z)
		InteriorBuilder._add_door_frame(kit, hinge + Vector3.RIGHT * DOORWAY.x / 2.0, Vector3.RIGHT, DOORWAY, PARTITION)
		_add_door(root, "apartment door", hinge, 0.0, Color(0.34, 0.22, 0.15)).open_angle *= -1.0
		_add_text(root, "%d%02d" % [level + 1, i + 1], hinge + Vector3(DOORWAY.x + 0.28, 1.6, -PARTITION / 2.0 - 0.012), 0.12, Color(0.75, 0.56, 0.22), PI)
		if i > 0:
			kit.block("plaster", Vector3(edges[i], y, (wall_z + tower.front) / 2.0), Vector3(PARTITION, tall, tower.front - wall_z), paint)
		_furnish_flat(tower, root, kit, Rect2(edges[i] + PARTITION / 2.0, wall_z + PARTITION / 2.0, edges[i + 1] - edges[i] - PARTITION, tower.front - wall_z - PARTITION / 2.0), y, rng)
	for x: float in [tower.left + 0.6, tower.right - 0.6]:
		InteriorBuilder.place(kit, x, y, tower.back + 0.5, Vector3.BACK)
		Furniture.plant(kit, rng)
	kit.place = Transform3D.IDENTITY


static func _furnish_flat(tower: TowerBuilding, root: Node3D, kit: MeshKit, room: Rect2, y: float, rng: RandomNumberGenerator) -> void:
	var z := room.position.y
	var has_bath := room.size.y > 6.0
	var kitchen_to := room.end.x - 0.1
	if has_bath: # In the corner beside the door.
		var bath := Rect2(room.end.x - 2.0, z, 2.0, 2.2)
		var tall := tower.story - EnterableBuilding.SLAB
		kitchen_to = bath.position.x - PARTITION - 0.95
		kit.block("plaster", Vector3(bath.get_center().x - PARTITION / 2.0, y, bath.end.y + PARTITION / 2.0), Vector3(bath.size.x + PARTITION, tall, PARTITION), Color(0.84, 0.88, 0.88))
		for piece in EnterableBuilding.cut(Rect2(bath.position.y, y, bath.size.y, tall), [Rect2(bath.end.y - 1.15, y, DOORWAY.x, DOORWAY.y)] as Array[Rect2]):
			kit.box("plaster", Vector3(bath.position.x - PARTITION / 2.0, piece.get_center().y, piece.get_center().x), Vector3(PARTITION, piece.size.y, piece.size.x), Color(0.84, 0.88, 0.88))
		_add_door(root, "bathroom door", Vector3(bath.position.x - PARTITION / 2.0, y, bath.end.y - 1.15), -PI / 2.0, Color(0.85, 0.84, 0.80))
		kit.collide = false
		kit.quad("tile", Vector3(bath.get_center().x, y + 0.004, bath.get_center().y), Vector3.RIGHT * bath.size.x / 2.0, Vector3.FORWARD * bath.size.y / 2.0)
		kit.collide = true
		InteriorBuilder.place(kit, bath.position.x + 0.45, y, z, Vector3.BACK)
		Furniture.toilet(kit)
		InteriorBuilder.place(kit, bath.end.x - 0.5, y, z, Vector3.BACK)
		Furniture.sink(kit)
	var from := room.position.x + 1.75
	if kitchen_to - from > 0.7:
		InteriorBuilder.place(kit, (from + kitchen_to) / 2.0, y, z, Vector3.BACK)
		Furniture.kitchen(kit, minf(kitchen_to - from, 2.6))
	InteriorBuilder.place(kit, room.end.x, y, room.end.y - 1.2, Vector3.LEFT)
	Furniture.bed(kit, rng)
	InteriorBuilder.place(kit, room.position.x, y, room.end.y - 1.3, Vector3.RIGHT)
	Furniture.sofa(kit, rng)
	if room.size.y > 7.5:
		InteriorBuilder.place(kit, room.position.x + 1.4, y, room.end.y - 4.2, Vector3.BACK)
		Furniture.dining_table(kit, rng)
		InteriorBuilder.place(kit, room.end.x, y, room.end.y - 2.9, Vector3.LEFT)
		Furniture.wardrobe(kit, rng)
	kit.place = Transform3D.IDENTITY


## Moves a wall between two flats so it never ends in the middle of a window.
static func _miss_windows(x: float, windows: Array[Rect2], half: float) -> float:
	for window in windows:
		var from := window.position.x - half - 0.15
		var to := window.end.x - half + 0.15
		if x > from and x < to:
			return from if x - from < to - x else to
	return x
