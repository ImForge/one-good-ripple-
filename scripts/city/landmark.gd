class_name Landmark
extends Node3D
## Famous things you can find your way by, each at its real spot:
## the clock tower of the old Jefferson Market courthouse, George Washington on his
## horse in Union Square, and the big black cube on Astor Place (see spinning_cube.gd).

const BRICK := Color(0.66, 0.28, 0.22)
const LIMESTONE := Color(0.86, 0.82, 0.74)
const BRONZE := Color(0.24, 0.34, 0.29)
const TOWER_WIDTH := 6.0

var _hands: Array[Node3D] = [] ## An hour hand and a minute hand for every clock.
var _wait := 0.0


static func make(mark: Dictionary) -> Node3D:
	var node: Node3D
	if mark.kind == "cube":
		node = SpinningCube.new()
	else:
		node = Landmark.new()
		if mark.kind == "rider":
			(node as Landmark)._build_rider()
		else:
			(node as Landmark)._build_clock_tower(mark.height)
	node.name = (mark.kind as String).to_pascal_case()
	node.position = Vector3(mark.x, CityBuilder.CURB_HEIGHT, mark.z)
	node.rotation.y = mark.angle
	return node


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _hands.is_empty() or Engine.is_editor_hint():
		return
	_wait = 0.5
	var day := DayTime.find(self)
	if day == null:
		return
	for i in range(0, _hands.size(), 2):
		_hands[i].rotation.z = -TAU * fposmod(day.hour, 12.0) / 12.0
		_hands[i + 1].rotation.z = -TAU * fposmod(day.hour, 1.0)


func _build_clock_tower(height: float) -> void:
	var kit := MeshKit.new()
	kit.collide = true
	var half := TOWER_WIDTH / 2.0
	var top := height * 0.74    # Where the walls end and the roof begins.
	var clock := top - 3.4
	kit.block("brick", Vector3.ZERO, Vector3(TOWER_WIDTH, top, TOWER_WIDTH), BRICK)
	kit.collide = false
	for x: float in [-half, half]:
		for z: float in [-half, half]: # Round corners, like a castle.
			kit.bar("brick", Vector3(x, 0, z), Vector3(x, top + 1.2, z), 0.55, 0.55, 12, BRICK)
			kit.bar("roof", Vector3(x, top + 1.2, z), Vector3(x, top + 4.0, z), 0.68, 0.02, 12, Color(0.5, 0.52, 0.56))
	for y: float in [18.5, 23.0, 27.5, clock - 2.6, clock + 2.5, top]:
		kit.box("stone", Vector3(0, y, 0), Vector3(TOWER_WIDTH + 0.5, 0.34, TOWER_WIDTH + 0.5), LIMESTONE)
	for i in 4:
		var turn := Basis(Vector3.UP, TAU * i / 4.0)
		var out := turn.z
		for y: float in [20.7, 25.2]: # Tall, narrow windows in pairs.
			for x: float in [-0.85, 0.85]:
				kit.box("stone", turn.x * x + out * (half + 0.03) + Vector3.UP * y, Vector3(1.05, 2.9, 0.14), LIMESTONE, turn)
				kit.box("car_glass", turn.x * x + out * (half + 0.08) + Vector3.UP * y, Vector3(0.70, 2.5, 0.10), Color.WHITE, turn)
		# The clock: a stone ring, a pale face that glows at night, and twelve marks.
		var face := out * (half + 0.10) + Vector3.UP * clock
		kit.bar("stone", face - out * 0.2, face + out * 0.05, 2.15, 2.10, 32, LIMESTONE)
		kit.bar("lamp_glow", face, face + out * 0.08, 1.85, 1.85, 32, Color(0.93, 0.91, 0.84))
		for k in 12:
			var spoke := turn * Basis(Vector3.BACK, TAU * k / 12.0)
			kit.box("plain", face + out * 0.09 + spoke.y * 1.55, Vector3(0.11, 0.36, 0.03), Color(0.05, 0.05, 0.05), spoke)
		for size: Vector2 in [Vector2(0.17, 1.05), Vector2(0.11, 1.55)]:
			var hand_kit := MeshKit.new()
			hand_kit.box("plain", Vector3(0, size.y / 2.0 - 0.15, 0), Vector3(size.x, size.y, 0.03), Color(0.04, 0.04, 0.04))
			var pivot := Node3D.new()
			pivot.transform = Transform3D(turn, face + out * (0.13 if size.x > 0.15 else 0.17))
			var hand := Node3D.new()
			hand.add_child(hand_kit.make_node("Hand"))
			pivot.add_child(hand)
			add_child(pivot)
			_hands.append(hand)
		# A small pointed gable above each clock.
		var gable := out * (half + 0.15) + Vector3.UP * (top + 0.17)
		kit.corners("brick", gable - turn.x * 1.7, gable + Vector3.UP * 3.0, gable + Vector3.UP * 3.0, gable + turn.x * 1.7, BRICK)
		for side: float in [-1.0, 1.0]:
			var low := gable + turn.x * side * 1.7
			var peak := gable + Vector3.UP * 3.0
			var slope := [low, peak, peak - out * 2.2, low - out * 1.0]
			if side > 0.0:
				slope.reverse()
			kit.corners("roof", slope[0], slope[1], slope[2], slope[3], Color(0.5, 0.52, 0.56))
		# One side of the steep roof.
		var eave := Vector3.UP * (top + 0.17)
		var tip := Vector3.UP * (height - 1.5)
		kit.corners("roof", eave + (out - turn.x) * half, tip, tip, eave + (out + turn.x) * half, Color(0.5, 0.52, 0.56))
	kit.bar("metal", Vector3.UP * (height - 1.7), Vector3.UP * height, 0.10, 0.02, 8, Color(0.8, 0.65, 0.3))
	add_child(kit.make_node("Tower"))
	add_child(kit.make_body("TowerBody"))


## +Z is where the horse is going.
func _build_rider() -> void:
	var kit := MeshKit.new()
	kit.collide = true
	kit.block("stone", Vector3.ZERO, Vector3(3.0, 0.35, 5.4), LIMESTONE.darkened(0.12))
	kit.block("stone", Vector3(0, 0.35, 0), Vector3(2.3, 0.45, 4.7), LIMESTONE)
	kit.block("stone", Vector3(0, 0.8, 0), Vector3(1.8, 2.5, 4.1), LIMESTONE)
	kit.block("stone", Vector3(0, 3.3, 0), Vector3(2.2, 0.28, 4.5), LIMESTONE.darkened(0.06))
	kit.collide = false
	kit.place = Transform3D(Basis.from_scale(Vector3.ONE * 1.45), Vector3(0, 3.58, 0))
	var metal := "painted_metal"
	# The horse: body, neck, head and tail, each a row of ovals.
	kit.skin(metal, [
		[Vector3(0, 1.50, -1.02), 0.02, 0.02], [Vector3(0, 1.48, -0.92), 0.24, 0.28], [Vector3(0, 1.45, -0.6), 0.35, 0.38],
		[Vector3(0, 1.38, 0.0), 0.34, 0.35], [Vector3(0, 1.42, 0.5), 0.33, 0.39], [Vector3(0, 1.50, 0.78), 0.22, 0.30], [Vector3(0, 1.52, 0.90), 0.02, 0.02],
	], 16, BRONZE)
	kit.bar(metal, Vector3(0, 1.58, 0.62), Vector3(0, 2.26, 1.08), 0.27, 0.15, 12, BRONZE)
	kit.bar(metal, Vector3(0, 2.30, 1.02), Vector3(0, 1.98, 1.50), 0.155, 0.085, 12, BRONZE)
	kit.box(metal, Vector3(0, 2.10, 0.70), Vector3(0.06, 0.62, 0.20), BRONZE.darkened(0.2), Basis(Vector3.RIGHT, 0.6))
	kit.bar(metal, Vector3(0, 1.62, -0.96), Vector3(0, 0.75, -1.30), 0.09, 0.05, 8, BRONZE.darkened(0.2))
	for x: float in [-0.065, 0.065]:
		kit.bar(metal, Vector3(x, 2.36, 1.02), Vector3(x, 2.52, 1.03), 0.04, 0.005, 6, BRONZE)
	# Three legs stand, and one front leg steps forward.
	var legs: Array[Array] = [
		[Vector3(0.19, 1.25, -0.72), Vector3(0.19, 0.68, -0.90), Vector3(0.19, 0.0, -0.84)],
		[Vector3(-0.19, 1.25, -0.72), Vector3(-0.19, 0.68, -0.72), Vector3(-0.19, 0.0, -0.58)],
		[Vector3(0.17, 1.20, 0.58), Vector3(0.17, 0.62, 0.60), Vector3(0.17, 0.0, 0.56)],
		[Vector3(-0.17, 1.20, 0.62), Vector3(-0.17, 0.95, 1.05), Vector3(-0.17, 0.48, 0.92)],
	]
	for leg in legs:
		kit.bar(metal, leg[0], leg[1], 0.145, 0.075, 10, BRONZE)
		kit.bar(metal, leg[1], leg[2], 0.075, 0.055, 10, BRONZE)
		kit.bar(metal, leg[2], leg[2] + Vector3(0, 0.11, 0.02), 0.095, 0.06, 10, BRONZE)
	# The general, with one arm stretched out.
	kit.bar(metal, Vector3(0, 1.72, -0.02), Vector3(0, 2.42, 0.0), 0.20, 0.25, 12, BRONZE)
	kit.bar(metal, Vector3(0, 2.42, 0.0), Vector3(0, 2.56, 0.01), 0.20, 0.08, 12, BRONZE)
	kit.skin(metal, [
		[Vector3(0, 2.69, -0.12), 0.01, 0.01], [Vector3(0, 2.69, -0.07), 0.09, 0.11], [Vector3(0, 2.69, 0.02), 0.105, 0.14],
		[Vector3(0, 2.68, 0.10), 0.075, 0.11], [Vector3(0, 2.66, 0.14), 0.01, 0.01],
	], 12, BRONZE)
	kit.box(metal, Vector3(0, 2.83, 0), Vector3(0.46, 0.05, 0.30), BRONZE.darkened(0.15))
	kit.bar(metal, Vector3(0, 2.83, 0), Vector3(0, 2.95, 0), 0.12, 0.10, 10, BRONZE.darkened(0.15))
	for x: float in [-1.0, 1.0]:
		kit.bar(metal, Vector3(x * 0.14, 1.78, 0.02), Vector3(x * 0.40, 1.45, 0.34), 0.13, 0.10, 10, BRONZE)
		kit.bar(metal, Vector3(x * 0.40, 1.45, 0.34), Vector3(x * 0.40, 0.95, 0.22), 0.10, 0.07, 10, BRONZE)
		kit.box(metal, Vector3(x * 0.40, 0.92, 0.30), Vector3(0.11, 0.10, 0.30), BRONZE)
	kit.bar(metal, Vector3(-0.24, 2.36, 0.0), Vector3(-0.42, 2.20, 0.34), 0.09, 0.07, 8, BRONZE)
	kit.bar(metal, Vector3(-0.42, 2.20, 0.34), Vector3(-0.48, 2.36, 0.72), 0.07, 0.05, 8, BRONZE)
	kit.bar(metal, Vector3(0.24, 2.36, 0.0), Vector3(0.34, 2.05, 0.06), 0.09, 0.07, 8, BRONZE)
	kit.bar(metal, Vector3(0.34, 2.05, 0.06), Vector3(0.10, 1.98, 0.38), 0.07, 0.05, 8, BRONZE)
	kit.place = Transform3D.IDENTITY
	var node := kit.make_node("Rider")
	node.visibility_range_end = 260.0
	add_child(node)
	add_child(kit.make_body("RiderBody"))
	for side: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = "WASHINGTON"
		label.font_size = 90
		label.pixel_size = 0.0034
		label.outline_size = 0
		label.modulate = Color(0.30, 0.27, 0.22)
		label.double_sided = false
		label.position = Vector3(side * 0.91, 2.1, 0)
		label.rotation.y = side * PI / 2.0
		label.visibility_range_end = 50.0
		add_child(label)
