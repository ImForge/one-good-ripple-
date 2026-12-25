@tool
class_name TestBlock
extends StaticBody3D
## A solid box for test levels.
##
## Set its size and color in the Inspector. The visible mesh and the collision
## shape are always built from the same size, so they can never disagree.
## "@tool" means this script also runs inside the editor, so you see changes live.

const GRID_SHADER := preload("res://shaders/grid.gdshader")

@export var size := Vector3.ONE:
	set(value):
		size = value
		_rebuild()

@export var color := Color(0.6, 0.6, 0.6):
	set(value):
		color = value
		_rebuild()

var _mesh_instance: MeshInstance3D
var _collision_shape: CollisionShape3D


func _ready() -> void:
	_mesh_instance = MeshInstance3D.new()
	_collision_shape = CollisionShape3D.new()
	add_child(_mesh_instance)
	add_child(_collision_shape)
	_rebuild()


func _rebuild() -> void:
	# The setters above also run while the scene loads, before _ready().
	if _mesh_instance == null:
		return

	var material := ShaderMaterial.new()
	material.shader = GRID_SHADER
	material.set_shader_parameter("base_color", color)

	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	_mesh_instance.mesh = mesh

	var shape := BoxShape3D.new()
	shape.size = size
	_collision_shape.shape = shape
