class_name Furniture
extends Object
## The shapes of everything in an apartment. Each piece has the middle of its back
## at the origin, stands on y = 0, and faces +Z.

const FABRICS: Array[Color] = [
	Color(0.32, 0.38, 0.45), Color(0.52, 0.30, 0.22), Color(0.36, 0.42, 0.32),
	Color(0.62, 0.55, 0.45), Color(0.50, 0.38, 0.52), Color(0.70, 0.56, 0.28),
]
const WHITE := Color(0.92, 0.92, 0.90)
const DARK := Color(0.10, 0.10, 0.11)


static func _fabric(rng: RandomNumberGenerator) -> Color:
	return FABRICS[rng.randi() % FABRICS.size()]


static func sofa(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	var cloth := _fabric(rng)
	kit.block("cloth", Vector3(0, 0.10, 0.45), Vector3(2.0, 0.22, 0.85), cloth.darkened(0.2))
	kit.box("cloth", Vector3(0, 0.55, 0.14), Vector3(2.0, 0.62, 0.22), cloth, Basis(Vector3.RIGHT, -0.10))
	for x: float in [-0.92, 0.92]:
		kit.block("cloth", Vector3(x, 0.10, 0.45), Vector3(0.20, 0.50, 0.85), cloth)
	kit.collide = false
	for x: float in [-0.41, 0.41]:
		kit.box("cloth", Vector3(x, 0.39, 0.53), Vector3(0.80, 0.15, 0.68), cloth.lightened(0.06))
		kit.box("cloth", Vector3(x, 0.62, 0.30), Vector3(0.76, 0.38, 0.15), cloth.lightened(0.04), Basis(Vector3.RIGHT, -0.18))
	kit.box("cloth", Vector3(-0.68, 0.60, 0.44), Vector3(0.38, 0.36, 0.12), _fabric(rng).lightened(0.2), Basis.from_euler(Vector3(-0.35, 0.3, 0.1)))
	for x: float in [-0.9, 0.9]:
		for z: float in [0.12, 0.80]:
			kit.block("wood", Vector3(x, 0, z), Vector3(0.06, 0.10, 0.06), Color(0.4, 0.35, 0.3))
	kit.collide = true


static func coffee_table(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.box("wood", Vector3(0, 0.38, 0), Vector3(1.0, 0.05, 0.5))
	kit.collide = false
	for x: float in [-0.44, 0.44]:
		for z: float in [-0.20, 0.20]:
			kit.block("wood", Vector3(x, 0, z), Vector3(0.05, 0.36, 0.05))
	kit.block("plain", Vector3(-0.22, 0.405, 0.02), Vector3(0.26, 0.03, 0.19), _fabric(rng))
	kit.block("plain", Vector3(-0.20, 0.435, 0.02), Vector3(0.22, 0.025, 0.16), _fabric(rng))
	kit.bar("plain", Vector3(0.26, 0.405, 0.06), Vector3(0.26, 0.50, 0.06), 0.035, 0.042, 10, WHITE)
	kit.collide = true


static func rug(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.collide = false
	var cloth := _fabric(rng)
	kit.box("cloth", Vector3(0, 0.008, 0), Vector3(2.3, 0.012, 1.7), cloth)
	kit.box("cloth", Vector3(0, 0.012, 0), Vector3(2.0, 0.012, 1.4), cloth.lightened(0.35))
	kit.box("cloth", Vector3(0, 0.016, 0), Vector3(1.8, 0.012, 1.2), cloth)
	kit.collide = true


static func television(kit: MeshKit) -> void:
	kit.block("wood", Vector3(0, 0.08, 0.20), Vector3(1.05, 0.40, 0.36))
	kit.collide = false
	kit.box("plain", Vector3(0, 0.82, 0.18), Vector3(0.98, 0.58, 0.04), DARK)
	kit.box("car_glass", Vector3(0, 0.82, 0.202), Vector3(0.94, 0.54, 0.004))
	kit.block("plain", Vector3(0, 0.48, 0.18), Vector3(0.30, 0.06, 0.18), DARK)
	kit.collide = true


## For where there is no room for a cupboard below it.
static func wall_television(kit: MeshKit) -> void:
	kit.collide = false
	kit.box("plain", Vector3(0, 1.38, 0.03), Vector3(1.10, 0.64, 0.04), DARK)
	kit.box("car_glass", Vector3(0, 1.38, 0.052), Vector3(1.06, 0.60, 0.004))
	kit.collide = true


static func bookshelf(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	for x: float in [-0.46, 0.46]:
		kit.block("wood", Vector3(x, 0, 0.15), Vector3(0.03, 1.9, 0.30))
	kit.block("wood", Vector3(0, 0, 0.012), Vector3(0.92, 1.9, 0.02), Color(0.7, 0.7, 0.7))
	for i in 6:
		var y := 0.05 + i * 0.365
		kit.box("wood", Vector3(0, y, 0.15), Vector3(0.90, 0.025, 0.29))
		if i == 5:
			break
		kit.collide = false
		var x := -0.42
		while x < 0.34:
			var thick := rng.randf_range(0.022, 0.05)
			var tall := rng.randf_range(0.19, 0.30)
			if rng.randf() < 0.88:
				var hue := Color.from_hsv(rng.randf(), rng.randf_range(0.2, 0.65), rng.randf_range(0.25, 0.75))
				kit.block("plain", Vector3(x + thick / 2.0, y + 0.013, 0.14), Vector3(thick - 0.003, tall, 0.19), hue)
			x += thick
		kit.collide = true


static func plant(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.bar("plain", Vector3.ZERO, Vector3(0, 0.32, 0), 0.13, 0.18, 12, Color(0.66, 0.36, 0.24))
	kit.collide = false
	for i in 16:
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		var lean := rng.randf_range(0.15, 0.9)
		var tip := turn * Vector3(sin(lean), cos(lean), 0) * rng.randf_range(0.45, 0.85)
		var side := turn * Vector3(0, 0, 0.05)
		var middle := tip * 0.55 + Vector3.UP * 0.36
		var green := Color(0.16, 0.34, 0.13).lightened(rng.randf() * 0.15)
		kit.corners("plain", Vector3(0, 0.30, 0), middle + side, tip + Vector3.UP * 0.30, middle - side, green)
	kit.collide = true


static func kitchen(kit: MeshKit, length: float) -> void:
	if length < 0.7:
		return
	var cupboard := Color(0.80, 0.83, 0.80)
	kit.block("plain", Vector3(0, 0.08, 0.29), Vector3(length, 0.80, 0.58), cupboard)
	kit.box("dry_stone", Vector3(0, 0.90, 0.31), Vector3(length, 0.04, 0.64), Color(0.35, 0.35, 0.36))
	kit.box("plain", Vector3(0, 1.75, 0.17), Vector3(length, 0.65, 0.34), cupboard)
	kit.collide = false
	kit.box("tile", Vector3(0, 1.17, 0.008), Vector3(length, 0.50, 0.012), Color(0.95, 0.95, 0.95))
	# Cupboard doors, with a stove in place of the first one.
	var doors := maxi(1, floori(length / 0.6))
	var wide := length / doors
	for i in doors:
		var x := -length / 2.0 + wide * (i + 0.5)
		kit.box("plain", Vector3(x, 1.75, 0.345), Vector3(wide - 0.03, 0.60, 0.015), cupboard.lightened(0.15))
		kit.box("metal", Vector3(x + wide * 0.36, 1.53, 0.365), Vector3(0.015, 0.10, 0.02), Color(0.7, 0.7, 0.7))
		if i == 0:
			kit.box("metal", Vector3(x, 0.50, 0.595), Vector3(wide - 0.03, 0.72, 0.03), Color(0.6, 0.6, 0.62))
			kit.box("car_glass", Vector3(x, 0.46, 0.612), Vector3(wide - 0.16, 0.34, 0.01))
			kit.box("metal", Vector3(x, 0.70, 0.64), Vector3(wide - 0.12, 0.025, 0.025), Color(0.8, 0.8, 0.8))
			for dx: float in [-0.13, 0.13]:
				for z: float in [0.18, 0.44]:
					kit.bar("plain", Vector3(x + dx, 0.92, z), Vector3(x + dx, 0.935, z), 0.085, 0.085, 12, DARK)
		else:
			kit.box("plain", Vector3(x, 0.48, 0.585), Vector3(wide - 0.03, 0.74, 0.015), cupboard.lightened(0.15))
			kit.box("metal", Vector3(x + wide * 0.36, 0.76, 0.605), Vector3(0.015, 0.10, 0.02), Color(0.7, 0.7, 0.7))
	if doors > 1:
		var x := length / 2.0 - wide * 0.5
		kit.box("metal", Vector3(x, 0.922, 0.32), Vector3(0.44, 0.008, 0.36), Color(0.45, 0.45, 0.47))
		kit.bar("metal", Vector3(x, 0.92, 0.10), Vector3(x, 1.18, 0.10), 0.014, 0.014, 8, Color(0.8, 0.8, 0.8))
		kit.bar("metal", Vector3(x, 1.18, 0.10), Vector3(x, 1.16, 0.26), 0.012, 0.012, 8, Color(0.8, 0.8, 0.8))
	kit.collide = true


## The body of the fridge. Its door is a real Door, so you can open it.
static func fridge(kit: MeshKit) -> void:
	var shell := Color(0.86, 0.87, 0.87)
	for x: float in [-0.33, 0.33]:
		kit.block("painted_metal", Vector3(x, 0.06, 0.34), Vector3(0.04, 1.66, 0.62), shell)
	kit.block("painted_metal", Vector3(0, 0.06, 0.05), Vector3(0.68, 1.66, 0.04), WHITE)
	kit.box("painted_metal", Vector3(0, 1.72, 0.34), Vector3(0.70, 0.04, 0.64), shell)
	kit.box("painted_metal", Vector3(0, 0.08, 0.34), Vector3(0.70, 0.05, 0.64), shell)
	kit.collide = false
	for y: float in [0.45, 0.80, 1.15, 1.45]:
		kit.box("car_chrome", Vector3(0, y, 0.33), Vector3(0.62, 0.012, 0.52))
	kit.box("lamp_glow", Vector3(0, 1.67, 0.40), Vector3(0.20, 0.02, 0.10))
	kit.bar("plain", Vector3(-0.18, 0.81, 0.36), Vector3(-0.18, 1.05, 0.36), 0.045, 0.045, 10, WHITE)
	kit.bar("plain", Vector3(-0.05, 0.81, 0.40), Vector3(-0.05, 1.00, 0.40), 0.035, 0.035, 10, Color(0.85, 0.45, 0.10))
	kit.block("plain", Vector3(0.16, 0.81, 0.34), Vector3(0.20, 0.10, 0.24), Color(0.30, 0.50, 0.65))
	kit.block("plain", Vector3(0.12, 1.16, 0.34), Vector3(0.24, 0.07, 0.20), Color(0.80, 0.70, 0.25))
	for x: float in [-0.20, -0.11, -0.02]:
		kit.bar("plain", Vector3(x, 0.46, 0.38), Vector3(x, 0.53, 0.38), 0.036, 0.030, 8, Color(0.70, 0.12, 0.10))
	kit.collide = true


static func dining_table(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.box("wood", Vector3(0, 0.74, 0), Vector3(1.1, 0.04, 0.75))
	kit.collide = false
	for x: float in [-0.48, 0.48]:
		for z: float in [-0.30, 0.30]:
			kit.block("wood", Vector3(x, 0, z), Vector3(0.06, 0.72, 0.06))
	kit.bar("plain", Vector3(0.05, 0.76, 0), Vector3(0.05, 0.82, 0), 0.08, 0.15, 14, _fabric(rng).lightened(0.3))
	kit.collide = true
	for side: float in [-1.0, 1.0]:
		var z := side * 0.55
		kit.box("wood", Vector3(0, 0.45, z), Vector3(0.42, 0.04, 0.42), Color(0.8, 0.8, 0.8))
		kit.box("wood", Vector3(0, 0.72, z + side * 0.20), Vector3(0.42, 0.42, 0.03), Color(0.8, 0.8, 0.8))
		kit.collide = false
		for x: float in [-0.18, 0.18]:
			for dz: float in [-0.18, 0.18]:
				kit.block("wood", Vector3(x, 0, z + dz), Vector3(0.04, 0.44, 0.04), Color(0.8, 0.8, 0.8))
		kit.collide = true


static func bed(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	var cover := _fabric(rng)
	kit.block("wood", Vector3(0, 0.0, 0.03), Vector3(1.6, 1.05, 0.06), Color(0.8, 0.8, 0.8))
	kit.block("wood", Vector3(0, 0.12, 1.03), Vector3(1.55, 0.18, 1.95))
	kit.block("cloth", Vector3(0, 0.30, 1.03), Vector3(1.48, 0.22, 1.90), WHITE)
	kit.collide = false
	kit.block("cloth", Vector3(0, 0.33, 1.32), Vector3(1.56, 0.22, 1.36), cover)
	kit.block("cloth", Vector3(0, 0.55, 0.74), Vector3(1.54, 0.03, 0.26), cover.lightened(0.4))
	for x: float in [-0.37, 0.37]:
		kit.box("cloth", Vector3(x, 0.59, 0.33), Vector3(0.62, 0.13, 0.38), WHITE, Basis(Vector3.RIGHT, -0.2))
	for x: float in [-0.70, 0.70]:
		for z: float in [0.12, 1.92]:
			kit.block("wood", Vector3(x, 0, z), Vector3(0.07, 0.14, 0.07))
	kit.collide = true


static func wardrobe(kit: MeshKit, _rng: RandomNumberGenerator) -> void:
	kit.block("wood", Vector3(0, 0.05, 0.28), Vector3(1.1, 2.0, 0.55), Color(0.9, 0.85, 0.8))
	kit.collide = false
	for x: float in [-0.27, 0.27]:
		kit.box("wood", Vector3(x, 1.05, 0.562), Vector3(0.52, 1.88, 0.015))
		kit.box("metal", Vector3(x * 0.18, 1.05, 0.585), Vector3(0.015, 0.16, 0.03), Color(0.75, 0.62, 0.35))
	kit.collide = true


static func desk(kit: MeshKit, rng: RandomNumberGenerator) -> void:
	kit.box("wood", Vector3(0, 0.73, 0.30), Vector3(1.2, 0.04, 0.6))
	kit.block("wood", Vector3(0.42, 0, 0.30), Vector3(0.34, 0.71, 0.54))
	kit.collide = false
	kit.block("wood", Vector3(-0.56, 0, 0.30), Vector3(0.05, 0.71, 0.54))
	kit.box("plain", Vector3(-0.08, 0.762, 0.34), Vector3(0.34, 0.018, 0.24), Color(0.5, 0.5, 0.52))
	kit.box("plain", Vector3(-0.08, 0.88, 0.20), Vector3(0.34, 0.22, 0.012), DARK, Basis(Vector3.RIGHT, -0.25))
	kit.bar("plain", Vector3(0.44, 0.75, 0.16), Vector3(0.44, 1.02, 0.16), 0.012, 0.012, 6, DARK)
	kit.bar("lamp_glow", Vector3(0.44, 1.00, 0.16), Vector3(0.44, 1.16, 0.16), 0.11, 0.06, 12, _fabric(rng).lightened(0.5))
	kit.collide = true


static func bathtub(kit: MeshKit) -> void:
	for x: float in [-0.78, 0.78]:
		kit.block("painted_metal", Vector3(x, 0, 0.38), Vector3(0.08, 0.56, 0.74), WHITE)
	for z: float in [0.05, 0.71]:
		kit.block("painted_metal", Vector3(0, 0, z), Vector3(1.56, 0.56, 0.08), WHITE)
	kit.block("painted_metal", Vector3(0, 0, 0.38), Vector3(1.5, 0.16, 0.62), WHITE)
	kit.collide = false
	kit.bar("metal", Vector3(0.6, 0.62, 0.04), Vector3(0.6, 0.62, 0.20), 0.018, 0.018, 8, Color(0.8, 0.8, 0.8))
	kit.collide = true


static func toilet(kit: MeshKit) -> void:
	kit.block("painted_metal", Vector3(0, 0.38, 0.10), Vector3(0.40, 0.38, 0.18), WHITE)
	kit.bar("painted_metal", Vector3(0, 0, 0.36), Vector3(0, 0.38, 0.40), 0.12, 0.20, 14, WHITE)
	kit.collide = false
	kit.bar("painted_metal", Vector3(0, 0.38, 0.40), Vector3(0, 0.42, 0.40), 0.215, 0.215, 16, WHITE.darkened(0.05))
	kit.collide = true


static func sink(kit: MeshKit) -> void:
	kit.block("painted_metal", Vector3(0, 0.74, 0.22), Vector3(0.52, 0.12, 0.42), WHITE)
	kit.collide = false
	kit.bar("painted_metal", Vector3(0, 0, 0.18), Vector3(0, 0.74, 0.18), 0.09, 0.07, 10, WHITE)
	kit.box("plain", Vector3(0, 0.861, 0.24), Vector3(0.38, 0.004, 0.28), Color(0.7, 0.7, 0.7))
	kit.bar("metal", Vector3(0, 0.86, 0.06), Vector3(0, 0.98, 0.14), 0.014, 0.014, 8, Color(0.8, 0.8, 0.8))
	kit.box("car_chrome", Vector3(0, 1.50, 0.012), Vector3(0.50, 0.65, 0.02))
	kit.collide = true


static func mailboxes(kit: MeshKit) -> void:
	kit.box("metal", Vector3(0, 1.25, 0.05), Vector3(0.95, 0.62, 0.09), Color(0.62, 0.52, 0.32))
	kit.collide = false
	for column in 4:
		for row in 2:
			kit.box("metal", Vector3(-0.345 + column * 0.23, 1.10 + row * 0.29, 0.10), Vector3(0.20, 0.25, 0.01), Color(0.72, 0.62, 0.40))
	kit.collide = true
