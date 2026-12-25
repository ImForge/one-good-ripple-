class_name Flocks
extends Node3D
## Small groups of sparrows and pigeons on the ground. Come close and they fly off
## to another spot nearby, all at once and with a lot of noise.

const FLOCK_SIZE := 7
const SCARE_DISTANCE := 3.4
const FAR := 60.0

## How many groups are around you, for low, medium and high graphics.
@export var amounts: Array[int] = [1, 3, 4]

var flocks: Array[Array] = []

var _walkways: Walkways
var _graphics: Graphics
var _player: Player
var _wait := 0.5


func _ready() -> void:
	_walkways = get_parent().get_node("Walkways")
	_graphics = get_parent().get_node("Graphics")
	_player = get_parent().get_node("Player")


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not _walkways.is_ready():
		return
	_wait = 0.12
	var danger := _player.vehicle.global_position if _player.vehicle else _player.global_position
	var speed := _player.vehicle.linear_velocity.length() if _player.vehicle else _player.get_ground_speed()
	var reach := SCARE_DISTANCE + speed * 0.35
	for flock in flocks:
		var middle := (flock[0] as Bird).home
		if (flock[0] as Bird).is_flying:
			continue
		var distance := middle.distance_to(danger)
		if distance < reach:
			_scare(flock, danger)
		elif distance > FAR:
			_settle(flock, _walkways.find_spot(danger, 25.0, 50.0), false)
	if flocks.size() < amounts[_graphics.level]:
		_add_flock()


func _add_flock() -> void:
	var spot := _walkways.find_spot(_player.global_position, 12.0, 45.0)
	if not spot.is_finite():
		return
	var flock: Array[Bird] = []
	var are_pigeons := flocks.size() % 2 == 0
	for i in FLOCK_SIZE:
		var bird := Bird.new()
		bird.is_pigeon = are_pigeons
		bird.rotation.y = randf() * TAU
		add_child(bird)
		flock.append(bird)
	flocks.append(flock)
	_settle(flock, spot, false)


func _scare(flock: Array, danger: Vector3) -> void:
	var middle := (flock[0] as Bird).home
	Sounds.play("wings", self, middle + Vector3.UP * 0.5, -6.0, 30.0)
	# The best spot out of a few is the one farthest from whatever scared them.
	var best := Vector3.INF
	var farthest := 0.0
	for attempt in 5:
		var spot := _walkways.find_spot(middle, 9.0, 24.0)
		if spot.is_finite() and spot.distance_to(danger) > farthest:
			farthest = spot.distance_to(danger)
			best = spot
	_settle(flock, best, true)


func _settle(flock: Array, spot: Vector3, by_air: bool) -> void:
	if not spot.is_finite():
		return
	for bird: Bird in flock:
		var place := spot + Vector3(randf_range(-1.3, 1.3), 0.0, randf_range(-1.3, 1.3))
		place = _walkways.get_nearest(place)
		place.y = CityBuilder.CURB_HEIGHT
		if by_air:
			bird.fly_to(place)
		else:
			bird.home = place
			bird.global_position = place
