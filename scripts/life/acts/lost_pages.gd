extends Act
## Quest: the wind takes Ines' poem, one page at a time. Run after them!
##
## You catch a page by touching it, so there is no button to press. Some pages fly
## off again just before you get there.

enum Step { ASKING, CATCHING, BRINGING, READING, DONE }

const POEM: Array[String] = [
	"The city hums a song that nobody taught it.",
	"A bus sighs. A pigeon takes a seat in the front row.",
	"Somebody holds a door for somebody else's whole afternoon.",
	"We are all late, and we all stop for the same dog.",
	"Drop a kind word here, and it rolls downhill for blocks.",
	"So drop one. Then listen.",
]
## How often the wind steals each page from under your nose.
const GUSTS: Array[int] = [0, 1, 0, 1, 1, 2]
const CATCH := 1.3             ## Meters. Generous, because thumbs are not precise.
const SCARE := 3.2
const TOO_HIGH := 2.3

var step := Step.ASKING
var poet: Person
var pages: Array[LoosePage] = []

var _is_windy := false         ## The pages are out of her hands.
var _bundle: Node3D
var _line := 0


func set_up() -> void:
	duration = 300.0
	poet = cast("female_adult_12", Vector3.ZERO, Vector3.FORWARD, ["idle"])
	_hold_pages()


## Both hands hold the page up in front of her, however she stands.
func _hold_pages() -> void:
	var body := poet.get_model()
	_bundle = LoosePage.make_sheet()
	body.add_child(_bundle)
	_bundle.transform = Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(0.0, 1.18, -0.34))
	body.hands.hold("left_hand", _bundle, Vector3(-0.15, -0.01, 0.06))
	body.hands.hold("right_hand", _bundle, Vector3(0.15, -0.01, 0.06))


func _let_go() -> void:
	poet.get_model().hands.let_go()
	_bundle.queue_free()


func beat(_number: int) -> float:
	match step:
		Step.ASKING:
			if not _is_windy and get_player_distance() < 13.0 and player.vehicle == null:
				_blow_away()
				return poet.say_silently("No, no, no! My poem!") + 1.0
			if _is_windy and get_player_distance() < 12.0:
				return poet.say_silently("That was the only copy! Can you help me catch it?") + 12.0
		Step.READING:
			return _read_on()
	return 1.0


func get_prompt(_someone: Person) -> String:
	match step:
		Step.ASKING:
			return "Help catch the pages"
		Step.BRINGING:
			return "Give Ines her poem"
	return ""


func use(_someone: Person, who: Player) -> void:
	if step == Step.ASKING:
		_start()
		who.perform("greet", 1.6, poet.global_position)
		poet.say_silently("Thank you! Six pages. They went everywhere!")
	elif step == Step.BRINGING:
		step = Step.READING
		who.perform("present", 1.8, poet.global_position)
		who.get_model().hands.reach_once("right_hand", poet.global_position + Vector3.UP * 1.2)
		_hold_pages()
		poet.keep_facing(who)
		poet.set_moves(["idle", "talk_relaxed"])
		_next_beat = poet.say_silently("All six! Okay. Deep breath. Will you stay and listen?") + 0.5
		invite(4, 3.0, ["listen", "nod", "listen"], 45.0, poet)


func _start() -> void:
	if not _is_windy:
		_blow_away()
	step = Step.CATCHING
	must_stay = true
	# She doesn't wait forever, but longer than anyone needs.
	duration = age + 1500.0


func _blow_away() -> void:
	_is_windy = true
	_let_go()
	poet.set_moves(["nervous", "look_around", "annoyed"])
	Sounds.play("whoosh", self, global_position + Vector3.UP, -4.0, 25.0, 0.6)
	for i in POEM.size():
		var page := LoosePage.new()
		page.number = i
		page.gusts = GUSTS[i]
		add_child(page)
		page.global_position = poet.global_position + Vector3.UP * 1.2
		page.fly_to(_find_landing(global_position, 8.0 + i * 3.0, 14.0 + i * 4.0))
		pages.append(page)


## On top of whatever is there, because the road is lower than the sidewalk.
func _find_landing(from: Vector3, closest: float, farthest: float) -> Vector3:
	var spot := find_place(from, closest, farthest)
	var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 0.6, CityBuilder.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit.position if hit else spot) + Vector3.UP * 0.02


func _physics_process(delta: float) -> void:
	super(delta)
	if pages.is_empty() or player.vehicle or player.station or player.is_down:
		return
	for page: LoosePage in pages.duplicate():
		var way := page.global_position - player.global_position
		var height := way.y
		way.y = 0.0
		if absf(height) > TOO_HIGH:
			continue
		# In the first second they all leave her hands. Nobody is that quick.
		if page.is_flying and page.gusts == GUSTS[page.number] and way.length() > 0.5 and step == Step.ASKING:
			continue
		if way.length() < CATCH:
			_catch(page)
		elif way.length() < SCARE and page.gusts > 0 and not page.is_flying:
			page.gusts -= 1
			# Away from you, and never far: a chase, not a hike.
			page.fly_to(_find_landing(page.global_position + way.normalized() * 4.0, 1.0, 4.0))
			Sounds.play("whoosh", self, page.global_position, -12.0, 15.0, 0.8)


func _catch(page: LoosePage) -> void:
	if step == Step.ASKING:
		_start() # Catching one says more than a yes.
	player.get_model().hands.reach_once("right_hand", page.global_position, 0.5)
	Sounds.play("shelf", self, page.global_position, -6.0, 10.0, 1.3)
	Hud.find(self).announce("Page %d: \"%s\"" % [page.number + 1, POEM[page.number]])
	pages.erase(page)
	page.queue_free()
	if pages.is_empty():
		step = Step.BRINGING
		poet.set_moves(["cheer", "look_around", "nervous"])


## One line at a time, and then the street claps.
func _read_on() -> float:
	if _line < POEM.size():
		_line += 1
		return poet.say_silently(POEM[_line - 1]) + 0.3
	step = Step.DONE
	must_stay = false
	duration = age + 25.0
	_let_go()
	poet.set_moves(["laugh", "greet", "cheer"])
	poet.say_silently("I did it. I really did it! Thank you.")
	for person in life.crowd.people:
		if person.act == null and person.state == Person.State.STANDING and person.position.distance_to(global_position) < 5.0:
			person.set_moves(["clap", "cheer"])
	if get_player_distance() < 8.0 and player.vehicle == null and player.station == null:
		player.perform("clap", 3.0, poet.global_position)
	Sounds.play("cheer", self, global_position + Vector3.UP, -8.0, 30.0)
	life.make_ripple("A poem found its voice, and its audience.")
	Phone.tell(self, "poem")
	return 5.0


func get_goal() -> Dictionary:
	match step:
		Step.ASKING:
			if is_expected:
				return {text = "Ines and her poem", spot = poet.global_position}
		Step.CATCHING:
			var nearest := pages[0]
			for page in pages:
				if page.global_position.distance_to(player.global_position) < nearest.global_position.distance_to(player.global_position):
					nearest = page
			return {text = "Catch the pages: %d of %d" % [POEM.size() - pages.size(), POEM.size()], spot = nearest.global_position}
		Step.BRINGING:
			return {text = "Bring Ines her poem", spot = poet.global_position}
	return {}
