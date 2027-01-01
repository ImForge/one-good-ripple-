class_name LandMap
extends Resource
## The shape of Ripple Pass, worked out once by tools/mountain/bake_land.gd and then
## only read. It holds how high the ground is every 2 meters, where the road and the
## railway run, and where each of the 9,000 pines stands.

const FILE := "res://assets/mountain/land.res"
const SIDE := 513              ## Height samples along one edge.
const STEP := 2.0              ## Meters between them.
const HALF := 512.0            ## The map reaches this far from its middle.
const ROAD_HALF := 4.0         ## Half the width of the road, in meters.
const SMOKE := 48              ## The block of noise for the smoke is this many dots wide.
const ICE := 9.0               ## The height of the frozen river in the gorge.

@export var heights := PackedFloat32Array()
## Per sample: how the ground leans (red, green), how close the road is (blue), and
## how much open sky it sees (alpha).
@export var look: Image
## x, z, size, turn for every pine.
@export var pines := PackedFloat32Array()
## The middle of the road and of the track, every 2 meters. Both are closed loops.
@export var road := PackedVector3Array()
@export var rail := PackedVector3Array()
## Soft 3D noise, one byte per dot. Smoke and mist are carved out of it.
@export var smoke := PackedByteArray()

static var _smoke_block: ImageTexture3D


static func get_smoke_block() -> ImageTexture3D:
	if _smoke_block == null:
		var all := (load(FILE) as LandMap).smoke
		var layers: Array[Image] = []
		for i in SMOKE:
			layers.append(Image.create_from_data(SMOKE, SMOKE, false, Image.FORMAT_R8, all.slice(i * SMOKE * SMOKE, (i + 1) * SMOKE * SMOKE)))
		_smoke_block = ImageTexture3D.new()
		_smoke_block.create(Image.FORMAT_R8, SMOKE, SMOKE, SMOKE, false, layers)
	return _smoke_block


## The middle of the gorge, at this spot along it.
static func get_gorge_x(z: float) -> float:
	return 10.0 * sin((z - 40.0) * 0.0157)


func get_height(x: float, z: float) -> float:
	var u := clampf((x + HALF) / STEP, 0.0, SIDE - 1.001)
	var v := clampf((z + HALF) / STEP, 0.0, SIDE - 1.001)
	var i := int(u)
	var k := int(v)
	var at := k * SIDE + i
	return lerpf(lerpf(heights[at], heights[at + 1], u - i), lerpf(heights[at + SIDE], heights[at + SIDE + 1], u - i), v - k)


func get_normal(x: float, z: float) -> Vector3:
	return Vector3(get_height(x - 1.0, z) - get_height(x + 1.0, z), 2.0, get_height(x, z - 1.0) - get_height(x, z + 1.0)).normalized()


## The place on a loop closest to a spot: its number, for road[] or rail[].
static func find_nearest(loop: PackedVector3Array, spot: Vector3) -> int:
	var best := 0
	var least := INF
	for i in loop.size():
		var far := Vector2(loop[i].x - spot.x, loop[i].z - spot.z).length_squared()
		if far < least:
			least = far
			best = i
	return best


## A place on a loop, facing along it. -Z is ahead, as for people.
static func get_place(loop: PackedVector3Array, index: int) -> Transform3D:
	var here := loop[posmod(index, loop.size())]
	var ahead := loop[posmod(index + 1, loop.size())] - loop[posmod(index - 1, loop.size())]
	return Transform3D(Basis.looking_at(ahead, Vector3.UP), here)
