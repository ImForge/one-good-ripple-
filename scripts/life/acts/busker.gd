extends Act
## A guitarist with an open case. Drop a dollar, or ask for another song.

const SONGS: Array[String] = ["guitar_slow", "guitar_fast"]
const THANKS: Array[String] = ["Thank you, kindly.", "You're keeping the strings on!", "God bless New York."]

var _musician: Person
var _speaker: AudioStreamPlayer3D
var _strum: Node3D
var _fret: Node3D
var _song := 0


func set_up() -> void:
	duration = 480.0
	var case := MeshKit.new()
	var red := Color(0.50, 0.07, 0.10)
	# The open case: a wide part, a long part, and the lid leaning back.
	for part: Array in [[Vector3(0.22, 0, 0), Vector3(0.52, 0.10, 0.44)], [Vector3(-0.32, 0, 0), Vector3(0.60, 0.10, 0.22)]]:
		case.block("car_dark", part[0], part[1])
		case.box("cloth", part[0] + Vector3.UP * 0.101, Vector3(part[1].x - 0.04, 0.002, part[1].z - 0.04), red)
		var lid: Vector3 = part[0] + Vector3(0, 0.10 + part[1].z * 0.47, part[1].z / 2.0 + 0.07)
		case.box("car_dark", lid, Vector3(part[1].x, part[1].z, 0.03), Color.WHITE, Basis(Vector3.RIGHT, 0.25))
		case.box("cloth", lid - Vector3(0, -0.004, 0.0165), Vector3(part[1].x - 0.04, part[1].z - 0.04, 0.002), red, Basis(Vector3.RIGHT, 0.25))
	for i in 11:
		var spot := Vector3(0.22 + sin(i * 2.4) * 0.19, 0.103, cos(i * 2.4) * 0.14)
		if i % 3 == 0:
			case.box("cloth", spot, Vector3(0.13, 0.002, 0.055), Color(0.45, 0.58, 0.42), Basis(Vector3.UP, i * 0.7))
		else:
			case.bar("metal", spot, spot + Vector3.UP * 0.002, 0.012, 0.012, 8, Color(0.85, 0.65, 0.25) if i % 2 else Color(0.8, 0.8, 0.82))
	add_mesh(case, Vector3(0.0, 0, -1.0))
	_musician = cast(["male_adult_04", "male_adult_10", "male_adult_09"].pick_random(), Vector3.ZERO, Vector3.FORWARD, ["idle"])
	_musician.get_model().no_things = true
	_add_guitar()
	_song = randi() % SONGS.size()
	_speaker = add_music(SONGS[_song], Vector3(0, 1.1, -0.2), -5.0, 42.0)


## The guitar hangs on the body, and both hands follow it.
func _add_guitar() -> void:
	var kit := MeshKit.new()
	var wood := Color(0.78, 0.50, 0.24)
	var dark := Color(0.24, 0.13, 0.08)
	var back := Vector3(0, 0, 0.045)
	# The neck points along -X. Two round parts and a waist make the body.
	for part: Array in [[0.10, 0.195], [0.0, 0.135], [-0.12, 0.145]]:
		var middle := Vector3(part[0], 0, 0)
		kit.bar("wood", middle + back, middle - back, part[1], part[1], 28, dark)
		kit.bar("painted_metal", middle - back, middle - back * 1.06, part[1] - 0.006, part[1] - 0.006, 28, wood)
	kit.bar("car_dark", Vector3(-0.05, 0, -0.0478), Vector3(-0.05, 0, -0.0484), 0.047, 0.047, 20)
	kit.box("wood", Vector3(0.14, 0, -0.053), Vector3(0.025, 0.15, 0.010), dark)
	kit.box("wood", Vector3(-0.43, 0, -0.045), Vector3(0.50, 0.052, 0.024), dark)
	kit.box("wood", Vector3(-0.75, 0, -0.038), Vector3(0.16, 0.072, 0.018), wood.darkened(0.3))
	for i in 6:
		var y := -0.02 + i * 0.008
		kit.bar("car_chrome", Vector3(0.14, y, -0.060), Vector3(-0.68, y, -0.059), 0.0007, 0.0007, 3)
		kit.bar("car_chrome", Vector3(-0.70 - (i % 3) * 0.045, 0.045 * (1 if i < 3 else -1), -0.038), Vector3(-0.70 - (i % 3) * 0.045, 0.058 * (1 if i < 3 else -1), -0.038), 0.007, 0.007, 6)
	var guitar := kit.make_node("Guitar")
	guitar.visibility_range_end = 70.0
	guitar.position = Vector3(0.10, 1.05, -0.24)
	guitar.rotation = Vector3(0.10, 0.10, -0.30)
	_musician.get_model().add_child(guitar)
	_strum = Node3D.new()
	_fret = Node3D.new()
	guitar.add_child(_strum)
	guitar.add_child(_fret)
	_musician.get_model().hands.hold("right_hand", _strum, Vector3.ZERO, 1.0)
	_musician.get_model().hands.hold("left_hand", _fret, Vector3.ZERO, 1.0)


func _process(_delta: float) -> void:
	# Down on the beat and up in between. The other hand changes chords every bar.
	var beats := _speaker.get_playback_position() * (84.0 if _song == 0 else 126.0) / 60.0
	_strum.position = Vector3(0.03, 0.02 + 0.045 * cos(beats * TAU * (1.0 if _song == 0 else 2.0)), -0.11)
	var places: Array[float] = [-0.58, -0.44, -0.52, -0.38]
	var bar := floori(beats / 4.0)
	var change := smoothstep(0.0, 0.12, beats / 4.0 - bar)
	_fret.position = Vector3(lerpf(places[posmod(bar - 1, 4)], places[bar % 4], change), -0.045, -0.075)


func beat(number: int) -> float:
	if number < 12 and number % 2 == 0:
		invite(1, 3.0, ["clap", "listen", "nod", "photo"], 30.0, _musician)
	return randf_range(4.0, 7.0)


func get_prompt(_someone: Person) -> String:
	return "Listen to the music"


func use(_someone: Person, who: Player) -> void:
	var hud := Hud.find(self)
	if hud:
		hud.ask(["Drop a dollar in the case", "Drop five dollars", "Ask for another song", "Dance"], _answer.bind(who), _musician)


func _answer(number: int, who: Player) -> void:
	match number:
		0, 1:
			if not who.wallet.pay([1.0, 5.0][number]):
				_musician.say_silently("Just listen, friend. That's free.")
				return
			who.perform("present", 1.6, to_global(Vector3.FORWARD))
			Sounds.play("coins", self, to_global(Vector3.FORWARD), -4.0, 14.0)
			_musician.say_silently(THANKS.pick_random())
			make_ripple_once("He plays a little louder now.")
		2:
			_song = (_song + 1) % SONGS.size()
			_speaker.stream = Sounds.get_loop(SONGS[_song])
			_speaker.play()
			_musician.say_silently("This one is for you.")
		3:
			who.perform("dance", 14.0, _musician.global_position)
			invite(2, 3.0, ["clap", "cheer", "laugh"], 20.0, _musician)
