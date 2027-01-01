class_name DetailShapes
extends Object
## The shapes of all the small things that make a street look lived in. Like in
## street_props.gd, they stand on y = 0 and face +Z. On a curb, +Z is the road. On a
## wall, +Z is the street.

## The squares of assets/textures/decals.png, in order. tools/make_decals.py draws them.
enum Cell {
	MANHOLE, DRAIN, HATCH, DOMES, PAPER, LEAVES, SPRAY, ARROW,
	TAG_A, TAG_B, TAG_C, TAG_D, HEART, LOST_CAT, GIG, THEATER,
	STOOP_SALE, NO_STANDING, TWO_HOURS, CLEANING, BANNER, FLAG, NEWS, KIOSK,
	MENU, CUP, BOOK, SHIRT, APPLE, CROSS, FLOWER, PIZZA,
}
const CELL_COLUMNS := 8
const CELL_ROWS := 4

const STEEL := Color(0.52, 0.54, 0.55)
const IRON := Color(0.10, 0.11, 0.11)
const LEAF := Color(0.24, 0.42, 0.16)
const BLOOMS: Array[Color] = [
	Color(0.86, 0.20, 0.26), Color(0.95, 0.56, 0.66), Color(0.96, 0.80, 0.26), Color(0.94, 0.93, 0.88), Color(0.56, 0.38, 0.78),
]

static var _decals: ShaderMaterial


## Every shape by name, and how to make it. DetailBatch.prepare() makes each one once.
static func get_all() -> Dictionary:
	var all := {
		"parking_meter": parking_meter, "mailbox": mailbox, "news_boxes": news_boxes, "kiosk": kiosk,
		"fire_alarm": fire_alarm, "signal_box": signal_box, "cup": cup, "can": can, "lamp_banner": lamp_banner,
		"air_conditioner": air_conditioner, "wall_lamp": wall_lamp, "standpipe": standpipe, "wall_flag": wall_flag,
		"menu_board": menu_board, "shop_stand3": shop_stand.bind(3), "shop_stand5": shop_stand.bind(5),
		"roof_house": roof_house, "roof_cooler": roof_cooler, "roof_pipes": roof_pipes,
		"roof_chimney": roof_chimney, "roof_antenna": roof_antenna, "roof_skylight": roof_skylight,
		"manhole": flat.bind(Cell.MANHOLE, Vector2(0.78, 0.78), 0.006, 0.6),
		"drain": flat.bind(Cell.DRAIN, Vector2(1.0, 0.46), 0.006, 0.6),
		"domes": flat.bind(Cell.DOMES, Vector2(1.5, 0.7), 0.006, 0.72),
		"spray": flat.bind(Cell.SPRAY, Vector2(1.3, 1.3)),
		"arrow": flat.bind(Cell.ARROW, Vector2(1.9, 3.4)),
		"hatch": flat.bind(Cell.HATCH, Vector2(1.5, 1.3)),
		"leaves": flat.bind(Cell.LEAVES, Vector2(0.9, 0.9), 0.008),
		"paper": flat.bind(Cell.PAPER, Vector2(0.24, 0.24), 0.009),
		"parking_sign0": parking_sign.bind(Cell.NO_STANDING), "parking_sign1": parking_sign.bind(Cell.TWO_HOURS),
		"parking_sign2": parking_sign.bind(Cell.CLEANING),
	}
	for i in 3:
		all["planter%d" % i] = planter.bind(i)
		all["trash_pile%d" % i] = trash_pile.bind(i)
		all["tree_bed%d" % i] = tree_bed.bind(i)
		all["flower_box%d" % i] = flower_box.bind(i)
	for i in 2:
		all["weeds%d" % i] = weeds.bind(i)
	for i in 4:
		all["lamp_basket%d" % i] = lamp_basket.bind(i)
		# The paper itself is only in the middle of its square.
		all["poster%d" % i] = on_wall.bind((Cell.LOST_CAT + i) as Cell, Vector2(0.40, 0.60), Rect2(0.168, 0, 0.664, 1))
	for i in 5: # One meter wide. They are stretched to fit.
		all["graffiti%d" % i] = on_wall.bind((Cell.TAG_A + i) as Cell, Vector2.ONE)
	for i in 7:
		all["shop_sign%d" % i] = shop_sign.bind(i)
	return all


static func decal_material() -> ShaderMaterial:
	if _decals == null:
		_decals = ShaderMaterial.new()
		_decals.shader = load("res://shaders/decal.gdshader")
		_decals.set_shader_parameter("pictures", load("res://assets/textures/decals.png"))
	return _decals


# ---------- Pictures ----------

## Adds a flat picture to a mesh. "right" and "up" reach from its middle to its edges.
## "part" picks a piece of the square, from 0 to 1. "loose" is how much the wind moves its
## right edge, and "glow" how much it shines at night.
static func picture(mesh: ArrayMesh, cell: Cell, center: Vector3, right: Vector3, up: Vector3, part := Rect2(0, 0, 1, 1), loose := 0.0, glow := 0.0, tint := 1.0) -> void:
	var across := 8 if loose > 0.0 else 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(right.cross(up).normalized())
	var corner := Vector2(cell % CELL_COLUMNS, cell / CELL_COLUMNS)
	for i in across:
		for k: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
			var u := float(i + k.x) / across
			var inside := part.position + Vector2(u, 1.0 - k.y) * part.size
			# A little inside the square, so its neighbors don't show at the edge.
			inside = inside * 0.985 + Vector2(0.0075, 0.0075)
			tool.set_uv((corner + inside) / Vector2(CELL_COLUMNS, CELL_ROWS))
			tool.set_color(Color(tint, loose * u, glow))
			tool.add_vertex(center + right * (u * 2.0 - 1.0) + up * (k.y * 2.0 - 1.0))
	tool.set_material(decal_material())
	tool.commit(mesh)


## A picture lying on the ground.
static func flat(cell: Cell, size: Vector2, height := 0.006, tint := 1.0) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	picture(mesh, cell, Vector3.UP * height, Vector3.RIGHT * size.x / 2.0, Vector3.FORWARD * size.y / 2.0, Rect2(0, 0, 1, 1), 0.0, 0.0, tint)
	return mesh


## A picture on a wall.
static func on_wall(cell: Cell, size: Vector2, part := Rect2(0, 0, 1, 1)) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	picture(mesh, cell, Vector3.BACK * 0.012, Vector3.RIGHT * size.x / 2.0, Vector3.UP * size.y / 2.0, part)
	return mesh


# ---------- Along the curb ----------

## The machine where drivers pay for parking, with a small solar panel on top.
static func parking_meter() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.block("painted_metal", Vector3.ZERO, Vector3(0.34, 1.25, 0.26), Color(0.30, 0.33, 0.36))
	kit.block("painted_metal", Vector3(0, 1.25, 0), Vector3(0.38, 0.32, 0.30), Color(0.10, 0.42, 0.30))
	for side: float in [-1.0, 1.0]:
		kit.box("screen", Vector3(0, 1.10, side * 0.132), Vector3(0.18, 0.12, 0.01), Color(0.5, 0.6, 0.5))
		kit.box("plain", Vector3(0, 0.90, side * 0.134), Vector3(0.20, 0.14, 0.012), Color(0.75, 0.76, 0.74))
		kit.box("car_dark", Vector3(0, 0.66, side * 0.134), Vector3(0.14, 0.05, 0.012))
		kit.box("plain", Vector3(0, 1.41, side * 0.153), Vector3(0.16, 0.20, 0.008), Color(0.92, 0.92, 0.90))
	kit.bar("painted_metal", Vector3(0, 1.57, 0), Vector3(0, 1.76, 0), 0.02, 0.02, 6, STEEL)
	kit.box("car_dark", Vector3(0, 1.79, 0), Vector3(0.30, 0.02, 0.24), Color.WHITE, Basis(Vector3.RIGHT, 0.35))
	return kit.make_mesh()


static func parking_sign(cell: Cell) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 2.85, 0), 0.028, 0.028, 6, STEEL)
	kit.box("painted_metal", Vector3(0, 2.50, 0.032), Vector3(0.32, 0.62, 0.006), STEEL)
	var mesh := kit.make_mesh()
	picture(mesh, cell, Vector3(0, 2.50, 0.038), Vector3.RIGHT * 0.16, Vector3.UP * 0.31, Rect2(0.25, 0, 0.5, 1))
	return mesh


static func mailbox() -> ArrayMesh:
	var kit := MeshKit.new()
	var blue := Color(0.10, 0.20, 0.46)
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.20, 0.20]:
			kit.block("painted_metal", Vector3(x, 0, z), Vector3(0.05, 0.16, 0.05), blue.darkened(0.3))
	kit.block("painted_metal", Vector3(0, 0.14, 0), Vector3(0.54, 0.84, 0.50), blue)
	# The round top: half a circle, with a flat side at both ends.
	const STEPS := 8
	for i in STEPS:
		var a := PI * i / STEPS
		var b := PI * (i + 1) / STEPS
		var p := Vector3(0, 0.98 + sin(a) * 0.25, cos(a) * 0.25)
		var q := Vector3(0, 0.98 + sin(b) * 0.25, cos(b) * 0.25)
		var half := Vector3.RIGHT * 0.27
		kit.corners("painted_metal", p - half, q - half, q + half, p + half, blue)
		for side: float in [-1.0, 1.0]:
			for vertex: Vector3 in [Vector3(0, 0.98, 0), p, q]:
				kit.add_vertex("painted_metal", vertex + half * side, Vector3.RIGHT * side, blue)
	# The flap faces the people on the sidewalk.
	kit.box("painted_metal", Vector3(0, 1.02, -0.245), Vector3(0.40, 0.16, 0.04), blue.lightened(0.12))
	kit.box("metal", Vector3(0, 1.00, -0.275), Vector3(0.22, 0.02, 0.03), STEEL)
	for side: float in [-1.0, 1.0]:
		kit.box("plain", Vector3(side * 0.273, 0.72, 0), Vector3(0.006, 0.12, 0.34), Color(0.88, 0.89, 0.92))
		kit.box("plain", Vector3(side * 0.273, 0.60, 0), Vector3(0.006, 0.03, 0.34), Color(0.72, 0.14, 0.16))
	return kit.make_mesh()


## Three newspaper boxes next to each other.
static func news_boxes() -> ArrayMesh:
	var kit := MeshKit.new()
	var colors: Array[Color] = [Color(0.72, 0.12, 0.10), Color(0.12, 0.28, 0.55), Color(0.90, 0.68, 0.10)]
	for i in 3:
		var x := (i - 1) * 0.50
		kit.block("painted_metal", Vector3(x, 0, 0), Vector3(0.30, 0.30, 0.28), IRON)
		kit.block("painted_metal", Vector3(x, 0.30, 0), Vector3(0.45, 0.72, 0.40), colors[i])
		kit.box("painted_metal", Vector3(x, 1.045, 0.0), Vector3(0.43, 0.05, 0.36), colors[i].darkened(0.2))
	var mesh := kit.make_mesh()
	for i in 3: # The papers look at the sidewalk.
		picture(mesh, Cell.NEWS, Vector3((i - 1) * 0.50, 0.70, -0.204), Vector3.LEFT * 0.19, Vector3.UP * 0.26)
	return mesh


## A tall kiosk with a screen on both sides, which glows at night.
static func kiosk() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.block("painted_metal", Vector3.ZERO, Vector3(0.28, 2.85, 0.82), Color(0.20, 0.21, 0.23))
	kit.block("metal", Vector3(0, 2.85, 0), Vector3(0.30, 0.06, 0.84), STEEL)
	kit.block("metal", Vector3.ZERO, Vector3(0.32, 0.10, 0.86), STEEL)
	for side: float in [-1.0, 1.0]:
		kit.box("screen", Vector3(0, 1.15, side * 0.412), Vector3(0.16, 0.24, 0.01), Color(0.5, 0.6, 0.7))
	var mesh := kit.make_mesh()
	for side: float in [-1.0, 1.0]:
		picture(mesh, Cell.KIOSK, Vector3(side * 0.143, 1.80, 0), Vector3(0, 0, -side) * 0.35, Vector3.UP * 0.85, Rect2(0, 0, 1, 1), 0.0, 1.0)
	return mesh


## The red post for calling the firefighters.
static func fire_alarm() -> ArrayMesh:
	var kit := MeshKit.new()
	var red := Color(0.62, 0.09, 0.07)
	kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.22, 0), 0.19, 0.13, 8, red)
	kit.bar("painted_metal", Vector3(0, 0.22, 0), Vector3(0, 1.05, 0), 0.08, 0.06, 8, red)
	kit.block("painted_metal", Vector3(0, 1.05, 0), Vector3(0.32, 0.46, 0.22), red)
	kit.bar("painted_metal", Vector3(0, 1.51, 0), Vector3(0, 1.66, 0), 0.17, 0.02, 4, red.lightened(0.08))
	kit.box("plain", Vector3(0, 1.28, -0.115), Vector3(0.20, 0.24, 0.02), Color(0.88, 0.87, 0.83))
	for y: float in [1.34, 1.22]:
		kit.bar("painted_metal", Vector3(0, y, -0.12), Vector3(0, y, -0.15), 0.04, 0.04, 10, red if y > 1.3 else Color(0.10, 0.20, 0.50))
	return kit.make_mesh()


## The gray box that runs the traffic lights. Somebody wrote on it.
static func signal_box() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.block("stone", Vector3.ZERO, Vector3(0.66, 0.10, 0.46), Color(0.7, 0.7, 0.7))
	kit.block("painted_metal", Vector3(0, 0.10, 0), Vector3(0.60, 1.15, 0.40), Color(0.50, 0.53, 0.50))
	kit.block("painted_metal", Vector3(0, 1.25, 0), Vector3(0.64, 0.05, 0.44), Color(0.44, 0.47, 0.44))
	kit.box("car_dark", Vector3(0.22, 0.70, -0.21), Vector3(0.03, 0.14, 0.03))
	for y: float in [0.28, 0.33, 0.38, 0.43]:
		kit.box("car_dark", Vector3(0, y, -0.202), Vector3(0.34, 0.015, 0.006))
	var mesh := kit.make_mesh()
	picture(mesh, Cell.TAG_C, Vector3(-0.02, 0.86, -0.206), Vector3.LEFT * 0.25, Vector3.UP * 0.25)
	picture(mesh, Cell.HEART, Vector3(0.306, 0.80, 0.02), Vector3.FORWARD * 0.15, Vector3.UP * 0.15)
	return mesh


## A concrete pot full of flowers.
static func planter(variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 60 + variant
	kit.bar("stone", Vector3.ZERO, Vector3(0, 0.52, 0), 0.26, 0.36, 12, Color(0.66, 0.64, 0.60))
	kit.bar("stone", Vector3(0, 0.52, 0), Vector3(0, 0.60, 0), 0.39, 0.39, 12, Color(0.74, 0.72, 0.68))
	kit.bar("plain", Vector3(0, 0.60, 0), Vector3(0, 0.605, 0), 0.34, 0.34, 12, Color(0.14, 0.10, 0.07))
	_greens(kit, rng, Vector3(0, 0.58, 0), Vector2(0.30, 0.30), 46, 0.34, BLOOMS[variant % BLOOMS.size()])
	return kit.make_mesh()


## Loose leaves and flowers growing out of an oval. Used for pots, boxes and baskets.
static func _greens(kit: MeshKit, rng: RandomNumberGenerator, from: Vector3, half: Vector2, amount: int, tall: float, bloom: Color, droop := 0.0) -> void:
	for i in amount:
		var spread := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var root := from + Vector3(spread.x * half.x, 0.0, spread.y * half.y)
		var lean := Vector3(spread.x, 0.0, spread.y) * 0.45
		var tip := root + (Vector3.UP * (1.0 - droop * rng.randf()) + lean + Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5) * 0.7) * tall * rng.randf_range(0.5, 1.1)
		if droop > 0.0 and rng.randf() < droop:
			tip = root + Vector3(spread.x * 0.5, -rng.randf_range(0.4, 1.0), spread.y * 0.5) * tall
		var side := (tip - root).cross(Vector3(rng.randf() - 0.5, 0.2, rng.randf() - 0.5)).normalized() * 0.035
		var green := LEAF.lerp(Color(0.40, 0.56, 0.22), rng.randf())
		var middle := root.lerp(tip, 0.55)
		kit.corners("plain", root, middle - side, tip, middle + side, green)
		if i % 3 == 0:
			var color := bloom.lerp(Color.WHITE, rng.randf() * 0.25)
			var turn := Basis.from_euler(Vector3(rng.randf() * 0.8, rng.randf() * TAU, 0))
			# Two squares on top of each other, like a star with eight points.
			kit.quad("plain", tip + turn.y * 0.012, turn.x * 0.034, -turn.z * 0.034, color)
			kit.quad("plain", tip + turn.y * 0.018, (turn.x + turn.z) * 0.024, (turn.x - turn.z) * 0.024, color.darkened(0.12))


## Tuesday night in New York: full black bags and folded boxes, waiting for the truck.
static func trash_pile(variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + variant
	var bags := 3 + variant
	for i in bags:
		var x := (i - (bags - 1) / 2.0) * 0.48 + rng.randf_range(-0.06, 0.06)
		_bag(kit, rng, Vector3(x, 0.0, rng.randf_range(-0.05, 0.05)), rng.randf_range(0.27, 0.34))
		if i > 0 and rng.randf() < 0.45:
			_bag(kit, rng, Vector3(x - 0.24, 0.34, 0.0), rng.randf_range(0.22, 0.27))
	var board := Color(0.60, 0.45, 0.28)
	for i in 3: # Flat cardboard, leaning on the last bag.
		kit.box("plain", Vector3(bags * 0.24 + 0.08 + i * 0.03, 0.27, 0.0), Vector3(0.02, 0.56 - i * 0.06, 0.52 - i * 0.07), board.darkened(i * 0.10), Basis(Vector3.BACK, 0.28))
	return kit.make_mesh()


static func _bag(kit: MeshKit, rng: RandomNumberGenerator, base: Vector3, radius: float) -> void:
	var black := Color(0.15, 0.15, 0.16)
	const SIDES := 9
	const LEVELS: Array[Vector2] = [Vector2(0.0, 0.70), Vector2(0.25, 1.0), Vector2(0.62, 0.98), Vector2(1.0, 0.68), Vector2(1.25, 0.14), Vector2(1.45, 0.20)]
	var rows: Array[PackedVector3Array] = []
	var dents := PackedFloat32Array()
	for i in SIDES * LEVELS.size():
		dents.append(rng.randf_range(0.84, 1.12))
	for level in LEVELS.size():
		var row := PackedVector3Array()
		for i in SIDES + 1:
			var a := TAU * (i % SIDES) / SIDES
			var out := LEVELS[level].y * radius * dents[level * SIDES + i % SIDES]
			row.append(base + Vector3(cos(a) * out, LEVELS[level].x * radius, sin(a) * out))
		rows.append(row)
	kit.sheet(rows, func(_i: int, _k: int) -> Array: return ["painted_metal", black])


# ---------- On the ground ----------

## The square of earth around a street tree, with a low iron fence and some plants.
static func tree_bed(variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 30 + variant
	const HALF := 0.62
	kit.quad("grass" if variant == 2 else "plain", Vector3(0, 0.012, 0), Vector3.RIGHT * HALF, Vector3.FORWARD * HALF, Color(0.24, 0.17, 0.12) if variant < 2 else Color.WHITE)
	for i in 4:
		var turn := Basis(Vector3.UP, PI / 2.0 * i)
		kit.box("stone", turn * Vector3(0, 0.02, HALF), Vector3(HALF * 2.0 + 0.1, 0.05, 0.10), Color(0.62, 0.60, 0.57), turn)
		if variant == 1:
			continue # Not every tree has a fence.
		for y: float in [0.16, 0.38]:
			kit.bar("painted_metal", turn * Vector3(-HALF, y, HALF), turn * Vector3(HALF, y, HALF), 0.014, 0.014, 3, IRON, false)
		for k in 6:
			var foot := turn * Vector3((k / 6.0 - 0.5) * HALF * 2.0, 0.0, HALF)
			kit.bar("painted_metal", foot, foot + Vector3.UP * 0.42, 0.012, 0.012, 3, IRON, false)
	if variant != 1:
		for i in 5:
			var a := TAU * i / 5.0 + 0.4
			_greens(kit, rng, Vector3(cos(a), 0.0, sin(a)) * 0.42, Vector2(0.14, 0.14), 11, 0.24, BLOOMS[(variant + i) % BLOOMS.size()])
	return kit.make_mesh()


static func cup() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.bar("plain", Vector3(-0.05, 0.036, 0), Vector3(0.05, 0.042, 0.02), 0.030, 0.040, 8, Color(0.88, 0.87, 0.83))
	kit.bar("plain", Vector3(0.05, 0.042, 0.02), Vector3(0.062, 0.043, 0.022), 0.043, 0.043, 8, Color(0.30, 0.20, 0.14))
	return kit.make_mesh()


static func can() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.bar("painted_metal", Vector3(-0.055, 0.032, 0), Vector3(0.055, 0.032, 0), 0.032, 0.032, 8, Color(0.16, 0.44, 0.62))
	return kit.make_mesh()


## Grass that found a crack.
static func weeds(variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 10 + variant
	_greens(kit, rng, Vector3.ZERO, Vector2(0.12, 0.05), 9, 0.17, Color(0.94, 0.82, 0.24) if variant else LEAF)
	return kit.make_mesh()


# ---------- On lamp posts ----------

## Two hanging baskets and a banner, for the tall street lamps.
static func lamp_basket(variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20 + variant
	for side: float in [-1.0, 1.0]:
		kit.bar("painted_metal", Vector3(0, 3.55, 0), Vector3(side * 0.50, 3.60, 0), 0.014, 0.014, 5, IRON)
		for k in 3:
			var a := TAU * k / 3.0
			kit.bar("painted_metal", Vector3(side * 0.46, 3.60, 0), Vector3(side * 0.46 + cos(a) * 0.20, 3.22, sin(a) * 0.20), 0.005, 0.005, 3, IRON, false)
		kit.bar("plain", Vector3(side * 0.46, 3.02, 0), Vector3(side * 0.46, 3.22, 0), 0.10, 0.21, 10, Color(0.30, 0.22, 0.13))
		_greens(kit, rng, Vector3(side * 0.46, 3.20, 0), Vector2(0.21, 0.21), 44, 0.28, BLOOMS[(variant + int(side > 0.0)) % BLOOMS.size()], 0.5)
	return kit.make_mesh()


static func lamp_banner() -> ArrayMesh:
	var kit := MeshKit.new()
	for y: float in [3.45, 4.95]:
		kit.bar("painted_metal", Vector3.ZERO + Vector3.UP * y, Vector3(0.80, y, 0), 0.014, 0.014, 5, IRON)
	var mesh := kit.make_mesh()
	for side: float in [-1.0, 1.0]:
		picture(mesh, Cell.BANNER, Vector3(0.43, 4.20, side * 0.006), Vector3.RIGHT * side * 0.34, Vector3.UP * 0.73, Rect2(0.25, 0, 0.5, 1))
	return mesh


# ---------- On walls ----------

## A window air conditioner. The sill is at y = 0. There are thousands of these, so each
## face that nobody can see is left out.
static func air_conditioner() -> ArrayMesh:
	var kit := MeshKit.new()
	var shell := Color(0.74, 0.73, 0.69)
	var dark := Color(0.16, 0.16, 0.17)
	_open_box(kit, Vector3(0, 0.21, 0.17), Vector3(0.58, 0.38, 0.44), shell)
	for i in 5:
		kit.quad("painted_metal", Vector3(0, 0.08 + i * 0.065, 0.393), Vector3.RIGHT * 0.25, Vector3.UP * 0.014, dark)
	for side: float in [-1.0, 1.0]:
		for i in 2:
			kit.quad("painted_metal", Vector3(side * 0.293, 0.14 + i * 0.10, 0.24), Vector3.FORWARD * side * 0.10, Vector3.UP * 0.02, dark)
	# The white panel that closes the rest of the window.
	kit.quad("painted_metal", Vector3(0, 0.20, 0.022), Vector3.RIGHT * 0.45, Vector3.UP * 0.21, Color(0.84, 0.83, 0.79))
	return kit.make_mesh()


## A box without its back.
static func _open_box(kit: MeshKit, center: Vector3, size: Vector3, color: Color) -> void:
	var x := Vector3.RIGHT * size.x / 2.0
	var y := Vector3.UP * size.y / 2.0
	var z := Vector3.BACK * size.z / 2.0
	kit.quad("painted_metal", center + z, x, y, color)
	kit.quad("painted_metal", center + x, -z, y, color)
	kit.quad("painted_metal", center - x, z, y, color)
	kit.quad("painted_metal", center + y, x, -z, color)
	kit.quad("painted_metal", center - y, x, z, color)


## A box of flowers under a window. Its top is at y = 0.
static func flower_box(variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 70 + variant
	var wood: Color = [Color(0.16, 0.24, 0.20), Color(0.50, 0.30, 0.20), Color(0.84, 0.82, 0.76)][variant % 3]
	kit.box("plain", Vector3(0, -0.10, 0.22), Vector3(0.96, 0.20, 0.22), wood)
	kit.box("plain", Vector3(0, -0.01, 0.22), Vector3(1.00, 0.03, 0.26), wood.lightened(0.1))
	for side: float in [-0.36, 0.36]:
		kit.box("plain", Vector3(side, -0.24, 0.13), Vector3(0.03, 0.10, 0.26), IRON)
	_greens(kit, rng, Vector3(0, -0.01, 0.23), Vector2(0.44, 0.09), 48, 0.25, BLOOMS[variant % BLOOMS.size()], 0.35)
	return kit.make_mesh()


## An old lantern next to a door.
static func wall_lamp() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box("painted_metal", Vector3(0, 0, 0.02), Vector3(0.11, 0.26, 0.04), IRON)
	kit.bar("painted_metal", Vector3(0, 0.08, 0.03), Vector3(0, 0.15, 0.17), 0.014, 0.014, 5, IRON)
	kit.bar("painted_metal", Vector3(0, 0.10, 0.17), Vector3(0, 0.19, 0.17), 0.11, 0.03, 6, IRON)
	kit.bar("lamp_glow", Vector3(0, -0.12, 0.17), Vector3(0, 0.10, 0.17), 0.055, 0.085, 6, Color(0.95, 0.93, 0.88))
	kit.bar("painted_metal", Vector3(0, -0.15, 0.17), Vector3(0, -0.12, 0.17), 0.03, 0.065, 6, IRON)
	return kit.make_mesh()


## The brass pipe where firefighters connect their hoses.
static func standpipe() -> ArrayMesh:
	var kit := MeshKit.new()
	var brass := Color(0.78, 0.58, 0.26)
	kit.box("metal", Vector3(0, 0.62, 0.02), Vector3(0.44, 0.30, 0.03), brass)
	for side: float in [-1.0, 1.0]:
		var end := Vector3(side * 0.11, 0.62, 0.26)
		kit.bar("metal", Vector3(side * 0.07, 0.62, 0.03), end, 0.05, 0.05, 10, brass)
		kit.bar("painted_metal", end, end + Vector3(side * 0.01, 0, 0.05), 0.065, 0.06, 10, Color(0.56, 0.09, 0.07))
	return kit.make_mesh()


## A round sign that sticks out over the sidewalk, so you can read it while you walk.
static func shop_sign(kind: int) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.bar("painted_metal", Vector3(0, 0.42, 0), Vector3(0, 0.42, 0.98), 0.016, 0.016, 6, IRON)
	kit.bar("painted_metal", Vector3(0, 0.62, 0), Vector3(0, 0.42, 0.62), 0.010, 0.010, 4, IRON)
	kit.bar("painted_metal", Vector3(-0.022, 0, 0.58), Vector3(0.022, 0, 0.58), 0.345, 0.345, 20, Color(0.80, 0.76, 0.66))
	for z: float in [0.42, 0.74]:
		kit.bar("painted_metal", Vector3(0, 0.28, z), Vector3(0, 0.42, z), 0.007, 0.007, 4, IRON)
	var mesh := kit.make_mesh()
	for side: float in [-1.0, 1.0]:
		picture(mesh, (Cell.CUP + kind) as Cell, Vector3(side * 0.028, 0, 0.58), Vector3(0, 0, -side) * 0.35, Vector3.UP * 0.35, Rect2(0, 0, 1, 1), 0.0, 0.35)
	return mesh


## A flag on a slanted pole over an entrance.
static func wall_flag() -> ArrayMesh:
	var kit := MeshKit.new()
	var tip := Vector3(0, 1.35, 1.75)
	kit.bar("metal", Vector3.ZERO, tip, 0.026, 0.020, 6, Color(0.80, 0.80, 0.78))
	kit.bar("metal", tip, tip + tip.normalized() * 0.07, 0.045, 0.02, 8, Color(0.85, 0.68, 0.25))
	kit.box("painted_metal", Vector3(0, 0, 0.02), Vector3(0.14, 0.24, 0.04), IRON)
	var mesh := kit.make_mesh()
	# It hangs from the pole. The free edge, farthest from the pole, moves the most.
	for side: float in [-1.0, 1.0]:
		var along := tip * 0.30
		picture(mesh, Cell.FLAG, tip * 0.68 + Vector3.DOWN * 0.72 + Vector3(side * 0.004, 0, 0), Vector3.DOWN * 0.72, along * side, Rect2(0, 0, 1, 1), 1.0)
	return mesh


## Things for sale next to a shop's window, by kind: 3 is fruit and 5 is flowers.
static func shop_stand(kind: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 50 + kind
	if kind == 3:
		var fruit: Array[Color] = [Color(0.72, 0.12, 0.08), Color(0.92, 0.50, 0.08), Color(0.46, 0.60, 0.14), Color(0.90, 0.76, 0.18)]
		for row in 2:
			for i in 3:
				var middle := Vector3((i - 1) * 0.52, 0.38 + row * 0.22, 0.36 - row * 0.20)
				var tilt := Basis(Vector3.RIGHT, 0.35)
				kit.box("wood", middle, Vector3(0.49, 0.14, 0.24), Color(0.9, 0.85, 0.75), tilt)
				var color := fruit[(row * 3 + i) % fruit.size()]
				for k in 8:
					var spot := tilt * Vector3((k % 4 - 1.5) * 0.11, 0.085, (k / 4 - 0.5) * 0.11)
					kit.box("plain", middle + spot, Vector3.ONE * 0.085, color.darkened(rng.randf() * 0.2), Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 3.0))
		for x: float in [-0.74, 0.74]:
			kit.block("wood", Vector3(x, 0, 0.24), Vector3(0.05, 0.50, 0.40), Color(0.6, 0.55, 0.5))
	else:
		for i in 5:
			var base := Vector3((i - 2) * 0.33, 0.0, 0.20 + (i % 2) * 0.05)
			kit.bar("painted_metal", base, base + Vector3.UP * 0.30, 0.11, 0.145, 10, Color(0.42, 0.45, 0.47))
			_greens(kit, rng, base + Vector3.UP * 0.28, Vector2(0.11, 0.11), 24, 0.34, BLOOMS[i % BLOOMS.size()])
	return kit.make_mesh()


## A folding board with today's menu.
static func menu_board() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis(Vector3.RIGHT, -0.16)
		picture(mesh, Cell.MENU, Vector3(0, 0.48, 0.22 + side * 0.10), turn.x * 0.29, turn.y * 0.48, Rect2(0.2, 0, 0.6, 1))
		# The back of each half, seen from the side.
		picture(mesh, Cell.MENU, Vector3(0, 0.48, 0.22 + side * 0.094), -turn.x * 0.29, turn.y * 0.48, Rect2(0.205, 0.1, 0.02, 0.5))
	return mesh


# ---------- On roofs ----------

static func roof_cooler() -> ArrayMesh:
	var kit := MeshKit.new()
	var shell := Color(0.66, 0.67, 0.66)
	kit.block("painted_metal", Vector3(0, 0.15, 0), Vector3(2.0, 1.15, 1.3), shell)
	for x: float in [-0.8, 0.8]:
		kit.block("painted_metal", Vector3(x, 0, 0), Vector3(0.12, 0.16, 1.3), IRON)
	for side: float in [-1.0, 1.0]:
		for i in 9:
			kit.quad("car_dark", Vector3(0, 0.32 + i * 0.10, side * 0.655), Vector3.RIGHT * side * 0.9, Vector3.UP * 0.022)
	for x: float in [-0.48, 0.48]:
		kit.bar("painted_metal", Vector3(x, 1.30, 0), Vector3(x, 1.40, 0), 0.40, 0.40, 16, shell.darkened(0.15))
		kit.bar("car_dark", Vector3(x, 1.40, 0), Vector3(x, 1.405, 0), 0.35, 0.35, 16)
		for k in 4:
			kit.box("painted_metal", Vector3(x, 1.412, 0), Vector3(0.66, 0.01, 0.09), shell, Basis(Vector3.UP, PI / 4.0 * k))
	kit.bar("painted_metal", Vector3(1.0, 0.45, 0.3), Vector3(1.9, 0.45, 0.3), 0.09, 0.09, 8, shell)
	kit.bar("painted_metal", Vector3(1.9, 0.54, 0.3), Vector3(1.9, -0.1, 0.3), 0.09, 0.09, 8, shell)
	return kit.make_mesh()


## The little house with the door at the top of the stairs.
static func roof_house() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.block("brick", Vector3.ZERO, Vector3(2.5, 2.4, 2.9), Color(0.55, 0.36, 0.30))
	kit.block("painted_metal", Vector3(0, 2.4, 0), Vector3(2.8, 0.10, 3.2), Color(0.34, 0.35, 0.36))
	kit.block("painted_metal", Vector3(0, 0.05, 1.45), Vector3(0.95, 2.05, 0.05), Color(0.36, 0.20, 0.16))
	kit.box("metal", Vector3(0.36, 1.05, 1.50), Vector3(0.04, 0.16, 0.05), STEEL)
	kit.bar("lamp_glow", Vector3(0, 2.22, 1.46), Vector3(0, 2.22, 1.60), 0.07, 0.05, 8, Color(0.95, 0.93, 0.88))
	return kit.make_mesh()


static func roof_pipes() -> ArrayMesh:
	var kit := MeshKit.new()
	for spot: Vector3 in [Vector3(0, 0.9, 0), Vector3(0.45, 0.6, 0.2), Vector3(-0.2, 0.5, 0.5)]:
		var base := Vector3(spot.x, 0, spot.z)
		kit.bar("painted_metal", base, base + Vector3.UP * spot.y, 0.07, 0.07, 8, STEEL)
		kit.bar("painted_metal", base + Vector3.UP * spot.y, base + Vector3.UP * (spot.y + 0.16), 0.17, 0.03, 8, STEEL.darkened(0.15))
	return kit.make_mesh()


static func roof_chimney() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.block("brick", Vector3.ZERO, Vector3(0.75, 1.9, 0.75), Color(0.58, 0.34, 0.27))
	kit.block("stone", Vector3(0, 1.9, 0), Vector3(0.90, 0.12, 0.90), Color(0.6, 0.58, 0.54))
	for x: float in [-0.17, 0.17]:
		kit.bar("plain", Vector3(x, 2.02, 0), Vector3(x, 2.36, 0), 0.13, 0.10, 8, Color(0.58, 0.32, 0.22))
	return kit.make_mesh()


static func roof_antenna() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 3.4, 0), 0.025, 0.02, 5, STEEL)
	kit.bar("painted_metal", Vector3(-0.8, 3.1, 0), Vector3(0.8, 3.1, 0), 0.014, 0.014, 4, STEEL)
	for i in 7:
		var x := -0.75 + i * 0.25
		kit.bar("painted_metal", Vector3(x, 3.1, -0.45 + i * 0.04), Vector3(x, 3.1, 0.45 - i * 0.04), 0.009, 0.009, 3, STEEL)
	var aim := Vector3(0.5, 0.5, 0.7).normalized()
	kit.bar("painted_metal", Vector3(0, 1.3, 0) + aim * 0.10, Vector3(0, 1.3, 0) + aim * 0.20, 0.08, 0.36, 14, Color(0.80, 0.80, 0.78))
	kit.bar("painted_metal", Vector3(0, 1.1, 0) + aim * 0.15, Vector3(0, 1.3, 0) + aim * 0.52, 0.012, 0.012, 4, STEEL)
	return kit.make_mesh()


static func roof_skylight() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.block("painted_metal", Vector3.ZERO, Vector3(2.2, 0.32, 1.4), Color(0.30, 0.34, 0.33))
	for side: float in [-1.0, 1.0]:
		var tilt := Basis(Vector3.RIGHT, side * 0.62)
		kit.box("car_glass", Vector3(0, 0.54, side * 0.33), Vector3(2.1, 0.02, 0.80), Color.WHITE, tilt)
		for i in 5:
			kit.box("painted_metal", Vector3((i - 2) * 0.52, 0.555, side * 0.33), Vector3(0.04, 0.03, 0.82), Color(0.30, 0.34, 0.33), tilt)
	return kit.make_mesh()
