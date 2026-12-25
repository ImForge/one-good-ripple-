class_name GymStation
extends Interactable
## A machine or a spot where someone can train. It faces -Z.
##
## You: E starts, Space is one repetition, E or walking away stops. Every repetition
## gives you a bit of a pump, and shows (see "pump" in character_model.gd).

const SECONDS_PER_REP := 1.5
const PUMP_PER_REP := {"curl": 0.035, "bench": 0.045, "squat": 0.045, "pull_up": 0.055, "punch": 0.012, "run": 0.004}
const TIRING := 14.0           ## After about this many you start to shake.

var exercise := "curl"
var exit := Vector3(0.0, 0.0, 0.9)
var workout: Workout
var player: Player
var athlete: Person
var reps := 0
var meters := 0.0

var _way := 0.0                ## 0 to 1 while a repetition is going on.
var _is_lifting := false
var _bag: Node3D
var _bag_swing := Vector2.ZERO ## How far the bag hangs, and how fast it swings.
var _belt: Node3D
var _sets_left := 0
var _pause := randf_range(0.5, 3.0)
var _left_first := false


func setup(what: String, bar: Node3D = null) -> void:
	exercise = what
	focus = Vector3(0.0, 1.0, 0.0)
	workout = Workout.new()
	add_child(workout)
	if bar:
		add_child(bar)
	workout.setup(what, bar)
	workout.rest_bar()


func set_bag(bag: Node3D) -> void:
	_bag = bag


func set_belt(belt: Node3D) -> void:
	_belt = belt


func get_prompt() -> String:
	if player:
		return "Stop"
	return {
		"curl": "Do biceps curls", "squat": "Do squats", "bench": "Bench press", "pull_up": "Do pull-ups",
		"run": "Run on the treadmill", "punch": "Punch the bag"}[exercise]


## What the screen says while you train.
func get_status() -> String:
	var pump := roundi(player.get_model().pump * 100.0) if player else 0
	if exercise == "run":
		return "Treadmill   %d m   Space: faster   Pump %d%%" % [meters, pump]
	return "%s   %d   Space: one more   Pump %d%%" % [Workout.NAMES[exercise], reps, pump]


func can_use(_who: Player) -> bool:
	return athlete == null


func use(who: Player) -> void:
	if player:
		stop()
		return
	player = who
	reps = 0
	meters = 0.0
	player.global_position = global_position
	player.reset_physics_interpolation()
	player.use_station(self)
	workout.run_speed = 2.4
	workout.begin(player, player.get_model())
	if exercise != "run" and exercise != "punch":
		Sounds.play("weights", self, get_focus(), -8.0, 15.0)


func stop() -> void:
	var who := player
	player = null
	workout.end()
	_finish_rep()
	_way = 0.0
	who.leave_station(global_transform * exit, global_rotation.y)
	if exercise != "run" and exercise != "punch":
		Sounds.play("weights", self, get_focus(), -4.0, 20.0)


## A neighbor trains here, set after set.
func add_athlete(person: Person) -> void:
	athlete = person
	person.position = global_position
	person.start_training()
	person.reset_physics_interpolation()
	workout.run_speed = randf_range(2.3, 3.6)
	workout.begin(person, person.get_model())
	_sets_left = randi_range(6, 12)


func _physics_process(delta: float) -> void:
	if player:
		_train_player()
	elif is_instance_valid(athlete):
		_train_athlete(delta)
	if exercise == "run" and workout.model:
		meters += workout.run_speed * delta
	_swing_bag(delta)
	if workout.model == null:
		return
	if _is_lifting:
		_way += delta / (SECONDS_PER_REP * (0.3 if exercise == "punch" else 1.0 + workout.tired * 0.5))
		var wave := sin(_way * PI)
		workout.lift = (-wave if _left_first else wave) if exercise == "punch" else smoothstep(0.0, 1.0, wave)
		if _way >= 0.5 and _way - delta / 0.45 < 0.5 and exercise == "punch":
			_hit_bag()
		if _way >= 1.0:
			_finish_rep()
			reps += 1
			if player:
				player.gain_pump(PUMP_PER_REP[exercise])
	workout.pose(delta)


func _process(delta: float) -> void:
	if _belt and workout.model:
		# The stripes on the belt run backward under your feet.
		_belt.position.z = fmod(_belt.position.z + workout.run_speed * delta, 0.30)


func _train_player() -> void:
	workout.tired = clampf((reps - TIRING * 0.5) / TIRING, 0.0, 1.0)
	if Input.is_action_just_pressed("jump"):
		if exercise == "run":
			workout.run_speed = workout.run_speed + 0.8 if workout.run_speed < 6.0 else 2.4
		elif not _is_lifting:
			_start_rep()
	if exercise == "run":
		player.gain_pump(PUMP_PER_REP.run * get_physics_process_delta_time() * workout.run_speed)
	for key: String in ["move_forward", "move_back", "move_left", "move_right"]:
		if Input.is_action_just_pressed(key):
			stop()
			return


func _train_athlete(delta: float) -> void:
	workout.tired = clampf(1.0 - _sets_left / 5.0, 0.0, 0.7)
	_pause -= delta
	if exercise == "run" or _is_lifting or _pause > 0.0:
		return
	_start_rep()
	_sets_left -= 1
	_pause = 0.2 if exercise == "punch" else SECONDS_PER_REP * 1.5 + 0.1
	if _sets_left <= 0:
		_sets_left = randi_range(6, 12)
		_pause += randf_range(4.0, 9.0) # A breather between two sets.


func _start_rep() -> void:
	_is_lifting = true
	_way = 0.0
	_left_first = not _left_first


func _finish_rep() -> void:
	_is_lifting = false
	workout.lift = 0.0


func _hit_bag() -> void:
	_bag_swing.y += 2.2
	Sounds.play("hit_body", self, global_transform * Vector3(0.0, 1.4, -0.7), -5.0, 18.0)


## A bag on a chain is a pendulum: the farther out it hangs, the harder it is pulled back.
func _swing_bag(delta: float) -> void:
	if _bag == null:
		return
	_bag_swing.y -= (_bag_swing.x * 9.0 + _bag_swing.y * 1.1) * delta
	_bag_swing.x += _bag_swing.y * delta * 0.35
	_bag.rotation.x = _bag_swing.x
