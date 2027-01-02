extends SceneTree
## Makes the small version of everybody that people/far_crowd.gd shows in the distance.
##
##   godot --headless --path . -s tools/people/bake_far_people.gd
##
## A person up close has 8,500 triangles and a skeleton of 80 bones. The small one has
## about 1,100 triangles and no skeleton at all: where every corner is, in every moment of
## a movement, is written into a picture. The graphics card reads the picture by itself,
## so hundreds of people cost the processor almost nothing.
##
## The picture has one column per corner. Each row is one moment. The top half has the
## places, and the bottom half has which way the surface faces.

const OUT := "res://assets/crowd/"
const SIZE := 0.072            ## Corners closer together than this become one...
const SIZE_FINE := 0.046       ## ...but faces and hands keep more of them.

## Movement: how many moments of it we keep. far_crowd.gdshader has the same numbers.
const CLIPS := {"walk": 12, "talk": 12, "phone": 4, "sit": 4}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_bake_all.call_deferred()


func _bake_all() -> void:
	var total := 0
	for look: Dictionary in Looks.ALL:
		total += _bake(look)
	print("%d people, %d triangles each on average" % [Looks.ALL.size(), total / Looks.ALL.size()])
	quit()


func _bake(look: Dictionary) -> int:
	var body: Node3D = Looks.get_scene(look).instantiate()
	body.rotation.y = PI # Like in character_model.gd: they come facing +Z.
	root.add_child(body)
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var mesh_node: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	var player := AnimationPlayer.new()
	body.add_child(player)
	player.add_animation_library("", CharacterModel._get_library("f" if Looks.is_woman(look) else "m"))
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	# Every corner of the big model, which small corner it joins, and its color.
	var places: Array[Vector3] = []
	var normals: Array[Vector3] = []
	var bones: Array[PackedInt32Array] = []
	var weights: Array[PackedFloat32Array] = []
	var joins := PackedInt32Array()
	var groups := {}
	var colors: Array[Color] = []
	var counts := PackedInt32Array()
	var insides := PackedByteArray() # Teeth and eyeballs must not pull at the face...
	var outside := PackedInt32Array() # ...so we count who in every group is not one of those.
	var spare: Array[Color] = []     # The color of a group that is nothing but those.
	var triangles := {}
	for surface in mesh_node.mesh.get_surface_count():
		var material: BaseMaterial3D = mesh_node.mesh.surface_get_material(surface)
		if material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or material.albedo_texture == null:
			continue # Glasses.
		var arrays := mesh_node.mesh.surface_get_arrays(surface)
		var picture := material.albedo_texture.get_image()
		if picture.is_compressed():
			picture.decompress()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var first := places.size()
		var each: int = arrays[Mesh.ARRAY_BONES].size() / vertices.size()
		var clear := PackedByteArray()
		# The middle of the head, to tell a face from the teeth and eyes inside it.
		var top: float = mesh_node.mesh.get_aabb().end.y
		var middle := Vector3(0.0, top - 0.13 / _get_scale(mesh_node, skeleton), 0.0)
		for i in vertices.size():
			var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i].posmod(1.0)
			var color := picture.get_pixel(mini(int(uv.x * picture.get_width()), picture.get_width() - 1), mini(int(uv.y * picture.get_height()), picture.get_height() - 1))
			clear.append(int(material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and color.a < 0.35))
			var b := PackedInt32Array()
			var w := PackedFloat32Array()
			var strongest := 0
			for k in each:
				b.append(arrays[Mesh.ARRAY_BONES][i * each + k])
				w.append(arrays[Mesh.ARRAY_WEIGHTS][i * each + k])
				if w[k] > w[strongest]:
					strongest = k
			var bone_name := _get_bone_name(mesh_node.skin, skeleton, b[strongest])
			var is_fine := "Head" in bone_name or "Hand" in bone_name or "Finger" in bone_name or "Neck" in bone_name
			var is_solid := material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
			var is_inside := false
			if "Tongue" in bone_name or (is_solid and vertices[i].y > middle.y - 0.1 and "Eye" in bone_name and "Brow" not in bone_name and "Lid" not in bone_name and "Blink" not in bone_name):
				is_inside = true
			elif is_solid and is_fine and absf(vertices[i].y - middle.y) < 0.11 and (arrays[Mesh.ARRAY_NORMAL][i] as Vector3).dot((vertices[i] - middle).normalized()) < 0.0:
				is_inside = true
			var size := SIZE_FINE if is_fine else SIZE
			# An arm that hangs next to the hip must not melt into it.
			var part := "L" if " L " in bone_name else "R" if " R " in bone_name else "M"
			if "Arm" in bone_name or "arm" in bone_name or "Hand" in bone_name or "Finger" in bone_name:
				part += "arm"
			var key := [part, is_fine, (vertices[i] * _get_scale(mesh_node, skeleton) / size).floor()]
			if not groups.has(key):
				groups[key] = groups.size()
				colors.append(Color(0, 0, 0))
				counts.append(0)
				spare.append(color.srgb_to_linear())
				outside.append(0)
			var group: int = groups[key]
			joins.append(group)
			insides.append(int(is_inside))
			outside[group] += int(not is_inside)
			if clear[i] == 0 and not is_inside:
				var linear := color.srgb_to_linear()
				colors[group] += Color(linear.r, linear.g, linear.b, 0.0)
				counts[group] += 1
			places.append(vertices[i])
			normals.append(arrays[Mesh.ARRAY_NORMAL][i])
			bones.append(b)
			weights.append(w)
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, index.size(), 3):
			if clear[index[i]] + clear[index[i + 1]] + clear[index[i + 2]] > 1:
				continue
			var a := joins[first + index[i]]
			var c := joins[first + index[i + 1]]
			var d := joins[first + index[i + 2]]
			if a != c and c != d and a != d and outside[a] + outside[c] + outside[d] > 0:
				var sorted := [a, c, d]
				sorted.sort()
				if not triangles.has(sorted):
					triangles[sorted] = [a, c, d]

	# Only the corners that a triangle really uses.
	var number := {}
	var order := PackedInt32Array()
	var indices := PackedInt32Array()
	for triangle: Array in triangles.values():
		for group: int in triangle:
			if not number.has(group):
				number[group] = order.size()
				order.append(group)
			indices.append(number[group])

	var rows := 0
	for count: int in CLIPS.values():
		rows += count
	var sheet := Image.create(order.size(), rows * 2, false, Image.FORMAT_RGBAH)
	var row := 0
	var rest := PackedVector3Array()
	var stride := 1.2
	var rest_normals := PackedVector3Array()
	for clip: String in CLIPS:
		var move: String = "walk_slow" if clip == "walk" and look.get("elder", false) else "talk_relaxed" if clip == "talk" else clip
		player.play(move)
		if clip == "walk": # How many meters one round of it covers.
			stride = CharacterModel._get_paces()["f" if Looks.is_woman(look) else "m"][move] * player.current_animation_length
		for moment: int in CLIPS[clip]:
			player.seek(player.current_animation_length * moment / float(CLIPS[clip]), true)
			skeleton.force_update_all_bone_transforms()
			var now := _pose(mesh_node, skeleton, places, normals, bones, weights, joins, outside, insides)
			for i in order.size():
				var place: Vector3 = now[0][order[i]]
				var normal: Vector3 = now[1][order[i]]
				sheet.set_pixel(i, row, Color(place.x, place.y, place.z))
				sheet.set_pixel(i, row + rows, Color(normal.x, normal.y, normal.z))
				if row == 0:
					rest.append(place)
					rest_normals.append(normal)
			row += 1

	var corner_numbers := PackedVector2Array()
	var paints := PackedColorArray()
	for i in order.size():
		corner_numbers.append(Vector2(i, 0))
		var paint := colors[order[i]] / counts[order[i]] if counts[order[i]] > 0 else spare[order[i]]
		paints.append(Color(paint.r, paint.g, paint.b, 1.0).linear_to_srgb())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = rest
	arrays[Mesh.ARRAY_NORMAL] = rest_normals
	arrays[Mesh.ARRAY_TEX_UV] = corner_numbers
	arrays[Mesh.ARRAY_COLOR] = paints
	arrays[Mesh.ARRAY_INDEX] = indices
	var small := ArrayMesh.new()
	small.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/far_person.gdshader")
	material.set_shader_parameter("moments", ImageTexture.create_from_image(sheet))
	material.set_shader_parameter("stride", stride)
	small.surface_set_material(0, material)
	ResourceSaver.save(small, OUT + look.file + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-22s %4d corners %4d triangles, %.2f m tall" % [look.file, order.size(), indices.size() / 3, small.get_aabb().end.y])
	root.remove_child(body)
	body.free()
	return indices.size() / 3


## Where every small corner is right now: the middle of all the big ones that joined it.
func _pose(mesh_node: MeshInstance3D, skeleton: Skeleton3D, places: Array[Vector3], normals: Array[Vector3], bones: Array[PackedInt32Array], weights: Array[PackedFloat32Array], joins: PackedInt32Array, outside: PackedInt32Array, insides: PackedByteArray) -> Array:
	var groups := outside.size()
	var skin := mesh_node.skin
	var poses: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(i))
		poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(i))
	var sums := PackedVector3Array()
	var ways := PackedVector3Array()
	var counts := PackedInt32Array()
	sums.resize(groups)
	ways.resize(groups)
	counts.resize(groups)
	for i in places.size():
		if insides[i] and outside[joins[i]] > 0:
			continue
		var place := Vector3.ZERO
		var way := Vector3.ZERO
		for k in bones[i].size():
			var weight := weights[i][k]
			if weight > 0.0:
				var pose := poses[bones[i][k]]
				place += pose * places[i] * weight
				way += pose.basis * normals[i] * weight
		sums[joins[i]] += place
		ways[joins[i]] += way.normalized()
		counts[joins[i]] += 1
	for i in groups:
		sums[i] /= counts[i]
		ways[i] = ways[i].normalized()
	return [sums, ways]


func _get_bone_name(skin: Skin, skeleton: Skeleton3D, bind: int) -> String:
	var bone := skin.get_bind_bone(bind)
	return String(skin.get_bind_name(bind)) if bone < 0 else skeleton.get_bone_name(bone)


## Some models are made in centimeters. We want to compare meters.
func _get_scale(mesh_node: MeshInstance3D, skeleton: Skeleton3D) -> float:
	return roundf(1.75 / mesh_node.mesh.get_aabb().get_longest_axis_size() * 10.0) / 10.0 if mesh_node.mesh.get_aabb().get_longest_axis_size() > 10.0 else 1.0
