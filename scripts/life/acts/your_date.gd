extends "res://scripts/life/acts/sidewalk_date.gd"
## Quest: this time the second chair is yours.

const TALK := [
	{line = "You came! I got us a table, a candle and one cake. I may have eaten the first one.", answers = [
		["You look great.", "Stop. Okay, don't stop.", 1],
		["There was a first cake?", "There were two first cakes. We don't talk about it.", 1],
		["Is this chair clean?", "Wow. Romance is alive.", 0]]},
	{line = "So what do you do all day? Everyone keeps telling me about 'that person who helps'.", answers = [
		["I just say hi to people.", "That's rarer than you think.", 1],
		["I lift. A lot.", "I noticed. The table noticed.", 1],
		["What do you do?", "I teach music. Nobody ever asks back. Thank you.", 2]]},
	{line = "Can I tell you something? I almost didn't text you. I was scared it would be weird.", answers = [
		["I'm really glad you did.", "Me too.", 2],
		["It is a bit weird.", "Good weird, though. Right? Good weird.", 1],
		["I almost didn't answer.", "Then we were both brave today.", 2]]},
]

var _seat: Seat
var _round := 0
var _score := 0
var _is_done := false


func set_up() -> void:
	duration = 900.0
	must_stay = true
	_set_table()
	_her = cast_sitting("female_adult_08", Vector3(0, 0, -0.72), Vector3.ZERO, ["sit_look"])
	_seat = Seat.new()
	_seat.position = Vector3(0, 0, 0.74)
	_seat.exit = Vector3(0.75, 0.05, 0.35)
	_seat.sat_down.connect(_on_sat_down)
	_seat.stood_up.connect(_on_stood_up)
	add_child(_seat)


func beat(_number: int) -> float:
	_her.get_model().face.target = player if get_player_distance() < 12.0 else null
	return 1.0


func get_prompt(_someone: Person) -> String:
	return ""


func get_goal() -> Dictionary:
	return {} if _is_done or _seat.player else {text = "Maya's table", spot = global_position}


## If you never show up, she goes home, and she tells you so.
func is_over() -> bool:
	if super() and _seat.player == null:
		if not _is_done:
			_is_done = true
			Phone.tell(self, "stood_up")
		must_stay = false
		return true
	return false


func _on_sat_down() -> void:
	player.get_model().face.target = _her
	_her.get_model().face.target = player
	if not _is_done:
		_ask()


func _on_stood_up() -> void:
	Hud.find(self).stop_asking()
	if not _is_done and _round > 0:
		_her.say_silently("Oh. Okay. I'll be here a little longer, if you want to finish the cake.")


func _ask() -> void:
	var part: Dictionary = TALK[_round]
	_her.get_model().show_move("sit_talk")
	_her.say_silently(part.line)
	var words: Array[String] = []
	for answer: Array in part.answers:
		words.append(answer[0])
	await get_tree().create_timer(1.2).timeout
	if _seat.player and not _is_done:
		Hud.find(self).ask(words, _answer)


func _answer(number: int) -> void:
	var answer: Array = TALK[_round].answers[number]
	_score += answer[2]
	_round += 1
	player.get_model().show_move("sit_talk")
	_her.get_model().show_move("sit_look")
	await get_tree().create_timer(1.4).timeout
	var seconds := _her.say_silently(answer[1])
	_her.get_model().show_move("sit_talk")
	await get_tree().create_timer(seconds).timeout
	if _round < TALK.size():
		if _seat.player:
			_ask()
		return
	_is_done = true
	must_stay = false
	duration = age + 60.0
	_her.say_silently("I should go, I have a class at six. But... again? Soon?" if _score >= 3 else "Well. The cake was good.")
	if _score >= 3:
		life.make_ripple("Two brave people had one good evening.")
	Phone.tell(self, "after_date" if _score >= 3 else "after_bad_date")
