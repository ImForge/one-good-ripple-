class_name Ironwork
extends Node3D
## Bolts, rivets and screws on the iron of the street: procedural modeling, bolt by bolt.
##
## There are about 4,000 hydrants, lamps, benches and boxes in the city, with more than
## 60,000 bolts on them. You only see a bolt from a few steps away. So this looks around
## you three times a second, and puts bolts on what is close. All of them together are one
## job for the graphics card (GPU instancing).

const SEEN := 15.0
const SEEN_ON_PHONE := 9.0
const MOST := 900
const MOST_ON_PHONE := 350

var _bolts: MultiMeshInstance3D
var _plans := {}               ## Kind: where its bolts are, on the thing itself.
var _last := Vector3.INF
var _wait := 0.0
var _is_light := MountainLook.is_simple() or Handheld.is_on()


func _ready() -> void:
	for kind: String in ["hydrant", "lamp", "park_lamp", "bench", "bin", "mailbox", "news_boxes", "parking_meter"]:
		_plans[kind] = _plan(kind)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Bolts._get_mesh(false)
	many.instance_count = MOST_ON_PHONE if _is_light else MOST
	many.visible_instance_count = 0
	many.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	_bolts = MultiMeshInstance3D.new()
	_bolts.name = "Bolts"
	_bolts.multimesh = many
	_bolts.material_override = Surfaces.find("steel")
	_bolts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bolts)


## How many bolts are drawn right now.
func count() -> int:
	return _bolts.multimesh.visible_instance_count


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.33
	var camera := get_viewport().get_camera_3d()
	var breakables := Breakables.find(self)
	if camera == null or breakables == null:
		return
	var number := 0
	var many := _bolts.multimesh
	for thing in breakables.get_near(camera.global_position, SEEN_ON_PHONE if _is_light else SEEN):
		for spot: Transform3D in _plans.get(thing.kind, []):
			if number >= many.instance_count:
				break
			many.set_instance_transform(number, thing.place * spot)
			number += 1
	many.visible_instance_count = number


## The numbers come from the shapes in street_props.gd and detail_shapes.gd.
func _plan(kind: String) -> Array[Transform3D]:
	var bolts := Bolts.new()
	match kind:
		"hydrant":
			bolts.ring(Vector3(0, 0.08, 0), Vector3.UP, 0.160, 6, 0.013)
			bolts.ring(Vector3(0, 0.63, 0), Vector3.UP, 0.147, 8, 0.009)
			bolts.add(Vector3(0, 0.42, 0.21), Vector3.BACK, 0.030)
			for side: float in [-1.0, 1.0]:
				bolts.add(Vector3(0.2 * side, 0.44, 0), Vector3.RIGHT * side, 0.022)
		"lamp":
			bolts.ring(Vector3(0, 0.0, 0), Vector3.UP, 0.275, 4, 0.022)
			bolts.ring(Vector3(0, 0.25, 0), Vector3.UP, 0.172, 8, 0.013)
			for y: float in [0.45, 0.85]: # The little door for the cables.
				bolts.add(Vector3(0, y, lerpf(0.15, 0.10, (y - 0.25) / 0.75)), Vector3.BACK, 0.010)
		"park_lamp":
			bolts.ring(Vector3(0, 0.12, 0), Vector3.UP, 0.148, 6, 0.012)
		"bench":
			for x: float in [-0.75, 0.0, 0.75]:
				for i in 4:
					bolts.add(Vector3(x, 0.4675, -0.12 + i * 0.115), Vector3.UP, 0.009)
				for i in 3:
					bolts.add(Vector3(x, 0.60 + i * 0.13, -0.184 - i * 0.024), Vector3(0, 0.18, 1).normalized(), 0.009)
		"bin":
			for y: Vector2 in [Vector2(0.45, 0.283), Vector2(0.88, 0.318)]:
				for i in 6:
					var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0)
					bolts.add(Vector3(0, y.x, 0) + out * y.y, out, 0.008)
		"mailbox":
			for side: float in [-1.0, 1.0]:
				bolts.row(Vector3(0.235 * side, 0.20, 0.25), Vector3(0.235 * side, 0.92, 0.25), Vector3.BACK, 6, 0.009)
				bolts.row(Vector3(0.27 * side, 0.20, 0.215), Vector3(0.27 * side, 0.92, 0.215), Vector3.RIGHT * side, 6, 0.009)
				bolts.row(Vector3(0.27 * side, 0.20, -0.215), Vector3(0.27 * side, 0.92, -0.215), Vector3.RIGHT * side, 6, 0.009)
		"news_boxes":
			for i in 3:
				for side: float in [-0.19, 0.19]:
					for y: float in [0.34, 0.98]:
						bolts.add(Vector3((i - 1) * 0.5 + side, y, 0.20), Vector3.BACK, 0.009)
						bolts.add(Vector3((i - 1) * 0.5 + side, y, -0.20), Vector3.FORWARD, 0.009)
		"parking_meter":
			for side: float in [-1.0, 1.0]:
				for x: float in [-0.14, 0.14]:
					for y: float in [0.06, 1.19]:
						bolts.add(Vector3(x, y, 0.13 * side), Vector3.BACK * side, 0.010)
	return bolts._places
