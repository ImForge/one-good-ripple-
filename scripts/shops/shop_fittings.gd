class_name ShopFittings
## Draws shelves, counters, a cash register and every product.


## One product, standing on y = 0. Its label side is +Z.
static func draw_item(kit: MeshKit, item: String, at: Transform3D) -> void:
	var goods: Dictionary = Goods.ALL[item]
	var color: Color = goods.color
	var before := kit.place
	kit.place = before * at
	match goods.look:
		"cup":
			kit.bar("plain", Vector3.ZERO, Vector3(0, 0.10, 0), 0.028, 0.038, 12, color)
			kit.bar("plain", Vector3(0, 0.10, 0), Vector3(0, 0.115, 0), 0.041, 0.038, 12, Color(0.10, 0.09, 0.09))
			kit.bar("cloth", Vector3(0, 0.035, 0), Vector3(0, 0.075, 0), 0.034, 0.038, 12, Color(0.55, 0.40, 0.26), false)
		"bottle":
			kit.bar("plain", Vector3.ZERO, Vector3(0, 0.15, 0), 0.034, 0.034, 12, color)
			kit.bar("plain", Vector3(0, 0.15, 0), Vector3(0, 0.19, 0), 0.034, 0.014, 12, color, false)
			kit.bar("plain", Vector3(0, 0.19, 0), Vector3(0, 0.215, 0), 0.016, 0.016, 10, Color(0.92, 0.92, 0.92))
			kit.bar("plain", Vector3(0, 0.05, 0), Vector3(0, 0.11, 0), 0.035, 0.035, 12, color.lightened(0.6), false)
		"can":
			kit.bar("painted_metal", Vector3.ZERO, Vector3(0, 0.115, 0), 0.032, 0.032, 14, color)
			kit.bar("car_chrome", Vector3(0, 0.115, 0), Vector3(0, 0.121, 0), 0.029, 0.027, 14)
		"fruit":
			kit.bar("plain", Vector3(0, 0.0, 0), Vector3(0, 0.022, 0), 0.020, 0.036, 10, color, false)
			kit.bar("plain", Vector3(0, 0.022, 0), Vector3(0, 0.052, 0), 0.036, 0.034, 10, color, false)
			kit.bar("plain", Vector3(0, 0.052, 0), Vector3(0, 0.070, 0), 0.034, 0.010, 10, color)
			kit.bar("wood", Vector3(0, 0.066, 0), Vector3(0.006, 0.085, 0), 0.003, 0.002, 4, Color(0.4, 0.3, 0.2))
		"pack":
			kit.box("plain", Vector3(0, 0.085, 0), Vector3(0.13, 0.16, 0.05), color, Basis(Vector3.RIGHT, -0.1))
			kit.box("plain", Vector3(0, 0.085, 0.027), Vector3(0.09, 0.06, 0.004), color.lightened(0.55), Basis(Vector3.RIGHT, -0.1))
		"ring":
			for i in 10:
				var a := Vector3(cos(TAU * i / 10.0), 0, sin(TAU * i / 10.0)) * 0.032
				var b := Vector3(cos(TAU * (i + 1) / 10.0), 0, sin(TAU * (i + 1) / 10.0)) * 0.032
				kit.bar("plain", a + Vector3.UP * 0.018, b + Vector3.UP * 0.018, 0.018, 0.018, 7, color, false)
		"muffin":
			kit.bar("cloth", Vector3.ZERO, Vector3(0, 0.045, 0), 0.026, 0.036, 12, Color(0.90, 0.86, 0.78))
			kit.bar("cloth", Vector3(0, 0.045, 0), Vector3(0, 0.080, 0), 0.044, 0.016, 12, color)
		"slice":
			kit.corners("plain", Vector3(-0.09, 0.014, -0.10), Vector3(0.0, 0.014, 0.11), Vector3(0.0, 0.014, 0.11), Vector3(0.09, 0.014, -0.10), color)
			kit.corners("plain", Vector3(0.09, 0.014, -0.10), Vector3(0.0, 0.014, 0.11), Vector3(0.0, 0.014, 0.11), Vector3(-0.09, 0.014, -0.10), color)
			kit.bar("plain", Vector3(-0.095, 0.015, -0.10), Vector3(0.095, 0.015, -0.10), 0.016, 0.016, 7, Color(0.72, 0.48, 0.24))
			for spot: Vector3 in [Vector3(-0.03, 0.016, -0.05), Vector3(0.035, 0.016, -0.04), Vector3(0.0, 0.016, 0.03)]:
				kit.bar("plain", spot, spot + Vector3.UP * 0.004, 0.018, 0.018, 9, Color(0.66, 0.12, 0.08))
		"flat_box":
			kit.box("plain", Vector3(0, 0.022, 0), Vector3(0.34, 0.044, 0.34), color)
			kit.box("plain", Vector3(0, 0.045, 0), Vector3(0.18, 0.003, 0.18), Color(0.70, 0.12, 0.10))
		"bar":
			kit.box("plain", Vector3(0, 0.012, 0), Vector3(0.16, 0.024, 0.09), color)
			kit.box("plain", Vector3(0, 0.025, 0), Vector3(0.10, 0.003, 0.04), color.lightened(0.5))
		"flower", "bouquet":
			var count := 1 if goods.look == "flower" else 9
			for i in count:
				var lean := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.0 if count == 1 else 0.035 + 0.004 * i)
				var top := Vector3(0, 0.34 + 0.012 * (i % 3), 0) + lean * 1.6
				kit.bar("plain", Vector3.ZERO + lean * 0.2, top, 0.004, 0.003, 4, Color(0.20, 0.42, 0.18), false)
				var tint := color if i % 3 else color.lightened(0.45)
				kit.bar("cloth", top, top + Vector3.UP * 0.022, 0.010, 0.026, 8, tint, false)
				kit.bar("cloth", top + Vector3.UP * 0.022, top + Vector3.UP * 0.034, 0.026, 0.008, 8, tint)
			if count > 1:
				kit.bar("cloth", Vector3(0, 0.0, 0), Vector3(0, 0.24, 0), 0.022, 0.085, 10, Color(0.88, 0.84, 0.76), false)
		"plant":
			kit.bar("plain", Vector3.ZERO, Vector3(0, 0.07, 0), 0.032, 0.045, 12, Color(0.70, 0.40, 0.28))
			for i in 9:
				var out := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.045 - i * 0.004)
				kit.bar("plain", Vector3(0, 0.07, 0), Vector3(0, 0.10 + i * 0.004, 0) + out, 0.012, 0.003, 5, color.lightened(0.02 * i))
		"book":
			kit.box("plain", Vector3(0, 0.105, 0), Vector3(0.14, 0.21, 0.032), color)
			kit.box("plain", Vector3(0.003, 0.105, 0), Vector3(0.138, 0.202, 0.024), Color(0.90, 0.87, 0.80))
			kit.box("plain", Vector3(0, 0.15, 0.017), Vector3(0.10, 0.05, 0.002), color.lightened(0.65))
			kit.box("plain", Vector3(0, 0.05, 0.017), Vector3(0.06, 0.012, 0.002), color.lightened(0.5))
		"glasses":
			for x: float in [-0.035, 0.035]:
				kit.bar("car_glass", Vector3(x, 0.035, 0.0), Vector3(x, 0.035, 0.004), 0.028, 0.028, 14)
				kit.bar("plain", Vector3(x * 1.8, 0.042, 0), Vector3(x * 1.9, 0.040, -0.11), 0.003, 0.003, 4, color)
			kit.bar("plain", Vector3(-0.01, 0.042, 0.002), Vector3(0.01, 0.042, 0.002), 0.003, 0.003, 4, color)
		"cloth":
			for i in 3:
				kit.box("cloth", Vector3(0, 0.018 + i * 0.034, 0), Vector3(0.24, 0.030, 0.20), color.lightened(0.04 * i))
		"bag":
			kit.box("cloth", Vector3(0, 0.19, 0), Vector3(0.28, 0.36, 0.13), color)
			kit.box("cloth", Vector3(0, 0.13, 0.08), Vector3(0.20, 0.18, 0.05), color.darkened(0.2))
			kit.bar("cloth", Vector3(-0.05, 0.37, -0.03), Vector3(0.05, 0.37, -0.03), 0.012, 0.012, 6, color.darkened(0.4))
		"suitcase":
			kit.place = kit.place * Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * 0.62), Vector3(0, 0.30, 0))
			Suitcase.draw(kit, color)
		"gas_can":
			kit.box("plain", Vector3(0, 0.14, 0), Vector3(0.26, 0.28, 0.16), color)
			kit.bar("plain", Vector3(-0.08, 0.32, 0), Vector3(0.05, 0.32, 0), 0.014, 0.014, 7, color)
			for x: float in [-0.08, 0.05]:
				kit.bar("plain", Vector3(x, 0.27, 0), Vector3(x, 0.32, 0), 0.014, 0.014, 7, color)
			kit.bar("plain", Vector3(0.09, 0.27, 0), Vector3(0.19, 0.38, 0), 0.020, 0.012, 9, Color(0.90, 0.75, 0.12))
		"umbrella":
			kit.bar("cloth", Vector3(0, 0.10, 0), Vector3(0, 0.62, 0), 0.012, 0.034, 9, color)
			kit.bar("car_chrome", Vector3(0, 0.0, 0), Vector3(0, 0.10, 0), 0.004, 0.006, 6)
			kit.bar("wood", Vector3(0, 0.62, 0), Vector3(0, 0.76, 0), 0.012, 0.014, 8, Color(0.5, 0.35, 0.22))
		"record":
			kit.box("plain", Vector3(0, 0.155, 0), Vector3(0.31, 0.31, 0.008), color, Basis(Vector3.RIGHT, -0.12))
			kit.bar("plain", Vector3(0, 0.155, 0.005), Vector3(0, 0.155, 0.007), 0.09, 0.09, 20, color.lightened(0.6))
		"coin":
			kit.bar("metal", Vector3(0, 0.0, 0), Vector3(0, 0.008, 0), 0.030, 0.030, 18, color)
			kit.bar("metal", Vector3(0, 0.008, 0), Vector3(0, 0.010, 0), 0.022, 0.022, 18, color.darkened(0.25))
		"cigarettes":
			kit.box("plain", Vector3(0, 0.044, 0), Vector3(0.056, 0.088, 0.023), Color(0.95, 0.94, 0.91))
			kit.box("plain", Vector3(0, 0.072, 0), Vector3(0.0565, 0.034, 0.0235), color)
			kit.corners("plain", Vector3(-0.028, 0.056, 0.0122), Vector3(0, 0.040, 0.0122), Vector3(0, 0.040, 0.0122), Vector3(0.028, 0.056, 0.0122), color)
			kit.box("car_chrome", Vector3(0, 0.048, 0.0118), Vector3(0.016, 0.010, 0.001))
		"cigarette":
			kit.bar("plain", Vector3(0, 0, 0), Vector3(0, 0.024, 0), 0.0042, 0.0042, 8, Color(0.80, 0.52, 0.25))
			kit.bar("plain", Vector3(0, 0.024, 0), Vector3(0, 0.080, 0), 0.0040, 0.0040, 8, color)
		"cigar":
			kit.bar("plain", Vector3(0, 0, 0), Vector3(0, 0.012, 0), 0.005, 0.009, 10, color)
			kit.bar("plain", Vector3(0, 0.012, 0), Vector3(0, 0.135, 0), 0.009, 0.009, 10, color)
			kit.bar("plain", Vector3(0, 0.030, 0), Vector3(0, 0.046, 0), 0.0096, 0.0096, 10, Color(0.80, 0.62, 0.20), false)
		"lighter":
			kit.box("plain", Vector3(0, 0.030, 0), Vector3(0.025, 0.060, 0.013), color)
			kit.box("car_chrome", Vector3(0, 0.067, 0), Vector3(0.024, 0.014, 0.0125))
			kit.bar("car_dark", Vector3(0.004, 0.076, -0.005), Vector3(0.004, 0.076, 0.005), 0.0055, 0.0055, 10)
			kit.box("plain", Vector3(-0.008, 0.073, 0), Vector3(0.009, 0.006, 0.011), Color(0.8, 0.1, 0.1))
		"card":
			kit.box("plain", Vector3(0, 0.055, 0), Vector3(0.075, 0.11, 0.002), color)
			kit.box("car_chrome", Vector3(0, 0.035, 0.0015), Vector3(0.060, 0.045, 0.001))
			for i in 3:
				kit.bar("plain", Vector3(-0.022 + i * 0.022, 0.085, 0.001), Vector3(-0.022 + i * 0.022, 0.085, 0.0022), 0.009, 0.009, 10, Color(0.75, 0.10, 0.20))
		"jar":
			kit.bar("plain", Vector3.ZERO, Vector3(0, 0.055, 0), 0.030, 0.032, 14, color)
			kit.bar("plain", Vector3(0, 0.055, 0), Vector3(0, 0.064, 0), 0.032, 0.024, 14, color.lightened(0.5), false)
			kit.bar("car_chrome", Vector3(0, 0.064, 0), Vector3(0, 0.080, 0), 0.027, 0.027, 14)
			for i in 9: # Glitter behind the glass.
				var way := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.0318
				kit.box("strobe", way + Vector3.UP * (0.010 + (i * 7 % 9) * 0.0045), Vector3.ONE * 0.0032)
		_:
			kit.box("plain", Vector3(0, 0.06, 0), Vector3(0.15, 0.12, 0.09), color)
			kit.box("plain", Vector3(0, 0.07, 0.046), Vector3(0.09, 0.05, 0.003), color.inverted().lerp(color, 0.5))
	kit.place = before


static func make_item(item: String) -> MeshInstance3D:
	var kit := MeshKit.new()
	draw_item(kit, item, Transform3D.IDENTITY)
	var node := kit.make_node(item.to_pascal_case())
	node.layers = 1 | EnterableBuilding.INDOOR_LAYER
	return node


## How wide a product is, so shelves can be filled neatly.
static func get_width(item: String) -> float:
	match Goods.ALL[item].look:
		"flat_box", "record", "bag", "gas_can", "suitcase": return 0.38
		"cloth": return 0.28
		"bouquet": return 0.24
		"cup", "bottle", "can", "fruit", "ring", "muffin", "coin", "cigarettes", "lighter", "cigar", "cigarette", "jar", "card": return 0.105
	return 0.19


## A shelf unit against a wall. Its back is at z = 0 and it faces +Z.
static func draw_shelf(kit: MeshKit, width: float, height: float, levels: int, wood: Color) -> void:
	kit.block("wood", Vector3(0, 0, 0.02), Vector3(width, height, 0.03), wood.darkened(0.25))
	for x: float in [-1.0, 1.0]:
		kit.block("wood", Vector3(x * (width / 2.0 - 0.02), 0, 0.20), Vector3(0.04, height, 0.40), wood)
	for i in levels + 1:
		kit.box("wood", Vector3(0, get_shelf_y(i, levels, height) - 0.015, 0.20), Vector3(width - 0.06, 0.03, 0.38), wood)
	kit.collide = false
	for i in levels: # Price rails.
		kit.box("plain", Vector3(0, get_shelf_y(i, levels, height) - 0.015, 0.395), Vector3(width - 0.06, 0.035, 0.006), Color(0.93, 0.92, 0.88))
	kit.collide = true


static func get_shelf_y(level: int, levels: int, height: float) -> float:
	return lerpf(0.16, height - 0.02, float(level) / levels)


## A counter with a cash register. Customers stand at +Z.
static func draw_counter(kit: MeshKit, width: float, color: Color) -> void:
	kit.block("wood", Vector3(0, 0, 0), Vector3(width, 0.98, 0.55), color)
	kit.block("stone", Vector3(0, 0.98, 0.02), Vector3(width + 0.08, 0.05, 0.66), Color(0.85, 0.84, 0.81))
	kit.collide = false
	for i in maxi(2, floori(width / 0.5)):
		var x := (i + 0.5) / maxi(2, floori(width / 0.5)) * width - width / 2.0
		kit.box("wood", Vector3(x, 0.50, 0.28), Vector3(0.40, 0.76, 0.012), color.lightened(0.12))
	# The register: a drawer, keys, a screen for each side and a card reader.
	var dark := Color(0.09, 0.09, 0.10)
	kit.box("plain", Vector3(-0.35, 1.08, -0.04), Vector3(0.38, 0.10, 0.36), dark)
	kit.box("plain", Vector3(-0.35, 1.17, -0.08), Vector3(0.34, 0.08, 0.26), dark.lightened(0.1), Basis(Vector3.RIGHT, 0.25))
	for i in 12:
		kit.box("plain", Vector3(-0.43 + (i % 4) * 0.05, 1.215 + (i / 4) * 0.010, -0.14 + (i / 4) * 0.045), Vector3(0.034, 0.014, 0.030), Color(0.85, 0.84, 0.80), Basis(Vector3.RIGHT, 0.25))
	kit.bar("plain", Vector3(-0.35, 1.18, 0.05), Vector3(-0.35, 1.36, 0.05), 0.014, 0.014, 6, dark)
	kit.box("plain", Vector3(-0.35, 1.40, 0.05), Vector3(0.24, 0.13, 0.03), dark)
	kit.box("screen", Vector3(-0.35, 1.40, 0.068), Vector3(0.20, 0.09, 0.004), Color(0.25, 0.55, 0.45))
	kit.box("plain", Vector3(0.05, 1.055, 0.16), Vector3(0.08, 0.03, 0.14), dark, Basis(Vector3.RIGHT, 0.3))
	kit.box("screen", Vector3(0.05, 1.075, 0.13), Vector3(0.06, 0.004, 0.05), Color(0.4, 0.6, 0.7), Basis(Vector3.RIGHT, 0.3))
	# A tip jar and a bell.
	kit.bar("mirror", Vector3(0.28, 1.03, 0.10), Vector3(0.28, 1.17, 0.10), 0.045, 0.050, 12, Color.WHITE, false)
	kit.box("plain", Vector3(0.28, 1.07, 0.10), Vector3(0.05, 0.07, 0.03), Color(0.42, 0.56, 0.38), Basis(Vector3.UP, 0.4))
	kit.bar("metal", Vector3(0.45, 1.03, 0.16), Vector3(0.45, 1.06, 0.16), 0.045, 0.020, 14, Color(0.85, 0.70, 0.35))
	kit.collide = true


## A tall fridge with a glass front, full of light. Its back is at z = 0.
static func draw_cooler(kit: MeshKit, width: float) -> void:
	kit.block("painted_metal", Vector3(0, 0, 0.02), Vector3(width, 2.0, 0.04), Color(0.88, 0.90, 0.92))
	for x: float in [-1.0, 1.0]:
		kit.block("painted_metal", Vector3(x * (width / 2.0 - 0.03), 0, 0.30), Vector3(0.06, 2.0, 0.60), Color(0.16, 0.17, 0.19))
	kit.block("painted_metal", Vector3(0, 0, 0.30), Vector3(width, 0.20, 0.60), Color(0.16, 0.17, 0.19))
	kit.block("painted_metal", Vector3(0, 1.84, 0.30), Vector3(width, 0.22, 0.62), Color(0.16, 0.17, 0.19))
	kit.collide = false
	kit.box("strobe", Vector3(0, 1.82, 0.52), Vector3(width - 0.16, 0.02, 0.03))
	for i in 4:
		kit.box("car_chrome", Vector3(0, 0.22 + i * 0.40, 0.28), Vector3(width - 0.12, 0.012, 0.46))
	kit.box("car_chrome", Vector3(width / 2.0 - 0.10, 1.0, 0.63), Vector3(0.025, 0.5, 0.03))
	kit.collide = true
