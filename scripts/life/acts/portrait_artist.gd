extends Act
## Sit down on the stool and somebody paints you. It really is you: the game takes a
## picture of your face, and a shader turns it into brush strokes.

const SECONDS := 20.0
const PRICE := 15.0
const CALLS: Array[String] = ["Portraits! You have an interesting face!", "Twenty seconds, that's all I need!", "Sit, sit! The light is perfect."]
const TALK: Array[String] = ["Chin up. Yes. Like that.", "Don't move!", "You have a very brave nose.", "Almost there..."]

var seat: Seat
var is_painting := false
var is_done := false

var _artist: Person
var _canvas: Node3D
var _paint: ShaderMaterial
var _brush: Node3D
var _share := 0.0
var _next_talk := 3.0


func set_up() -> void:
	duration = 600.0
	var kit := MeshKit.new()
	var wood := Color(0.60, 0.42, 0.26)
	# The stool, a small table with paint, and finished pictures against a crate.
	kit.bar("wood", Vector3(0, 0.40, -1.1), Vector3(0, 0.44, -1.1), 0.18, 0.18, 20, wood)
	for i in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.5) / 4.0)
		kit.bar("wood", out * 0.19 + Vector3(0, 0, -1.1), out * 0.12 + Vector3(0, 0.40, -1.1), 0.014, 0.014, 6, wood)
	kit.block("wood", Vector3(0.55, 0, 0.95), Vector3(0.42, 0.50, 0.34), wood.lightened(0.1))
	for i in 9:
		var spot := Vector3(0.42 + (i % 3) * 0.13, 0.50, 0.86 + (i / 3) * 0.09)
		kit.bar("painted_metal", spot, spot + Vector3.UP * 0.05, 0.024, 0.024, 10, Color.from_hsv(i / 9.0, 0.75, 0.80))
	for i in 2:
		kit.place = Transform3D(Basis(Vector3.UP, 0.3 - i * 0.7) * Basis(Vector3.RIGHT, 0.22), Vector3(1.05 + i * 0.35, 0.0, -0.1 + i * 0.25))
		kit.box("wood", Vector3(0, 0.30, 0), Vector3(0.44, 0.58, 0.02), wood.darkened(0.4))
		kit.box("plain", Vector3(0, 0.30, -0.011), Vector3(0.38, 0.52, 0.002), [Color(0.42, 0.56, 0.70), Color(0.80, 0.66, 0.42)][i])
		kit.bar("plain", Vector3(0, 0.34, -0.012), Vector3(0, 0.34, -0.0135), 0.09, 0.09, 18, [Color(0.86, 0.66, 0.52), Color(0.50, 0.33, 0.24)][i])
		kit.box("plain", Vector3(0, 0.13, -0.0125), Vector3(0.26, 0.17, 0.002), [Color(0.55, 0.16, 0.18), Color(0.18, 0.30, 0.28)][i])
	kit.place = Transform3D.IDENTITY
	add_mesh(kit)
	_add_easel(wood)
	add_sign("PORTRAITS\n$15", Vector3(-1.15, 0.62, -0.30), 0.078, Color(0.30, 0.13, 0.10), 0.12)
	_artist = cast(["female_adult_03", "male_adult_13", "female_adult_12"].pick_random(), Vector3(-0.22, 0, 0.95), Vector3(-0.50, 0, 0.0), ["idle"])
	_brush = Node3D.new()
	add_child(_brush)
	_brush.position = Vector3(-0.2, 1.05, 0.55)
	_artist.get_model().give(HandThings.make("brush"))
	_artist.get_model().hands.hold("right_hand", _brush, Vector3.ZERO)
	seat = PosingSeat.new()
	seat.act = self
	seat.position = Vector3(0, 0, -1.1)
	seat.rotation.y = PI
	seat.exit = Vector3(0.0, 0.05, -0.55)
	add_child(seat)
	seat.sat_down.connect(_start)
	seat.stood_up.connect(_stop)


func _add_easel(wood: Color) -> void:
	var board := MeshKit.new()
	board.box("plain", Vector3(-1.15, 0.45, -0.28), Vector3(0.52, 0.90, 0.02), Color(0.93, 0.89, 0.80), Basis(Vector3.RIGHT, 0.12))
	board.bar("wood", Vector3(-1.15, 0, 0.02), Vector3(-1.15, 0.85, -0.22), 0.012, 0.012, 6, wood)
	add_mesh(board)
	_canvas = Node3D.new()
	_canvas.position = Vector3(-0.50, 0, 0.25)
	add_child(_canvas)
	var kit := MeshKit.new()
	for x: float in [-0.26, 0.26]:
		kit.bar("wood", Vector3(x, 0, 0.16), Vector3(x * 0.25, 1.75, -0.06), 0.014, 0.012, 6, wood)
	kit.bar("wood", Vector3(0, 0, -0.50), Vector3(0, 1.70, -0.05), 0.014, 0.012, 6, wood)
	kit.box("wood", Vector3(0, 0.84, 0.06), Vector3(0.62, 0.03, 0.07), wood)
	kit.box("cloth", Vector3(0, 1.17, 0.045), Vector3(0.48, 0.64, 0.022), Color(0.90, 0.87, 0.80))
	var easel := kit.make_node("Easel")
	easel.visibility_range_end = 90.0
	_canvas.add_child(easel)
	# The painted side looks at the artist, until it is done.
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/painted.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.48, 0.64)
	quad.material = _paint
	var picture := MeshInstance3D.new()
	picture.mesh = quad
	picture.position = Vector3(0, 1.17, 0.0575)
	picture.visibility_range_end = 50.0
	_canvas.add_child(picture)


func _start() -> void:
	if is_done: # Another picture, on a fresh canvas.
		_canvas.rotation.y = 0.0
	is_done = false
	is_painting = true
	must_stay = true
	_share = 0.0
	_next_talk = 2.5
	_paint.set_shader_parameter("share", 0.0)
	_artist.say_silently("Wonderful. Look at me, and hold still.")
	_take_picture()


## A second camera looks at your face for a single frame.
func _take_picture() -> void:
	await get_tree().create_timer(0.8).timeout
	if seat.player == null or DisplayServer.get_name() == "headless":
		return # Without a screen there is nothing to photograph.
	var view := SubViewport.new()
	view.size = Vector2i(384, 512)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var camera := Camera3D.new()
	camera.fov = 36.0
	camera.cull_mask = 0xFFFFF # Also your head, which you don't see in first person.
	view.add_child(camera)
	var head := seat.to_global(Vector3(0.0, 1.20, 0.0))
	camera.look_at_from_position(seat.to_global(Vector3(0.30, 1.30, -1.35)), head)
	for i in 3:
		await RenderingServer.frame_post_draw
	var photo := ImageTexture.create_from_image(view.get_texture().get_image())
	# The photo goes through the brush once, and after that the canvas costs nothing.
	camera.queue_free()
	view.disable_3d = true
	var sheet := TextureRect.new()
	sheet.texture = photo
	sheet.material = ShaderMaterial.new()
	(sheet.material as ShaderMaterial).shader = preload("res://shaders/brush.gdshader")
	view.add_child(sheet)
	for i in 2:
		await RenderingServer.frame_post_draw
	_paint.set_shader_parameter("picture", ImageTexture.create_from_image(view.get_texture().get_image()))
	view.queue_free()


func _stop() -> void:
	must_stay = false
	if is_painting:
		is_painting = false
		_artist.say_silently("Hey! You can't leave without a nose!")


func _process(delta: float) -> void:
	if not is_ready(_artist):
		return
	var time := Time.get_ticks_msec() / 1000.0
	if not is_painting:
		_brush.position = _brush.position.lerp(Vector3(0.05, 1.0, 0.62), 1.0 - exp(-4.0 * delta))
		return
	_share += delta / SECONDS
	_paint.set_shader_parameter("share", _share)
	# Short strokes, working down from the top, with the picture's own rhythm.
	_brush.position = Vector3(-0.42 + 0.15 * sin(time * 1.7) + 0.03 * sin(time * 9.0), lerpf(1.40, 0.98, fposmod(_share * 2.0, 1.0)) + 0.02 * cos(time * 8.0), 0.42)
	_next_talk -= delta
	if _next_talk <= 0.0:
		_next_talk = randf_range(4.5, 6.5)
		_artist.say_silently(TALK.pick_random())
	if _share >= 1.0:
		_finish()


func _finish() -> void:
	is_painting = false
	is_done = true
	_artist.say_silently("Voilà! That is you. But better.")
	create_tween().tween_property(_canvas, "rotation:y", PI, 1.2).set_trans(Tween.TRANS_SINE)
	invite(2, 2.3, ["clap", "nod", "photo"], 14.0, _artist)
	var hud := Hud.find(self)
	if hud:
		hud.ask(["Buy it for $15", "Leave a $5 tip", "\"Is my nose really that big?\""], _answer, _artist)


func _answer(number: int) -> void:
	match number:
		0:
			if not player.wallet.pay(PRICE):
				_artist.say_silently("No money? Then it stays with me. I like it.")
				return
			player.wallet.add("portrait")
			_artist.say_silently("Hang it somewhere with good light. Here is your copy.")
			make_ripple_once("An artist can pay the rent this month.")
		1:
			if player.wallet.pay(5.0):
				_artist.say_silently("You are kind. I keep the picture, you keep the memory.")
				make_ripple_once("An artist has lunch today.")
			else:
				_artist.say_silently("A smile is fine too.")
		2:
			_artist.say_silently("I painted what I saw.")


func beat(_number: int) -> float:
	if not is_painting and seat.player == null and get_player_distance() < 12.0:
		_artist.say_silently(CALLS.pick_random())
	return randf_range(10.0, 17.0)


func get_prompt(_someone: Person) -> String:
	return "Have your portrait painted" if seat.player == null else ""


func use(_someone: Person, who: Player) -> void:
	if seat.player == null:
		seat.use(who)


class PosingSeat extends Seat:
	var act: Act

	func get_prompt() -> String:
		return "Stand up" if player else "Sit for a portrait"

	func get_status() -> String:
		return "Hold still..." if act.is_painting else "Your portrait is done" if act.is_done else ""
