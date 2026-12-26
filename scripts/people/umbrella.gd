class_name Umbrella
extends Node3D
## An umbrella that stays upright while its owner walks. The hand follows it, so
## nobody waves it around with every step.

const HAND := Vector3(0.17, 1.17, -0.27)
const COLORS: Array[Color] = [Color(0.05, 0.05, 0.06), Color(0.05, 0.05, 0.06), Color(0.10, 0.16, 0.30), Color(0.50, 0.06, 0.08), Color(0.10, 0.30, 0.22), Color(0.80, 0.62, 0.12)]

static var _meshes := {}

var is_away := false           ## In a car or a room, or while the hand is busy.

var _model: CharacterModel


static func give_to(model: CharacterModel, color := Color.TRANSPARENT) -> Umbrella:
	var umbrella := Umbrella.new()
	umbrella._model = model
	umbrella._draw(color if color.a > 0.0 else COLORS.pick_random())
	model.add_child(umbrella)
	return umbrella


func _draw(color: Color) -> void:
	if not _meshes.has(color):
		var kit := MeshKit.new()
		HandThings.draw_umbrella(kit, color)
		_meshes[color] = kit.make_mesh()
	var cloth := MeshInstance3D.new()
	cloth.mesh = _meshes[color]
	cloth.layers = 1 | EnterableBuilding.INDOOR_LAYER
	cloth.visibility_range_end = 80.0
	# It is drawn with the stick along +Z. Here the stick points up, and leans in a bit.
	cloth.rotation = Vector3(-PI / 2.0 + 0.10, 0.0, 0.0)
	cloth.position = Vector3(-0.08, 0.0, 0.0)
	add_child(cloth)
	position = HAND


func _process(_delta: float) -> void:
	if visible == is_away:
		visible = not is_away
		if is_away:
			_model.hands.let_go("right_hand")
	if visible:
		_model.hands.hold("right_hand", self, Vector3(0.0, -0.02, 0.0))


func _exit_tree() -> void:
	if is_instance_valid(_model) and _model.hands:
		_model.hands.let_go("right_hand")
