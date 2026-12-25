class_name BenchSeats
extends Seat
## Every bench in the neighborhood. One node serves them all: it moves to the
## nearest free bench, so hundreds of benches cost nothing.

const LOOK_AGAIN := 0.2

var _crowd: Crowd
var _who: Player
var _wait := 0.0
var _is_near := false


func _ready() -> void:
	super()
	_crowd = get_parent().get_node_or_null("Crowd") as Crowd
	_who = get_parent().get_node("Player")
	exit = Vector3(0.0, 0.05, -0.7)


func can_use(_someone: Player) -> bool:
	return player != null or _is_near


func _physics_process(delta: float) -> void:
	super(delta)
	_wait -= delta
	if player or _wait > 0.0 or not is_instance_valid(_crowd):
		return
	_wait = LOOK_AGAIN
	var bench := _crowd.find_free_bench(_who.global_position, 2.6)
	_is_near = bench != Transform3D.IDENTITY
	if _is_near:
		# A bench faces +Z, and people face -Z.
		global_transform = bench * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
