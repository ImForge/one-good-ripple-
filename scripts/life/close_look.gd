class_name CloseLook
extends Camera3D
## Leans in for a good view of something small, like a chessboard, and back out again.
##
##     _look = CloseLook.begin(self, Vector3(0, 1.8, -1), Vector3(0, 0.8, 0))
##     _look.end()
##
## Walking away also ends it. Places are measured from the middle of the scene.

signal ended

const SECONDS := 0.55
const TOO_FAR := 3.4

var _rig: Camera3D             ## The camera we took over from.
var _goal: Transform3D
var _share := 0.0              ## 0 is the normal view, and 1 is all the way there.
var _is_ending := false
var _act: Act
var _hidden: CharacterModel   ## Your body, if we had to hide it.


## With "through_your_eyes", your own body is out of the picture.
static func begin(act: Act, from: Vector3, at: Vector3, through_your_eyes := false) -> CloseLook:
	var look := CloseLook.new()
	look._act = act
	look._rig = act.player.get_node("CameraRig/Camera3D")
	look._goal = act.global_transform * Transform3D(Basis.looking_at(at - from), from)
	look.fov = look._rig.fov
	look.cull_mask = look._rig.cull_mask
	look.near = 0.05
	look.top_level = true
	look.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	act.add_child(look)
	look.global_transform = look._rig.global_transform
	look.make_current()
	if through_your_eyes:
		look._hidden = act.player.get_model()
		look._hidden.show_only_in_mirrors(true)
	return look


func end() -> void:
	if not _is_ending:
		_is_ending = true
		_show_body()
		ended.emit()


func _process(delta: float) -> void:
	if not _is_ending and (_act.get_player_distance() > TOO_FAR or _act.player.vehicle):
		end()
	_share = move_toward(_share, 0.0 if _is_ending else 1.0, delta / SECONDS)
	global_transform = _rig.global_transform.interpolate_with(_goal, smoothstep(0.0, 1.0, _share))
	if _is_ending and _share == 0.0:
		queue_free()


func _show_body() -> void:
	var rig := _rig.get_parent() as CameraRig if is_instance_valid(_rig) else null
	if is_instance_valid(_hidden) and rig and not rig.first_person:
		_hidden.show_only_in_mirrors(false)
	_hidden = null


func _exit_tree() -> void:
	_show_body()
	if current and is_instance_valid(_rig) and _rig.is_inside_tree():
		_rig.make_current()
