@tool
class_name BuildingDetails
extends Node3D
## The small things on the outside of buildings: cornices, ledges, awnings, shop
## signs, raised window frames and fire escapes.
##
## For all 2,387 buildings at once they would need far too much memory, above all on
## a phone. So they are only made for the blocks around the player, by another
## processor core while you play, and thrown away once you are far off.

const SHOW := 160.0            ## Meters to the edge of a block.
const HIDE := 200.0

## Every shop gets one of these over its window. They are all made up.
## In the same order as "kind" in shaders/rooms.gdshaderinc, so sign and window match.
const SHOPS: Array[Array] = [
	["BAKERY", "CAFE", "CAKES & PIES"], ["BOOKS", "RECORDS", "COMICS"], ["TAILOR", "LAUNDROMAT", "THRIFT SHOP", "SHOES"],
	["FRUIT MARKET", "DELI & GROCERY", "CORNER STORE"], ["PHARMACY", "BARBER", "OPTICIAN"], ["FLOWERS", "PLANTS & POTS"],
	["PIZZA", "NOODLES", "DINER", "TACOS"],
]

var _city: Dictionary
var _shop_spots: Dictionary
var _chunks: Dictionary        ## Block: the numbers of its buildings.
var _made := {}                ## Block: the node with its details.
var _jobs := {}                ## Block: [task number, results].
var _frame: Mesh
var _player: Node3D
var _wait := 0.0


func setup(city: Dictionary, chunks: Dictionary, shop_spots: Dictionary) -> void:
	_city = city
	_chunks = chunks
	_shop_spots = shop_spots
	_frame = StreetProps.window_frame()
	# Made here once, so that no two tasks ever make the same one at the same time.
	for material: String in ["stone", "plain", "cloth", "painted_metal"]:
		Surfaces.find(material)


func _ready() -> void:
	_player = get_node_or_null("../../Player") as Node3D


func _exit_tree() -> void:
	for key: Vector2i in _jobs.keys():
		_finish(key)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.1
	for key: Vector2i in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[key][0]):
			_finish(key)
			return # One at a time, so the picture never stops.
	var here := _player.global_position if _player else Vector3.ZERO
	var spot := Vector2(here.x, here.z)
	var best := Vector2i.ZERO
	var best_distance := INF
	var is_start := _made.is_empty()
	for key: Vector2i in _chunks:
		var low := Vector2(key) * CityBuilder.CHUNK_SIZE
		var distance := spot.distance_to(spot.clamp(low, low + Vector2.ONE * CityBuilder.CHUNK_SIZE))
		if _made.has(key):
			if distance > HIDE:
				_made[key].queue_free()
				_made.erase(key)
		elif distance < SHOW and not _jobs.has(key):
			if is_start:
				_start(key)
			elif distance < best_distance:
				best_distance = distance
				best = key
	if is_start: # Nothing to see yet, so all cores work and we wait for them.
		for key: Vector2i in _jobs.keys():
			_finish(key)
	elif best_distance < INF and _jobs.is_empty():
		_start(best)


func _start(key: Vector2i) -> void:
	var results := []
	_jobs[key] = [WorkerThreadPool.add_task(_build.bind(key, results)), results]


func _finish(key: Vector2i) -> void:
	WorkerThreadPool.wait_for_task_completion(_jobs[key][0])
	var node: Node3D = _jobs[key][1][0]
	for settings: Dictionary in _jobs[key][1][1]:
		node.add_child(_make_sign(settings))
	_jobs.erase(key)
	_made[key] = node
	add_child(node)


## Runs on another core. It only touches new things, never the scene itself.
func _build(key: Vector2i, results: Array) -> void:
	var kit := MeshKit.new()
	var frames := {}
	var signs: Array[Dictionary] = []
	for number: int in _chunks[key]:
		_add_details(_city.buildings[number], number, kit, frames, signs)
	var node := Node3D.new()
	node.name = "Details_%d_%d" % [key.x, key.y]
	if not kit.is_empty():
		node.add_child(kit.make_node("Kit"))
	# Real, raised window frames up close. Farther away the painted ones are enough.
	for square: Vector2i in frames:
		var many := CityBuilder.make_many("WindowFrames_%d_%d" % [square.x, square.y], _frame, frames[square][0], frames[square][1])
		many.visibility_range_end = 75.0
		many.visibility_range_end_margin = 5.0
		node.add_child(many)
	results.append(node)
	results.append(signs)


func _make_sign(settings: Dictionary) -> Label3D:
	var name_sign := Label3D.new()
	name_sign.text = settings.text
	name_sign.font_size = 72
	name_sign.outline_size = 0
	name_sign.pixel_size = settings.size
	name_sign.modulate = Color(0.95, 0.90, 0.78)
	name_sign.double_sided = false
	name_sign.transform = settings.place
	name_sign.visibility_range_end = 60.0
	return name_sign


func _add_details(building: Dictionary, number: int, details: MeshKit, frames: Dictionary, signs: Array[Dictionary]) -> void:
	var height: float = building.height
	var floors := maxi(1, roundi(height / CityBuilder.FLOOR_HEIGHT))
	var story := height / floors
	var seed_value: float = roundf(building.seed * 255.0) / 255.0
	var paint := Color(building.color[0], building.color[1], building.color[2])
	# These must match shaders/facade.gdshader, which draws the flat version.
	var trim := Color(0.80, 0.78, 0.73) if seed_value < 0.62 else Color(0.25, 0.25, 0.26)
	var is_shop := seed_value > 0.45
	var is_tall := height > 32.0
	var has_escape := is_shop and not is_tall and floors >= 4 and floors <= 7
	var longest_street := 0.0
	var escape := []

	for r in building.rings.size():
		var ring: Dictionary = building.rings[r]
		var points: Array = ring.points
		var kinds: Array = ring.walls
		for i in kinds.size():
			var from := Vector3(points[i * 2], 0.0, points[i * 2 + 1])
			var to := Vector3(points[i * 2 + 2], 0.0, points[i * 2 + 3])
			var length := from.distance_to(to)
			if length < 0.01:
				continue
			var columns := floori(length / CityBuilder.WINDOW_SPACING + 0.3)
			var has_windows: bool = kinds[i] != 1 and columns > 0
			var on_street: bool = kinds[i] == 2
			columns = maxi(columns, 1)
			var column := length / columns
			var shop: Array = _shop_spots.get("%d %d %d" % [number, r, i], [])
			var along := (to - from) / length
			var out := Vector3(-along.z, 0.0, along.x)
			var turn := Basis(along, Vector3.UP, out)
			var middle := (from + to) / 2.0
			details.quad("stone", middle + Vector3.UP * (height + CityBuilder.PARAPET) - out * 0.12, along * length / 2.0, -out * 0.13, Color(0.7, 0.67, 0.6))
			if not has_windows:
				continue

			for level in floors:
				if level == 0 and on_street:
					continue # Doors and shops: the shader draws those.
				for k in columns:
					var spot := from + along * column * (k + 0.5) + Vector3.UP * story * (level + 0.515)
					var key := Vector2i(floori(spot.x / CityBuilder.SMALL_CHUNK), floori(spot.z / CityBuilder.SMALL_CHUNK))
					if not frames.has(key):
						frames[key] = [[] as Array[Transform3D], PackedColorArray()]
					frames[key][0].append(Transform3D(turn.scaled_local(Vector3(column * 0.40, story * 0.52, 1.0)), spot))
					frames[key][1].append(trim)

			if length > 3.5:
				# The cornice along the top, and a ledge above the ground floor.
				var top := height + CityBuilder.PARAPET - 0.18
				var deep := 0.30 if is_tall else 0.42
				if on_street or is_tall:
					var ledge := paint.lightened(0.25) if is_tall else trim
					details.box("plain", middle + Vector3.UP * top + out * deep / 2.0, Vector3(length + 0.1, 0.18, deep), ledge, turn)
					details.box("plain", middle + Vector3.UP * (top - 0.24) + out * deep / 4.0, Vector3(length, 0.32, deep / 2.0), ledge.darkened(0.12), turn)
				if on_street:
					details.box("stone", middle + Vector3.UP * (story * 0.97) + out * 0.06, Vector3(length, 0.20, 0.14), Color(0.72, 0.68, 0.60), turn)
					var base: Array[Vector2] = [Vector2(0.0, length)]
					if not shop.is_empty():
						base = [Vector2(0.0, shop[0] * column), Vector2((shop[0] + shop[1]) * column, length)]
					for part in base:
						if part.y - part.x > 0.05:
							details.box("stone", from + along * (part.x + part.y) / 2.0 + Vector3.UP * 0.32 + out * 0.03, Vector3(part.y - part.x, 0.40, 0.07), Color(0.60, 0.57, 0.52), turn)
					if is_shop:
						_add_awnings(details, from, along, out, turn, columns, column, story, building.seed, shop, signs)
					if length > longest_street:
						longest_street = length
						escape = [from, along, out, turn, columns, column]

	if has_escape and longest_street > 4.5:
		_add_fire_escape(details, escape, floors, story)


func _add_awnings(kit: MeshKit, from: Vector3, along: Vector3, out: Vector3, turn: Basis, columns: int, column: float, story: float, seed_value: float, shop: Array, signs: Array[Dictionary]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_value * 1000.0) + columns
	var cloth := Color.from_hsv(rng.randf(), 0.65, 0.36)
	# Shops are two windows wide. Not every shop has its awning out.
	var k := 0
	while k < columns:
		var wide := mini(2, columns - k)
		var has_awning := rng.randf() < 0.6
		var number := rng.randi()
		if not shop.is_empty() and k < shop[0] + shop[1] and k + wide > shop[0]:
			cloth = Color.from_hsv(rng.randf(), 0.65, 0.36) # A real shop is here already.
			k += wide
			continue
		if has_awning:
			var center := from + along * column * (k + wide / 2.0) + Vector3.UP * story * 0.76
			var span := column * wide - 0.3
			kit.box("cloth", center + out * 0.55 + Vector3.DOWN * 0.08, Vector3(span, 0.04, 1.15), cloth, turn * Basis(Vector3.RIGHT, 0.32))
			kit.box("cloth", center + out * 1.09 + Vector3.DOWN * 0.36, Vector3(span, 0.22, 0.02), cloth.lightened(0.08), turn)
		if column * wide > 2.4:
			var names: Array = SHOPS[(roundi(seed_value * 255.0) * 5 + k / 2 * 3) % SHOPS.size()]
			var text: String = names[number % names.size()]
			signs.append({
				text = text, size = minf(0.0052, (column * wide - 0.4) / (text.length() * 50.0)),
				place = Transform3D(turn, from + along * column * (k + wide / 2.0) + Vector3.UP * story * 0.845 + out * 0.02),
			})
		cloth = Color.from_hsv(rng.randf(), 0.65, 0.36)
		k += wide


## The iron stairs down the front of old apartment houses.
func _add_fire_escape(kit: MeshKit, wall: Array, floors: int, story: float) -> void:
	var from: Vector3 = wall[0]
	var along: Vector3 = wall[1]
	var out: Vector3 = wall[2]
	var turn: Basis = wall[3]
	var columns: int = wall[4]
	var column: float = wall[5]
	var iron := Color(0.09, 0.09, 0.10)
	var span := minf(2.0, columns) * column - 0.3
	var start := from + along * (column * maxi(0, (columns - 2) / 2) + 0.15 + span / 2.0)
	for level in range(1, floors):
		var deck := start + out * 0.55 + Vector3.UP * (story * level + 0.55)
		for i in 7:
			kit.box("painted_metal", deck + out * (i * 0.15 - 0.45), Vector3(span, 0.03, 0.05), iron, turn)
		for y: float in [0.45, 0.9]:
			kit.box("painted_metal", deck + out * 0.48 + Vector3.UP * y, Vector3(span, 0.03, 0.03), iron, turn)
			for side: float in [-1.0, 1.0]:
				kit.box("painted_metal", deck + along * side * span / 2.0 + Vector3.UP * y, Vector3(0.03, 0.03, 0.98), iron, turn)
		var posts := maxi(4, floori(span / 0.28))
		for i in posts + 1:
			kit.box("painted_metal", deck + out * 0.48 + along * (float(i) / posts - 0.5) * span + Vector3.UP * 0.45, Vector3(0.018, 0.9, 0.018), iron, turn)
		if level < floors - 1:
			# A steep ladder-stair up to the next deck, on alternating sides.
			var side := 1.0 if level % 2 else -1.0
			var foot := deck + along * side * (span / 2.0 - 0.35) + out * 0.18
			var top := deck - along * side * (span / 2.0 - 0.75) + out * 0.18 + Vector3.UP * story
			for rail: float in [-0.22, 0.22]:
				kit.bar("painted_metal", foot + out * rail, top + out * rail, 0.022, 0.022, 4, iron, false)
			for i in 11:
				kit.box("painted_metal", foot.lerp(top, (i + 0.5) / 11.0), Vector3(0.18, 0.02, 0.42), iron, turn)
