class_name Court
extends Interactable
## A neighborhood basketball court with a fence, lights and one basket, where people
## really play. (0, 0, 0) is the middle of it, and +Z points to the street.

const RIM := 3.05
const FENCE := 3.6
const GATE := 3.4
const WAKES := 62.0            ## People only play when you are this close.
const SLEEPS := 90.0

var width := 17.0
var depth := 15.0
var board_z := -6.0
var rim_z := -5.4
var game: HoopGame

var _net: Node3D
var _board: Label3D
var _lights: Array[SpotLight3D] = []
var _wait := 0.0
var _bar: ColorRect
var _mark: ColorRect
var _back: ColorRect


func setup(place: Dictionary) -> void:
	width = place.width
	depth = place.depth
	position = Vector3(place.x, CityBuilder.CURB_HEIGHT + 0.012, place.z)
	rotation.y = place.angle
	board_z = -depth / 2.0 + 1.5
	rim_z = board_z + 0.45
	_build()


func get_rim() -> Vector3:
	return to_global(Vector3(0.0, RIM, rim_z))


func contains(point: Vector3) -> bool:
	var spot := to_local(point)
	return absf(spot.x) < width / 2.0 and absf(spot.z) < depth / 2.0 and spot.y > -0.5 and spot.y < 3.0


# ---------- Joining ----------

func get_focus() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Player
	return player.global_position + Vector3.UP * 1.1 if player and contains(player.global_position) else Vector3.INF


func can_use(player: Player) -> bool:
	return game != null and player.fighter.carried == null and not player.is_down and contains(player.global_position)


func get_prompt() -> String:
	if game.you:
		return "Leave the game"
	return "Shoot some hoops" if game.ballers.is_empty() else "Join the game"


func use(player: Player) -> void:
	if game.you:
		game.leave()
		return
	game.join(player)
	var hud := Hud.find(self)
	if hud:
		hud.announce("Hold left click and let go in the green to shoot. Right click passes.")


# ---------- Life ----------

func _process(delta: float) -> void:
	_show_bar()
	_wait -= delta
	if _wait > 0.0 or Engine.is_editor_hint():
		return
	_wait = 0.5
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if life == null:
		return
	var distance := life._player.global_position.distance_to(global_position)
	var is_dark := DayTime.is_dim(self)
	for light in _lights:
		light.visible = is_dark and distance < 110.0
	var day := DayTime.find(self)
	var is_good_time := Weather.get_rain(self) < 0.3 and (day == null or (day.hour > 7.5 and day.hour < 23.5))
	if game == null:
		if distance < WAKES:
			_start(life, is_good_time)
	elif game.you:
		if not contains(life._player.global_position) or life._player.vehicle:
			game.leave()
	elif distance > SLEEPS or (game.ballers.is_empty() == is_good_time and distance > 25.0 and not life.crowd.is_seen(global_position)):
		game.queue_free()
		game = null


func _start(life: StreetLife, with_people: bool) -> void:
	game = HoopGame.new()
	game.name = "HoopGame"
	add_child(game)
	game.set_up(self, life, with_people)
	show_score(game.score)


func show_score(score: Array[int]) -> void:
	_board.text = "RED  %d : %d  BLUE" % [score[0], score[1]]


func swing_net() -> void:
	var tween := create_tween()
	tween.tween_property(_net, "scale", Vector3(0.82, 1.22, 0.82), 0.08)
	tween.tween_property(_net, "scale", Vector3(1.12, 0.80, 1.12), 0.12)
	tween.tween_property(_net, "scale", Vector3.ONE, 0.25)


## The bar that fills up while you hold a shot.
func _show_bar() -> void:
	var charge := game.get_charge() if game and game.you else -1.0
	if _back == null:
		if charge < 0.0:
			return
		var layer := CanvasLayer.new()
		add_child(layer)
		_back = ColorRect.new()
		_back.color = Color(0, 0, 0, 0.55)
		_back.size = Vector2(260, 16)
		layer.add_child(_back)
		_mark = ColorRect.new()
		_mark.color = Color(0.25, 0.85, 0.35, 0.9)
		_back.add_child(_mark)
		_bar = ColorRect.new()
		_bar.color = Color(1.0, 0.95, 0.85)
		_back.add_child(_bar)
	_back.visible = charge >= 0.0
	if charge >= 0.0:
		var screen := get_viewport().get_visible_rect().size
		_back.position = Vector2(screen.x / 2.0 - 130.0, screen.y * 0.66)
		_mark.position = Vector2((HoopGame.PERFECT - 0.07) * 260.0, 0.0)
		_mark.size = Vector2(0.14 * 260.0, 16.0)
		_bar.position = Vector2(clampf(charge, 0.0, 1.0) * 260.0 - 2.0, -3.0)
		_bar.size = Vector2(4.0, 22.0)


# ---------- Building ----------

func _build() -> void:
	var kit := MeshKit.new()
	var blue := Color(0.34, 0.55, 0.64)
	var red := Color(0.80, 0.40, 0.28)
	kit.collide = true
	kit.quad("court", Vector3.ZERO, Vector3.RIGHT * width / 2.0, Vector3.FORWARD * depth / 2.0, blue)
	kit.collide = false
	kit.quad("court", Vector3(0, 0.006, board_z + 2.65), Vector3.RIGHT * 2.0, Vector3.FORWARD * 2.95, red)
	_draw_lines(kit)
	_draw_hoop(kit)
	kit.collide = true
	_draw_fence(kit)
	_draw_lamps(kit)
	# Benches along the side, a water bottle and a bag.
	for z: float in [-1.2, 1.6]:
		kit.box("wood", Vector3(width / 2.0 - 0.55, 0.44, z), Vector3(0.36, 0.05, 2.2), Color(0.8, 0.62, 0.42))
		for end: float in [-0.9, 0.9]:
			kit.box("painted_metal", Vector3(width / 2.0 - 0.55, 0.21, z + end), Vector3(0.30, 0.42, 0.05), Color(0.2, 0.21, 0.22))
	kit.collide = false
	kit.bar("plain", Vector3(width / 2.0 - 0.5, 0.465, -0.6), Vector3(width / 2.0 - 0.5, 0.68, -0.6), 0.034, 0.030, 10, Color(0.35, 0.65, 0.85))
	kit.box("cloth", Vector3(width / 2.0 - 0.55, 0.14, 0.2), Vector3(0.28, 0.28, 0.5), Color(0.12, 0.12, 0.14))
	add_child(kit.make_node("Court"))
	add_child(kit.make_body("CourtBody"))


func _draw_lines(kit: MeshKit) -> void:
	var line := func(a: Vector3, b: Vector3) -> void:
		var along := b - a
		kit.quad("court_line", (a + b) / 2.0 + Vector3.UP * 0.012, along.normalized().cross(Vector3.UP) * 0.03, along / 2.0)
	var half := width / 2.0 - 0.9
	var front := depth / 2.0 - 0.9
	var back := board_z - 0.35
	line.call(Vector3(-half, 0, back), Vector3(half, 0, back))
	line.call(Vector3(-half, 0, front), Vector3(half, 0, front))
	for side: float in [-1.0, 1.0]:
		line.call(Vector3(side * half, 0, back), Vector3(side * half, 0, front))
		line.call(Vector3(side * 2.0, 0, back), Vector3(side * 2.0, 0, board_z + 5.6))
	line.call(Vector3(-2.0, 0, board_z + 5.6), Vector3(2.0, 0, board_z + 5.6))
	# The free throw circle and the big arc.
	for i in 24:
		var a := TAU * i / 24.0
		var b := TAU * (i + 1) / 24.0
		line.call(Vector3(cos(a) * 1.6, 0, board_z + 5.6 + sin(a) * 1.6), Vector3(cos(b) * 1.6, 0, board_z + 5.6 + sin(b) * 1.6))
	for i in 30:
		var a := PI * i / 30.0
		var b := PI * (i + 1) / 30.0
		line.call(Vector3(cos(a) * HoopGame.ARC, 0, rim_z + sin(a) * HoopGame.ARC), Vector3(cos(b) * HoopGame.ARC, 0, rim_z + sin(b) * HoopGame.ARC))


func _draw_hoop(kit: MeshKit) -> void:
	var steel := Color(0.18, 0.19, 0.21)
	kit.collide = true
	kit.bar("painted_metal", Vector3(0, 0, board_z - 0.95), Vector3(0, 3.1, board_z - 0.95), 0.085, 0.075, 12, steel)
	kit.collide = false
	kit.bar("cloth", Vector3(0, 0.1, board_z - 0.95), Vector3(0, 1.9, board_z - 0.95), 0.15, 0.15, 12, Color(0.10, 0.18, 0.40))
	for x: float in [-0.4, 0.4]:
		kit.bar("painted_metal", Vector3(0, 3.05, board_z - 0.95), Vector3(x, 3.45, board_z - 0.03), 0.04, 0.035, 8, steel)
		kit.bar("painted_metal", Vector3(0, 2.55, board_z - 0.95), Vector3(x, 3.05, board_z - 0.03), 0.035, 0.03, 8, steel)
	kit.collide = true
	kit.box("painted_metal", Vector3(0, 3.42, board_z), Vector3(1.8, 1.06, 0.05), Color(0.93, 0.94, 0.95))
	kit.collide = false
	var ink := Color(0.75, 0.10, 0.08)
	for frame: Array in [[Vector2(1.8, 1.06), 3.42], [Vector2(0.60, 0.45), 3.34]]:
		var size: Vector2 = frame[0]
		for side: float in [-1.0, 1.0]:
			kit.box("plain", Vector3(side * (size.x / 2.0 - 0.025), frame[1], board_z + 0.027), Vector3(0.05, size.y, 0.006), ink)
			kit.box("plain", Vector3(0, frame[1] + side * (size.y / 2.0 - 0.025), board_z + 0.027), Vector3(size.x, 0.05, 0.006), ink)
	var orange := Color(0.92, 0.30, 0.05)
	kit.box("painted_metal", Vector3(0, RIM, board_z + 0.13), Vector3(0.12, 0.05, 0.20), orange)
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		kit.bar("painted_metal", Vector3(cos(a) * 0.23, RIM, rim_z + sin(a) * 0.23), Vector3(cos(b) * 0.23, RIM, rim_z + sin(b) * 0.23), 0.011, 0.011, 6, orange, false)
	# The net hangs on its own, so it can swing.
	var strings := MeshKit.new()
	var radii: Array[float] = [0.225, 0.19, 0.155, 0.135, 0.13]
	for ring in 4:
		for i in 12:
			for way: float in [-0.5, 0.5]:
				var a := TAU * (i + ring * 0.5) / 12.0
				var b := a + TAU * way / 12.0
				strings.bar("plain", Vector3(cos(a) * radii[ring], -ring * 0.10, sin(a) * radii[ring]), Vector3(cos(b) * radii[ring + 1], -(ring + 1) * 0.10, sin(b) * radii[ring + 1]), 0.004, 0.004, 3, Color(0.95, 0.95, 0.93), false)
	_net = strings.make_node("Net")
	_net.position = Vector3(0, RIM, rim_z)
	(_net as MeshInstance3D).visibility_range_end = 60.0
	add_child(_net)


func _draw_fence(kit: MeshKit) -> void:
	var green := Color(0.10, 0.17, 0.14)
	var x := width / 2.0
	var z := depth / 2.0
	var sides: Array[Array] = [
		[Vector3(-x, 0, -z), Vector3(x, 0, -z)], [Vector3(-x, 0, -z), Vector3(-x, 0, z)], [Vector3(x, 0, -z), Vector3(x, 0, z)],
		[Vector3(-x, 0, z), Vector3(-GATE / 2.0, 0, z)], [Vector3(GATE / 2.0, 0, z), Vector3(x, 0, z)],
	]
	for side in sides:
		var from: Vector3 = side[0]
		var to: Vector3 = side[1]
		var length := from.distance_to(to)
		var count := ceili(length / 2.8)
		for i in count + 1:
			var foot := from.lerp(to, float(i) / count)
			kit.collide = false
			kit.bar("painted_metal", foot, foot + Vector3.UP * FENCE, 0.032, 0.032, 8, green)
		for height: float in [0.08, FENCE / 2.0, FENCE]:
			kit.bar("painted_metal", from + Vector3.UP * height, to + Vector3.UP * height, 0.022, 0.022, 6, green)
		var panel := MeshInstance3D.new()
		var sheet := QuadMesh.new()
		sheet.size = Vector2(length, FENCE)
		sheet.material = _get_wire(Vector2(length, FENCE))
		panel.mesh = sheet
		panel.position = (from + to) / 2.0 + Vector3.UP * FENCE / 2.0
		panel.rotation.y = 0.0 if absf(from.z - to.z) < 0.01 else PI / 2.0
		panel.visibility_range_end = 75.0
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(panel)
		var shape := BoxShape3D.new()
		shape.size = Vector3(length, FENCE, 0.06)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		var body := StaticBody3D.new()
		body.collision_layer = CityBuilder.LAYER_WORLD
		body.position = panel.position
		body.rotation.y = panel.rotation.y
		body.add_child(collision)
		add_child(body)
	_board = Label3D.new()
	_board.font_size = 120
	_board.pixel_size = 0.0036
	_board.outline_size = 0
	_board.modulate = Color(1.0, 0.72, 0.25)
	_board.position = Vector3(-x * 0.55, 2.75, -z + 0.10)
	add_child(_board)
	kit.box("painted_metal", _board.position - Vector3(0, 0, 0.04), Vector3(3.3, 0.72, 0.05), Color(0.05, 0.06, 0.06))
	var name_board := Label3D.new()
	name_board.text = "THE CAGE"
	name_board.font_size = 110
	name_board.pixel_size = 0.0036
	name_board.outline_size = 0
	name_board.modulate = Color(0.95, 0.95, 0.92)
	name_board.position = Vector3(0, FENCE - 0.28, z + 0.07)
	add_child(name_board)
	kit.box("painted_metal", Vector3(0, FENCE - 0.28, z + 0.03), Vector3(GATE, 0.56, 0.05), green)


## Wire you can see through, drawn once.
static var _wire: ImageTexture

static func _get_wire(size: Vector2) -> StandardMaterial3D:
	if _wire == null:
		var image := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var near := minf(absf(fposmod(x + y, 64.0) - 32.0), absf(fposmod(x - y, 64.0) - 32.0))
				image.set_pixel(x, y, Color(0.56, 0.60, 0.60, clampf(4.2 - near, 0.0, 1.0)))
		image.generate_mipmaps()
		_wire = ImageTexture.create_from_image(image)
	var wire := StandardMaterial3D.new()
	wire.albedo_texture = _wire
	wire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wire.cull_mode = BaseMaterial3D.CULL_DISABLED
	wire.metallic = 0.4
	wire.roughness = 0.5
	wire.uv1_scale = Vector3(size.x / 0.13, size.y / 0.13, 1.0)
	return wire


func _draw_lamps(kit: MeshKit) -> void:
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * (width / 2.0 - 0.15), 0.0, 0.0)
		var top := foot + Vector3(-side * 0.5, 7.0, 0.0)
		kit.bar("painted_metal", foot, foot + Vector3.UP * 7.0, 0.07, 0.05, 10, Color(0.2, 0.21, 0.22))
		kit.box("painted_metal", top + Vector3.UP * 0.05, Vector3(1.1, 0.10, 0.5), Color(0.2, 0.21, 0.22))
		kit.box("lamp_glow", top, Vector3(0.9, 0.04, 0.4))
		var light := SpotLight3D.new()
		light.position = top - Vector3.UP * 0.1
		light.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
		light.rotate_z(-side * 0.55)
		light.spot_angle = 64.0
		light.spot_range = 19.0
		light.spot_attenuation = 0.6
		light.light_energy = 7.0
		light.light_color = Color(0.92, 0.96, 1.0)
		light.light_cull_mask = 1
		light.visible = false
		add_child(light)
		_lights.append(light)
