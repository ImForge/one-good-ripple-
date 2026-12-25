extends Act
## Three men in dark suits and a briefcase. It is about dessert. It always was.

var _men: Array[Person] = []
var _lid: Node3D
var _is_open := false


func set_up() -> void:
	duration = 300.0
	var kit := MeshKit.new()
	kit.block("wood", Vector3.ZERO, Vector3(0.62, 0.58, 0.46), Color(0.45, 0.30, 0.18))
	for y: float in [0.06, 0.29, 0.52]:
		kit.box("wood", Vector3(0, y, 0), Vector3(0.65, 0.07, 0.49), Color(0.55, 0.38, 0.24))
	# The case, and what is inside.
	kit.block("cloth", Vector3(0, 0.58, 0), Vector3(0.50, 0.09, 0.36), Color(0.09, 0.06, 0.05))
	kit.box("cloth", Vector3(0, 0.672, 0), Vector3(0.46, 0.004, 0.32), Color(0.55, 0.06, 0.10))
	for i in 6:
		var spot := Vector3(-0.17 + (i % 3) * 0.17, 0.692, -0.075 + (i / 3) * 0.15)
		kit.bar("cloth", spot - Vector3(0.055, 0, 0), spot + Vector3(0.055, 0, 0), 0.019, 0.019, 10, Color(0.74, 0.46, 0.20))
		for side: float in [-1.0, 1.0]:
			kit.bar("plain", spot + Vector3(side * 0.05, 0, 0), spot + Vector3(side * 0.070, 0, 0), 0.018, 0.007, 10, Color(0.97, 0.95, 0.88))
	add_mesh(kit, Vector3.ZERO, Vector3(0.62, 0.68, 0.46))
	var lid := MeshKit.new()
	lid.box("cloth", Vector3(0, 0.025, -0.18), Vector3(0.50, 0.05, 0.36), Color(0.09, 0.06, 0.05))
	for x: float in [-0.15, 0.15]:
		lid.box("metal", Vector3(x, 0.01, -0.362), Vector3(0.05, 0.03, 0.008), Color(0.85, 0.70, 0.35))
	_lid = add_mesh(lid, Vector3(0, 0.672, 0.18))
	var files: Array[String] = ["business_male_01", "business_male_03", "business_male_02"]
	var spots: Array[Vector3] = [Vector3(0, 0, 0.85), Vector3(-0.95, 0, 0.10), Vector3(0.95, 0, 0.10)]
	for i in 3:
		var man := cast(files[i], spots[i], Vector3.ZERO if i == 0 else Vector3(0, 0, -3), ["think", "nod", "idle"] if i == 0 else ["look_around", "idle", "listen"])
		man.get_model().give(HandThings.make("fedora"), "Bip01 Head")
		_men.append(man)


func beat(number: int) -> float:
	var near := get_player_distance() < 13.0
	match number % 5:
		0:
			if near:
				return _men[1].say("tiramisu") + 1.5
		1:
			_open(true)
			return 6.0
		2:
			if near:
				_men[0].set_moves(["annoyed", "think"])
				return _men[0].say("dessert") + 2.0
		3:
			_open(false)
	return randf_range(4.0, 7.0)


func _open(open: bool) -> void:
	if open == _is_open:
		return
	_is_open = open
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_lid, "rotation:x", 1.75 if open else 0.0, 0.7)
	Sounds.play("car_door", self, global_position + Vector3.UP * 0.7, -22.0, 9.0)


func get_prompt(_someone: Person) -> String:
	return "Pretend you saw nothing"


func use(someone: Person, who: Player) -> void:
	_open(true)
	who.perform("think", 3.0, someone.global_position)
	_men[0].say("cannoli")
	if not has_meta("helped"):
		set_meta("helped", true)
		var treat := who.get_model().give(HandThings.make("cannoli"), "Bip01 L Hand")
		get_tree().create_timer(12.0).timeout.connect(func() -> void:
			if is_instance_valid(treat):
				treat.get_parent().queue_free())
		life.make_ripple("You have one cannoli and no questions.")
