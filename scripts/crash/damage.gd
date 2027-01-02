class_name Damage
extends Node3D
## Everything that is broken on one vehicle: dents, scratches, cracked windows, dead lamps
## and a smoking engine. It is only made when something really hits the vehicle, so whole
## cars cost nothing.
##
##     Damage.of(car).hit(where, way, 9.0)
##
## It looks for the meshes under the vehicle by itself. It knows paint from glass by the
## names in surfaces.gd.

const MOST_MARKS := 10         ## The same number as in shaders/crash/marks.gdshaderinc.
const SCRATCHES := preload("res://shaders/crash/scratches.gdshader")
const CRACKS := preload("res://shaders/crash/cracked_glass.gdshader")
## What is outside on a vehicle, by its name in surfaces.gd. Glass comes with its darkness.
const GLASS := {"clear_glass": 0.14, "car_window": 0.22, "engine_glass": 0.10, "car_glass": 0.95}
const LAMPS := {"headlight": 1, "car_red": 1, "lamp_glow": 1, "tail_glow": 1}
const METAL := {
	"car_paint": 1, "car_stripe": 1, "car_chrome": 1, "car_dark": 1, "carbon": 1, "gunmetal": 1, "metal": 1, "painted_metal": 1,
	"lacquer": 1, "enamel": 1, "bare_iron": 1, "cast_iron": 1, "old_iron": 1, "bright_steel": 1,
}
const SOFTEST := 1.2           ## Meters per second. Slower bumps only scratch.

var vehicle: Node3D
## Every scratched place, in meters as seen from the vehicle: {at, wide, way, bad, paint, stuck}.
var marks: Array[Dictionary] = []
## How deep all dents together are, in meters.
var total := 0.0
## 1 is a healthy engine. Hits on the nose bring it down.
var engine := 1.0

var _sheets: Array[Dents.Sheet] = []
var _layers: Array[ShaderMaterial] = []
var _waiting: Array[Dents.Hit] = []
var _task := -1
var _bent: Array = []          ## [sheet, its new mesh], made on the other core.
var _cabin: AABB
var _noise := FastNoiseLite.new()
var _smoke: GPUParticles3D
var _is_bike := false
var _engine_side := 1.0        ## In the nose, or -1 behind the seats.
var _last_scrape := Vector3.INF


## The damage of this vehicle. Made the first time somebody asks.
static func of(body: Node3D) -> Damage:
	var found := find(body)
	if found == null:
		found = Damage.new()
		found.name = "Damage"
		found.vehicle = body
		body.add_child(found)
	return found


## Null if it is still whole.
static func find(body: Node3D) -> Damage:
	return body.get_node_or_null("Damage") as Damage


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 2.6
	_is_bike = vehicle is Bike or (vehicle is TrafficCar and (vehicle as TrafficCar).is_bike())
	var lift := 0.0
	var kind: Variant = vehicle.get("type")
	if kind is String and CarShape.TYPES.has(kind):
		lift = CarShape.read_type(kind, "seat_lift")
		_engine_side = -1.0 if CarShape.read_type(kind, "engine_behind") else 1.0
	_cabin = AABB(Vector3(-0.74, 0.22, -1.5), Vector3(1.48, 1.0 + lift, 2.2))
	if _is_bike:
		_cabin = AABB()


func _exit_tree() -> void:
	if _task != -1:
		Workers.wait_for(_task)
		_task = -1


## Something hit us at this spot in the world, moving this way, and changed our speed by
## "speed" meters per second. "slide" is how it moved along our side, and "paint" its color.
func hit(where: Vector3, way: Vector3, speed: float, slide := Vector3.ZERO, paint := Color(0, 0, 0, 0), wide := 0.0) -> void:
	var back := vehicle.global_transform.affine_inverse()
	var at := back * where
	var into := (back.basis * way).normalized()
	if not into.is_finite() or into == Vector3.ZERO:
		into = -at.normalized()
	# Metal folds in, and hardly ever up or down.
	into = Vector3(into.x, clampf(into.y, -0.5, 0.35), into.z).normalized()
	var bad := clampf(0.15 + speed * 0.075, 0.0, 1.0)
	var along := back.basis * slide
	if along.length() < 0.5:
		# No sliding: scratches point every way a little. Mostly down looks natural.
		along = Vector3(into.z, -0.35, -into.x) * 0.5
	var depth := 0.0
	if speed > SOFTEST:
		var dent := Dents.Hit.new()
		dent.at = at
		dent.way = into
		dent.depth = clampf(0.035 + (speed - SOFTEST) * 0.030, 0.0, 0.46)
		dent.wide = clampf(0.35 + speed * 0.045, 0.35, 1.0) + wide
		if _is_bike:
			dent.depth *= 0.55
			dent.wide = minf(dent.wide, 0.55)
		elif absf(into.x) > 0.7:
			dent.depth = minf(dent.depth, 0.24) # Doors have a beam inside.
		elif absf(into.z) > 0.7:
			dent.wide += 0.35 # The bumper pulls the whole nose in.
		depth = dent.depth
		_waiting.append(dent)
		total += dent.depth
		if into.z * _engine_side < -0.6 and at.z * _engine_side > 0.8 and not _is_bike:
			_hurt_engine(dent.depth)
	# The scratches belong on the bent metal, and that isn't where it was anymore.
	_add_mark(at + into * depth * 0.75, 0.32 + clampf(speed * 0.045, 0.0, 0.55) + wide * 0.5, along.normalized(), bad, paint)
	if speed > 4.0:
		_break_lamps(at, 0.45 + speed * 0.03)
	_show_marks()


## Rubbing along something. Leaves a long scratch, and no dent.
func scrape(where: Vector3, slide: Vector3, paint := Color(0, 0, 0, 0)) -> void:
	var back := vehicle.global_transform.affine_inverse()
	var at := back * where
	if at.distance_to(_last_scrape) < 0.22:
		return
	_last_scrape = at
	_add_mark(at, 0.42, (back.basis * slide).normalized(), clampf(0.30 + slide.length() * 0.03, 0.3, 0.7), paint)
	_show_marks()


## Everything is as good as new again.
func repair() -> void:
	queue_free()
	name = "Repaired"
	for sheet in _sheets:
		if is_instance_valid(sheet.node) and sheet.node.has_meta("whole_mesh"):
			sheet.node.mesh = sheet.node.get_meta("whole_mesh")
			for i in sheet.node.mesh.get_surface_count():
				sheet.node.set_surface_override_material(i, null)
			sheet.node.remove_meta("whole_mesh")
	for lamp: Node in vehicle.find_children("*", "SpotLight3D", true, false):
		if lamp.has_meta("bright"):
			(lamp as SpotLight3D).light_energy = lamp.get_meta("bright")
			lamp.remove_meta("bright")
	if "engine_health" in vehicle:
		vehicle.set("engine_health", 1.0)


func is_settled() -> bool:
	return _task == -1 and _waiting.is_empty()


# ---------- Inside ----------

func _add_mark(at: Vector3, wide: float, way: Vector3, bad: float, paint: Color) -> void:
	# Two hits on the same spot make one worse mark.
	for mark in marks:
		if (mark.at as Vector3).distance_to(at) < 0.20 + 0.25 * float(mark.wide):
			mark.at = (mark.at as Vector3).lerp(at, 0.3)
			mark.wide = minf(maxf(mark.wide, wide) + 0.05, 1.1)
			mark.bad = minf(maxf(mark.bad, bad) + 0.06, 1.0)
			if paint.a > 0.0:
				mark.paint = paint
			return
	if marks.size() >= MOST_MARKS:
		marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.bad > b.bad)
		if marks.back().bad > bad + 0.1:
			return
		marks.pop_back()
	marks.append({at = at, wide = wide, way = way, bad = bad, paint = paint})


func _process(_delta: float) -> void:
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		for pair: Array in _bent:
			var sheet: Dents.Sheet = pair[0]
			if is_instance_valid(sheet.node):
				sheet.node.mesh = pair[1]
		_bent = []
	if _waiting.is_empty():
		return
	_read_sheets()
	var hits := _waiting.duplicate()
	_waiting.clear()
	_task = WorkerThreadPool.add_task(_bend_all.bind(hits), false, "Dent a car")


func _bend_all(hits: Array[Dents.Hit]) -> void:
	var made := []
	for sheet in _sheets:
		var near: Array[Dents.Hit] = []
		for one in hits:
			if Dents.touches(sheet, one):
				near.append(one)
		if near.is_empty():
			continue
		var mesh := Dents.bend(sheet, near, _cabin, _noise)
		if mesh:
			made.append([sheet, mesh])
	_bent = made


## Finds the vehicle's meshes, and gives each one a layer for the scratches.
func _read_sheets() -> void:
	if not _sheets.is_empty():
		return
	var back := vehicle.global_transform.affine_inverse()
	var glass := _find_materials(GLASS)
	var lamps := _find_materials(LAMPS)
	var metal := _find_materials(METAL)
	for node: MeshInstance3D in vehicle.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or not node.mesh is ArrayMesh or _is_left_out(node):
			continue
		var sheet := Dents.read(node, back * node.global_transform)
		node.set_meta("whole_mesh", node.mesh)
		_sheets.append(sheet)
		var scratches := _make_layer(SCRATCHES, sheet.to_car)
		for i in sheet.parts.size():
			var material: Material = sheet.parts[i][0]
			sheet.hard[i] = node.name != &"Inside" and (material in glass or material in lamps or material in metal)
			if not sheet.hard[i]:
				continue # Seats and carpets bend with the doors, but nothing scratches them.
			if material in glass:
				var cracked := _make_layer(CRACKS, sheet.to_car)
				cracked.set_shader_parameter("darkness", GLASS[GLASS.keys()[glass.find(material)]])
				node.set_surface_override_material(i, cracked)
				continue
			var own := material.duplicate() as Material
			if material in lamps:
				var dark := _make_layer(SCRATCHES, sheet.to_car)
				dark.set_shader_parameter("is_lamp", 1.0)
				own.next_pass = dark
			else:
				own.next_pass = scratches
			node.set_surface_override_material(i, own)


## The people inside, the wheels and the mirrors' film keep their shape.
func _is_left_out(node: Node) -> bool:
	while node != vehicle:
		if node is CharacterModel or node is VehicleWheel3D or node is CarMirrors or node is GPUParticles3D or node is Damage:
			return true
		if node is Label3D or (not _is_bike and node.has_meta("wheel")):
			return true
		node = node.get_parent()
	return false


## The names of the mountain car are only known once the mountain has been visited.
func _find_materials(names: Dictionary) -> Array:
	return names.keys().map(func(key: String) -> Material:
		return Surfaces.find(key) if Surfaces.has(key) else null)


func _make_layer(shader: Shader, to_car: Transform3D) -> ShaderMaterial:
	var layer := ShaderMaterial.new()
	layer.shader = shader
	layer.set_shader_parameter("to_car", Projection(to_car))
	_layers.append(layer)
	return layer


func _show_marks() -> void:
	_read_sheets()
	var at := PackedVector4Array()
	var way := PackedVector4Array()
	var paint := PackedVector4Array()
	for i in MOST_MARKS:
		if i >= marks.size():
			at.append(Vector4.ZERO)
			way.append(Vector4.ZERO)
			paint.append(Vector4.ZERO)
			continue
		var mark := marks[i]
		at.append(Vector4(mark.at.x, mark.at.y, mark.at.z, mark.wide))
		way.append(Vector4(mark.way.x, mark.way.y, mark.way.z, mark.bad))
		var color: Color = (mark.paint as Color).srgb_to_linear()
		paint.append(Vector4(color.r, color.g, color.b, mark.paint.a))
	for layer in _layers:
		layer.set_shader_parameter("mark_count", marks.size())
		layer.set_shader_parameter("mark_at", at)
		layer.set_shader_parameter("mark_way", way)
		layer.set_shader_parameter("mark_paint", paint)


func _break_lamps(at: Vector3, reach: float) -> void:
	var back := vehicle.global_transform.affine_inverse()
	for lamp: SpotLight3D in vehicle.find_children("*", "SpotLight3D", true, false):
		if lamp.has_meta("bright") or (back * lamp.global_position).distance_to(at) > reach:
			continue
		lamp.set_meta("bright", lamp.light_energy)
		lamp.light_energy = 0.0
		CrashBits.glass(vehicle, lamp.global_position, 10)


## White steam first. A really bad engine smokes black and has no strength left.
func _hurt_engine(depth: float) -> void:
	engine = maxf(engine - depth * 0.9, 0.0)
	if "engine_health" in vehicle:
		vehicle.set("engine_health", lerpf(0.45, 1.0, clampf(engine * 1.6, 0.0, 1.0)))
	if engine > 0.62:
		return
	if _smoke == null:
		_smoke = CrashBits.make_engine_smoke()
		_smoke.position = Vector3(0.0, 0.95, 1.75 * _engine_side)
		add_child(_smoke)
	CrashBits.color_engine_smoke(_smoke, engine < 0.3)
	_smoke.emitting = true
