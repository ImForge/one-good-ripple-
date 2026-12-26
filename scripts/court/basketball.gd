class_name Basketball
extends Node3D
## The ball of a game: in someone's hand, bouncing, on its way to somebody, on its way
## to the basket, or loose. It is not a physics body, because a shot has to go exactly
## where the shooter's luck says.

enum State { HELD, PASS, SHOT, LOOSE }

const RADIUS := 0.12
const GRAVITY := 9.8

var state := State.LOOSE
var velocity := Vector3.ZERO
var court: Court
var goes_in := false

var _bounce := 0.0
var _flight := 0.0             ## Seconds since it left the hands.
var _arrives := 0.0
var _quiet := 0.0

static var _mesh: SphereMesh


static func make_mesh() -> SphereMesh:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = RADIUS
		_mesh.height = RADIUS * 2.0
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://shaders/basketball.gdshader")
		_mesh.material = skin
	return _mesh


func _ready() -> void:
	var look := MeshInstance3D.new()
	look.mesh = make_mesh()
	look.visibility_range_end = 90.0
	add_child(look)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Bounces under a hand, twice as fast on the run.
func dribble(hand: Vector3, floor_height: float, pace: float, delta: float) -> void:
	state = State.HELD
	var before := _bounce
	_bounce = fmod(_bounce + delta * (1.75 + pace * 0.12), 1.0)
	var high := 1.0 - absf(_bounce * 2.0 - 1.0)  # 0 in the hand and 1 on the floor.
	var low := floor_height + RADIUS
	global_position = Vector3(hand.x, lerpf(maxf(hand.y - 0.10, low + 0.3), low, high * high), hand.z)
	_spin(pace, delta)
	if before < 0.5 and _bounce >= 0.5:
		Sounds.play("hit_ball", self, global_position, -9.0, 28.0)


func hold(hand: Vector3) -> void:
	state = State.HELD
	_bounce = 0.0
	global_position = hand


## A flat pass that arrives after a moment.
func pass_to(goal: Vector3) -> void:
	state = State.PASS
	var way := goal - global_position
	var seconds := clampf(way.length() / 9.5, 0.18, 1.1)
	velocity = way / seconds + Vector3.UP * GRAVITY * seconds / 2.0
	_flight = 0.0
	_arrives = seconds
	Sounds.play("whoosh", self, global_position, -16.0, 15.0)


## A high arc to the rim. Misses hit the edge of it.
func shoot(rim: Vector3, will_score: bool) -> void:
	state = State.SHOT
	goes_in = will_score
	var goal := rim
	if not goes_in:
		goal += Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(0.19, 0.30)
	var flat := Vector2(goal.x - global_position.x, goal.z - global_position.z)
	var top := maxf(global_position.y, goal.y) + 0.55 + flat.length() * 0.16
	var up := sqrt(2.0 * GRAVITY * (top - global_position.y))
	_arrives = up / GRAVITY + sqrt(2.0 * (top - goal.y) / GRAVITY)
	_flight = 0.0
	velocity = Vector3(flat.x / _arrives, up, flat.y / _arrives)


func drop(new_velocity: Vector3) -> void:
	state = State.LOOSE
	velocity = new_velocity
	_flight = 0.0


## True in the moment a pass or a shot gets where it should.
func fly(delta: float) -> bool:
	_flight += delta
	velocity.y -= GRAVITY * delta
	global_position += velocity * delta
	_spin(-6.0, delta)
	return _flight >= _arrives


## Bounces around until somebody takes it.
func roll(floor_height: float, delta: float) -> void:
	_quiet -= delta
	velocity.y -= GRAVITY * delta
	var spot := court.to_local(global_position + velocity * delta)
	var way := court.global_basis.inverse() * velocity
	# The fence around the court, and the board behind the rim.
	for axis: int in [0, 2]:
		var edge := (court.width if axis == 0 else court.depth) / 2.0 - 0.25
		if absf(spot[axis]) > edge:
			spot[axis] = signf(spot[axis]) * edge
			way[axis] *= -0.55
			_knock("hit_ball", -8.0)
	if absf(spot.y - 3.35) < 0.6 and absf(spot.x) < 0.9 and absf(spot.z - court.board_z) < 0.16 and way.z < 0.0:
		way.z *= -0.6
		_knock("hit_ball", -5.0)
	velocity = court.global_basis * way
	global_position = court.to_global(spot)
	if global_position.y < floor_height + RADIUS:
		global_position.y = floor_height + RADIUS
		if velocity.y < -0.6:
			_knock("hit_ball", linear_to_db(clampf(-velocity.y / 6.0, 0.1, 1.0)) - 4.0)
			velocity.y *= -0.70
		else:
			velocity.y = 0.0
		var rolling := Vector3(velocity.x, 0.0, velocity.z)
		rolling = rolling.move_toward(Vector3.ZERO, 0.9 * delta)
		velocity = Vector3(rolling.x, velocity.y, rolling.z)
	_spin(Vector2(velocity.x, velocity.z).length(), delta)


func _spin(speed: float, delta: float) -> void:
	(get_child(0) as Node3D).rotate_object_local(Vector3.RIGHT, -speed * delta * 2.0)


func _knock(sound: String, volume: float) -> void:
	if _quiet <= 0.0:
		_quiet = 0.1
		Sounds.play(sound, self, global_position, volume, 30.0)
