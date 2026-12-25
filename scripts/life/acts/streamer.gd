extends Act
## Someone live on the internet, with a ring light, a tripod and a very fast chat.

const NAMES: Array[String] = ["slice_king", "nyc_nadia", "pigeonfan88", "mom", "torchwood", "lil_bagel", "subway_steve", "not_a_bot"]
const COMMENTS: Array[String] = [
	"first", "W stream", "the pigeon is back!!", "say hi to Queens", "is that Washington Sq?", "LOL", "drink water",
	"drop the hoodie link", "do a flip", "who else is at work rn", "that arch is so pretty", "chat is this real",
	"my cat is watching", "call your mother", "GERALD???",
]
const ABOUT_YOU: Array[String] = [
	"who is that behind you", "main character just walked in", "blue jacket guy!!", "he's so tall wth", "ask him his name",
	"he looks nice", "bro is lost", "is he with you??",
]

var _streamer: Person
var _chat: Label3D
var _count: Label3D
var _lines: Array[String] = []
var _viewers := 41
var _next_line := 0.5
var _excited := 0.0


func set_up() -> void:
	duration = 420.0
	var kit := MeshKit.new()
	var middle := Vector3(0, 1.52, -1.5)
	for i in 3:
		var foot := Vector3(sin(TAU * i / 3.0), 0.0, cos(TAU * i / 3.0)) * 0.42
		kit.bar("car_dark", middle * Vector3(1, 0, 1) + foot, Vector3(0, 0.75, middle.z), 0.012, 0.014, 6)
	kit.bar("car_dark", Vector3(0, 0.70, middle.z), middle - Vector3.UP * 0.22, 0.013, 0.011, 8)
	# The glowing ring.
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 1) / 28.0
		var from := middle + Vector3(cos(a), sin(a), 0.0) * 0.22
		var to := middle + Vector3(cos(b), sin(b), 0.0) * 0.22
		kit.bar("car_dark", from - Vector3.BACK * 0.012, to - Vector3.BACK * 0.012, 0.024, 0.024, 6)
		kit.bar("strobe", from + Vector3.BACK * 0.008, to + Vector3.BACK * 0.008, 0.018, 0.018, 6)
	kit.box("car_dark", middle, Vector3(0.078, 0.16, 0.010))
	kit.box("screen", middle + Vector3.BACK * 0.006, Vector3(0.070, 0.148, 0.001), Color(0.8, 0.9, 1.0))
	add_mesh(kit)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.97, 0.93)
	glow.light_energy = 0.9
	glow.omni_range = 2.6
	glow.position = middle + Vector3.BACK * 0.35
	add_child(glow)

	_chat = _make_text(Vector3(0.62, 1.42, -1.5), 26)
	_count = _make_text(Vector3(0.62, 2.02, -1.5), 32)
	_count.modulate = Color(1.0, 0.35, 0.35)
	_streamer = cast(["female_party_02", "female_adult_08"].pick_random(), Vector3.ZERO, middle, ["present", "talk_excited", "laugh", "greet", "dance"])
	_streamer.get_model().face.target = null


func _make_text(where: Vector3, size: int) -> Label3D:
	var text := Label3D.new()
	text.font_size = size
	text.outline_size = 8
	text.pixel_size = 0.0028
	text.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if size < 30 else VERTICAL_ALIGNMENT_CENTER
	text.position = where
	text.visibility_range_end = 14.0
	add_child(text)
	return text


func _process(delta: float) -> void:
	_next_line -= delta
	_excited -= delta
	if _next_line > 0.0 or get_player_distance() > 16.0:
		return
	_next_line = randf_range(0.15, 0.4) if _excited > 0.0 else randf_range(0.6, 2.2)
	# The chat notices you when you stand in the picture.
	var spot := to_local(player.global_position)
	var in_picture := spot.z > -1.2 and spot.z < 7.0 and absf(spot.x) < 1.2 + spot.z * 0.4
	var words: String = (ABOUT_YOU if in_picture and randf() < 0.7 else COMMENTS).pick_random()
	if _excited > 0.0:
		words = ["HE SAID HI", "omg hi", "protect him", "W guy", "marry him", "RIPPLE", "hiiiii", "new co host??"].pick_random()
	_lines.append("%s: %s" % [NAMES.pick_random(), words])
	if _lines.size() > 7:
		_lines.pop_front()
	_chat.text = "\n".join(_lines)
	_viewers = maxi(_viewers + randi_range(-2, 3) + (randi_range(3, 12) if _excited > 0.0 else 0), 12)
	_count.text = "● LIVE   %d watching" % _viewers


func beat(number: int) -> float:
	if number % 3 == 1:
		invite(1, 2.6, ["listen", "photo", "laugh", "text"], 18.0, _streamer)
	if number % 2 == 0 and get_player_distance() < 15.0:
		return _streamer.say("pigeon_style" if number % 4 == 0 else "one_follower") + 5.0
	return randf_range(5.0, 9.0)


func get_prompt(_someone: Person) -> String:
	return "Say hi to the stream"


func use(_someone: Person, who: Player) -> void:
	who.perform("greet", 3.0, to_global(Vector3(0, 0, -1.5)))
	_excited = 9.0
	_streamer.set_moves(["cheer", "laugh"])
	get_tree().create_timer(5.0).timeout.connect(func() -> void:
		if is_instance_valid(_streamer):
			_streamer.set_moves(["present", "talk_excited", "laugh", "greet"]))
	if not has_meta("helped"):
		set_meta("helped", true)
		life.make_ripple("One more follower. That's a hundred!")
