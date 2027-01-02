class_name Dents
extends RefCounted
## Bends metal. Every mesh is a long list of corners, and a dent just moves the corners near
## the hit inward. There is no hand-made "broken" version of any car, so every crash looks
## different, and new cars can be damaged without extra work.
##
## Going through 25,000 corners takes a moment, so that runs on another processor core and
## the bent shape appears a few frames after the bang.

const DEEPEST := 0.50          ## Meters. No corner ever moves farther than this.

## One hit, in meters and as seen from the vehicle: the front is +Z.
class Hit:
	var at: Vector3
	var way: Vector3           ## Into the metal. Its length is 1.
	var depth: float
	var wide: float            ## How far to the sides the metal is pulled in.

## One mesh of the vehicle.
class Sheet:
	var node: MeshInstance3D
	var to_car: Transform3D
	var parts: Array           ## [material, arrays], as the mesh is now.
	var whole: Array[PackedVector3Array] = [] ## Where every corner was before the first hit.
	var box: AABB              ## Around it, as seen from the vehicle.
	var hard: Array[bool] = [] ## Which parts are outside: metal, glass and lamps. The rest is soft.


static func read(node: MeshInstance3D, to_car: Transform3D) -> Sheet:
	var sheet := Sheet.new()
	sheet.node = node
	sheet.to_car = to_car
	sheet.box = to_car * node.mesh.get_aabb()
	for i in node.mesh.get_surface_count():
		var arrays := node.mesh.surface_get_arrays(i)
		sheet.parts.append([node.mesh.surface_get_material(i), arrays])
		sheet.whole.append(arrays[Mesh.ARRAY_VERTEX])
		sheet.hard.append(true)
	return sheet


## Does this hit reach this mesh at all?
static func touches(sheet: Sheet, hit: Hit) -> bool:
	return sheet.box.grow(hit.wide + hit.depth).has_point(hit.at)


## Runs on another core. Returns the bent mesh, or null if nothing moved. "cabin" is the room
## for the people: nothing in there gets crushed.
static func bend(sheet: Sheet, hits: Array[Hit], cabin: AABB, noise: FastNoiseLite) -> ArrayMesh:
	var back := sheet.to_car.affine_inverse()
	var has_moved := false
	for s in sheet.parts.size():
		var arrays: Array = sheet.parts[s][1]
		if arrays[Mesh.ARRAY_INDEX] != null:
			continue # Every car here is made of loose triangles. Anything else stays as it is.
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var whole := sheet.whole[s]
		var part_moved := false
		var is_soft := not sheet.hard[s]
		for hit in hits:
			var reach := (hit.wide + hit.depth * 3.0 + 0.3) ** 2
			for i in range(0, corners.size(), 3):
				var a := sheet.to_car * corners[i]
				if a.distance_squared_to(hit.at) > reach:
					continue
				var old := [corners[i], corners[i + 1], corners[i + 2]]
				var flat_before := (old[2] - old[0] as Vector3).cross(old[1] - old[0]).normalized()
				var any := false
				for k in 3:
					var spot: Vector3 = sheet.to_car * (old[k] as Vector3)
					var push := _get_push(spot, hit, cabin, noise, is_soft)
					if push.length_squared() < 1e-7:
						continue
					any = true
					var first := sheet.to_car * whole[i + k]
					corners[i + k] = back * (first + (spot + push - first).limit_length(DEEPEST))
				if not any:
					continue
				part_moved = true
				# The light has to follow the bent metal: turn each normal as its triangle turned.
				var flat_after := (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i]).normalized()
				if flat_before != Vector3.ZERO and flat_after != Vector3.ZERO:
					for k in 3:
						var turned := normals[i + k] + (flat_after - flat_before)
						if turned.length_squared() > 0.01:
							normals[i + k] = turned.normalized()
		if part_moved:
			arrays[Mesh.ARRAY_VERTEX] = corners
			arrays[Mesh.ARRAY_NORMAL] = normals
			has_moved = true
	if not has_moved:
		return null
	var mesh := ArrayMesh.new()
	for part: Array in sheet.parts:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[1])
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[0])
	return mesh


## How far one corner moves.
static func _get_push(spot: Vector3, hit: Hit, cabin: AABB, noise: FastNoiseLite, is_soft: bool) -> Vector3:
	var offset := spot - hit.at
	var along := offset.dot(hit.way)
	var side := offset - hit.way * along
	if absf(hit.way.z) > 0.7:
		side.y *= 0.45 # A wall pushes the whole nose in, from the bumper up to the lid.
	elif is_soft:
		side *= 0.3 # The lining of a door is one stiff board. It moves as a whole.
	var aside := side.length() / hit.wide
	# The metal behind gives way too, but less and less. It never folds through itself,
	# because that takes three times as long as the dent is deep.
	var long := hit.depth * 3.0 + 0.2
	if aside >= 1.0 or along >= long:
		return Vector3.ZERO
	var part := (1.0 - smoothstep(0.30, 1.0, aside)) * (1.0 - smoothstep(0.0, long, along))
	if cabin.has_point(spot):
		part *= lerpf(0.10, 1.0, smoothstep(0.50, 0.70, absf(spot.x))) # The doors do give way.
	var crumple := noise.get_noise_3dv(spot)
	var push := hit.way * hit.depth * part * (1.0 + 0.55 * crumple)
	# A hit on the nose or the tail makes the lid above it fold up.
	if absf(hit.way.z) > 0.7 and hit.depth > 0.08 and along > 0.0 and spot.y > hit.at.y + 0.12:
		push.y += hit.depth * 0.55 * sin(PI * along / long) * (1.0 - aside) * (1.0 + crumple)
	return push
