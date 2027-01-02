class_name TreeLights
extends Node3D
## Warm little lights around the trees of the park in winter. All of them together are
## one single thing to draw, so a phone can have them too.

const MIDDLE := Vector2(-3.0, 0.0)
const REACH := 95.0
const EACH := 26               ## Bulbs on one tree.

var _bulbs: MultiMeshInstance3D
var _seasons: Seasons


func build(city: Dictionary) -> void:
	_seasons = Seasons.find(self)
	var spots: Array[Transform3D] = []
	for i in range(0, city.trees.size(), 3):
		var flat := Vector2(city.trees[i], city.trees[i + 1])
		if flat.distance_to(MIDDLE) > REACH or i % 2 == 1:
			continue
		for k in EACH:
			# Around and around, up the trunk.
			var part := k / float(EACH)
			var angle := k * 1.15 + i
			var around := lerpf(0.33, 0.22, part)
			spots.append(Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + 0.5 * (k % 3))),
				Vector3(flat.x + cos(angle) * around, CityBuilder.CURB_HEIGHT + 0.5 + part * 2.3, flat.y + sin(angle) * around)))
	var bulb := SphereMesh.new()
	bulb.radius = 0.022
	bulb.height = 0.044
	bulb.radial_segments = 5
	bulb.rings = 2
	bulb.material = Surfaces.find("lamp_glow")
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = bulb
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	_bulbs = MultiMeshInstance3D.new()
	_bulbs.multimesh = many
	_bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bulbs)


func count() -> int:
	return _bulbs.multimesh.instance_count


func _process(_delta: float) -> void:
	_bulbs.visible = _seasons != null and _seasons.season == "winter"
