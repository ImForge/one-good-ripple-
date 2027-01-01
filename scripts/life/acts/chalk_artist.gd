extends Act
## Someone fills the sidewalk with a huge chalk flower, petal by petal. Add your own.
## The next rain washes it all away, and that is fine.

const TAKES := 150.0           ## Seconds until the big one is finished.
const MOST := 7                ## Small ones that fit around it.
const TALK: Array[String] = ["Watch your step, please!", "It will be gone when it rains. That's the point.", "More blue. It always needs more blue.", "Nobody owns a sidewalk, so everybody does."]

var drawings := 0              ## How many small ones you added.

var _artist: Person
var _big: ShaderMaterial


func set_up() -> void:
	duration = 480.0
	var kit := MeshKit.new()
	kit.block("cloth", Vector3(1.75, 0, 0.5), Vector3(0.30, 0.10, 0.20), Color(0.66, 0.49, 0.31))
	for i in 8:
		var spot := Vector3(1.64 + (i % 4) * 0.07, 0.11, 0.45 + (i / 4) * 0.08)
		kit.bar("plain", spot + Vector3.FORWARD * 0.04, spot + Vector3.BACK * 0.04, 0.014, 0.014, 8, Color.from_hsv(i / 8.0, 0.5, 0.95))
	add_mesh(kit)
	_big = _draw(Vector3.ZERO, 1.25, 9.0, 0.02)
	_artist = cast(["female_adult_06", "male_adult_10"].pick_random(), Vector3(0, 0, 1.55), Vector3.ZERO, ["crouch"])


## One drawing on the ground. It shows more and more of itself as "share" goes up.
func _draw(where: Vector3, size: float, petals: float, share: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/chalk.gdshader")
	look.set_shader_parameter("petals", petals)
	look.set_shader_parameter("hue", randf())
	look.set_shader_parameter("share", share)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size * 2.0
	plane.material = look
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position = where + Vector3.UP * (0.008 + 0.001 * drawings)
	node.rotation.y = randf() * TAU
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 60.0
	add_child(node)
	return look


func _process(_delta: float) -> void:
	_big.set_shader_parameter("share", minf(0.15 + age / TAKES, 1.0))
	var rain := Weather.get_rain(self)
	if rain > 0.1: # It runs, and then it is gone.
		_big.set_shader_parameter("strength", clampf(1.0 - rain, 0.0, 1.0))


func beat(number: int) -> float:
	# Around the flower, so every side gets its turn.
	if number > 0 and number % 3 == 0 and is_ready(_artist) and get_player_distance() < 40.0:
		var spot := Vector3.BACK.rotated(Vector3.UP, number / 3 * TAU / 5.0) * 1.55
		if life.is_walkable(to_global(spot)):
			_artist.go_to(to_global(spot), func() -> void:
				var offset := global_position - _artist.global_position
				_artist.start_standing(_artist.position, atan2(-offset.x, -offset.z), ["crouch"]))
			return 9.0
	if number % 3 == 1 and get_player_distance() < 12.0:
		_artist.say_silently(TALK.pick_random())
	if number % 4 == 2:
		invite(1, 2.4, ["photo", "look_around", "nod", "think"], 20.0)
	return randf_range(7.0, 11.0)


func get_prompt(_someone: Person) -> String:
	return "Draw something too" if drawings < MOST else ""


func use(_someone: Person, who: Player) -> void:
	if drawings >= MOST:
		return
	# In front of your feet, unless that is on the big one.
	var spot := to_local(who.global_position + who.get_view_direction() * 0.6)
	spot.y = 0.0
	if spot.length() < 1.75:
		spot = (spot if spot.length() > 0.1 else Vector3.FORWARD).normalized() * 1.75
	if not life.is_walkable(to_global(spot)):
		_artist.say_silently("Not there. Try the other side.")
		return
	drawings += 1
	var look := _draw(spot, randf_range(0.30, 0.45), [5.0, 6.0, 7.0, 8.0].pick_random(), 0.0)
	who.perform("crouch", 4.0, to_global(spot))
	create_tween().tween_method(func(share: float) -> void: look.set_shader_parameter("share", share), 0.0, 1.0, 4.0)
	_artist.say_silently(["Oh, I like that one!", "You have done this before.", "Now it's our picture."].pick_random())
	make_ripple_once("The sidewalk has a garden now.")
