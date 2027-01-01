extends Act
## Giant soap bubbles. They drift along with the wind, and they pop when you touch them.

const MOST := 12
const LOVELY := 10             ## Pop this many and somebody is impressed.

var popped := 0

var _maker: Person
var _wand: Node3D
var _bubbles: Array[Bubble] = []
var _next_bubble := 2.0

static var _skin: ShaderMaterial
static var _ball: SphereMesh


class Bubble:
	var node: MeshInstance3D
	var speed: Vector3
	var age := 0.0
	var life := randf_range(7.0, 13.0)
	var size := 0.3


func set_up() -> void:
	duration = 420.0
	var kit := MeshKit.new()
	var blue := Color(0.20, 0.45, 0.72)
	kit.bar("painted_metal", Vector3(0.55, 0, -0.1), Vector3(0.55, 0.28, -0.1), 0.12, 0.155, 20, blue)
	kit.bar("plain", Vector3(0.55, 0.245, -0.1), Vector3(0.55, 0.281, -0.1), 0.14, 0.147, 20, Color(0.80, 0.90, 0.96))
	for i in 3: # Splashes around the bucket.
		kit.bar("plain", Vector3(0.35 + i * 0.22, 0.002, -0.35 + (i % 2) * 0.1), Vector3(0.35 + i * 0.22, 0.004, -0.35 + (i % 2) * 0.1), 0.06 + 0.02 * i, 0.05 + 0.02 * i, 14, Color(0.72, 0.76, 0.80))
	add_mesh(kit)
	_maker = cast(["female_adult_06", "female_adult_07", "male_adult_08"].pick_random(), Vector3.ZERO, Vector3.FORWARD, ["idle"])
	# A long stick with a ring of rope at the end.
	var wand := MeshKit.new()
	wand.bar("wood", Vector3(0, -0.35, 0), Vector3(0, 0.30, 0), 0.010, 0.010, 7, Color(0.80, 0.62, 0.38))
	for i in 20:
		var a := Vector3(sin(TAU * i / 20.0), -cos(TAU * i / 20.0), 0) * 0.21 + Vector3.UP * 0.51
		var b := Vector3(sin(TAU * (i + 1) / 20.0), -cos(TAU * (i + 1) / 20.0), 0) * 0.21 + Vector3.UP * 0.51
		wand.bar("cloth", a, b, 0.008, 0.008, 5, Color(0.92, 0.90, 0.84), false)
	_wand = wand.make_node("Wand")
	_maker.get_model().add_child(_wand)
	_maker.get_model().hands.hold("right_hand", _wand, Vector3(0, -0.02, 0))
	_maker.get_model().hands.hold("left_hand", _wand, Vector3(0, -0.24, 0))


func _process(delta: float) -> void:
	# A slow swing from one side to the other, which pulls the air through the ring.
	var swing := sin(age * 1.1)
	_wand.position = Vector3(0.05 + swing * 0.16, 1.20, -0.42)
	_wand.rotation = Vector3(-0.45, swing * 0.5, -swing * 0.55)
	_next_bubble -= delta
	if _next_bubble <= 0.0 and is_ready(_maker):
		_next_bubble = randf_range(0.9, 2.2)
		blow(_wand.to_global(Vector3(0, 0.51, -0.1)), randf_range(0.14, 0.34), -_maker.get_model().global_basis.z)
	_float(delta)


func blow(from: Vector3, size: float, way: Vector3) -> void:
	if _bubbles.size() >= MOST:
		return
	var bubble := Bubble.new()
	bubble.size = size
	bubble.speed = way * randf_range(0.5, 0.9) + Vector3.UP * randf_range(0.10, 0.35)
	bubble.node = MeshInstance3D.new()
	bubble.node.mesh = _get_ball()
	bubble.node.material_override = _get_skin()
	bubble.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.node.visibility_range_end = 60.0
	bubble.node.scale = Vector3.ONE * 0.01
	add_child(bubble.node)
	bubble.node.global_position = from
	_bubbles.append(bubble)


func _float(delta: float) -> void:
	var weather := Weather.find(self)
	var wind := Vector3(0.5, 0.0, 0.25) * (weather.wind if weather else 0.4)
	var chest := player.global_position + Vector3.UP
	for bubble: Bubble in _bubbles.duplicate():
		bubble.age += delta
		bubble.speed = bubble.speed.lerp(wind + Vector3.UP * 0.09 * sin(bubble.age * 1.3), 1.0 - exp(-0.5 * delta))
		bubble.node.global_position += bubble.speed * delta
		bubble.node.scale = Vector3.ONE * bubble.size * smoothstep(0.0, 0.7, bubble.age)
		var is_touched := bubble.age > 0.8 and player.vehicle == null and bubble.node.global_position.distance_to(chest) < bubble.size + 0.45
		if is_touched:
			popped += 1
			if popped == LOVELY:
				_maker.say_silently("Ten! You are worse than the kids!")
				make_ripple_once("You are never too old for soap bubbles.")
		if is_touched or bubble.age > bubble.life or bubble.node.position.y < bubble.size:
			_pop(bubble)


func _pop(bubble: Bubble) -> void:
	_bubbles.erase(bubble)
	if bubble.node.global_position.distance_to(player.global_position) < 15.0:
		Sounds.play("pop", self, bubble.node.global_position, -8.0, 15.0, lerpf(1.5, 0.8, bubble.size / 0.5))
	bubble.node.queue_free()


func beat(number: int) -> float:
	if number % 2 == 0:
		invite(1, 3.2, ["photo", "laugh", "clap", "look_around"], 24.0)
	return randf_range(5.0, 9.0)


func get_prompt(_someone: Person) -> String:
	return "Blow a giant bubble"


func use(_someone: Person, who: Player) -> void:
	_maker.say_silently("Slowly... slowly... there!")
	var way := who.get_view_direction()
	who.perform("present", 2.0, who.global_position + way)
	blow(who.global_position + Vector3.UP * 1.45 + way * 0.95, randf_range(0.42, 0.55), way)
	make_ripple_once("Everyone who walked by smiled.")


static func _get_skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/bubble.gdshader")
	return _skin


static func _get_ball() -> SphereMesh:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = 1.0
		_ball.height = 2.0
		_ball.radial_segments = 28
		_ball.rings = 14
	return _ball
