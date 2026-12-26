extends Act
## Two people argue about something very small, until it gets out of hand. You can
## step in and calm them down, if you are quick enough.

const ABOUT: Array[Array] = [
	["You took my parking spot!", "It's a PUBLIC street!"],
	["Pineapple does NOT go on pizza!", "It does on MINE!"],
	["You stepped on my new shoes!", "Your shoes stepped on ME!"],
	["The Mets are better and you know it!", "Say that again. Say it AGAIN."],
]

var _a: Person
var _b: Person
var _talk: Array
var _peace: PeaceMaker
var _is_over := false


func set_up() -> void:
	duration = 90.0
	_talk = ABOUT.pick_random()
	var men: Array = ["male_adult_01", "male_adult_06", "male_adult_12", "male_adult_18", "male_adult_20"]
	men.shuffle()
	_a = cast(men[0], Vector3(0, 0, 0.6), Vector3(0, 0, -0.6), ["annoyed", "talk_excited", "shrug"])
	_b = cast(men[1], Vector3(0, 0, -0.6), Vector3(0, 0, 0.6), ["annoyed", "talk_excited", "shrug"])
	_peace = PeaceMaker.new()
	_peace.fight = self
	add_child(_peace)


func beat(number: int) -> float:
	if _is_over or not is_instance_valid(_a) or not is_instance_valid(_b):
		return 60.0
	match number:
		0:
			_a.say_silently(_talk[0])
			return 2.6
		1:
			_b.say_silently(_talk[1])
			return 3.0
		2:
			_a.say_silently("That's IT!")
			return 1.6
		3:
			# Nobody starts swinging while no one is there to see it.
			if get_player_distance() > 30.0:
				_beat = 0
				return 4.0
			for person: Person in [_a, _b]:
				person.get_trouble().nerve = 1.0
				person.get_trouble().health = 90.0
			_a.get_trouble().start_fight(_b)
			_b.get_trouble().start_fight(_a)
			life.crowd.alarm(get_middle(), _a)
			return 60.0
	return 60.0


func can_calm() -> bool:
	return not _is_over and is_instance_valid(_a) and is_instance_valid(_b) and get_player_distance() < 3.5


func get_middle() -> Vector3:
	return (_a.global_position + _b.global_position) / 2.0 if is_instance_valid(_a) and is_instance_valid(_b) else global_position


## Words first. It works better before the first punch than after it.
func calm(who: Player) -> void:
	var is_fighting := _a.state == Person.State.TROUBLE or _b.state == Person.State.TROUBLE
	who.perform("talk_excited", 1.5, get_middle())
	if is_fighting and randf() < 0.4:
		_a.say_silently("Stay out of this!")
		return
	_is_over = true
	duration = age + 12.0
	for person: Person in [_a, _b]:
		if person.trouble:
			person.trouble.culprit = null
		person.start_calmly(["talk_relaxed", "nod", "shrug"])
	_a.say_silently("...You're right. This is stupid.")
	_b.say_silently("Sorry, man. Want to get a slice?")
	life.make_ripple("You broke up a fight. With words!")


func is_over() -> bool:
	return super() or not is_instance_valid(_a) or not is_instance_valid(_b)


## What you use to step in between them.
class PeaceMaker extends Interactable:
	var fight: Act

	func get_focus() -> Vector3:
		return fight.get_middle() + Vector3.UP * 1.1

	func get_prompt() -> String:
		return "Hey! Break it up!"

	func can_use(player: Player) -> bool:
		return fight.can_calm() and not player.is_down

	func use(player: Player) -> void:
		fight.calm(player)
