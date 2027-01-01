class_name Curtains
extends Interactable
## A pair of curtains that sway in the draft. Press E to draw them.
##
## They fit any window, in any room. Say where the middle of the hole is on the
## inside of the wall, how big the hole is, and which way the room is:
##
##     Curtains.hang(room, kit, Vector3(0, 1.5, -3), Vector2(1.1, 1.6), Vector3.BACK)
##
## The moving is done by shaders/curtain.gdshader, which also listens to the weather.

const COLORS: Array[Color] = [
	Color(0.90, 0.86, 0.77), Color(0.66, 0.24, 0.20), Color(0.36, 0.48, 0.62),
	Color(0.46, 0.56, 0.42), Color(0.84, 0.66, 0.34), Color(0.72, 0.60, 0.66),
]
const ABOVE := 0.12            ## The rod is this far above the window.
const BELOW := 0.16            ## The cloth ends this far below it.
const BESIDE := 0.15           ## And it reaches this far past each side.
const FROM_WALL := 0.07
const SEE_FROM := 45.0         ## Farther away than this, they aren't drawn.
const SEE_FROM_PHONE := 24.0   ## Rooms unload at 20 meters, so this hides very little.

## Phones get cloth with fewer points and no shadow. It moves and looks the same.
static var is_phone := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

var is_closed := false

var _cloth: MeshInstance3D
var _tween: Tween

static var _mesh: ArrayMesh
static var _material: ShaderMaterial


## Hangs curtains in front of a window. The rod goes into "kit", because it never
## moves. "drawn" is how far they are closed: 0 is open, 1 is closed.
static func hang(parent: Node3D, kit: MeshKit, middle: Vector3, window: Vector2, into_room: Vector3, color := COLORS[0], drawn := 0.0) -> Curtains:
	var curtains := Curtains.new()
	curtains.name = "Curtains"
	curtains.basis = Basis(Vector3.UP.cross(into_room), Vector3.UP, into_room)
	curtains.position = middle + Vector3.UP * (window.y / 2.0 + ABOVE) + into_room * FROM_WALL
	curtains._setup(Vector2(window.x + BESIDE * 2.0, window.y + ABOVE + BELOW), color, drawn)
	parent.add_child(curtains, true)

	var was_solid := kit.collide
	kit.collide = false
	var iron := Color(0.16, 0.14, 0.12)
	var half := curtains.basis.x * (window.x / 2.0 + BESIDE + 0.05)
	kit.bar("painted_metal", curtains.position - half, curtains.position + half, 0.013, 0.013, 6, iron)
	for end: Vector3 in [-half, half]:
		kit.box("painted_metal", curtains.position + end, Vector3.ONE * 0.045, iron, curtains.basis)
		var bracket := curtains.position + end * 0.97
		kit.bar("painted_metal", bracket, bracket - into_room * FROM_WALL, 0.008, 0.008, 4, iron)
	kit.collide = was_solid
	return curtains


## Curtains for every window on one floor of a building.
static func dress_floor(home: EnterableBuilding, root: Node3D, kit: MeshKit, level: int) -> void:
	for side: String in ["front", "right", "back"]:
		var info := home.get_side(side)
		var out: Vector3 = info[2]
		var holes := home.get_holes(side)
		for i in holes.size():
			var look := pick(home, side, i, holes[i])
			if look.is_empty() or get_level(home, holes[i]) != level:
				continue
			var middle: Vector3 = info[0] + info[1] * holes[i].get_center().x + Vector3.UP * holes[i].get_center().y
			hang(root, kit, middle - out * EnterableBuilding.WALL, holes[i].size, -out, COLORS[look.color], look.drawn)


## What hangs in one window of a building: a color, and how far it is drawn. Always
## the same answer for the same window, so the painted glass you see from far away
## matches the real cloth. Nothing for the front door, and nothing for a gym.
static func pick(home: EnterableBuilding, side: String, index: int, hole: Rect2) -> Dictionary:
	var level := get_level(home, hole)
	if (side == "front" and index == 0) or (home.has_gym and level == 0):
		return {}
	var chance := RandomNumberGenerator.new()
	chance.seed = home.seed_value * 31 + level
	# One color for the whole apartment.
	var color := chance.randi() % COLORS.size()
	chance.seed = hash([home.seed_value, side, index])
	var drawn: float = [0.0, 0.0, 0.0, 0.15, 0.4, 1.0][chance.randi() % 6]
	return {color = color, drawn = drawn}


static func get_level(home: EnterableBuilding, hole: Rect2) -> int:
	return floori((hole.get_center().y - EnterableBuilding.FLOOR_Y) / home.story)


func get_prompt() -> String:
	return "Open curtains" if is_closed else "Close curtains"


## Only from inside the room, close by and looking at them. Doors matter more.
func can_use(player: Player) -> bool:
	var offset := to_local(player.global_position + Vector3.UP * 1.1) - focus
	return offset.z > 0.0 and offset.length() < 1.5 and player.get_view_direction().dot(-global_basis.z) > 0.6


func use(_player: Player) -> void:
	set_closed(not is_closed)


func set_closed(closed: bool) -> void:
	is_closed = closed
	Sounds.play("whoosh", self, get_focus(), -16.0, 12.0, 0.7)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_drawn, get_drawn(), 1.0 if closed else 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# The bottom follows a little later, and swings until it hangs still again.
	_tween.parallel().tween_method(_set_swing, 0.0, -0.14 if closed else 0.14, 0.4).set_trans(Tween.TRANS_SINE)
	_tween.tween_method(_set_swing, -0.14 if closed else 0.14, 0.0, 1.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func get_drawn() -> float:
	return _cloth.get_instance_shader_parameter("drawn")


func _set_drawn(drawn: float) -> void:
	_cloth.set_instance_shader_parameter("drawn", drawn)


func _set_swing(swing: float) -> void:
	_cloth.set_instance_shader_parameter("swing", swing)


func _setup(size: Vector2, color: Color, drawn: float) -> void:
	is_closed = drawn > 0.5
	focus = Vector3(0.0, -size.y / 2.0, 0.0)
	_cloth = MeshInstance3D.new()
	_cloth.mesh = _get_mesh()
	_cloth.material_override = _get_material()
	_cloth.layers = EnterableBuilding.INDOOR_LAYER
	_cloth.visibility_range_end = SEE_FROM_PHONE if is_phone else SEE_FROM
	if is_phone:
		_cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The mesh itself is flat and tiny: the shader gives it its real size.
	_cloth.custom_aabb = AABB(Vector3(-size.x / 2.0 - 0.15, -size.y, -0.05), Vector3(size.x + 0.3, size.y, 0.45))
	_cloth.set_instance_shader_parameter("size", size)
	_cloth.set_instance_shader_parameter("cloth", color)
	_set_drawn(drawn)
	_set_swing(0.0)
	add_child(_cloth)


## Two flat grids, one for each half. Shared by all curtains everywhere.
static func _get_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	# Six folds need at least four columns each.
	var columns := 24 if is_phone else 48
	var rows := 5 if is_phone else 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 2:
		for row in rows + 1:
			for column in columns + 1:
				var at := Vector2(float(column) / columns, float(row) / rows)
				tool.set_color(Color(side, 0.0, 0.0))
				tool.set_normal(Vector3.BACK)
				tool.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
				tool.set_uv(at)
				tool.add_vertex(Vector3((side * 2.0 - 1.0) * (1.0 - at.x), -at.y, 0.0))
		var first := side * (rows + 1) * (columns + 1)
		for row in rows:
			for column in columns:
				var corner := first + row * (columns + 1) + column
				# The right half runs the other way, so its triangles do too. Otherwise
				# one half would be lit from behind.
				var steps := [0, 1, columns + 2, 0, columns + 2, columns + 1]
				if side == 1:
					steps.reverse()
				for step: int in steps:
					tool.add_index(corner + step)
	_mesh = tool.commit()
	return _mesh


static func _get_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://shaders/curtain.gdshader")
		_material.set_shader_parameter("weave", load(Surfaces.TEXTURES + "plaster_normal.png"))
	return _material
