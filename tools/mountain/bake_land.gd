extends SceneTree
## Works out the shape of Ripple Pass and saves it, so the game only has to read it.
##
##   godot --headless --path . --script res://tools/mountain/bake_land.gd
##
## Change a number here, run it again, and the whole mountain follows: the ground,
## what you can stand on, the road, the railway and every tree.

const PINES := 9000
const SIDE := LandMap.SIDE
const STEP := LandMap.STEP

## The road, as x, height, z. It is a loop, and starts at the lodge.
const ROAD: Array[Vector3] = [
	Vector3(-250, 53, 205), Vector3(-165, 56, 140), Vector3(-106, 59, 58), Vector3(-58, 60, 40), Vector3(-20, 60, 40), Vector3(20, 60, 40), Vector3(58, 60, 40),
	Vector3(112, 61, 56), Vector3(205, 67, 120), Vector3(300, 77, 70), Vector3(285, 88, -50), Vector3(335, 99, -170),
	Vector3(260, 110, -300), Vector3(100, 117, -385), Vector3(-60, 118, -395), Vector3(-205, 109, -340), Vector3(-255, 97, -225),
	Vector3(-330, 84, -120), Vector3(-325, 69, 10), Vector3(-350, 57, 130),
]
## The railway stays level, because trains can't climb. It crosses the gorge twice.
const RAIL: Array[Vector3] = [
	Vector3(-90, 68, -62), Vector3(-44, 68, -60), Vector3(-10, 68, -60), Vector3(28, 68, -60), Vector3(84, 68, -66), Vector3(132, 68, -100),
	Vector3(142, 68, -160), Vector3(100, 68, -210), Vector3(46, 68, -218), Vector3(8, 68, -218), Vector3(-30, 68, -218),
	Vector3(-92, 68, -208), Vector3(-136, 68, -160), Vector3(-130, 68, -98),
]

## Flat places next to the road, as x, z and size: the lodge, and the lookout at the bridge.
const YARDS: Array[Vector3] = [Vector3(-255, 228, 26), Vector3(-52, 58, 9)]

var _land := LandMap.new()
var _rough := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()
var _small := FastNoiseLite.new()
var _road_far := PackedFloat32Array() ## How far every sample is from the road...
var _road_high := PackedFloat32Array() ## ...and how high the road is there.
var _rail_far := PackedFloat32Array()
var _rail_high := PackedFloat32Array()


func _init() -> void:
	_rough.seed = 4
	_rough.frequency = 0.006
	_rough.fractal_octaves = 4
	_ridges.seed = 11
	_ridges.frequency = 0.0042
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridges.fractal_octaves = 5
	_small.seed = 7
	_small.frequency = 0.045
	_small.fractal_octaves = 3
	_land.road = _draw_loop(ROAD)
	_land.rail = _draw_loop(RAIL)
	_measure(_land.road, 110.0, _road_far, _road_high)
	_measure(_land.rail, 40.0, _rail_far, _rail_high)
	_raise()
	_paint()
	_plant()
	_bake_smoke()
	print("road %d m, rail %d m, pines %d" % [_land.road.size() * 2, _land.rail.size() * 2, _land.pines.size() / 4])
	ResourceSaver.save(_land, LandMap.FILE, ResourceSaver.FLAG_COMPRESS)
	quit()


## A smooth closed curve through all the points, cut into steps of 2 meters.
func _draw_loop(points: Array[Vector3]) -> PackedVector3Array:
	var curve := Curve3D.new()
	curve.bake_interval = 0.5
	for i in points.size() + 1:
		var before := points[posmod(i - 1, points.size())]
		var here := points[i % points.size()]
		var after := points[(i + 1) % points.size()]
		var way := (after - before).normalized()
		curve.add_point(here, -way * here.distance_to(before) * 0.34, way * here.distance_to(after) * 0.34)
	var loop := PackedVector3Array()
	var count := roundi(curve.get_baked_length() / 2.0)
	for i in count:
		loop.append(curve.sample_baked(curve.get_baked_length() * i / count, true))
	return loop


func _measure(loop: PackedVector3Array, reach: float, far: PackedFloat32Array, high: PackedFloat32Array) -> void:
	far.resize(SIDE * SIDE)
	far.fill(reach * reach)
	high.resize(SIDE * SIDE)
	for i in loop.size():
		var a := loop[i]
		var b := loop[(i + 1) % loop.size()]
		var along := Vector2(b.x - a.x, b.z - a.z)
		var low_x := maxi(int((a.x - reach + 512.0) / STEP), 0)
		var low_z := maxi(int((a.z - reach + 512.0) / STEP), 0)
		for k in range(low_z, mini(low_z + int(reach), SIDE)):
			for j in range(low_x, mini(low_x + int(reach), SIDE)):
				var spot := Vector2(j * STEP - 512.0 - a.x, k * STEP - 512.0 - a.z)
				var part := clampf(spot.dot(along) / along.length_squared(), 0.0, 1.0)
				var gap := (spot - along * part).length_squared()
				if gap < far[k * SIDE + j]:
					far[k * SIDE + j] = gap
					high[k * SIDE + j] = lerpf(a.y, b.y, part)
	for i in far.size():
		far[i] = sqrt(far[i])


func _raise() -> void:
	_land.heights.resize(SIDE * SIDE)
	for k in SIDE:
		for j in SIDE:
			var at := k * SIDE + j
			var x := j * STEP - 512.0
			var z := k * STEP - 512.0
			var edge := maxf(absf(x), absf(z))
			# Hills in the middle, and a wall of mountains all around.
			var ridge := (_ridges.get_noise_2d(x, z) + 1.0) * 0.5
			var high := 62.0 + _rough.get_noise_2d(x, z) * 34.0 + ridge * lerpf(34.0, 215.0, smoothstep(230.0, 500.0, edge)) - z * 0.07
			high += _small.get_noise_2d(x, z) * 3.2
			# The road and the railway lie in the ground, not on top of it.
			var road := 1.0 - smoothstep(LandMap.ROAD_HALF + 3.0, 92.0, _road_far[at])
			high = lerpf(high, _road_high[at], road)
			# A bank of plowed snow along both sides.
			var bank := smoothstep(4.6, 6.4, _road_far[at]) * (1.0 - smoothstep(6.6, 10.0, _road_far[at]))
			for yard in YARDS:
				var away := Vector2(x - yard.x, z - yard.y).length()
				high = lerpf(high, _road_high[at], 1.0 - smoothstep(yard.z, yard.z * 2.0, away))
				bank *= smoothstep(yard.z, yard.z + 8.0, away)
			high += bank * (0.75 + 0.35 * _small.get_noise_2d(x * 3.0, z * 3.0))
			high = lerpf(high, _rail_high[at] - 0.55, 1.0 - smoothstep(3.4, 30.0, _rail_far[at]))
			_land.heights[at] = _cut_gorge(x, z, high)
	_smooth()


## The gorge: steep walls, a flat frozen river, and a closed end in the north.
func _cut_gorge(x: float, z: float, high: float) -> float:
	var far := absf(x - LandMap.get_gorge_x(z))
	# Where something crosses, the edge has to stay where the bridge expects it.
	var calm := 1.0
	for crossing: float in [40.0, -60.0, -218.0]:
		calm = minf(calm, smoothstep(8.0, 30.0, absf(z - crossing)))
	far += _small.get_noise_2d(x, z * 1.6) * 7.0 * calm
	far += smoothstep(-262.0, -318.0, z) * 40.0
	var wall := smoothstep(7.0, 31.0, far)
	return lerpf(LandMap.ICE - 0.6, high, pow(wall, 0.62)) if wall < 1.0 else high


## Takes the sharpest corners off, except on the road and the track.
func _smooth() -> void:
	var before := _land.heights.duplicate()
	for k in range(1, SIDE - 1):
		for j in range(1, SIDE - 1):
			var at := k * SIDE + j
			if _road_far[at] > 11.0 and _rail_far[at] > 5.0:
				_land.heights[at] = before[at] * 0.5 + (before[at - 1] + before[at + 1] + before[at - SIDE] + before[at + SIDE]) * 0.125


func _paint() -> void:
	_land.look = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for k in SIDE:
		for j in SIDE:
			var at := k * SIDE + j
			var x := j * STEP - 512.0
			var z := k * STEP - 512.0
			var normal := _land.get_normal(x, z)
			# Deep places see less sky, so they are darker.
			var hidden := 0.0
			for i in 12:
				var way := Vector2.from_angle(TAU * i / 12.0)
				var steepest := 0.0
				for reach: float in [5.0, 13.0, 30.0]:
					steepest = maxf(steepest, (_land.get_height(x + way.x * reach, z + way.y * reach) - _land.heights[at]) / reach)
				hidden += steepest / sqrt(1.0 + steepest * steepest) / 12.0
			var near := 1.0 - smoothstep(3.0, 11.0, minf(_road_far[at], _rail_far[at] + 2.0))
			_land.look.set_pixel(j, k, Color(normal.x * 0.5 + 0.5, normal.z * 0.5 + 0.5, near, 1.0 - hidden * 0.85))


func _plant() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 2027
	var taken := {}
	while _land.pines.size() < PINES * 4:
		var x := dice.randf_range(-500.0, 500.0)
		var z := dice.randf_range(-500.0, 500.0)
		var at := roundi((z + 512.0) / STEP) * SIDE + roundi((x + 512.0) / STEP)
		var high := _land.get_height(x, z)
		# Not on roads, not on rock walls, not above the tree line, and in groups.
		if _road_far[at] < 9.5 or _rail_far[at] < 6.0 or absf(x - LandMap.get_gorge_x(z)) < 36.0 and z > -325.0:
			continue
		if _land.get_normal(x, z).y < 0.74 or high > 205.0 + _rough.get_noise_2d(x * 2.0, z * 2.0) * 50.0:
			continue
		if YARDS.any(func(yard: Vector3) -> bool: return Vector2(x - yard.x, z - yard.y).length() < yard.z + 3.0):
			continue
		var crowded := smoothstep(-0.25, 0.22, _rough.get_noise_2d(x * 1.7 + 900.0, z * 1.7))
		# More of them where you drive past.
		crowded *= 0.35 + 0.65 * (1.0 - smoothstep(30.0, 110.0, _road_far[at]))
		var cell := Vector2i(int(x / 2.6), int(z / 2.6))
		if dice.randf() > crowded or taken.has(cell):
			continue
		taken[cell] = true
		_land.pines.append_array([x, z, dice.randf_range(0.62, 1.35), dice.randf() * TAU])


## A block of soft noise that repeats without a seam. The smoke is carved out of it.
func _bake_smoke() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.055
	noise.fractal_octaves = 3
	for layer in noise.get_seamless_image_3d(LandMap.SMOKE, LandMap.SMOKE, LandMap.SMOKE):
		layer.convert(Image.FORMAT_R8)
		_land.smoke.append_array(layer.get_data())
