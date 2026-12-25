extends Act
## A street dancer, a boombox and a hat for coins. People stop, clap and film.

var _dancer: Person
var _speaker: AudioStreamPlayer3D
var _box: MeshInstance3D


func set_up() -> void:
	duration = 360.0
	var kit := MeshKit.new()
	kit.block("car_dark", Vector3(0, 0.02, 0), Vector3(0.62, 0.32, 0.18))
	kit.block("painted_metal", Vector3(0, 0.04, -0.005), Vector3(0.58, 0.28, 0.175), Color(0.62, 0.64, 0.66))
	for x: float in [-0.19, 0.19]:
		kit.bar("car_dark", Vector3(x, 0.17, -0.09), Vector3(x, 0.17, -0.105), 0.105, 0.105, 20)
		kit.bar("metal", Vector3(x, 0.17, -0.104), Vector3(x, 0.17, -0.112), 0.080, 0.030, 20, Color(0.3, 0.3, 0.32))
	kit.box("screen", Vector3(0, 0.25, -0.094), Vector3(0.12, 0.05, 0.004), Color(1.0, 0.7, 0.4))
	for i in 5:
		kit.box("car_chrome", Vector3(-0.05 + i * 0.025, 0.12, -0.096), Vector3(0.016, 0.02, 0.012))
	kit.bar("car_chrome", Vector3(-0.24, 0.34, 0), Vector3(-0.24, 0.42, 0), 0.010, 0.010, 6)
	kit.bar("car_chrome", Vector3(0.24, 0.34, 0), Vector3(0.24, 0.42, 0), 0.010, 0.010, 6)
	kit.bar("car_dark", Vector3(-0.25, 0.42, 0), Vector3(0.25, 0.42, 0), 0.014, 0.014, 8)
	_box = add_mesh(kit, Vector3(1.1, 0, 0.6), Vector3(0.62, 0.4, 0.2))
	# The hat, upside down, with a few coins and one brave dollar.
	var hat := MeshKit.new()
	hat.bar("cloth", Vector3(0, 0.0, 0), Vector3(0, 0.10, 0), 0.075, 0.10, 18, Color(0.12, 0.12, 0.14))
	hat.bar("cloth", Vector3(0, 0.10, 0), Vector3(0, 0.104, 0), 0.16, 0.16, 20, Color(0.12, 0.12, 0.14))
	hat.bar("plain", Vector3(0, 0.105, 0), Vector3(0, 0.106, 0), 0.09, 0.09, 18, Color(0.03, 0.03, 0.03))
	for i in 7:
		var spot := Vector3(sin(i * 2.4), 0.0, cos(i * 2.4)) * 0.055 + Vector3.UP * 0.107
		hat.bar("metal", spot, spot + Vector3.UP * 0.002, 0.012, 0.012, 8, Color(0.85, 0.65, 0.25) if i % 2 else Color(0.8, 0.8, 0.82))
	hat.box("cloth", Vector3(0.01, 0.110, 0.0), Vector3(0.10, 0.002, 0.045), Color(0.45, 0.58, 0.42), Basis(Vector3.UP, 0.6))
	add_mesh(hat, Vector3(0.3, 0, -1.25))
	_speaker = add_music("boombox", Vector3(1.1, 0.3, 0.6), -4.0, 45.0)
	_dancer = cast(["male_adult_06", "male_adult_04", "male_adult_20"].pick_random(), Vector3.ZERO, Vector3.FORWARD, ["dance", "dance", "dance_wild", "silly"])


func _process(_delta: float) -> void:
	# The boombox hops a little on every beat.
	var beat_now := fmod(_speaker.get_playback_position() * 104.0 / 60.0, 1.0)
	_box.scale.y = 1.0 + 0.03 * maxf(1.0 - beat_now * 4.0, 0.0)


func beat(number: int) -> float:
	if number < 10 and number % 2 == 0:
		invite(1, 2.9, ["clap", "clap", "photo", "cheer", "laugh"], 26.0, _dancer)
	if number % 5 == 3 and get_player_distance() < 16.0:
		_dancer.say("clap_with_me")
	if number % 7 == 5 and get_player_distance() < 25.0:
		Sounds.play("cheer", self, global_position + Vector3.UP * 1.5, -9.0, 35.0)
	return randf_range(3.0, 5.0)


func get_prompt(_someone: Person) -> String:
	return "Dance with him"


func use(_someone: Person, who: Player) -> void:
	who.perform("dance", 14.0, to_global(Vector3.FORWARD * 6.0))
	Sounds.play("cheer", self, global_position + Vector3.UP * 1.5, -6.0, 35.0)
	invite(3, 2.9, ["clap", "cheer", "photo"], 20.0, _dancer)
	if not has_meta("helped"):
		set_meta("helped", true)
		life.make_ripple("The whole block is smiling.")
