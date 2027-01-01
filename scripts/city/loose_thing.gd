class_name LooseThing
extends RigidBody3D
## A bag, box or ball that real physics moves. Makes a sound when it hits something.

const GROUP := "loose"
const QUIETEST_HIT := 0.9   ## Meters per second. Slower hits make no sound.

var sound := "hit_box"
var floats := 1.6           ## Above 1 it floats, below 1 it sinks.

## Whoever threw it. Until it lands, it knocks people over.
var thrown_by: Node3D

var _speed_before := Vector3.ZERO
var _quiet_for := 2.0       ## Everything settles for a moment at the start.


func _ready() -> void:
	add_to_group(GROUP)
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_hit)


func _physics_process(delta: float) -> void:
	_quiet_for -= delta
	_speed_before = linear_velocity


func _on_hit(other: Node) -> void:
	if thrown_by and other is Person and _speed_before.length() > 3.0:
		(other as Person).hit(clampf(mass * 6.0, 5.0, 25.0), _speed_before.normalized() * clampf(mass * 2.2, 1.2, 6.5), thrown_by)
	if thrown_by and _speed_before.length() > 3.5:
		var breakables := Breakables.find(self)
		if breakables:
			breakables.hit(global_position, _speed_before, mass * _speed_before.length() * 1.5)
	thrown_by = null
	# How much the hit changed our speed says how hard it was.
	var force := maxf((_speed_before - linear_velocity).length(), _speed_before.length() * 0.5)
	if _quiet_for > 0.0 or force < QUIETEST_HIT:
		return
	_quiet_for = 0.12
	Sounds.play(sound, self, global_position, linear_to_db(clampf(force / 6.0, 0.08, 1.0)) - 4.0, 30.0)
