extends Act
## Quest: Emma lost her beagle. He is not far, and he barks when you come close.

enum Step { ASKING, SEARCHING, WALKING_BACK, FOUND }

var step := Step.ASKING
var dog: Dog
var owner_of_dog: Person

var _call: Action
var _last_seen := Vector3.ZERO
var _next_bark := 3.0


func set_up() -> void:
	duration = 300.0
	owner_of_dog = cast("female_adult_17", Vector3.ZERO, Vector3.FORWARD, ["look_around", "nervous", "look_around", "think"])


func beat(_number: int) -> float:
	if step == Step.ASKING and get_player_distance() < 12.0:
		owner_of_dog.keep_facing(player)
		return owner_of_dog.say("seen_my_dog") + 14.0
	return 2.0


func get_prompt(_someone: Person) -> String:
	return "Help find Biscuit" if step == Step.ASKING else ""


func use(_someone: Person, who: Player) -> void:
	var spot := life.find_spot(global_position, 45.0, 85.0)
	if not spot.is_finite():
		return
	step = Step.SEARCHING
	must_stay = true
	duration = INF
	who.perform("greet", 1.6, owner_of_dog.global_position)
	owner_of_dog.say_silently("Thank you! He's a beagle. He ran that way, he loves food trucks.")
	dog = Dog.new()
	add_child(dog)
	dog.global_position = spot
	# She only knows roughly where he went. Your ears have to do the rest.
	_last_seen = spot + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 14.0
	_call = Action.new()
	_call.words = "Call Biscuit"
	_call.focus = Vector3.UP * 0.4
	_call.effect = _find
	dog.add_child(_call)


func _find(who: Player) -> void:
	step = Step.WALKING_BACK
	_call.is_open = false
	who.perform("crouch", 1.8, dog.global_position)
	dog.be_happy(4.0)
	dog.follow(who, Vector3(0.7, 0.0, 0.6))


func _process(delta: float) -> void:
	if step == Step.SEARCHING:
		_next_bark -= delta
		if _next_bark < 0.0 and dog.global_position.distance_to(player.global_position) < 45.0:
			_next_bark = randf_range(4.0, 8.0)
			dog.bark(randi_range(1, 3))
	elif step == Step.WALKING_BACK and dog.global_position.distance_to(owner_of_dog.global_position) < 5.0:
		_reunite()


func _reunite() -> void:
	step = Step.FOUND
	must_stay = false
	duration = age + 25.0
	owner_of_dog.keep_facing(dog)
	owner_of_dog.set_moves(["cheer", "clap", "laugh"])
	owner_of_dog.say("found_him")
	dog.follow(owner_of_dog, Vector3(0.0, 0.0, -0.8))
	dog.be_happy(12.0)
	invite(3, 3.0, ["clap", "cheer"], 9.0, dog)
	life.make_ripple("Biscuit is home.")
	Phone.tell(self, "biscuit")


func get_goal() -> Dictionary:
	match step:
		Step.SEARCHING:
			if player.global_position.distance_to(_last_seen) > 22.0:
				return {text = "Biscuit was last seen here", spot = _last_seen}
			return {text = "Listen for barking", spot = Vector3.INF}
		Step.WALKING_BACK:
			if player.global_position.distance_to(dog.global_position) > 14.0:
				return {text = "Biscuit is waiting for you", spot = dog.global_position}
			return {text = "Bring Biscuit home", spot = owner_of_dog.global_position}
	return {}
