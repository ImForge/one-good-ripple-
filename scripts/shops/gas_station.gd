class_name GasStation
extends Node3D
## Two islands of pumps under a bright roof, a small shop, and a big sign with the
## price. The middle of the lot is at (0, 0, 0) and +Z points to the street.

const PRICE := 3.49            ## Dollars for a gallon.
const NAME := "RIPPLE GAS"
const BLUE := Color(0.05, 0.28, 0.46)
const ROOF := 4.7

var width := 26.0
var depth := 18.0
var pumps: Array[GasPump] = []


func setup(place: Dictionary) -> void:
	width = place.width
	depth = place.depth
	position = Vector3(place.x, CityBuilder.CURB_HEIGHT, place.z)
	rotation.y = place.angle
	_build(place.curbs)


func _build(curbs: Array) -> void:
	var kit := MeshKit.new()
	var front := depth / 2.0
	kit.collide = true
	kit.quad("lot", Vector3(0, 0.012, 0), Vector3.RIGHT * width / 2.0, Vector3.FORWARD * depth / 2.0, Color(0.95, 0.95, 0.95))
	# The two driveways: concrete across the sidewalk, and a slope down to the road.
	for i in 2:
		var x := (i * 2 - 1) * width * 0.3
		var long: float = curbs[i]
		kit.quad("lot", Vector3(x, 0.014, front + (long - 0.9) / 2.0), Vector3.RIGHT * 3.2, Vector3.FORWARD * (long - 0.9) / 2.0, Color(0.88, 0.88, 0.87))
		var edge := front + long
		var top := Vector3(x, 0.014, edge - 0.9)
		var low := Vector3(x, -CityBuilder.CURB_HEIGHT + 0.012, edge + 0.75)
		kit.corners("lot", low + Vector3.LEFT * 3.2, top + Vector3.LEFT * 3.2, top + Vector3.RIGHT * 3.2, low + Vector3.RIGHT * 3.2, Color(0.80, 0.80, 0.79))
	kit.collide = false
	for i in 2: # Arrows: in on one side and out on the other.
		var way := 1.0 if i else -1.0
		var x := (i * 2 - 1) * width * 0.3
		kit.quad("road_paint", Vector3(x, 0.022, front - 1.2), Vector3.RIGHT * 0.09, Vector3.FORWARD * 0.8)
		var tip := Vector3(x, 0.022, front - 1.2 + way * 1.3)
		kit.corners("road_paint", tip + Vector3(-0.4, 0, -way * 0.6), tip, tip, tip + Vector3(0.4, 0, -way * 0.6))
		kit.corners("road_paint", tip + Vector3(0.4, 0, -way * 0.6), tip, tip, tip + Vector3(-0.4, 0, -way * 0.6))
	kit.collide = true

	# The islands with their pumps.
	var island_z := front - 7.2
	var half := 5.0
	for x: float in [-half, half]:
		kit.block("stone", Vector3(x, 0.0, island_z), Vector3(3.4, 0.16, 1.1), Color(0.90, 0.89, 0.86))
		kit.collide = false
		for side: float in [-1.0, 1.0]:
			kit.box("amber_glow", Vector3(x + side * 1.705, 0.09, island_z), Vector3(0.01, 0.05, 0.9))
			kit.bar("painted_metal", Vector3(x + side * 1.5, 0.16, island_z), Vector3(x + side * 1.5, 0.95, island_z), 0.055, 0.055, 10, Color(0.92, 0.72, 0.08))
		kit.collide = true
		kit.block("painted_metal", Vector3(x, 0.16, island_z), Vector3(0.36, ROOF - 0.16, 0.36), Color(0.88, 0.89, 0.90))
		for side: float in [-1.0, 1.0]:
			var pump := GasPump.new()
			pump.position = Vector3(x + side * 0.85, 0.16, island_z)
			add_child(pump)
			pumps.append(pump)
		# A bin and a bucket with a window wiper.
		kit.bar("painted_metal", Vector3(x + 0.0, 0.16, island_z + 0.42), Vector3(x, 0.62, island_z + 0.42), 0.12, 0.14, 12, BLUE)

	# The roof, with a lit edge and lamps.
	var wide := half * 2.0 + 6.4
	kit.box("painted_metal", Vector3(0, ROOF + 0.35, island_z), Vector3(wide, 0.70, 8.4), Color(0.93, 0.94, 0.95))
	kit.collide = false
	for side: float in [-1.0, 1.0]:
		kit.box("painted_metal", Vector3(0, ROOF + 0.35, island_z + side * 4.21), Vector3(wide + 0.02, 0.34, 0.03), BLUE)
		kit.box("strobe", Vector3(0, ROOF + 0.10, island_z + side * 4.21), Vector3(wide + 0.02, 0.05, 0.035))
		kit.box("painted_metal", Vector3(side * (wide / 2.0 + 0.01), ROOF + 0.35, island_z), Vector3(0.03, 0.34, 8.4), BLUE)
		_write(NAME, Vector3(0, ROOF + 0.35, island_z + side * 4.235), 0.0 if side > 0.0 else PI, 0.0036)
	for x: float in [-half - 1.6, -half + 1.6, half - 1.6, half + 1.6]:
		for z: float in [-2.3, 2.3]:
			kit.box("strobe", Vector3(x, ROOF - 0.01, island_z + z), Vector3(0.7, 0.03, 0.35))
	for x: float in [-half, half]:
		var light := SpotLight3D.new()
		light.position = Vector3(x, ROOF - 0.1, island_z)
		light.rotation.x = -PI / 2.0
		light.spot_range = 9.0
		light.spot_angle = 65.0
		light.light_energy = 3.0
		light.light_color = Color(0.93, 0.97, 1.0)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 60.0
		light.light_cull_mask = 1
		add_child(light)

	# The sign you can see from down the street.
	kit.collide = true
	var pole := Vector3(0.0, 0.0, front - 0.7)
	kit.block("painted_metal", pole, Vector3(0.22, 5.6, 0.22), Color(0.85, 0.86, 0.87))
	kit.box("painted_metal", pole + Vector3.UP * 5.0, Vector3(0.22, 2.0, 2.5), BLUE)
	kit.collide = false
	for side: float in [-1.0, 1.0]:
		kit.box("plain", pole + Vector3(side * 0.112, 4.55, 0), Vector3(0.01, 0.86, 2.2), Color(0.05, 0.05, 0.06))
		_write(NAME, pole + Vector3(side * 0.12, 5.45, 0), side * PI / 2.0, 0.0028)
		_write("$%.2f" % PRICE, pole + Vector3(side * 0.125, 4.55, 0), side * PI / 2.0, 0.0060, Color(1.0, 0.55, 0.15))

	# The shop at the back, with its own walls and roof, and a machine for air.
	var shop := ShopRoom.new()
	shop.name = "MiniMart%d" % roundi(position.x)
	shop.setup("gas", Vector3(8.4, 3.1, 5.2))
	shop.position = Vector3(-width / 2.0 + 5.4, 0.012, -front + 5.7)
	add_child(shop)
	kit.collide = true
	var brick := Color(0.86, 0.84, 0.80)
	var middle := shop.position + Vector3(0, 0, -2.6)
	for side: float in [-1.0, 1.0]:
		kit.block("stone", middle + Vector3(side * 4.29, 0, 0), Vector3(0.18, 3.1, 5.2), brick)
	kit.block("stone", middle + Vector3(0, 0, -2.69), Vector3(8.76, 3.1, 0.18), brick)
	kit.block("roof", middle + Vector3(0, 3.1, 0), Vector3(8.9, 0.22, 5.6))
	kit.collide = false
	kit.box("painted_metal", middle + Vector3(0, 3.24, 2.9), Vector3(8.95, 0.32, 0.10), BLUE)
	kit.collide = true
	kit.block("painted_metal", Vector3(width / 2.0 - 1.0, 0, -front + 1.2), Vector3(0.6, 1.4, 0.45), Color(0.75, 0.12, 0.10))
	kit.block("painted_metal", Vector3(width / 2.0 - 2.6, 0, -front + 1.0), Vector3(1.5, 1.7, 0.9), Color(0.90, 0.91, 0.93))
	_write("ICE", Vector3(width / 2.0 - 2.6, 1.25, -front + 1.46), 0.0, 0.005, Color(0.15, 0.45, 0.75))
	_write("AIR", Vector3(width / 2.0 - 1.0, 1.05, -front + 1.44), 0.0, 0.0028)
	add_child(kit.make_node("Station"))
	add_child(kit.make_body("StationBody"))


func _write(text: String, where: Vector3, facing: float, scale_up: float, color := Color(0.97, 0.97, 0.97)) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 110
	label.outline_size = 0
	label.pixel_size = scale_up
	label.modulate = color
	label.double_sided = false
	label.position = where
	label.rotation.y = facing
	label.visibility_range_end = 130.0
	add_child(label)
