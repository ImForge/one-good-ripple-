extends Act
## Two neighbors clean up the block on their day off. Help them, and it goes faster.

const AMOUNT := 8
const REACH := 6.5
const TALK: Array[String] = ["Who throws away half a bagel?!", "Found another straw.", "My knees, oh, my knees.", "Every little bit counts!"]

## The litter that still lies there.
var litter: Array[Node3D] = []
var picked := 0                ## How many of them you picked up.

var _crew: Array[Person] = []
var _is_done := false

static var _meshes: Array[ArrayMesh] = []


func set_up() -> void:
	duration = 420.0
	var kit := MeshKit.new()
	# One full bag, and a broom that leans on it.
	kit.skin("car_dark", [[Vector3(0.9, 0.24, -0.30), 0.03, 0.03], [Vector3(0.9, 0.24, -0.20), 0.20, 0.20], [Vector3(0.9, 0.24, 0.02), 0.27, 0.24], [Vector3(0.9, 0.24, 0.20), 0.20, 0.20], [Vector3(0.9, 0.24, 0.28), 0.04, 0.04]], 14)
	kit.bar("wood", Vector3(0.62, 0.03, -0.1), Vector3(0.86, 1.25, 0.02), 0.012, 0.012, 7, Color(0.75, 0.58, 0.36))
	kit.box("cloth", Vector3(0.62, 0.06, -0.1), Vector3(0.30, 0.10, 0.05), Color(0.80, 0.66, 0.28))
	add_mesh(kit)
	_crew.append(cast("female_adult_14", Vector3(-0.3, 0, 0.2), Vector3(0, 0, -2), ["idle", "look_around"]))
	_crew.append(cast("gardener_male_01", Vector3(0.4, 0, 0.5), Vector3(0, 0, -2), ["idle", "stretch"]))
	for person in _crew:
		person.get_model().give(_make_bag(), "Bip01 L Hand")
	for attempt in 60:
		if litter.size() == AMOUNT:
			break
		var spot := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(1.3, REACH)
		if life.is_walkable(to_global(spot)) and litter.all(func(other: Node3D) -> bool: return other.position.distance_to(spot) > 0.9):
			_drop(spot)


func _drop(spot: Vector3) -> void:
	if _meshes.is_empty():
		_draw_litter()
	var piece := MeshInstance3D.new()
	piece.mesh = _meshes[litter.size() % _meshes.size()]
	piece.position = spot + Vector3.UP * 0.01
	piece.rotation.y = randf() * TAU
	piece.visibility_range_end = 45.0
	add_child(piece)
	litter.append(piece)
	var action := Action.new()
	action.words = "Pick it up"
	action.focus = Vector3.UP * 0.25
	action.effect = _pick_up.bind(piece)
	piece.add_child(action)


func _pick_up(who: Player, piece: Node3D) -> void:
	if piece not in litter:
		return
	who.perform("crouch", 0.9, piece.global_position)
	picked += 1
	Hud.find(self).announce("%d of %d pieces left" % [litter.size() - 1, AMOUNT])
	_take(piece)


func _take(piece: Node3D) -> void:
	if piece not in litter:
		return
	litter.erase(piece)
	Sounds.play("shelf", self, piece.global_position, -8.0, 12.0)
	piece.queue_free()
	if litter.is_empty():
		_finish()


func _finish() -> void:
	if _is_done:
		return
	_is_done = true
	duration = age + 25.0
	for person in _crew:
		if is_instance_valid(person) and person.state != Person.State.TROUBLE:
			person.start_calmly(["cheer", "clap", "stretch"])
			person.keep_facing(player)
	if picked >= 2:
		_crew[0].say_silently("Look at that! You could eat off this sidewalk. Please don't.")
		life.make_ripple("The block is clean again.")
	elif get_player_distance() < 20.0:
		_crew[0].say_silently("All done. Coffee?")


func beat(number: int) -> float:
	if _is_done:
		return 60.0
	if number == 0:
		return 2.0
	var person := _crew[number % _crew.size()]
	if not is_ready(person) or litter.is_empty():
		return 1.5
	# They are in no hurry, so there is always something left for you.
	var piece: Node3D = litter.pick_random()
	person.go_to(piece.global_position, func() -> void:
		person.start_standing(person.position, person.get_model().rotation.y, ["crouch"])
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			if is_instance_valid(piece) and not piece.is_queued_for_deletion():
				_take(piece)
			if is_instance_valid(person) and person.state == Person.State.STANDING:
				person.set_moves(["idle", "look_around"])))
	if randf() < 0.6 and get_player_distance() < 14.0:
		person.say_silently(TALK.pick_random())
	return randf_range(7.0, 11.0)


func get_prompt(_someone: Person) -> String:
	return "Help clean up" if not _is_done else ""


func use(someone: Person, _who: Player) -> void:
	someone.say_silently("Yes, please! Just pick up whatever you see.")


static func _make_bag() -> MeshInstance3D:
	var kit := MeshKit.new()
	# Hanging from a hand whose fingers point down along +X.
	kit.bar("car_dark", Vector3(0.08, 0.03, 0), Vector3(0.20, 0.03, 0), 0.02, 0.09, 10)
	kit.bar("car_dark", Vector3(0.20, 0.03, 0), Vector3(0.42, 0.03, 0), 0.09, 0.13, 10)
	kit.bar("car_dark", Vector3(0.42, 0.03, 0), Vector3(0.50, 0.03, 0), 0.13, 0.07, 10)
	var bag := kit.make_node("Bag")
	bag.visibility_range_end = 45.0
	return bag


static func _draw_litter() -> void:
	# A cup on its side, a can, a sheet of newspaper and a paper bag.
	var cup := MeshKit.new()
	cup.bar("plain", Vector3(-0.06, 0.035, 0), Vector3(0.05, 0.04, 0), 0.028, 0.038, 12, Color(0.93, 0.92, 0.88))
	cup.bar("cloth", Vector3(-0.03, 0.036, 0), Vector3(0.02, 0.038, 0), 0.032, 0.037, 12, Color(0.50, 0.34, 0.20))
	cup.bar("plain", Vector3(0.11, 0.008, 0.05), Vector3(0.12, 0.008, 0.05), 0.04, 0.04, 12, Color(0.12, 0.10, 0.09))
	var can := MeshKit.new()
	can.bar("metal", Vector3(-0.06, 0.033, 0), Vector3(0.06, 0.033, 0), 0.032, 0.032, 14, Color(0.85, 0.25, 0.15))
	var paper := MeshKit.new()
	paper.box("plain", Vector3(0, 0.012, 0), Vector3(0.30, 0.006, 0.22), Color(0.86, 0.84, 0.78), Basis(Vector3.BACK, 0.06))
	paper.box("plain", Vector3(0.06, 0.035, 0.03), Vector3(0.26, 0.005, 0.20), Color(0.80, 0.78, 0.72), Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, -0.22))
	var bag := MeshKit.new()
	bag.box("cloth", Vector3(0, 0.05, 0), Vector3(0.24, 0.10, 0.15), Color(0.68, 0.52, 0.34), Basis(Vector3.UP, 0.3))
	bag.box("cloth", Vector3(0.14, 0.04, 0.05), Vector3(0.10, 0.07, 0.12), Color(0.62, 0.46, 0.30), Basis(Vector3.UP, 0.6))
	for kit: MeshKit in [cup, can, paper, bag]:
		_meshes.append(kit.make_mesh())
