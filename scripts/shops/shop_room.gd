class_name ShopRoom
extends Node3D
## A real shop you can walk into, with a big window, shelves and someone at the till.
##
## The middle of its front is at (0, 0, 0). +Z points to the street, and the room lies
## behind it, toward -Z. The shell is always there. The shelves, products and people
## are only made when you come close.

const GROUP := "shops"
const OPEN_AT := 32.0          ## Meters. Closer than this, the inside is made...
const CLOSE_AT := 48.0         ## ...and farther than this, it is thrown away.
const FLOOR := 0.02
const WALL := 0.12
const DOOR := Vector2(1.15, 2.25)
const DOOR_COLOR := Color(0.95, 0.68, 0.10) ## All over the city, a yellow door is one that opens.
const OPENS_AT := 2.3          ## The door opens by itself when you come this close...
const SHUTS_AT := 3.6          ## ...and shuts once you are this far away.

var kind := "deli"
var width := 5.0
var depth := 6.5
var height := 3.0
var is_free_standing := false  ## The gas station's shop has walls outside as well.
var keeper: Shopkeeper
var basket: Array[String] = []

var _panes: Array[Array] = []  ## [the glass, its solid box, the middle of its lower edge, its size]
var _inside: Node3D
var _player: Player
var _wait := 0.0
var _was_inside := false
var _basket_from: Array[ShopShelf] = []
var _door: Door
var _is_at_door := false


func setup(new_kind: String, size: Vector3) -> void:
	kind = new_kind
	width = size.x
	height = size.y
	depth = size.z


func _ready() -> void:
	add_to_group(GROUP)
	_wait = randf() * 0.3
	_build_shell()
	var breakables := Breakables.find(self)
	for glass: Array in _panes if breakables else []:
		var pane: MeshInstance3D = glass[0]
		var collision: CollisionShape3D = glass[1]
		breakables.add("glass", null, global_transform.translated_local(glass[2]), Vector3(glass[3].x, glass[3].y, 0.1), func(is_broken: bool) -> void:
			pane.visible = not is_broken
			collision.set_deferred("disabled", is_broken))


func get_info() -> Dictionary:
	return Goods.SHOPS[kind]


## Is this point inside, between the walls?
func contains(point: Vector3) -> bool:
	var spot := global_transform.affine_inverse() * point
	return absf(spot.x) < width / 2.0 and spot.z < -0.05 and spot.z > -depth and spot.y > -0.5 and spot.y < height


## The spot on the sidewalk in front of the door.
func get_door_spot() -> Vector3:
	return global_transform * Vector3(_get_door_x(), 0.0, 1.0)


func _get_door_x() -> float:
	return -width / 2.0 + 0.25 + DOOR.x / 2.0


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
		return
	var distance := _player.global_position.distance_to(global_position)
	if _inside == null and distance < OPEN_AT:
		_furnish()
	elif _inside and distance > CLOSE_AT:
		basket.clear()
		_basket_from.clear()
		_inside.queue_free()
		_inside = null
		keeper = null
	_mind_the_door()
	var is_inside := _inside != null and contains(_player.global_position)
	if is_inside != _was_inside:
		_was_inside = is_inside
		_on_door(is_inside)


## Opens for anyone on foot. It only acts when you arrive or leave, so you can still shut
## the door yourself with E.
func _mind_the_door() -> void:
	var middle := global_transform * Vector3(_get_door_x(), 0.0, 0.0)
	var distance := _player.global_position.distance_to(middle)
	if not _is_at_door and distance < OPENS_AT and _player.vehicle == null:
		_is_at_door = true
		_door.set_open(true)
	elif _is_at_door and distance > SHUTS_AT:
		_is_at_door = false
		if _door.is_open:
			_door.set_open(false)


## The bell over the door, a hello, and a word about things nobody paid for.
func _on_door(came_in: bool) -> void:
	Sounds.play("bike_bell", self, global_transform * Vector3(_get_door_x(), 2.3, -0.2), -14.0, 14.0, 1.4)
	if keeper == null:
		return
	if came_in:
		keeper.welcome()
	elif not basket.is_empty():
		keeper.shout_thief()
		for item in basket:
			_player.wallet.add(item)
		basket.clear()
		_basket_from.clear()
	else:
		keeper.say_goodbye()


# ---------- The basket ----------

func put_in_basket(item: String) -> void:
	basket.append(item)
	for shelf: ShopShelf in _inside.find_children("*", "ShopShelf", true, false):
		if shelf.item == item:
			_basket_from.append(shelf)
			break
	var hud := Hud.find(self)
	if hud:
		hud.announce("Basket: %s.  Pay at the counter." % Goods.write_price(get_total()))


func get_total() -> float:
	var total := 0.0
	for item in basket:
		total += Goods.get_price(item)
	return total


## Pays for everything in the basket. Returns false when it costs too much.
func check_out(player: Player) -> bool:
	if not player.wallet.pay(get_total()):
		return false
	for item in basket:
		player.wallet.add(item)
	basket.clear()
	_basket_from.clear()
	Sounds.play("cash", self, keeper.global_position + Vector3.UP, -5.0, 20.0)
	return true


func empty_basket() -> void:
	for shelf in _basket_from:
		if is_instance_valid(shelf):
			shelf.put_back()
	basket.clear()
	_basket_from.clear()


# ---------- The shell ----------

func _build_shell() -> void:
	var info := get_info()
	var trim: Color = info.trim
	var kit := MeshKit.new()
	var half := width / 2.0
	var door_x := _get_door_x()
	kit.collide = true
	var floors := {"deli": "tile", "gas": "tile", "pizza": "tile", "flowers": "stone", "hardware": "rubber", "smokes": "tile"}
	kit.quad(floors.get(kind, "wood"), Vector3(0, FLOOR, -depth / 2.0), Vector3.RIGHT * half, Vector3.FORWARD * depth / 2.0)
	var paint := Color(0.90, 0.88, 0.83).lerp(trim, 0.10)
	kit.quad("plaster", Vector3(0, height / 2.0, -depth), Vector3.RIGHT * half, Vector3.UP * height / 2.0, paint)
	kit.quad("plaster", Vector3(-half, height / 2.0, -depth / 2.0), Vector3.FORWARD * depth / 2.0, Vector3.UP * height / 2.0, paint)
	kit.quad("plaster", Vector3(half, height / 2.0, -depth / 2.0), Vector3.BACK * depth / 2.0, Vector3.UP * height / 2.0, paint)
	kit.quad("plaster", Vector3(0, height, -depth / 2.0), Vector3.RIGHT * half, Vector3.BACK * depth / 2.0, Color(0.92, 0.91, 0.88))
	kit.collide = false
	# A darker band along the walls, and rails along the ceiling with lamps.
	for side: float in [-1.0, 1.0]:
		kit.box("wood", Vector3(side * (half - 0.012), 0.10, -depth / 2.0), Vector3(0.024, 0.18, depth), trim)
	kit.box("wood", Vector3(0, 0.10, -depth + 0.012), Vector3(width, 0.18, 0.024), trim)
	var rows := maxi(2, roundi(depth / 2.6))
	for i in rows:
		var z := -depth * (i + 0.5) / rows
		kit.box("strobe", Vector3(0, height - 0.03, z), Vector3(width * 0.55, 0.03, 0.10))
		kit.box("painted_metal", Vector3(0, height - 0.012, z), Vector3(width * 0.55 + 0.06, 0.024, 0.16), Color(0.75, 0.75, 0.74))
	var room := kit.make_node("Room")
	room.layers = EnterableBuilding.INDOOR_LAYER
	add_child(room)
	add_child(kit.make_body("RoomBody"))

	# The front: a frame, a big window over a low wall, a door, and the name on top.
	var front := MeshKit.new()
	front.collide = true
	var window_from := door_x + DOOR.x / 2.0 + 0.10
	var window_middle := (window_from + half) / 2.0
	var window_wide := half - window_from
	var top := minf(height, 2.62)
	front.box("wood", Vector3(window_middle, 0.24, 0.0), Vector3(window_wide, 0.48, WALL), trim)
	front.box("wood", Vector3(window_from - 0.05, top / 2.0, 0.0), Vector3(0.10, top, WALL + 0.02), trim)
	front.box("wood", Vector3(-half + 0.125, top / 2.0, 0.0), Vector3(0.25, top, WALL + 0.02), trim)
	front.box("wood", Vector3(half - 0.04, top / 2.0, 0.0), Vector3(0.08, top, WALL + 0.02), trim)
	front.box("wood", Vector3(door_x, (DOOR.y + top) / 2.0, 0.0), Vector3(DOOR.x + 0.02, top - DOOR.y, WALL), trim)
	front.box("wood", Vector3(0, (top + height) / 2.0, 0.04), Vector3(width, height - top + 0.02, WALL + 0.10), trim)
	front.box("wood", Vector3(0, top - 0.02, 0.07), Vector3(width, 0.05, WALL + 0.16), trim.lightened(0.15))
	front.collide = false
	front.box("wood", Vector3(window_middle, 0.50, 0.02), Vector3(window_wide, 0.05, WALL + 0.10), trim.lightened(0.15))
	for i in 2: # Panels in the low wall.
		front.box("wood", Vector3(lerpf(window_from, half, 0.27 + i * 0.46), 0.25, WALL / 2.0), Vector3(window_wide * 0.38, 0.26, 0.02), trim.lightened(0.08))
	if window_wide > 2.4:
		front.box("wood", Vector3(window_middle, (0.5 + top) / 2.0, 0.0), Vector3(0.06, top - 0.5, 0.08), trim)
	front.box("stone", Vector3(door_x, FLOOR - 0.03, 0.06), Vector3(DOOR.x, 0.07, 0.32), Color(0.7, 0.68, 0.64))
	for x: float in [-0.35, 0.35]: # Two lamps shine on the name.
		front.bar("painted_metal", Vector3(x * width, height + 0.02, 0.10), Vector3(x * width, height - 0.05, 0.48), 0.012, 0.012, 6, Color(0.1, 0.1, 0.1))
		front.bar("painted_metal", Vector3(x * width, height - 0.01, 0.50), Vector3(x * width, height - 0.09, 0.44), 0.03, 0.07, 12, Color(0.1, 0.1, 0.1))
		front.bar("lamp_glow", Vector3(x * width, height - 0.092, 0.44), Vector3(x * width, height - 0.096, 0.44), 0.055, 0.055, 12)
	var front_node := front.make_node("Front")
	front_node.layers = 1 | EnterableBuilding.INDOOR_LAYER
	add_child(front_node)
	add_child(front.make_body("FrontBody"))
	_add_glass(Vector3(window_middle, (0.52 + top) / 2.0, 0.0), Vector2(window_wide, top - 0.52))

	var name_sign := Label3D.new()
	name_sign.text = info.name
	name_sign.font_size = 110
	name_sign.outline_size = 0
	name_sign.pixel_size = minf(0.0030, (width - 0.6) / (name_sign.text.length() * 78.0))
	name_sign.modulate = Color(0.97, 0.92, 0.80)
	name_sign.double_sided = false
	name_sign.position = Vector3(0, (top + height) / 2.0, 0.155)
	name_sign.visibility_range_end = 90.0
	add_child(name_sign)
	var open_sign := Label3D.new()
	open_sign.text = "OPEN"
	open_sign.font_size = 64
	open_sign.pixel_size = 0.0022
	open_sign.outline_size = 14
	open_sign.outline_modulate = Color(0.7, 0.05, 0.08)
	open_sign.modulate = Color(1.0, 0.95, 0.9)
	open_sign.shaded = false
	open_sign.position = Vector3(half - 0.45, 2.25, -0.03)
	open_sign.visibility_range_end = 40.0
	add_child(open_sign)

	_add_side_sign(trim)
	_door = Door.new()
	_door.setup("door: %s" % info.name, Vector3(DOOR.x, DOOR.y, 0.05), DOOR_COLOR, true, true)
	_door.position = Vector3(door_x - DOOR.x / 2.0, FLOOR, 0.0)
	add_child(_door)
	for i in rows:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, height - 0.45, -depth * (i + 0.5) / rows)
		lamp.light_color = Color(1.0, 0.93, 0.82)
		lamp.light_energy = 1.5
		lamp.omni_attenuation = 0.8
		lamp.omni_range = maxf(width, 5.5)
		lamp.light_specular = 0.3
		lamp.light_cull_mask = EnterableBuilding.INDOOR_LAYER | Mirror.ONLY_MIRRORS
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 26.0
		lamp.distance_fade_length = 8.0
		add_child(lamp)


## A sign that sticks out over the sidewalk, so you find the shop from down the street.
func _add_side_sign(trim: Color) -> void:
	var color := Color.from_hsv(trim.h, 0.15 if trim.s < 0.2 else 0.85, 0.20 if trim.s < 0.2 else 0.62)
	var middle := Vector3(width / 2.0 - 0.30, 2.92, 0.86)
	var size := Vector3(0.12, 0.66, 1.16)
	var kit := MeshKit.new()
	kit.box("painted_metal", middle, size, color)
	for y: float in [-1.0, 1.0]: # A bright line along the top and the bottom.
		kit.box("lamp_glow", middle + Vector3.UP * y * (size.y / 2.0 + 0.012), Vector3(0.07, 0.024, size.z))
	kit.bar("painted_metal", middle + Vector3(0, 0.42, -0.80), middle + Vector3(0, 0.42, 0.45), 0.016, 0.016, 7, Color(0.08, 0.08, 0.08))
	for z: float in [-0.35, 0.35]:
		kit.bar("painted_metal", middle + Vector3(0, 0.33, z), middle + Vector3(0, 0.42, z), 0.008, 0.008, 5, Color(0.08, 0.08, 0.08))
	var node := kit.make_node("SideSign")
	add_child(node)
	for side: float in [-1.0, 1.0]:
		var words := Label3D.new()
		words.text = Goods.SIGNS[kind]
		words.font_size = 120
		words.outline_size = 0
		words.pixel_size = minf(0.0026, 1.02 / (words.text.length() * 84.0))
		words.modulate = Color(1.0, 0.96, 0.86)
		words.shaded = false
		words.double_sided = false
		words.position = middle + Vector3(side * (size.x / 2.0 + 0.006), 0, 0)
		words.rotation.y = side * PI / 2.0
		words.visibility_range_end = 110.0
		add_child(words)


func _add_glass(middle: Vector3, size: Vector2) -> void:
	var sheet := QuadMesh.new()
	sheet.size = size
	var pane := MeshInstance3D.new()
	pane.mesh = sheet
	pane.position = middle
	pane.material_override = EnterableBuilding._get_near_glass()
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.06)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var body := StaticBody3D.new()
	body.position = middle
	body.add_child(collision)
	_panes.append([pane, collision, middle - Vector3.UP * size.y / 2.0, size])
	add_child(body)


# ---------- Everything inside ----------

func _furnish() -> void:
	_inside = Node3D.new()
	_inside.name = "Inside"
	add_child(_inside)
	var info := get_info()
	var kit := MeshKit.new()
	kit.collide = true
	var half := width / 2.0
	var wood: Color = Color(0.78, 0.70, 0.60) if kind in ["coffee", "books", "flowers"] else Color(0.86, 0.86, 0.85)
	var sells: Array = info.sells.duplicate()

	# The counter stands across the back, with room for the cashier behind it.
	var counter_wide := minf(width - 1.5, 2.6)
	var counter := Transform3D(Basis.IDENTITY, Vector3(-half + 0.5 + counter_wide / 2.0, FLOOR, -depth + 1.75))
	kit.place = counter
	ShopFittings.draw_counter(kit, counter_wide, (info.trim as Color).lightened(0.08))
	kit.place = Transform3D.IDENTITY

	# Shelves along the right wall, from the window to the back.
	var places: Array[Array] = []
	var free := depth - 1.0
	var count := maxi(1, floori(free / 1.75))
	var long := free / count
	var has_cooler := kind in ["deli", "gas", "pizza", "smokes"]
	for i in count:
		var z := -0.8 - long * (i + 0.5)
		var place := Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(half, FLOOR, z))
		kit.place = place
		if has_cooler and i == count - 1:
			ShopFittings.draw_cooler(kit, long - 0.08)
			for level in 3:
				places.append([place, long - 0.3, 0.235 + 0.40 * (level + 1) - 0.40 * 0.0, 0.42, "cold"])
		else:
			ShopFittings.draw_shelf(kit, long - 0.06, 1.75, 4, wood)
			for level: int in [1, 2, 3]:
				places.append([place, long - 0.2, ShopFittings.get_shelf_y(level, 4, 1.75), 0.24, "dry"])
	# And along the left wall, between the door and the counter.
	var left_from := 1.75
	var left_long := depth - 2.35 - left_from
	if left_long > 1.0:
		var place := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-half, FLOOR, -left_from - left_long / 2.0))
		kit.place = place
		ShopFittings.draw_shelf(kit, left_long, 1.75, 4, wood)
		for level: int in [1, 2, 3]:
			places.append([place, left_long - 0.14, ShopFittings.get_shelf_y(level, 4, 1.75), 0.24, "dry"])
	kit.place = Transform3D.IDENTITY
	_decorate(kit, wood)
	_stock_shelves(places, sells)

	var mesh := kit.make_node("Fittings")
	mesh.layers = EnterableBuilding.INDOOR_LAYER
	_inside.add_child(mesh)
	_inside.add_child(kit.make_body("FittingsBody"))

	keeper = Shopkeeper.new()
	keeper.room = self
	keeper.position = Vector3(counter.origin.x - 0.1, FLOOR, -depth + 1.0)
	_inside.add_child(keeper)
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = Sounds.get_loop("shop_radio")
	speaker.bus = &"Effects"
	speaker.volume_db = -24.0
	speaker.max_db = -14.0
	speaker.unit_size = 3.0
	speaker.max_distance = 13.0
	speaker.position = Vector3(half - 0.4, height - 0.4, -depth + 0.5)
	_inside.add_child(speaker)
	speaker.play(randf() * 10.0)


## Every product gets its own piece of shelf, at eye level first.
func _stock_shelves(places: Array[Array], sells: Array) -> void:
	var cold := ["water", "soda", "juice", "energy_drink"]
	var slots: Array[Array] = []
	for most: int in [2, 3, 4]: # A small shop with a long list puts more things on each shelf.
		slots.clear()
		for level: int in [1, 0, 2]: # Of every three levels, the middle one first.
			for i in range(level, places.size(), 3):
				var parts: int = most if places[i][1] > 1.1 else most - 1
				for part in parts:
					slots.append([places[i], part, parts])
		if slots.size() >= sells.size():
			break
	var waiting := sells.duplicate()
	for want_cold: bool in [true, false]:
		for slot in slots.duplicate():
			var is_cold: bool = slot[0][4] == "cold"
			if is_cold != want_cold or waiting.is_empty():
				continue
			var item: String = ""
			for candidate: String in waiting:
				if (candidate in cold) == want_cold or (not want_cold and not _has_cooler_places(places)):
					item = candidate
					break
			if item.is_empty():
				continue
			waiting.erase(item)
			slots.erase(slot)
			_add_shelf(item, slot)
	# Room left? Then the shop shows more of the same.
	var again := sells.duplicate()
	for slot in slots:
		if waiting.is_empty() and again.is_empty():
			break
		var item: String = waiting.pop_front() if not waiting.is_empty() else again.pop_front()
		_add_shelf(item, slot)


func _has_cooler_places(places: Array[Array]) -> bool:
	return places.any(func(place: Array) -> bool: return place[4] == "cold")


func _add_shelf(item: String, slot: Array) -> void:
	var place: Transform3D = slot[0][0]
	var long: float = slot[0][1] / slot[2]
	var middle: float = -slot[0][1] / 2.0 + long * (slot[1] + 0.5)
	var y: float = slot[0][2]
	var step := ShopFittings.get_width(item)
	var fits := clampi(floori((long - 0.04) / step), 1, ShopShelf.PIECES)
	var spots: Array[Transform3D] = []
	for i in fits:
		var x := middle + (i - (fits - 1) / 2.0) * step
		spots.append(place * Transform3D(Basis.IDENTITY, Vector3(x, y, slot[0][3])))
	var shelf := ShopShelf.new()
	shelf.setup(item, self, spots, place * Vector3(middle, y + 0.08, slot[0][3]))
	_inside.add_child(shelf)
	var tag := Label3D.new()
	tag.text = "%s  %s" % [Goods.ALL[item].name, Goods.write_price(Goods.get_price(item))]
	tag.font_size = 40
	tag.outline_size = 0
	tag.pixel_size = minf(0.00065, long / (tag.text.length() * 24.0))
	tag.modulate = Color(0.12, 0.12, 0.13)
	tag.double_sided = false
	tag.visibility_range_end = 7.0
	tag.transform = place * Transform3D(Basis.IDENTITY, Vector3(middle, y - 0.015, 0.40 if slot[0][4] == "dry" else 0.52))
	if slot[0][4] == "cold":
		tag.modulate = Color(0.95, 0.96, 1.0)
	_inside.add_child(tag)


## What makes a bookshop feel like a bookshop.
func _decorate(kit: MeshKit, wood: Color) -> void:
	var half := width / 2.0
	var info := get_info()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	# A menu or shelf behind the cashier.
	kit.collide = false
	var board := Vector3(minf(-half + 3.45, half - 1.55), 1.75, -depth + 0.03)
	kit.box("plain", board, Vector3(1.9, 0.75, 0.04), Color(0.07, 0.08, 0.08))
	kit.box("wood", board - Vector3(0, 0, 0.01), Vector3(2.0, 0.85, 0.03), wood)
	var menu := Label3D.new()
	var lines: Array[String] = []
	for item: String in (info.sells as Array).slice(0, 5):
		lines.append("%s   %s" % [Goods.ALL[item].name, Goods.write_price(Goods.get_price(item))])
	menu.text = "\n".join(lines)
	menu.font_size = 44
	menu.outline_size = 0
	menu.pixel_size = 0.0020
	menu.modulate = Color(0.95, 0.93, 0.86)
	menu.position = board + Vector3(0, 0, 0.025)
	menu.visibility_range_end = 14.0
	menu.layers = EnterableBuilding.INDOOR_LAYER
	_inside.add_child(menu)
	kit.collide = true
	# In the window, so you see from the street what they sell.
	kit.block("wood", Vector3(half - 1.1, FLOOR, -0.42), Vector3(1.9, 0.50, 0.55), wood)
	kit.collide = false
	var sells: Array = info.sells
	for i in 6:
		if kind == "clothes" and i not in [0, 3]: # The figures stand there.
			continue
		var item: String = sells[i % sells.size()]
		ShopFittings.draw_item(kit, item, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), Vector3(half - 1.92 + i * 0.33, FLOOR + 0.50, -0.42 + rng.randf_range(-0.1, 0.1))))
	kit.collide = true
	if kind in ["coffee", "pizza"] and depth > 5.5:
		# A small table to sit at.
		var table := Vector3(0.35, FLOOR, -2.3)
		kit.bar("painted_metal", table, table + Vector3.UP * 0.74, 0.03, 0.03, 8, Color(0.1, 0.1, 0.1))
		kit.bar("wood", table + Vector3.UP * 0.74, table + Vector3.UP * 0.77, 0.34, 0.34, 20, wood)
		ShopFittings.draw_item(kit, "coffee" if kind == "coffee" else "slice", Transform3D(Basis.IDENTITY, table + Vector3(0.1, 0.77, 0.05)))
	elif kind == "flowers":
		for i in 5: # Buckets full of flowers on the floor.
			var bucket := Vector3(-0.3 + (i % 2) * 0.42, FLOOR, -1.6 - i * 0.42)
			kit.bar("painted_metal", bucket, bucket + Vector3.UP * 0.32, 0.12, 0.16, 14, Color(0.55, 0.60, 0.62))
			kit.collide = false
			for k in 4:
				ShopFittings.draw_item(kit, ["rose", "tulips", "bouquet"][(i + k) % 3], Transform3D(Basis.IDENTITY, bucket + Vector3(cos(k * 1.57) * 0.06, 0.14, sin(k * 1.57) * 0.06)))
			kit.collide = true
	elif kind == "clothes":
		for i in 2:
			var figure := ShopFigure.new()
			figure.room = self
			figure.item = sells[(absi(hash(name)) + i * 5) % Outfits.ALL.size()]
			figure.position = Vector3(half - (1.40 - i * 0.85), FLOOR + 0.50, -0.42)
			_inside.add_child(figure)
		var rail := Vector3(0.2, FLOOR, -2.6)
		for x: float in [-0.6, 0.6]:
			kit.bar("car_chrome", rail + Vector3(x, 0, 0), rail + Vector3(x, 1.5, 0), 0.015, 0.015, 8)
		kit.bar("car_chrome", rail + Vector3(-0.6, 1.5, 0), rail + Vector3(0.6, 1.5, 0), 0.015, 0.015, 8)
		for i in 11:
			var x := -0.52 + i * 0.104
			kit.box("cloth", rail + Vector3(x, 1.02, 0), Vector3(0.05, 0.72, 0.44), Color.from_hsv(rng.randf(), 0.45, rng.randf_range(0.25, 0.8)))
			kit.bar("car_chrome", rail + Vector3(x, 1.38, 0), rail + Vector3(x, 1.51, 0), 0.004, 0.004, 4)
	kit.collide = true
