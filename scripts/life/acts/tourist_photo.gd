extends Act
## Two tourists would love a photo with both of them in it. What you shout decides
## how it turns out.

const SHOUTS: Array[String] = ["Say cheese!", "Say PIZZA!", "Okay, now a silly one!"]
const POSES: Array[Array] = [["greet", "idle"], ["cheer", "laugh_loud"], ["silly", "dance_wild"]]
const ANSWERS: Array[String] = ["Perfect. My mother will print this.", "Ha! My eyes are closed, but I love it.", "That is the one. That goes on the wall!"]

var photos := 0

var _asks: Person
var _other: Person
var _look: CloseLook
var _is_posing := false


func set_up() -> void:
	duration = 300.0
	_asks = cast("female_adult_05", Vector3(0.42, 0, 0), Vector3(0.1, 0, -3), ["phone", "look_around", "talk_excited"])
	_other = cast("male_adult_09", Vector3(-0.42, 0, 0.05), Vector3(-0.1, 0, -3), ["look_around", "wait", "photo"])
	_asks.get_model().give(HandThings.make("backpack"), "Bip01 Spine2")


func beat(_number: int) -> float:
	if not _is_posing and photos == 0 and get_player_distance() < 9.0:
		_asks.keep_facing(player)
		_asks.say_silently("Excuse me! Could you take a photo of us?")
		return randf_range(13.0, 18.0)
	return 2.0


func get_prompt(_someone: Person) -> String:
	return "" if _is_posing or photos >= 3 else "Take their photo" if photos == 0 else "Take another one"


func use(_someone: Person, who: Player) -> void:
	var hud := Hud.find(self)
	if _is_posing or photos >= 3 or hud == null or not is_ready(_asks) or not is_ready(_other):
		return
	_is_posing = true
	must_stay = true
	# They turn to where you stand, so any background you like is fine.
	var offset := to_local(who.global_position)
	offset.y = 0.0
	offset = offset.normalized() if offset.length() > 0.1 else Vector3.FORWARD
	for person: Person in [_asks, _other]:
		person.keep_facing(who)
		person.set_moves(["idle"])
	_look = CloseLook.begin(self, offset * 2.5 + Vector3.UP * 1.45, Vector3.UP * 1.05, true)
	_look.ended.connect(_stop)
	_asks.say_silently("Here is my phone. Get the whole street in, okay?")
	hud.ask(SHOUTS, shoot, _asks)


func shoot(number: int) -> void:
	if not _is_posing:
		return
	photos += 1
	for i in 2:
		var person: Person = [_asks, _other][i]
		if is_ready(person):
			person.set_moves([POSES[number][i]])
	var tween := create_tween()
	tween.tween_interval(1.1)
	tween.tween_callback(func() -> void: _flash())
	tween.tween_interval(1.2)
	tween.tween_callback(func() -> void:
		if is_ready(_asks):
			_asks.say_silently(ANSWERS[number])
		make_ripple_once("A photo they will keep for forty years.")
		if is_instance_valid(_look):
			_look.end())


func _flash() -> void:
	var lamp := OmniLight3D.new()
	lamp.light_energy = 4.0
	lamp.omni_range = 5.0
	add_child(lamp)
	lamp.global_position = player.global_position + Vector3.UP * 1.6
	var tween := lamp.create_tween()
	tween.tween_property(lamp, "light_energy", 0.0, 0.18)
	tween.tween_callback(lamp.queue_free)
	Sounds.play("shutter", self, lamp.global_position, -5.0, 18.0)


## Also when you just walk off with their phone. They get it back somehow.
func _stop() -> void:
	_is_posing = false
	must_stay = false
	var hud := Hud.find(self)
	if hud and is_instance_valid(_asks) and hud.is_asking_about(_asks):
		hud.stop_asking()
	for person: Person in [_asks, _other]:
		if is_ready(person):
			person.set_moves(["laugh", "talk_excited", "phone"])
