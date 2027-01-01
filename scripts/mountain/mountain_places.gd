class_name MountainPlaces
extends Node3D
## Everything that was built on the pass, except the bridge: the railway with its stone
## viaducts, the lodge, the halt, the lookout, and the poles along the road.

const LODGE := Vector2(-262.0, 234.0)
const LOOKOUT := Vector2(-50.0, 57.0)
const WOOD := Color(0.50, 0.35, 0.22)

var _map: LandMap


func build(map: LandMap) -> void:
	_map = map
	_build_track()
	for z: float in [-60.0, -218.0]:
		_build_viaduct(z)
	_build_lodge()
	_build_halt()
	_build_poles()


func get_ground(x: float, z: float) -> Vector3:
	return Vector3(x, _map.get_height(x, z), z)


# ---------- The railway ----------

func _build_track() -> void:
	var count := _map.rail.size()
	const PIECE := 31
	var sleeper_kit := MeshKit.new()
	sleeper_kit.box("timber", Vector3.ZERO, Vector3(2.3, 0.14, 0.24), Color(0.34, 0.26, 0.20))
	for side: float in [-1.0, 1.0]:
		sleeper_kit.box("old_iron", Vector3(side * 0.66, 0.08, 0.0), Vector3(0.26, 0.02, 0.18), Color(0.4, 0.38, 0.36))
	var sleeper := sleeper_kit.make_mesh()
	for start in range(0, count, PIECE):
		var kit := MeshKit.new()
		var spikes := Bolts.new()
		var places: Array[Transform3D] = []
		var middle := _map.rail[mini(start + PIECE / 2, count - 1)]
		kit.place = Transform3D(Basis.IDENTITY, -middle)
		for i in range(start, mini(start + PIECE, count)):
			var a := LandMap.get_place(_map.rail, i)
			var b := LandMap.get_place(_map.rail, i + 1)
			for side: float in [-1.0, 1.0]:
				# A rail: a wide foot, and a head that the wheels have polished.
				var from := a * Vector3(side * 0.66, 0.0, 0.0)
				var to := b * Vector3(side * 0.66, 0.0, 0.0)
				var turn := Basis.looking_at(to - from)
				var long := from.distance_to(to) + 0.01
				kit.box("old_iron", (from + to) / 2.0 + Vector3.DOWN * 0.10, Vector3(0.13, 0.03, long), Color(0.42, 0.40, 0.38), turn)
				kit.box("bright_steel", (from + to) / 2.0 + Vector3.DOWN * 0.045, Vector3(0.065, 0.09, long), Color(0.60, 0.58, 0.56), turn)
			# Gravel, wider at the bottom.
			var edge: Array[Vector3] = [a * Vector3(-2.0, -0.62, 0), a * Vector3(-1.35, -0.19, 0), a * Vector3(1.35, -0.19, 0), a * Vector3(2.0, -0.62, 0)]
			var next: Array[Vector3] = [b * Vector3(-2.0, -0.62, 0), b * Vector3(-1.35, -0.19, 0), b * Vector3(1.35, -0.19, 0), b * Vector3(2.0, -0.62, 0)]
			for k in 3:
				kit.corners("gravel", edge[k], next[k], next[k + 1], edge[k + 1], Color(0.42, 0.41, 0.41))
			for part: float in [0.16, 0.5, 0.83]:
				var place := a.interpolate_with(b, part)
				places.append(Transform3D(place.basis, place.origin - middle + Vector3.DOWN * 0.18))
				for x: float in [-0.76, -0.56, 0.56, 0.76]:
					spikes.add(place * Vector3(x, -0.09, 0.04 * signf(x)) - middle, Vector3.UP, 0.022)
		kit.place = Transform3D.IDENTITY
		var piece := kit.make_node("Track_%d" % start)
		piece.position = middle
		piece.visibility_range_end = 420.0
		add_child(piece)
		piece.add_child(spikes.make_node("old_iron", 22.0, true))
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = sleeper
		many.instance_count = places.size()
		for i in places.size():
			many.set_instance_transform(i, places[i])
		var sleepers := MultiMeshInstance3D.new()
		sleepers.multimesh = many
		sleepers.visibility_range_end = 150.0
		sleepers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.add_child(sleepers)


## A row of stone arches, as tall as the gorge is deep below each pillar.
func _build_viaduct(z: float) -> void:
	var gorge := LandMap.get_gorge_x(z)
	var middle := _map.rail[LandMap.find_nearest(_map.rail, Vector3(gorge, 0, z))]
	var kit := MeshKit.new()
	kit.collide = true
	const SPAN := 12.0
	const ARCHES := 6
	var stone := Color(0.66, 0.62, 0.57)
	var left := -SPAN * ARCHES / 2.0
	var top := -0.60
	var spring := top - 7.0 # Where the arches begin.
	kit.box("masonry", Vector3(0, top - 0.25, 0), Vector3(SPAN * ARCHES + 2.0, 0.5, 4.4), stone.lightened(0.1))
	for side: float in [-1.0, 1.0]:
		kit.block("masonry", Vector3(0, top, side * 2.05), Vector3(SPAN * ARCHES + 2.0, 0.75, 0.32), stone)
	for i in ARCHES + 1:
		var x := left + i * SPAN
		var ground := _map.get_height(middle.x + x, middle.z) - middle.y - 1.5
		if ground < spring:
			kit.box("masonry", Vector3(x, (spring + ground) / 2.0, 0), Vector3(2.2, spring - ground, 3.6), stone.darkened(0.08))
			# Every ten meters the pillar gets a bit thicker.
			var y := spring - 10.0
			while y > ground:
				kit.box("masonry", Vector3(x, (y + ground) / 2.0, 0), Vector3(2.2 + (spring - y) * 0.03, y - ground, 3.6 + (spring - y) * 0.04), stone.darkened(0.12))
				y -= 10.0
			kit.box("masonry", Vector3(x, spring, 0), Vector3(2.6, 0.4, 4.0), stone.lightened(0.06))
	for i in ARCHES:
		var center := Vector3(left + (i + 0.5) * SPAN, spring, 0)
		var radius := SPAN / 2.0 - 1.1
		for k in 14:
			var a := PI * k / 14.0
			var b := PI * (k + 1) / 14.0
			var pa := center + Vector3(cos(a), sin(a) * 1.15, 0) * radius
			var pb := center + Vector3(cos(b), sin(b) * 1.15, 0) * radius
			var ua := Vector3(pa.x, top - 0.5, 0)
			var ub := Vector3(pb.x, top - 0.5, 0)
			for side: float in [-1.0, 1.0]:
				var off := Vector3(0, 0, side * 1.8)
				var face: Array[Vector3] = [pa + off, ua + off, ub + off, pb + off]
				if side > 0.0:
					face.reverse()
				kit.corners("masonry", face[0], face[1], face[2], face[3], stone)
				# The ring of wedge-shaped stones.
				var way := ((pa + pb) / 2.0 - center).normalized()
				kit.box("masonry", (pa + pb) / 2.0 + way * 0.25 + off * 1.01, Vector3(0.55, pa.distance_to(pb) * 0.94, 0.12), stone.lightened(0.10 if k % 2 else 0.02), Basis(way, Vector3.BACK.cross(way), Vector3.BACK))
			kit.corners("masonry", pa + Vector3(0, 0, 1.8), pb + Vector3(0, 0, 1.8), pb - Vector3(0, 0, 1.8), pa - Vector3(0, 0, 1.8), stone.darkened(0.1))
		for end: float in [-1.0, 1.0]: # The stone above each pillar.
			for side: float in [-1.0, 1.0]:
				kit.box("masonry", center + Vector3(end * (SPAN / 2.0 - 0.55), (top - 0.5 - spring) / 2.0, side * 1.74), Vector3(1.1, top - 0.5 - spring, 0.12), stone)
	var bridge := kit.make_node("Viaduct")
	bridge.position = middle
	add_child(bridge)
	var solid := kit.make_body("ViaductSolid")
	solid.position = middle
	add_child(solid)


## A platform with a bench and a lamp, where the train stops.
func _build_halt() -> void:
	var at := MountainTrain.HALT - 6
	var place := LandMap.get_place(_map.rail, at)
	var kit := MeshKit.new()
	kit.collide = true
	kit.box("concrete", Vector3(3.0, -0.2, 0), Vector3(2.9, 1.8, 30.0), Color(0.62, 0.61, 0.60))
	kit.box("timber", Vector3(6.2, 0.05, 0.0), Vector3(3.6, 0.12, 2.2), WOOD, Basis(Vector3.BACK, -0.32))
	kit.collide = false
	kit.box("enamel", Vector3(1.62, 0.705, 0), Vector3(0.10, 0.012, 30.0), Color(0.90, 0.88, 0.80))
	for z: float in [-7.0, 7.0]:
		kit.bar("bare_iron", Vector3(4.1, 0.7, z), Vector3(4.1, 3.9, z), 0.06, 0.04, 8, Color(0.15, 0.22, 0.18))
		kit.bar("lamp_glow", Vector3(4.1, 3.9, z), Vector3(4.1, 4.2, z), 0.12, 0.15, 10)
		kit.bar("bare_iron", Vector3(4.1, 4.2, z), Vector3(4.1, 4.36, z), 0.22, 0.03, 10, Color(0.15, 0.22, 0.18))
	kit.box("enamel", Vector3(4.2, 2.4, 0), Vector3(0.06, 0.5, 2.6), Color(0.12, 0.26, 0.20))
	for z: float in [-1.1, 1.1]:
		kit.bar("bare_iron", Vector3(4.2, 0.7, z), Vector3(4.2, 2.6, z), 0.035, 0.035, 8, Color(0.15, 0.22, 0.18))
	var halt := Node3D.new()
	halt.name = "Halt"
	halt.transform = place
	halt.add_child(kit.make_node("Look"))
	halt.add_child(kit.make_body("Solid"))
	var words := Label3D.new()
	words.text = "GORGE HALT"
	words.font_size = 72
	words.pixel_size = 0.005
	words.outline_size = 0
	words.modulate = Color(0.94, 0.90, 0.78)
	words.position = Vector3(4.16, 2.4, 0)
	words.rotation.y = -PI / 2.0
	halt.add_child(words)
	add_child(halt)


# ---------- The lodge ----------

func _build_lodge() -> void:
	var at := get_ground(LODGE.x, LODGE.y)
	var lodge := Node3D.new()
	lodge.name = "Lodge"
	lodge.position = at
	lodge.rotation.y = PI # The door looks at the road, which is toward -Z.
	add_child(lodge)
	var kit := MeshKit.new()
	kit.collide = true
	var half := Vector2(5.5, 4.0)
	var tall := 3.0
	kit.block("masonry", Vector3(0, -1.0, 0), Vector3(half.x * 2 + 0.7, 1.35, half.y * 2 + 0.7), Color(0.60, 0.58, 0.55))
	kit.box("timber", Vector3(0, 0.35 + tall / 2.0, 0), Vector3(half.x * 2 - 0.3, tall, half.y * 2 - 0.3), WOOD.darkened(0.3))
	kit.collide = false
	# Logs, crossing at the corners.
	for i in 11:
		var y := 0.50 + i * 0.27
		for side: float in [-1.0, 1.0]:
			kit.bar("timber", Vector3(-half.x - 0.35, y, side * half.y), Vector3(half.x + 0.35, y, side * half.y), 0.145, 0.145, 9, WOOD.darkened(0.10 * (i % 3)))
			kit.bar("timber", Vector3(side * half.x, y + 0.13, -half.y - 0.35), Vector3(side * half.x, y + 0.13, half.y + 0.35), 0.145, 0.145, 9, WOOD.darkened(0.10 * ((i + 1) % 3)))
	# The roof, steep enough for a lot of snow.
	var ridge := 0.35 + tall + 3.0
	for side: float in [-1.0, 1.0]:
		var low := Vector3(0, 0.35 + tall - 0.55, side * (half.y + 1.0))
		var high := Vector3(0, ridge, 0)
		var slope := atan2(high.y - low.y, half.y + 1.0)
		kit.collide = true
		kit.box("timber", (low + high) / 2.0, Vector3(half.x * 2 + 1.8, 0.16, low.distance_to(high) + 0.1), WOOD.darkened(0.45), Basis(Vector3.RIGHT, side * slope))
		kit.collide = false
		# A thick, soft layer of snow on top of it.
		kit.box("plain", (low + high) / 2.0 + Vector3(0, 0.24, side * 0.1), Vector3(half.x * 2 + 1.7, 0.30, low.distance_to(high) - 0.1), Color(0.93, 0.95, 0.98), Basis(Vector3.RIGHT, side * slope))
	for side: float in [-1.0, 1.0]: # Gables.
		for i in 9:
			var y := 0.35 + tall + 0.15 + i * 0.30
			var wide := (ridge - y) / 3.55 * (half.y + 1.0)
			if wide > 0.1:
				kit.box("timber", Vector3(side * (half.x - 0.05), y, 0), Vector3(0.16, 0.29, wide * 2), WOOD.darkened(0.08 * (i % 3)))
	# Door, windows with warm light, porch.
	kit.box("timber", Vector3(0, 1.45, half.y + 0.14), Vector3(1.15, 2.2, 0.10), Color(0.36, 0.16, 0.10))
	kit.bar("brass", Vector3(0.42, 1.4, half.y + 0.2), Vector3(0.42, 1.4, half.y + 0.27), 0.035, 0.04, 10, Color(0.86, 0.66, 0.30))
	for x: float in [-3.3, 3.3]:
		for front: float in [-1.0, 1.0]:
			var z := front * (half.y + 0.13)
			kit.box("lamp_glow", Vector3(x, 1.95, z), Vector3(1.4, 1.1, 0.04), Color(1.0, 0.72, 0.40))
			for bar: float in [-0.7, 0.0, 0.7]:
				kit.box("timber", Vector3(x + bar, 1.95, z + front * 0.03), Vector3(0.09, 1.2, 0.06), Color(0.85, 0.82, 0.76))
			for bar: float in [-0.56, 0.0, 0.56]:
				kit.box("timber", Vector3(x, 1.95 + bar, z + front * 0.03), Vector3(1.5, 0.08, 0.06), Color(0.85, 0.82, 0.76))
	kit.collide = true
	kit.block("timber", Vector3(0, 0.15, half.y + 1.1), Vector3(half.x * 2, 0.2, 2.0), WOOD)
	kit.box("timber", Vector3(0, 0.0, half.y + 2.3), Vector3(2.0, 0.1, 0.9), WOOD, Basis(Vector3.RIGHT, 0.35))
	# The chimney.
	kit.block("masonry", Vector3(-3.6, 0, -1.6), Vector3(1.0, ridge + 0.9, 1.0), Color(0.55, 0.50, 0.47))
	kit.collide = false
	kit.block("masonry", Vector3(-3.6, ridge + 0.9, -1.6), Vector3(1.2, 0.18, 1.2), Color(0.62, 0.58, 0.55))
	# A stack of firewood.
	for row in 5:
		for i in 9 - row % 2:
			kit.bar("timber", Vector3(half.x + 0.4, 0.15 + row * 0.19, -2.4 + i * 0.22 + (row % 2) * 0.11), Vector3(half.x + 1.1, 0.15 + row * 0.19, -2.4 + i * 0.22 + (row % 2) * 0.11), 0.10, 0.10, 8, Color(0.60, 0.44, 0.28).darkened(0.1 * ((row + i) % 3)))
	lodge.add_child(kit.make_node("Look"))
	lodge.add_child(kit.make_body("Solid"))

	var smoke := RaySmoke.make_trail(13.0, 0.32, 1.1, Color(0.86, 0.87, 0.90))
	smoke.rotation.y = 0.9
	smoke.speed = 1.3
	smoke.put(Vector3(-3.6, ridge + 1.1, -1.6))
	lodge.add_child(smoke)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 2.6, half.y + 1.6)
	glow.light_color = Color(1.0, 0.72, 0.42)
	glow.omni_range = 9.0
	glow.light_energy = 1.4
	lodge.add_child(glow)
	_add_bench(lodge, Vector3(2.6, 0.35, half.y + 0.75), PI)


## A bench facing -Z, turned by "turn". Hold Space on it and the day flies by.
func _add_bench(parent: Node3D, where: Vector3, turn: float) -> void:
	var kit := MeshKit.new()
	for i in 4:
		kit.box("timber", Vector3(0, 0.46, -0.14 + i * 0.11), Vector3(1.7, 0.04, 0.095), WOOD.lightened(0.05 * (i % 2)))
		kit.box("timber", Vector3(0, 0.60 + i * 0.12, 0.28 + i * 0.02), Vector3(1.7, 0.10, 0.035), WOOD.lightened(0.05 * (i % 2)))
	for x: float in [-0.7, 0.7]:
		kit.box("cast_iron", Vector3(x, 0.22, 0.0), Vector3(0.05, 0.44, 0.40), Color(0.14, 0.14, 0.15))
		kit.box("cast_iron", Vector3(x, 0.66, 0.32), Vector3(0.05, 0.60, 0.05), Color(0.14, 0.14, 0.15))
	var bench := Node3D.new()
	bench.position = where
	bench.rotation.y = turn
	bench.add_child(kit.make_node("Look"))
	var seat := Seat.new()
	seat.position.y = 0.02
	bench.add_child(seat)
	parent.add_child(bench)


## The lookout over the gorge. "pull" is called when somebody pushes the plunger.
func build_lookout(pull: Callable, can_pull: Callable) -> void:
	var at := get_ground(LOOKOUT.x, LOOKOUT.y)
	var view := atan2(-(0.0 - at.x), -(40.0 - at.z)) # Toward the middle of the bridge.
	_add_bench(self, at + Vector3(-1.5, 0.0, 1.0), view)
	var kit := MeshKit.new()
	kit.collide = true
	kit.block("timber", Vector3.ZERO, Vector3(0.50, 0.55, 0.38), Color(0.62, 0.16, 0.10))
	kit.collide = false
	for y: float in [0.06, 0.49]:
		kit.box("bare_iron", Vector3(0, y, 0), Vector3(0.52, 0.05, 0.40), Color(0.2, 0.2, 0.2))
	kit.bar("bright_steel", Vector3(0, 0.55, 0), Vector3(0, 0.95, 0), 0.02, 0.02, 8, Color(0.7, 0.7, 0.72))
	kit.bar("timber", Vector3(-0.22, 0.97, 0), Vector3(0.22, 0.97, 0), 0.025, 0.025, 8, WOOD)
	var box := Node3D.new()
	box.name = "Plunger"
	box.position = at + Vector3(1.6, 0.0, 0.2)
	box.rotation.y = view
	box.add_child(kit.make_node("Look"))
	box.add_child(kit.make_body("Solid"))
	var words := Label3D.new()
	words.text = "BRIDGE TEST\nkeep clear"
	words.font_size = 26
	words.pixel_size = 0.003
	words.outline_size = 0
	words.position = Vector3(0, 0.28, 0.195)
	box.add_child(words)
	var spot := UseSpot.make("Push the plunger and break the bridge", pull, 0.9)
	spot.is_ready = can_pull
	box.add_child(spot)
	add_child(box)


# ---------- Along the road ----------

## Orange poles show where the road is when everything else is white.
func _build_poles() -> void:
	var kit := MeshKit.new()
	kit.bar("timber", Vector3(0, -0.3, 0), Vector3(0, 1.7, 0), 0.035, 0.03, 6, Color(0.86, 0.36, 0.08))
	kit.bar("enamel", Vector3(0, 1.35, 0), Vector3(0, 1.55, 0), 0.042, 0.042, 6, Color(0.95, 0.95, 0.92))
	var pole := kit.make_mesh()
	var places := {}
	for i in range(0, _map.road.size(), 9):
		var place := LandMap.get_place(_map.road, i)
		for side: float in [-1.0, 1.0]:
			var spot := place * Vector3(side * 5.3, 0, 0)
			if absf(spot.x) < 52.0 and absf(spot.z - 40.0) < 12.0 or Vector2(spot.x, spot.z).distance_to(LODGE) < 34.0:
				continue
			var square := Vector2i(floori(spot.x / 128.0), floori(spot.z / 128.0))
			if not places.has(square):
				places[square] = []
			places[square].append(get_ground(spot.x, spot.z))
	for square: Vector2i in places:
		var middle: Vector3 = places[square][0]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = pole
		many.instance_count = places[square].size()
		for i in many.instance_count:
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY, places[square][i] - middle))
		var poles := MultiMeshInstance3D.new()
		poles.multimesh = many
		poles.position = middle
		poles.visibility_range_end = 200.0
		add_child(poles)
