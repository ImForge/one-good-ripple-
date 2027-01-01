class_name CitySmoke
extends Node3D
## Real smoke over the city: ray marching, as explained in scripts/mountain/README.md.
##
## Chimneys on the roofs smoke, and steam comes out of the manholes. A ray that walks
## through smoke is the most expensive thing in the picture. So there are only a few of
## these clouds, and they move to the closest places that smoke. Farther manholes keep
## their flat steam.

const CHIMNEY_SEEN := 150.0
const MANHOLE_SEEN := 42.0
const MANHOLE_ON_PHONE := 26.0

var _chimneys: Array[RaySmoke] = []
var _steams: Array[RaySmoke] = []
var _at := {}                  ## RaySmoke: the place it smokes from.
var _covered := {}             ## RaySmoke: the flat steam it stands in for.
var _wait := 0.0
var _graphics: Graphics
var _is_light := MountainLook.is_simple() or Handheld.is_on()


func _ready() -> void:
	_graphics = get_tree().get_first_node_in_group("graphics")
	for i in 1 if _is_light else 3:
		_chimneys.append(_add(RaySmoke.make_trail(15.0, 0.42, 2.2, Color(0.70, 0.69, 0.70)), 2.6))
	for i in 1 if _is_light else 2:
		_steams.append(_add(RaySmoke.make_trail(4.6, 0.36, 1.9, Color(0.97, 0.98, 1.0)), 3.4))


func _add(smoke: RaySmoke, thickness: float) -> RaySmoke:
	smoke.set_meta("full", thickness)
	smoke.set_meta("goal", 0.0)
	smoke.set_thickness(0.0)
	add_child(smoke)
	return smoke


## How many clouds can be seen right now.
func count() -> int:
	return (_chimneys + _steams).filter(func(smoke: RaySmoke) -> bool: return smoke.visible).size()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.6
		_choose()
	for smoke: RaySmoke in _at:
		smoke.set_thickness(move_toward(smoke.thickness, smoke.get_meta("goal"), delta * 2.5))


func _choose() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var wind := Weather.find(self).wind if Weather.find(self) else 0.6
	var player := get_tree().get_first_node_in_group("player") as Player
	var is_inside := player != null and player.is_indoors
	_send(_chimneys, [] if is_inside else _find_chimneys(camera), {}, wind)
	var flat := {}
	var manholes := []
	if not is_inside:
		for steam: Node3D in get_tree().get_nodes_in_group("manhole_steam"):
			if steam.global_position.distance_to(camera.global_position) < (MANHOLE_ON_PHONE if _is_light else MANHOLE_SEEN):
				manholes.append(steam.global_position)
				flat[steam.global_position] = steam
	_send(_steams, manholes, flat, wind * 0.6)


func _find_chimneys(camera: Camera3D) -> Array:
	var found := []
	var builder := get_tree().get_first_node_in_group("city_builder")
	var details := builder.get_node_or_null("StreetDetails") as StreetDetails if builder else null
	if details:
		for block: Vector2i in details.houses.chimneys:
			for place: Vector3 in details.houses.chimneys[block]:
				# Behind you nobody sees it.
				if place.distance_to(camera.global_position) < CHIMNEY_SEEN and camera.is_position_in_frustum(place + Vector3.UP * 2.0):
					found.append(place)
	return found


## The closest places win. A cloud only moves after it has faded away.
func _send(clouds: Array[RaySmoke], places: Array, flat: Dictionary, wind: float) -> void:
	var eye := get_viewport().get_camera_3d().global_position
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	var wanted := places.slice(0, clouds.size())
	var free: Array[RaySmoke] = []
	for smoke in clouds:
		smoke.speed = 0.8 + wind * 0.8
		if _at.has(smoke) and _at[smoke] in wanted:
			wanted.erase(_at[smoke])
			smoke.set_meta("goal", smoke.get_meta("full"))
		else:
			smoke.set_meta("goal", 0.0)
			if smoke.thickness <= 0.01:
				free.append(smoke)
				if _covered.has(smoke) and is_instance_valid(_covered[smoke]):
					_covered[smoke].visible = true
				_covered.erase(smoke)
	for smoke in free:
		if wanted.is_empty():
			return
		var place: Vector3 = wanted.pop_front()
		_at[smoke] = place
		# The wind of this city comes from the west.
		smoke.rotation.y = atan2(0.9, 0.5)
		smoke.put(place)
		smoke.set_meta("goal", smoke.get_meta("full"))
		if flat.has(place):
			_covered[smoke] = flat[place]
			flat[place].visible = false
