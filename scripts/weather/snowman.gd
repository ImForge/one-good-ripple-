class_name Snowman
extends Node3D
## Three balls of snow with a face. snowman.gd in scripts/life/acts builds it bit by
## bit, and seasons.gd lets it melt again.

const SIZES: Array[float] = [0.44, 0.31, 0.21]
## The middle of each ball once it is on top of the others.
const HEIGHTS: Array[float] = [0.38, 0.94, 1.34]
## What makes it a person, in the order it is put on.
const PARTS: Array[String] = ["arms", "buttons", "eyes", "nose", "scarf", "hat"]

static var _meshes := {}
static var _snow: ShaderMaterial

var balls: Array[MeshInstance3D] = []
var parts := 0                 ## How many of PARTS are on already.

var _figure := Node3D.new()    ## All you can see. Solid bodies may not be squeezed, so only this melts.
var _solid: CollisionShape3D


func _init() -> void:
	add_child(_figure)


## A ball of snow with a radius of one meter. Scale it to the size you need.
static func make_ball() -> MeshInstance3D:
	if _snow == null:
		_snow = ShaderMaterial.new()
		_snow.shader = preload("res://shaders/snow.gdshader")
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 24
		sphere.rings = 12
		sphere.material = _snow
		_meshes["ball"] = sphere
	var ball := MeshInstance3D.new()
	ball.mesh = _meshes["ball"]
	ball.visibility_range_end = 120.0
	return ball


## Adds the next ball, still tiny and on the ground.
func add_ball(where: Vector3) -> MeshInstance3D:
	var ball := make_ball()
	_figure.add_child(ball)
	balls.append(ball)
	ball.position = where
	ball.scale = Vector3.ONE * 0.1
	return ball


func add_part() -> void:
	if is_complete():
		return
	var part := PARTS[parts]
	parts += 1
	if not _meshes.has(part):
		var kit := MeshKit.new()
		_draw(kit, part)
		_meshes[part] = kit.make_mesh()
	var thing := MeshInstance3D.new()
	thing.mesh = _meshes[part]
	thing.visibility_range_end = 60.0
	_figure.add_child(thing)


func is_complete() -> bool:
	return parts >= PARTS.size()


## Everything at once, for a snowman somebody else built.
func finish() -> void:
	while balls.size() < 3:
		add_ball(Vector3.ZERO)
	for i in 3:
		balls[i].position = Vector3.UP * HEIGHTS[i]
		balls[i].scale = Vector3.ONE * SIZES[i]
	while not is_complete():
		add_part()


func make_solid() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.5
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.75
	var body := StaticBody3D.new()
	body.name = "Body"
	body.add_child(collision)
	add_child(body)
	_solid = collision


## Gets smaller as the snow around it goes. Returns true once nothing is left.
func melt(cover: float) -> bool:
	var melted := 1.0 - smoothstep(0.03, 0.40, cover)
	_figure.scale = Vector3(lerpf(1.0, 0.75, melted), lerpf(1.0, 0.12, melted), lerpf(1.0, 0.75, melted))
	if _solid:
		_solid.disabled = melted > 0.6
	return cover < 0.04


## It looks toward -Z, like everybody here.
func _draw(kit: MeshKit, part: String) -> void:
	var coal := Color(0.03, 0.03, 0.035)
	var head := Vector3.UP * HEIGHTS[2]
	match part:
		"arms":
			var bark := Color(0.24, 0.16, 0.10)
			for side: float in [-1.0, 1.0]:
				var hand := Vector3(side * 0.72, 1.24, -0.06)
				kit.bar("plain", Vector3(side * 0.24, 1.0, 0), hand, 0.016, 0.010, 6, bark)
				kit.bar("plain", hand, hand + Vector3(side * 0.10, 0.09, 0.02), 0.009, 0.004, 5, bark)
				kit.bar("plain", hand, hand + Vector3(side * 0.13, 0.0, -0.03), 0.009, 0.004, 5, bark)
				kit.bar("plain", hand - Vector3(side * 0.14, 0.07, 0), hand + Vector3(-side * 0.08, 0.10, 0), 0.008, 0.004, 5, bark)
		"buttons":
			for angle: float in [-0.35, 0.02, 0.38]:
				var out := Vector3(0, sin(angle), -cos(angle))
				var spot := Vector3.UP * HEIGHTS[1] + out * SIZES[1]
				kit.bar("plain", spot - out * 0.01, spot + out * 0.014, 0.024, 0.019, 9, coal)
		"eyes":
			for side: float in [-1.0, 1.0]:
				var out := Vector3(side * 0.36, 0.24, -0.90).normalized()
				kit.bar("plain", head + out * 0.200, head + out * 0.222, 0.024, 0.018, 9, coal)
			for i in 6: # A smile.
				var x := (i - 2.5) / 2.5
				var out := Vector3(x * 0.46, -0.48 + 0.20 * x * x, -0.85).normalized()
				kit.bar("plain", head + out * 0.200, head + out * 0.219, 0.013, 0.010, 7, coal)
		"nose":
			kit.bar("plain", head + Vector3(0, 0.0, -0.18), head + Vector3(0, -0.015, -0.40), 0.030, 0.003, 9, Color(0.93, 0.40, 0.07))
		"scarf":
			var wool := Color(0.66, 0.10, 0.12)
			for i in 16:
				var a := TAU * i / 16.0
				var b := TAU * (i + 1) / 16.0
				kit.bar("cloth", Vector3(cos(a) * 0.20, 1.185, sin(a) * 0.20), Vector3(cos(b) * 0.20, 1.185, sin(b) * 0.20), 0.045, 0.045, 8, wool if i % 4 < 2 else Color(0.86, 0.84, 0.78), false)
			kit.box("cloth", Vector3(0.12, 1.03, -0.275), Vector3(0.10, 0.30, 0.025), wool, Basis(Vector3.RIGHT, 0.12))
		"hat":
			var felt := Color(0.045, 0.045, 0.055)
			var turn := Transform3D(Basis(Vector3.BACK, 0.10), head + Vector3.UP * 0.155)
			kit.bar("cloth", turn.origin, turn * Vector3(0, 0.02, 0), 0.235, 0.235, 22, felt)
			kit.bar("cloth", turn * Vector3(0, 0.02, 0), turn * Vector3(0, 0.25, 0), 0.145, 0.155, 20, felt)
			kit.bar("cloth", turn * Vector3(0, 0.02, 0), turn * Vector3(0, 0.07, 0), 0.150, 0.151, 20, Color(0.60, 0.10, 0.12), false)
