class_name Garments
extends Node
## What somebody wears, and what sticks to it: snow, rain, mud and blood.
##
## Everybody has one. It swaps their plain materials for shaders/person.gdshader, and a
## few times a second it asks: is it snowing on them, do they walk through mud, are they
## indoors where snow melts? The shader then draws the answer. All people with the same
## look still share one material, because each of them only brings a few numbers along.

const SNOWS_IN := 40.0         ## Seconds of heavy snowfall until your shoulders are white.
const MELTS_INSIDE := 22.0     ## Seconds until the snow on you is gone indoors,
const MELTS_OUTSIDE := 150.0   ## and out in the cold once it stops snowing.
const SOAKS_IN := 18.0
const DRIES_IN := 90.0
const WASHES_IN := 100.0       ## Seconds of heavy rain that make clothes clean again.
const HEALS_IN := 240.0        ## Seconds until a black eye is gone.
const TICK := 0.4
const FAR := 45.0              ## Nobody sees a stain from farther away.
const SPOTS_SIZE := 128

var snow := 0.0
var wet := 0.0
var mud := 0.0
var blood := 0.0
var snow_on_legs := 0.0
var bruises := 0.0
var bloody_fists := 0.0
var bloody_face := 0.0
## The outfit from outfits.gd, or "" for your own clothes.
var outfit := ""

var _model: CharacterModel
var _who: Node3D
var _meshes: Array[MeshInstance3D] = []
var _own: MeshInstance3D        ## The mesh with the head, and the clothes you came in.
var _other: MeshInstance3D      ## Somebody else's clothes, or null.
var _own_body: Dictionary = {}  ## surface: its material, to put it back on.
var _wait := randf() * TICK
var _roof_wait := 0.0
var _has_roof := false
var _is_new := true
var _last_place := Vector3.INF
var _shown := PackedFloat32Array()
var _way := 0.0                 ## Meters walked since the last look.

static var _looks := {}         ## Materials that are made already.
static var _rest_maps := {}
static var _jobs: Array[RestMapJob] = []
static var _worked_at := -1
static var _shaders := {}
static var _spots: Texture2D
static var _hidden: ShaderMaterial


func setup(model: CharacterModel, body: Node3D) -> void:
	_model = model
	_shown.resize(8)
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var look := _get_look(mesh, surface)
			if look:
				mesh.set_surface_override_material(surface, look)
				if _is_body(mesh.mesh, surface):
					_own = mesh
					_own_body[surface] = look
		_add_mesh(mesh)


func _ready() -> void:
	_who = _model.get_parent() as Node3D


# ---------- Changing clothes ----------

## Puts on an outfit, or your own clothes with "". Snow and stains stay on the old ones.
func wear(new_outfit: String, skin := Outfits.YOUR_SKIN) -> void:
	if new_outfit == outfit or _own == null:
		return
	if _other:
		_meshes.erase(_other)
		_other.queue_free()
		_other = null
	outfit = new_outfit
	for surface: int in _own_body:
		_own.set_surface_override_material(surface, _get_hidden() if outfit else _own_body[surface])
	if outfit:
		_other = _make_clothes(outfit, skin)
	_shown.fill(-1.0)
	_show()


func _make_clothes(what: String, your_skin: Vector3) -> MeshInstance3D:
	var info: Dictionary = Outfits.ALL[what]
	var person: Node3D = Outfits.get_scene(what).instantiate()
	var source: MeshInstance3D
	for mesh: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin:
			source = mesh
	var clothes := MeshInstance3D.new()
	clothes.name = "Clothes"
	clothes.mesh = source.mesh
	clothes.skin = source.skin
	clothes.layers = _own.layers
	clothes.cast_shadow = _own.cast_shadow
	for surface in clothes.mesh.get_surface_count():
		# Only the clothes. His head, hair and glasses stay at home.
		clothes.set_surface_override_material(surface, _get_look(clothes, surface, info, your_skin) if _is_body(clothes.mesh, surface) else _get_hidden())
	_own.add_sibling(clothes)
	clothes.transform = _own.transform
	clothes.skeleton = _own.skeleton
	person.free()
	_add_mesh(clothes)
	return clothes


## Turns somebody into a shop window figure: all one color, and as still as a statue.
func make_dummy(what: String) -> void:
	wear(what, Vector3(0.52, 0.50, 0.47))
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color(0.75, 0.74, 0.72)
	plastic.roughness = 0.45
	for surface in _own.mesh.get_surface_count():
		if not _own_body.has(surface):
			_own.set_surface_override_material(surface, plastic)


func _add_mesh(mesh: MeshInstance3D) -> void:
	_meshes.append(mesh)
	mesh.set_instance_shader_parameter("luck", fmod(get_instance_id() * 0.0137, 1.0))


# ---------- What happens to them ----------

## A fist, a foot or a ball hits them. Only real hits draw blood.
func take_hit(damage: float) -> void:
	bruises = minf(bruises + damage / 90.0, 1.0)
	if damage < 5.0:
		return
	bloody_face = minf(bloody_face + damage / 110.0, 1.0)
	blood = minf(blood + damage / 140.0, 1.0)
	_show()


## Some of it ends up on whoever hit them.
func bloody_hands(damage: float) -> void:
	bloody_fists = minf(bloody_fists + damage / 160.0, 1.0)
	blood = minf(blood + damage / 900.0, 0.45)
	_show()


## Flat on the ground, in whatever lies there.
func fall_down() -> void:
	if _is_sheltered():
		return
	if Seasons.get_cover(self) > 0.3:
		add_snow(0.45)
		snow_on_legs = maxf(snow_on_legs, 0.7)
	else:
		mud = minf(mud + 0.18 + 0.25 * Weather.get_wet(self), 1.0)
	_show()


func add_snow(amount: float) -> void:
	snow = minf(snow + amount, 1.0)
	_show()


## Everything off the clothes. "skin" also cleans the face and the hands.
func clean(skin := true) -> void:
	mud = 0.0
	blood = 0.0
	if skin:
		bloody_face = 0.0
		bloody_fists = 0.0
	_show()


## Plasters and something cold on that eye.
func patch_up() -> void:
	bruises = 0.0
	bloody_face = 0.0
	bloody_fists = 0.0
	_show()


## What belongs to the clothes and not to you. Wardrobe keeps it while they hang there.
func get_dirt() -> Dictionary:
	return {snow = 0.0, wet = wet * 0.5, mud = mud, blood = blood, snow_on_legs = 0.0}


func set_dirt(dirt: Dictionary) -> void:
	for what: String in ["snow", "wet", "mud", "blood", "snow_on_legs"]:
		set(what, dirt.get(what, 0.0))
	_show()


func get_dirtiness() -> float:
	return maxf(mud, maxf(blood, bloody_face))


# ---------- A few times a second ----------

func _physics_process(delta: float) -> void:
	_work_a_little()
	_wait -= delta
	if _wait > 0.0 or _who == null:
		return
	_wait += TICK
	_roof_wait -= TICK
	var here := _who.global_position
	_way = here.distance_to(_last_place) if _last_place.is_finite() else 0.0
	_last_place = here
	if _way > 8.0: # A jump to another place is no walk.
		_way = 0.0
	_let_it_act(TICK)
	_show()


func _let_it_act(seconds: float) -> void:
	var falling := Weather.get_snow(self)
	var rain := Weather.get_rain(self)
	var cover := Seasons.get_cover(self)
	var ground_wet := Weather.get_wet(self)
	if falling + rain + cover + ground_wet + snow + wet + mud + blood + snow_on_legs + bruises + bloody_face + bloody_fists < 0.01 and not _who is Player:
		return
	var is_dry := _is_sheltered()
	if _is_new:
		# They have been out here for a while already when you first see them.
		_is_new = false
		if _who is Person and not is_dry:
			snow = falling * randf_range(0.3, 0.8)
			snow_on_legs = cover * randf_range(0.2, 0.7)
			wet = rain * randf_range(0.3, 0.9)
			mud = ground_wet * randf_range(0.0, 0.25)
	var share := 0.12 if _has_umbrella() else 1.0
	if is_dry:
		var gone := minf(snow, seconds / MELTS_INSIDE)
		snow -= gone
		wet = minf(wet + gone * 0.5, 1.0)
		snow_on_legs = move_toward(snow_on_legs, 0.0, seconds / MELTS_INSIDE)
		wet = move_toward(wet, 0.0, seconds / DRIES_IN) if gone == 0.0 else wet
	else:
		if falling > 0.05:
			snow = move_toward(snow, maxf(snow, 0.92 * share), seconds * falling / SNOWS_IN * share)
		else:
			snow = move_toward(snow, 0.0, seconds / (MELTS_OUTSIDE if cover > 0.3 else MELTS_INSIDE))
		if rain > 0.05:
			wet = move_toward(wet, maxf(wet, share), seconds * rain / SOAKS_IN * share)
			snow = move_toward(snow, 0.0, seconds * rain / 10.0)
			_wash(seconds * rain * share / WASHES_IN)
		else:
			wet = move_toward(wet, 0.0, seconds / DRIES_IN)
		_walk_through(cover, ground_wet, seconds)
	if _who is Player and (_who as Player).in_water:
		wet = move_toward(wet, 0.8, seconds / 2.0)
		snow_on_legs = 0.0
		_wash(seconds / 7.0)
	bruises = move_toward(bruises, 0.0, seconds / HEALS_IN)
	bloody_face = move_toward(bloody_face, 0.0, seconds / (HEALS_IN * 1.5))
	bloody_fists = move_toward(bloody_fists, 0.0, seconds / HEALS_IN)


## Every meter on foot leaves something on your shoes and legs.
func _walk_through(cover: float, ground_wet: float, seconds: float) -> void:
	if cover > 0.3:
		snow_on_legs = move_toward(snow_on_legs, maxf(snow_on_legs, minf(cover, 0.9)), _way * 0.025)
	else:
		snow_on_legs = move_toward(snow_on_legs, 0.0, seconds / MELTS_INSIDE)
	# Dust in dry weather, and splashes when it is wet. Running splashes more.
	var speed := _way / seconds
	var most := 0.20 + 0.35 * ground_wet
	if mud < most and cover < 0.3:
		mud = minf(mud + _way * (0.0004 + 0.0035 * ground_wet) * (2.0 if speed > 4.0 else 1.0), most)


func _wash(amount: float) -> void:
	mud = move_toward(mud, 0.0, amount)
	blood = move_toward(blood, 0.0, amount)
	bloody_face = move_toward(bloody_face, 0.0, amount)
	bloody_fists = move_toward(bloody_fists, 0.0, amount)


## Under a roof, in a car, or in a room.
func _is_sheltered() -> bool:
	if _who is Player:
		var player := _who as Player
		if player.is_indoors or (player.vehicle and not player.vehicle is Bike):
			return true
	if _roof_wait <= 0.0 and _who.is_inside_tree():
		_roof_wait = 1.2 if _who is Player else 4.0
		var from := _who.global_position + Vector3.UP * 1.9
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 14.0, CityBuilder.LAYER_WORLD)
		_has_roof = not _who.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	return _has_roof


func _has_umbrella() -> bool:
	for child in _model.get_children():
		if child is Umbrella:
			return not (child as Umbrella).is_away
	return false


## Tells the graphics card, but only when there is something new to see.
func _show() -> void:
	var now := PackedFloat32Array([snow, wet, mud, blood, snow_on_legs, bruises, bloody_fists, bloody_face])
	var change := 0.0
	for i in 8:
		change = maxf(change, absf(now[i] - _shown[i]))
	if change < 0.012:
		return
	if _who and not _who is Player and _who.is_inside_tree():
		var camera := _who.get_viewport().get_camera_3d()
		if camera and camera.global_position.distance_to(_who.global_position) > FAR:
			return
	_shown = now
	for mesh in _meshes:
		mesh.set_instance_shader_parameter("stains", Vector4(snow, wet, mud, blood))
		mesh.set_instance_shader_parameter("marks", Vector4(snow_on_legs, bruises, bloody_fists, bloody_face))


# ---------- Materials ----------

static func _is_body(mesh: Mesh, surface: int) -> bool:
	var material := mesh.surface_get_material(surface)
	return material != null and material.resource_name == "body"


## The same picture as before in our own shader, or null to leave it alone.
static func _get_look(from: MeshInstance3D, surface: int, outfit_info := {}, your_skin := Vector3.ZERO) -> Material:
	var mesh := from.mesh
	# Somebody may have given this person a nicer material than the file has.
	var plain := from.get_surface_override_material(surface) as BaseMaterial3D
	if plain == null:
		plain = mesh.surface_get_material(surface) as BaseMaterial3D
	if plain == null or plain.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		return null # Real glass, like a pair of glasses.
	var key := [mesh, surface, your_skin, plain.albedo_color, plain.rim if plain.rim_enabled else 0.0]
	if _looks.has(key):
		return _looks[key]
	var is_see_through := plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var look := ShaderMaterial.new()
	look.shader = _get_shader(is_see_through, plain.roughness_texture != null, plain.rim_enabled)
	look.resource_name = plain.resource_name
	look.set_shader_parameter("color_map", plain.albedo_texture)
	look.set_shader_parameter("normal_map", plain.normal_texture if plain.normal_enabled else null)
	look.set_shader_parameter("tint", plain.albedo_color)
	look.set_shader_parameter("dullness", plain.roughness)
	if plain.roughness_texture:
		look.set_shader_parameter("grain_map", plain.roughness_texture)
		look.set_shader_parameter("metal", plain.metallic if plain.metallic_texture else 0.0)
	if plain.rim_enabled:
		look.set_shader_parameter("rim", Vector2(plain.rim, plain.rim_tint))
	look.set_shader_parameter("cutoff", plain.alpha_scissor_threshold)
	look.set_shader_parameter("is_head", plain.resource_name != "body")
	look.set_shader_parameter("spots", _get_spots())
	_add_rest_map(look, from, surface, not outfit_info.is_empty())
	if not outfit_info.is_empty():
		look.set_shader_parameter("bare", outfit_info.bare)
		look.set_shader_parameter("skin_from", outfit_info.skin)
		look.set_shader_parameter("skin_to", your_skin)
	_looks[key] = look
	return look


## One shader, with parts that only some people need. Leaving them out is faster.
static func _get_shader(is_see_through: bool, has_grain: bool, has_rim: bool) -> Shader:
	var parts := ("#define SEE_THROUGH\n" if is_see_through else "") + ("#define GRAIN\n" if has_grain else "") + ("#define RIM_LIGHT\n" if has_rim else "")
	if parts.is_empty():
		return preload("res://shaders/person.gdshader")
	if not _shaders.has(parts):
		var shader := Shader.new()
		shader.code = preload("res://shaders/person.gdshader").code.replace("shader_type spatial;", "shader_type spatial;\n" + parts)
		_shaders[parts] = shader
	return _shaders[parts]


static func _get_hidden() -> ShaderMaterial:
	if _hidden == null:
		_hidden = ShaderMaterial.new()
		_hidden.shader = preload("res://shaders/hidden.gdshader")
	return _hidden


static func _get_spots() -> Texture2D:
	if _spots == null:
		var noise := FastNoiseLite.new()
		noise.seed = 7
		noise.frequency = 0.045
		noise.fractal_octaves = 3
		var image := noise.get_seamless_image(SPOTS_SIZE, SPOTS_SIZE)
		image.generate_mipmaps()
		_spots = ImageTexture.create_from_image(image)
	return _spots


## A picture that holds numbers instead of colors: for every corner of the mesh, where it
## is when nobody moves, which way it faces, and whether it belongs to a hand, arm or leg.
##
## Going through thousands of corners takes a few thousandths of a second, and on a phone
## that is a visible stutter. So it waits in a line, and every frame does a small part.
## Clothes you just put on can't wait, because without it your hands have the wrong color.
static func _add_rest_map(look: ShaderMaterial, from: MeshInstance3D, surface: int, now: bool) -> void:
	var key := [from.mesh, surface]
	if _rest_maps.has(key):
		look.set_shader_parameter("rest_map", _rest_maps[key])
		look.set_shader_parameter("is_ready", true)
		return
	for waiting in _jobs:
		if waiting.mesh == from.mesh and waiting.surface == surface and not now:
			waiting.looks.append(look)
			return
	var job := RestMapJob.new()
	job.looks.append(look)
	job.mesh = from.mesh
	job.surface = surface
	for i in from.skin.get_bind_count():
		var bone := String(from.skin.get_bind_name(i))
		var is_arm := "Hand" in bone or "Finger" in bone or "arm" in bone.to_lower()
		var is_leg := "Calf" in bone or "Thigh" in bone or "Foot" in bone or "Toe" in bone
		job.is_hand.append(1.0 if "Hand" in bone or "Finger" in bone else 0.0)
		job.is_limb.append(1.0 if is_arm else -1.0 if is_leg else 0.0)
	if now:
		while not job.work():
			pass
		_rest_maps[key] = job.looks[0].get_shader_parameter("rest_map")
	else:
		_jobs.append(job)


## Called by everybody, but only the first one in each frame does something.
static func _work_a_little() -> void:
	if _jobs.is_empty() or _worked_at == Engine.get_physics_frames():
		return
	_worked_at = Engine.get_physics_frames()
	var job: RestMapJob = _jobs[0]
	if job.work():
		_rest_maps[[job.mesh, job.surface]] = job.looks[0].get_shader_parameter("rest_map")
		_jobs.pop_front()


class RestMapJob:
	const AT_ONCE := 350

	var looks: Array[ShaderMaterial] = []
	var mesh: Mesh
	var surface := 0
	var is_hand := PackedFloat32Array()
	var is_limb := PackedFloat32Array()
	var _points := PackedVector3Array()
	var _normals: PackedVector3Array
	var _bones: PackedInt32Array
	var _weights: PackedFloat32Array
	var _numbers := PackedFloat32Array()
	var _next := 0

	## Does the next few corners. Returns true when the picture is finished.
	func work() -> bool:
		if _points.is_empty():
			var arrays := mesh.surface_get_arrays(surface)
			_points = arrays[Mesh.ARRAY_VERTEX]
			_normals = arrays[Mesh.ARRAY_NORMAL]
			_bones = arrays[Mesh.ARRAY_BONES]
			_weights = arrays[Mesh.ARRAY_WEIGHTS]
			_numbers.resize(128 * ceili(_points.size() / 64.0) * 4)
		var per_point := _bones.size() / _points.size()
		var last := mini(_next + AT_ONCE, _points.size())
		for i in range(_next, last):
			var hand := 0.0
			var limb := 0.0
			for k in range(i * per_point, (i + 1) * per_point):
				var weight := _weights[k]
				if weight > 0.0:
					hand += is_hand[_bones[k]] * weight
					limb += is_limb[_bones[k]] * weight
			# The files have Z up and -Y to the front. We want Y up and +Z to the front.
			var at := i * 8
			_numbers[at] = _points[i].x
			_numbers[at + 1] = _points[i].z
			_numbers[at + 2] = -_points[i].y
			_numbers[at + 3] = hand
			_numbers[at + 4] = _normals[i].x
			_numbers[at + 5] = _normals[i].z
			_numbers[at + 6] = -_normals[i].y
			_numbers[at + 7] = limb
		_next = last
		if _next < _points.size():
			return false
		var image := Image.create_from_data(128, _numbers.size() / 512, false, Image.FORMAT_RGBAF, _numbers.to_byte_array())
		image.convert(Image.FORMAT_RGBAH) # Half the memory, and still exact to a millimeter.
		var picture := ImageTexture.create_from_image(image)
		for look in looks:
			look.set_shader_parameter("rest_map", picture)
			look.set_shader_parameter("is_ready", true)
		return true
