class_name CarTrunk
extends Node3D
## The trunk of a real car: carpet, a spare wheel, whatever its owner left in there, and
## sometimes something useful that you may take. In supercars it is in the nose, because
## the engine sits in the back.
##
## Nothing of this exists until somebody opens it for the first time.

## What owners leave behind: [length along the car, width], for packing.
const STUFF := {
	"duffel": Vector2(0.30, 0.52), "toolbox": Vector2(0.24, 0.42), "groceries": Vector2(0.28, 0.24), "blanket": Vector2(0.32, 0.36),
	"cables": Vector2(0.30, 0.30), "ball": Vector2(0.25, 0.25), "extinguisher": Vector2(0.16, 0.38), "crate": Vector2(0.32, 0.38), "helmet": Vector2(0.30, 0.28),
}
const USEFUL: Array[String] = ["gas_can", "first_aid", "water", "motor_oil", "chocolate", "soda", "camera", "newspaper", "old_coin"]
const OPEN_TIME := 0.7

static var _boxes := {}

var car: Car
var is_open := false
var items: Array[Dictionary] = [] ## item: its name, node: what you see.

var _lid: Node3D
var _angle := 0.0
var _tween: Tween
var _space: Dictionary


func _init(new_car: Car, lid: Node3D) -> void:
	name = "TrunkBox"
	car = new_car
	_lid = lid
	var shape := CarShape.new(null, car.type, Color.WHITE)
	_angle = shape.get_lid_hinge()[1]
	_space = get_space(shape)
	visible = false


## The room inside: where it starts and ends, how wide it is, its floor and its rim.
static func get_space(shape: CarShape) -> Dictionary:
	var type := shape.type
	match type.lid:
		"hatch":
			var deep := -1.42 if type.back_seats else -0.78
			return {from = shape.back + 0.10, to = deep, half = 0.62 if type.back_seats else 0.72, floor = 0.62 if type.seat_lift > 0.1 else 0.56, rim = shape.get_height(shape.back + 0.3) - 0.10}
		"frunk":
			return {from = shape._get_lid_end() + 0.03, to = shape.front - 0.36, half = 0.40, floor = 0.34, rim = shape.get_top(shape.front - 0.36, 0.0).y - 0.015}
		"gate":
			return {from = shape.back + 0.12, to = type.roof[0][0] - 0.10, half = 0.50, floor = 0.755, rim = 1.10}
	return {from = shape.back + 0.13, to = -1.42, half = 0.50, floor = 0.42 if type.low == 0.0 else 0.46, rim = shape.get_height(shape.back + 0.2) - 0.03}


func _ready() -> void:
	add_child(_make_box())
	var lamp := OmniLight3D.new() # Only shines while the trunk is open, like a real one.
	lamp.position = Vector3((_space.from + _space.to) / 2.0, _space.rim - 0.02, 0.0)
	lamp.light_color = Color(1.0, 0.90, 0.76)
	lamp.light_energy = 0.55
	lamp.omni_range = 1.1
	add_child(lamp)
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(car.global_position.snapped(Vector3.ONE * 0.5))
	_pack(luck)


## Opens or closes it, with a sound.
func swing(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	visible = true
	Sounds.play("click", self, get_spot(), -2.0, 15.0, 0.6)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_lid, "rotation:z", _angle if open else 0.0, OPEN_TIME).set_trans(Tween.TRANS_BACK if open else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	if not open:
		_tween.tween_callback(func() -> void:
			visible = false
			Sounds.play("car_door", self, get_spot(), -4.0, 25.0))


## The middle of the opening, in the world.
func get_spot() -> Vector3:
	return global_transform * Vector3((_space.from + _space.to) / 2.0, _space.rim, 0.0)


func take(number: int, player: Player) -> void:
	var found: Dictionary = items[number]
	items.remove_at(number)
	player.get_model().hands.reach_once("right_hand", (found.node as Node3D).global_position)
	(found.node as Node3D).queue_free()
	player.wallet.add(found.item)
	Sounds.play("shelf", self, get_spot(), -6.0, 10.0)


# ---------- What is in it ----------

func _make_box() -> MeshInstance3D:
	if not _boxes.has(car.type):
		var kit := MeshKit.new()
		_draw_box(kit, CarShape.new(kit, car.type, Color.WHITE))
		_boxes[car.type] = kit.make_mesh()
	var box := MeshInstance3D.new()
	box.name = "Room"
	box.mesh = _boxes[car.type]
	return box


func _draw_box(kit: MeshKit, shape: CarShape) -> void:
	if shape.type.lid == "gate":
		return # The bed of a pickup is always there.
	var carpet: Color = (CarInside.get_look(shape.name).carpet as Color).lightened(0.10)
	var from: float = _space.from
	var to: float = _space.to
	var half: float = _space.half
	var low: float = _space.floor
	var rim: float = _space.rim
	var middle := Vector3((from + to) / 2.0, low, 0)
	KitShapes.pad(kit, "carpet", middle - Vector3(0, 0.02, 0), Vector3(to - from + 0.04, 0.05, half * 2.0 + 0.04), carpet, 0.10, Basis.IDENTITY, 10)
	for side: float in [1.0, -1.0]:
		kit.box("carpet", Vector3(middle.x, (low + rim) / 2.0, side * half), Vector3(to - from, rim - low, 0.03), carpet.darkened(0.15))
		# The ledge between the room and the metal, with rubber on it against the rain.
		kit.box("car_dark", Vector3(middle.x, rim, side * (half + 0.07)), Vector3(to - from, 0.02, 0.16))
		KitShapes.tube(kit, "car_dark", PackedVector3Array([Vector3(from, rim + 0.012, side * (half + 0.02)), Vector3(to, rim + 0.012, side * (half + 0.02))]), 0.010, Color.WHITE, 6)
		KitShapes.pad(kit, "lamp_glow", Vector3(middle.x, rim - 0.07, side * (half - 0.018)), Vector3(0.08, 0.028, 0.012), Color.WHITE, 0.3, Basis.IDENTITY, 8)
		for x: float in [from + 0.07, to - 0.07]: # Steel loops to tie things down.
			KitShapes.tube(kit, "car_chrome", CarInside._ring(Vector3(x, low + 0.022, side * (half - 0.05)), 0.020, Vector3.RIGHT, Vector3.UP, 12), 0.0035, Color.WHITE, 5, true)
	# The wall you lift things over is lower where the lid takes a part of the tail along.
	var lip: float = rim
	if shape.type.lid != "frunk":
		var up: float = (shape.type.lid_low if shape.type.lid == "deck" else 0.47) + 0.02
		lip = minf(rim, lerpf(shape.get_bottom(shape.back), shape.get_height(shape.back), up))
		kit.box("car_dark", Vector3((from + shape.back) / 2.0 - 0.02, lip - 0.01, 0), Vector3(from - shape.back + 0.06, 0.02, half * 2.0 + 0.26))
	else: # Covers around the room, up to the fenders and the nose.
		kit.box("car_dark", Vector3((to + shape.front - 0.28) / 2.0, rim - 0.06, 0), Vector3(shape.front - 0.28 - to, 0.02, 0.96))
		kit.box("car_dark", Vector3(from - 0.06, rim - 0.01, 0), Vector3(0.12, 0.02, 1.06))
	for wall: Array in [[from, rim if shape.type.lid == "frunk" else lip], [to, rim]]:
		kit.box("carpet", Vector3(wall[0], (low + wall[1]) / 2.0, 0), Vector3(0.03, wall[1] - low, half * 2.0), carpet.darkened(0.15))
	if shape.type.lid == "deck": # The dark behind the seats' back.
		kit.box("car_dark", Vector3(to, rim - 0.02, 0), Vector3(0.05, 0.10, half * 2.0 + 0.2))
	if shape.type.lid == "hatch":
		kit.box("car_chrome", Vector3(from - 0.02, low + 0.012, 0), Vector3(0.07, 0.012, half * 2.0 - 0.1))
		for i in 4: # Rails on the floor.
			kit.box("car_chrome", middle + Vector3(0, 0.008, (i - 1.5) * half * 0.55), Vector3(to - from - 0.12, 0.004, 0.018))


## The inner side of the lid: soft, with a handle, a red triangle and two struts.
static func draw_lid_inside(kit: MeshKit, shape: CarShape) -> void:
	var look := CarInside.get_look(shape.name)
	var dark: Color = (look.carpet as Color).lightened(0.06)
	var hinge: Vector3 = shape.get_lid_hinge()[0]
	if shape.type.lid == "gate":
		kit.box("plain", Vector3(shape.back + 0.035, 1.0, 0), Vector3(0.03, 0.25, 1.30), Color(0.10, 0.10, 0.11))
		return
	if shape.type.lid in ["deck", "frunk"]:
		var from := shape.back + 0.03 if shape.type.lid == "deck" else hinge.x + 0.03
		var to := hinge.x - 0.03 if shape.type.lid == "deck" else shape.front - 0.33
		var rows: Array[PackedVector3Array] = []
		for i in 7:
			var row := PackedVector3Array()
			for k in 9:
				row.append(shape.get_top(lerpf(from, to, i / 6.0), lerpf(-0.68, 0.68, k / 8.0), -0.028))
			rows.append(row)
		KitShapes.grid(kit, "carpet", rows, dark, Vector3.DOWN)
		if shape.type.lid == "deck":
			var spot := shape.get_top(lerpf(from, to, 0.35), 0.0, -0.035)
			kit.box("painted_metal", spot, Vector3(0.05, 0.006, 0.34), Color(0.80, 0.06, 0.04))
	if shape.type.lid == "deck" or shape.type.lid == "hatch":
		var inner: Array[PackedVector3Array] = []
		var wide := CarShape.LID_WIDE if shape.type.lid == "deck" else 0.80
		var low: float = (shape.type.lid_low if shape.type.lid == "deck" else 0.47) + 0.02
		for i in 5:
			var row := PackedVector3Array()
			for k in 9:
				row.append(shape.get_face(-1.0, lerpf(-wide, wide, k / 8.0) * 0.98, lerpf(low, 0.985, i / 4.0), -0.026))
			inner.append(row)
		KitShapes.grid(kit, "carpet", inner, dark, Vector3.RIGHT)
		KitShapes.pad(kit, "car_dark", shape.get_face(-1.0, 0.0, low + 0.06, -0.035), Vector3(0.03, 0.05, 0.16), Color.WHITE, 0.4, Basis.IDENTITY, 10)


## Puts a few things next to each other on the floor, and one or two that you can take.
func _pack(luck: RandomNumberGenerator) -> void:
	var kit := MeshKit.new()
	var long: float = _space.to - _space.from
	var half: float = _space.half - 0.05
	var kinds := STUFF.keys()
	for i in range(kinds.size() - 1, 0, -1): # Shuffled the same way every time for this car.
		var other := luck.randi_range(0, i)
		var kept: Variant = kinds[i]
		kinds[i] = kinds[other]
		kinds[other] = kept
	if CarShape.read_type(car.type, "low") > 0.0:
		kinds.erase("helmet")
		kinds.push_front("helmet")
	var z := -half
	var high: float = _space.floor + 0.008
	var spots: Array[Vector3] = []
	while z < half - 0.14:
		var is_packed := false
		for kind: String in kinds:
			var size: Vector2 = STUFF[kind]
			if z + size.y > half or size.x > long - 0.04 or spots.size() == 1 and i_leave_room(half, z):
				continue
			kinds.erase(kind)
			var x: float = _space.from + long * 0.5 + luck.randf_range(-0.5, 0.5) * maxf(long - size.x - 0.06, 0.0) * 0.5
			kit.place = Transform3D(Basis(Vector3.UP, luck.randf_range(-0.12, 0.12)), Vector3(x, high, z + size.y / 2.0))
			_draw_thing(kit, kind, luck)
			spots.append(kit.place.origin)
			z += size.y + 0.04
			is_packed = true
			break
		if not is_packed or spots.size() == 1:
			# A gap for something you may take.
			if items.size() < 2 and half - z > 0.12:
				_put_item(USEFUL[luck.randi_range(0, USEFUL.size() - 1)], Vector3(_space.from + long * 0.5, high, z + 0.10), luck)
				z += 0.22
			elif not is_packed:
				break
	if not kit.is_empty():
		kit.place = Transform3D.IDENTITY
		var stuff := kit.make_node("Stuff")
		stuff.visibility_range_end = 30.0
		add_child(stuff)


## Keeps the last bit of a narrow trunk free for the thing you can take.
func i_leave_room(half: float, z: float) -> bool:
	return items.is_empty() and half - z < 0.42


func _put_item(item: String, where: Vector3, luck: RandomNumberGenerator) -> void:
	var node := ShopFittings.make_item(item)
	node.position = where
	node.rotation.y = -PI / 2.0 + luck.randf_range(-0.3, 0.3)
	if Goods.ALL[item].look in ["record", "book"]:
		node.rotation.x = -PI / 2.0
		node.position.y += 0.02
	node.visibility_range_end = 30.0
	add_child(node)
	items.append({item = item, node = node})


static func _draw_thing(kit: MeshKit, kind: String, luck: RandomNumberGenerator) -> void:
	var tint := Color.from_hsv(luck.randf(), 0.55, 0.42)
	match kind:
		"duffel":
			KitShapes.pad(kit, "fabric", Vector3(0, 0.125, 0), Vector3(0.27, 0.25, 0.50), tint, 0.55, Basis.IDENTITY, 16)
			KitShapes.tube(kit, "car_chrome", PackedVector3Array([Vector3(0, 0.249, -0.19), Vector3(0, 0.252, 0), Vector3(0, 0.249, 0.19)]), 0.004, Color.WHITE, 5)
			for side: float in [1.0, -1.0]:
				KitShapes.tube(kit, "fabric", PackedVector3Array([Vector3(side * 0.128, 0.10, -0.10), Vector3(side * 0.10, 0.25, -0.08), Vector3(side * 0.05, 0.30, 0), Vector3(side * 0.10, 0.25, 0.08), Vector3(side * 0.128, 0.10, 0.10)]), 0.010, tint.darkened(0.5), 6)
		"toolbox":
			KitShapes.pad(kit, "painted_metal", Vector3(0, 0.08, 0), Vector3(0.20, 0.16, 0.40), Color(0.72, 0.07, 0.05), 0.10, Basis.IDENTITY, 10)
			KitShapes.pad(kit, "painted_metal", Vector3(0, 0.175, 0), Vector3(0.19, 0.05, 0.39), Color(0.60, 0.05, 0.04), 0.25, Basis.IDENTITY, 10)
			KitShapes.tube(kit, "car_chrome", PackedVector3Array([Vector3(0, 0.19, -0.08), Vector3(0, 0.225, -0.06), Vector3(0, 0.225, 0.06), Vector3(0, 0.19, 0.08)]), 0.008, Color.WHITE, 7)
			for side: float in [1.0, -1.0]:
				kit.box("car_chrome", Vector3(-0.101, 0.145, side * 0.12), Vector3(0.008, 0.045, 0.035))
		"groceries":
			var bag: Array[PackedVector3Array] = []
			for y: float in [0.0, 0.12, 0.27]:
				var row := PackedVector3Array()
				for i in 17:
					var a := TAU * i / 16.0
					row.append(Vector3(KitShapes._bend(cos(a), 0.3) * (0.085 + y * 0.06), y, KitShapes._bend(sin(a), 0.3) * 0.10))
				bag.append(row)
			KitShapes.grid(kit, "fabric", bag, Color(0.62, 0.45, 0.28), Vector3(-1, 0, 0))
			KitShapes.pad(kit, "fabric", Vector3(0.02, 0.33, 0.03), Vector3(0.055, 0.34, 0.06), Color(0.78, 0.52, 0.24), 0.8, Basis(Vector3.RIGHT, 0.2), 10)
			for i in 5:
				KitShapes.pad(kit, "cloth", Vector3(-0.03, 0.28 + 0.01 * i, -0.05 + i * 0.012), Vector3(0.05, 0.11, 0.03), Color(0.20, 0.45, 0.14), 0.8, Basis(Vector3.RIGHT, -0.5 + i * 0.25), 8)
			KitShapes.pad(kit, "gloss", Vector3(-0.045, 0.27, 0.05), Vector3(0.075, 0.07, 0.075), Color(0.75, 0.10, 0.08), 0.95, Basis.IDENTITY, 12)
		"blanket":
			for i in 4:
				KitShapes.pad(kit, "fabric", Vector3(0, 0.022 + i * 0.038, 0), Vector3(0.30 - i * 0.006, 0.046, 0.34), tint if i % 2 else tint.lightened(0.35), 0.35, Basis.IDENTITY, 12)
		"cables":
			for turn in 2:
				for coil in 2:
					var loop := PackedVector3Array()
					for i in 24:
						loop.append(Vector3(cos(TAU * i / 24.0) * (0.115 - coil * 0.02), 0.018 + turn * 0.02 + coil * 0.006, sin(TAU * i / 24.0) * 0.12))
					KitShapes.tube(kit, "gloss", loop, 0.009, Color(0.75, 0.05, 0.04) if turn else Color(0.05, 0.05, 0.055), 7, true)
			for side: float in [1.0, -1.0]:
				KitShapes.pad(kit, "car_chrome", Vector3(0.05, 0.05, side * 0.06), Vector3(0.12, 0.025, 0.03), Color.WHITE, 0.4, Basis(Vector3.UP, side * 0.4), 8)
				KitShapes.pad(kit, "gloss", Vector3(0.0, 0.05, side * 0.085), Vector3(0.07, 0.033, 0.036), Color(0.75, 0.05, 0.04) if side > 0.0 else Color(0.05, 0.05, 0.055), 0.4, Basis(Vector3.UP, side * 0.4), 8)
		"ball":
			KitShapes.pad(kit, "suede", Vector3(0, 0.12, 0), Vector3(0.24, 0.24, 0.24), Color(0.78, 0.34, 0.10), 1.0, Basis.IDENTITY, 22)
			for axis: Array in [[Vector3.RIGHT, Vector3.UP], [Vector3.BACK, Vector3.UP], [Vector3.RIGHT, Vector3.BACK]]:
				KitShapes.tube(kit, "car_dark", CarInside._ring(Vector3(0, 0.12, 0), 0.1195, axis[0], axis[1], 28), 0.0026, Color.WHITE, 4, true)
		"extinguisher":
			kit.bar("painted_metal", Vector3(0, 0.055, -0.15), Vector3(0, 0.055, 0.09), 0.054, 0.054, 20, Color(0.78, 0.04, 0.03))
			kit.bar("painted_metal", Vector3(0, 0.055, 0.09), Vector3(0, 0.055, 0.125), 0.054, 0.022, 20, Color(0.78, 0.04, 0.03), false)
			kit.bar("car_dark", Vector3(0, 0.055, 0.12), Vector3(0, 0.055, 0.165), 0.019, 0.016, 12)
			KitShapes.tube(kit, "car_dark", PackedVector3Array([Vector3(0, 0.06, 0.15), Vector3(0.05, 0.085, 0.13), Vector3(0.065, 0.075, 0.03), Vector3(0.060, 0.06, -0.06)]), 0.008, Color.WHITE, 7)
			kit.bar("plain", Vector3(0, 0.055, -0.08), Vector3(0, 0.055, 0.04), 0.0548, 0.0548, 20, Color(0.92, 0.92, 0.90), false)
		"crate":
			for side: float in [1.0, -1.0]:
				for i in 3:
					kit.box("wood", Vector3(side * 0.14, 0.035 + i * 0.065, 0), Vector3(0.014, 0.052, 0.34), Color(0.72, 0.54, 0.34))
					kit.box("wood", Vector3(0, 0.035 + i * 0.065, side * 0.17), Vector3(0.28, 0.052, 0.014), Color(0.72, 0.54, 0.34))
			for i in 12: # Oranges.
				KitShapes.pad(kit, "suede", Vector3(-0.095 + (i % 4) * 0.063, 0.15 + 0.012 * ((i * 7) % 3), -0.10 + (i / 4) * 0.10), Vector3(0.07, 0.068, 0.07), Color(0.95, 0.48, 0.06), 1.0, Basis.IDENTITY, 10)
		"helmet":
			KitShapes.pad(kit, "car_paint", Vector3(0, 0.125, 0), Vector3(0.28, 0.25, 0.235), tint.lightened(0.1), 0.95, Basis.IDENTITY, 22)
			KitShapes.pad(kit, "car_glass", Vector3(-0.045, 0.135, 0), Vector3(0.20, 0.085, 0.215), Color.WHITE, 0.8, Basis.IDENTITY, 18)
			KitShapes.pad(kit, "car_dark", Vector3(0, 0.02, 0), Vector3(0.22, 0.04, 0.19), Color.WHITE, 0.6, Basis.IDENTITY, 14)
			kit.box("car_stripe", Vector3(0.01, 0.2485, 0), Vector3(0.12, 0.004, 0.035))
