class_name SledRide
extends Seat
## The sled that is yours to take. Sit down at the top of the hill and hold on.

const LANE := -4.0
const COMES_BACK := 8.0        ## Seconds until it waits at the top again.

var life: MountainLife
var part := 0.0
var speed := 0.0

var _sled: Node3D
var _gone := 0.0
var _fastest := 0.0


func _ready() -> void:
	super()
	_sled = MountainLife.make_sled(Color(0.62, 0.20, 0.50))
	_sled.position = Vector3(0, 0.24, -0.1)
	add_child(_sled)
	exit = Vector3(-1.0, 0.35, 0.0)
	_place()


func get_prompt() -> String:
	return "Get off" if player else "Ride the sled down"


func get_leave_prompt() -> String:
	return "Jump off"


func get_status() -> String:
	return "%d km/h" % roundi(speed * 3.6)


func can_use(_who: Player) -> bool:
	return part <= 0.0 or player != null


func use(who: Player) -> void:
	super(who)
	if player:
		speed = 1.5
		_fastest = 0.0


func _physics_process(delta: float) -> void:
	if player == null:
		if part > 0.0:
			_gone += delta
			if _gone > COMES_BACK:
				part = 0.0
				_place()
		return
	player.get_model().show_move("sit")
	_gone = 0.0
	# Lean forward to go faster, and put your feet down to brake.
	var push := Input.get_axis("move_back", "move_forward")
	speed = clampf(speed + (MountainLife.slide(life.get_hill(part, LANE), part) + push * 1.5) * delta, 0.5, 14.0)
	_fastest = maxf(_fastest, speed)
	part += speed * delta / MountainLife.HILL_TOP.distance_to(MountainLife.HILL_END)
	_place()
	player.global_position = global_position
	player.get_model().rotation.y = global_rotation.y
	if part >= 1.0:
		var hud := Hud.find(self)
		if hud:
			hud.announce("%d km/h! The sled will be back at the top in a moment." % roundi(_fastest * 3.6))
		speed = 0.0
		stand_up()


func _place() -> void:
	var place := life.get_hill(minf(part, 1.0), LANE)
	global_transform = Transform3D(place.basis, place * Vector3(0, -0.24, 0.1))
	if player == null:
		reset_physics_interpolation()
