class_name Person
extends AnimatableBody3D
## Someone who lives in the neighborhood. They walk somewhere, stop now and then,
## step around others, sit on benches, and talk when you greet them.
##
## crowd.gd decides who exists. This script decides what each one does.

enum State { WALKING, RESTING, SITTING, STANDING, TALKING, BUMPED, TRAINING, TROUBLE }

const PERSONAL_SPACE := 1.5
const TURN_SPEED := 7.0

## Steps farther away than this make no sound.
const STEP_DISTANCE := 11.0

var state := State.WALKING
var walk_speed := 1.35
var velocity := Vector3.ZERO
var _ground := 0.0             ## How high the street is where they walk.

## The scene from scripts/life this person plays a part in, or null.
var act: Act

## What happens to them in a fight. Only made for those who need it.
var trouble: Trouble
## Seconds they keep running from something scary.
var panic := 0.0

var _walkways: Walkways
var _crowd: Crowd
var _model: CharacterModel
var _greeting: Greeting
var _speech: Label3D
var _speaker: AudioStreamPlayer3D
var _speech_left := 0.0
var _voice := ""
var _look: Dictionary
var _umbrella: Umbrella
var _talk: Conversation       ## What they know about you. Only made when you meet.
var _path := PackedVector3Array()
var _next := 0
var _time_left := 0.0
var _before_talking := State.WALKING
var _facing := 0.0
var _was_standing := false
var _away := Vector3.ZERO     ## Which way to lean to keep clear of others.
var _blocked := false
var _look_in := 0
var _home_facing := 0.0
var _moves: Array = []
var _startled := 0.0
var _waits_for_light := false
var _waited := 0.0
var _goal := Vector3.INF      ## Set when someone asked them to go somewhere.
var _on_arrival: Callable
var _look_at: Node3D          ## Someone standing keeps facing this.
var _leaves_in := INF         ## Someone watching something leaves again.


func setup(crowd: Crowd, walkways: Walkways, look: Dictionary) -> void:
	_crowd = crowd
	_walkways = walkways
	collision_layer = CityBuilder.LAYER_PEOPLE
	collision_mask = 0
	sync_to_physics = false

	_model = CharacterModel.new()
	_model.person = Looks.get_scene(look)
	_model.is_woman = Looks.is_woman(look)
	_model.stepped.connect(_play_step)
	_model.walk_style = ["walk", "walk_relaxed", "walk_cool", "walk_busy"].pick_random()
	walk_speed = randf_range(1.45, 1.75) if _model.walk_style == "walk_busy" else randf_range(1.0, 1.35)
	if look.get("elder", false):
		_model.walk_style = "walk_slow"
		walk_speed = randf_range(0.75, 0.95)
	# Nobody is exactly the same height.
	_model.scale = Vector3.ONE * randf_range(0.94, 1.05)
	add_child(_model)

	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.75
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.88
	add_child(collision)

	_greeting = Greeting.new()
	_greeting.person = self
	add_child(_greeting)

	_speech = Label3D.new()
	_speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_speech.font_size = 34
	_speech.outline_size = 10
	_speech.pixel_size = 0.004
	_speech.width = 520.0 # Long lines wrap instead of filling the whole screen.
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_speech.position.y = 2.02
	_speech.visible = false
	add_child(_speech)

	_voice = look.voice
	_look = look
	if act == null:
		Suitcase.maybe_give_to(self, look)
	_speaker = AudioStreamPlayer3D.new()
	_speaker.bus = &"Voices"
	_speaker.unit_size = 5.0
	_speaker.max_db = 0.0
	_speaker.max_distance = 28.0
	_speaker.position.y = 1.6
	# People who share a voice still sound a little different.
	_speaker.pitch_scale = randf_range(0.95, 1.05)
	add_child(_speaker)


func _ready() -> void:
	_model.face.voice = _speaker


## Puts them somewhere on the sidewalk, already on their way.
func start_walking(where: Vector3) -> void:
	position = where
	_facing = randf() * TAU
	_model.rotation.y = _facing
	_look_in = randi() % 6
	reset_physics_interpolation()
	_choose_destination()


## Goes on with a way that somebody in the distance (far_crowd.gd) was already walking.
func carry_on(where: Vector3, facing: float, speed: float, way: PackedVector3Array) -> void:
	position = where
	_ground = where.y
	_facing = facing
	_model.rotation.y = facing
	_look_in = randi() % 6
	velocity = Vector3.FORWARD.rotated(Vector3.UP, facing) * speed
	reset_physics_interpolation()
	if way.is_empty():
		_choose_destination()
		return
	state = State.WALKING
	_path = way
	_next = 0
	if speed > 0.0:
		_model.animate(speed, true, 0.0)


## The corners they still have to reach.
func get_way() -> PackedVector3Array:
	return _path.slice(_next) if state == State.WALKING else PackedVector3Array()


func get_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _facing)


## Somebody who stands around moves on after this many seconds.
func stay(seconds: float) -> void:
	_leaves_in = seconds


## Nothing about them would be lost if they were only a small figure in the distance.
func is_ordinary() -> bool:
	return act == null and panic <= 0.0 and trouble == null and _talk == null and not _goal.is_finite() \
			and not is_speaking() and not is_instance_valid(_look_at) \
			and state in [State.WALKING, State.RESTING, State.SITTING, State.STANDING]


func start_sitting(bench: Transform3D) -> void:
	state = State.SITTING
	transform = bench
	_model.rotation.y = PI # A bench faces +Z, and people face -Z.
	_facing = PI
	_model.start_anywhere(["sit", "sit", "sit_look"].pick_random())
	reset_physics_interpolation()


## Stays in one place and keeps doing one of these moves, like chatting or clapping.
func start_standing(where: Vector3, facing: float, moves: Array) -> void:
	if state == State.TROUBLE:
		return
	state = State.STANDING
	position = where
	_facing = facing
	_home_facing = facing
	_model.rotation.y = facing
	_moves = moves
	_model.start_anywhere(moves.pick_random())
	_time_left = randf_range(2.0, 7.0)
	reset_physics_interpolation()


## Walks straight to a place nearby, and then does something.
func go_to(where: Vector3, then := Callable()) -> void:
	_goal = where
	_on_arrival = then
	_choose_destination()


## Stops walking by, comes closer and watches for a while. Then life goes on.
func watch(where: Vector3, what: Node3D, moves: Array, seconds: float) -> void:
	var id := what.get_instance_id() if what else 0
	go_to(where, func() -> void:
		var it := instance_from_id(id) as Node3D if id else null # It may be gone by now.
		var offset := it.global_position - position if it else Vector3.FORWARD
		start_standing(position, atan2(-offset.x, -offset.z), moves)
		_look_at = it
		_leaves_in = seconds)


## Out of a fight and back to standing here, whatever happened before.
func start_calmly(moves: Array) -> void:
	state = State.STANDING
	velocity = Vector3.ZERO
	start_standing(position, _facing, moves)


## Keeps facing something that moves, like a star walking by.
func keep_facing(what: Node3D) -> void:
	_look_at = what


## Back to everyday life.
func move_on() -> void:
	act = null
	_look_at = null
	_leaves_in = INF
	_goal = Vector3.INF
	_choose_destination()


## A gym machine takes over their body.
func start_training() -> void:
	state = State.TRAINING
	velocity = Vector3.ZERO


func set_moves(moves: Array) -> void:
	_moves = moves
	_time_left = 0.0


func get_model() -> CharacterModel:
	return _model


## Says one special line, like "parking_ticket". Returns how long it takes.
func say(id: String) -> float:
	return _speak(Voices.get_act(id))


## Words without a recorded voice, for lines nobody has spoken yet.
func say_silently(text: String) -> float:
	_speech.text = text
	_speech.visible = true
	_speech_left = 1.6 + text.length() * 0.055
	return _speech_left


func _physics_process(delta: float) -> void:
	_notice_player()
	if panic > 0.0:
		panic -= delta
		if panic <= 0.0 and state != State.TROUBLE:
			walk_speed = randf_range(1.2, 1.7)
	_time_left -= delta
	_speech_left -= delta
	if _speech.visible and _speech_left <= 0.0:
		_speech.visible = false
	match state:
		State.WALKING:
			_walk(delta)
		State.RESTING:
			if _time_left <= 0.0:
				_choose_destination()
		State.STANDING:
			if is_instance_valid(_look_at):
				var offset := _look_at.global_position - position
				_home_facing = atan2(-offset.x, -offset.z)
			_turn_to(_home_facing, delta)
			_leaves_in -= delta
			if _leaves_in <= 0.0:
				move_on()
				return
			if _time_left <= 0.0:
				_time_left = randf_range(4.0, 9.0)
				_model.show_move(_moves.pick_random())
		State.TALKING:
			_face(_crowd.player.global_position, delta)
			if _time_left <= 0.0 and not (_talk and _talk.is_going_on()):
				_stop_talking()
		State.TROUBLE:
			trouble.update(delta)
		State.BUMPED:
			# They stumble a little in the direction they were pushed.
			position += velocity * delta
			velocity = velocity.move_toward(Vector3.ZERO, 4.0 * delta)
			# Whoever stands on the road runs to the sidewalk. The car can still catch them.
			position = position.move_toward(_on_walkway(position), 3.0 * delta)
			if _time_left <= 0.0:
				if _was_standing:
					state = State.STANDING
				else:
					_choose_destination()


# ---------- Walking ----------

func _choose_destination() -> void:
	if state == State.TROUBLE:
		return
	state = State.WALKING
	_ground = position.y
	var goal := _goal if _goal.is_finite() else _walkways.find_spot(position, 25.0, 80.0)
	_path = _walkways.find_path(position, goal) if goal.is_finite() else PackedVector3Array()
	_next = 1
	if _path.size() < 2:
		_rest()


func _rest() -> void:
	state = State.RESTING
	velocity = Vector3.ZERO
	if _goal.is_finite():
		_goal = Vector3.INF
		if _on_arrival.is_valid():
			var then := _on_arrival
			_on_arrival = Callable()
			then.call()
			return
	# Someone already stands here? Then only for a moment.
	_time_left = randf_range(4.0, 14.0) if _crowd.get_near(self, 0.7).is_empty() else randf_range(0.2, 0.8)
	_model.rest_style = ["idle", "look_around", "wait", "phone", "text", "text", "drink", "music"].pick_random()
	_model.show_move(_model.rest_style)


func _walk(delta: float) -> void:
	if _next >= _path.size():
		_rest()
		return
	var offset := _path[_next] - position
	offset.y = 0.0
	if offset.length() < 0.35:
		_next += 1
		if _next >= _path.size():
			_rest()
		return

	# Looking around six times a second instead of sixty is plenty, and cheap.
	_look_in -= 1
	if _look_in <= 0:
		_look_in = 10
		_look_for_others(offset.normalized())
		_ground = _get_ground(position + velocity * 0.1)
		_mind_the_light(offset.normalized())

	var direction := (offset.normalized() + _away).normalized()
	var speed := 0.0 if _blocked or _waits_for_light else walk_speed
	_waited = _waited + delta if _waits_for_light else maxf(_waited - delta * 0.2, 0.0)
	velocity = velocity.move_toward(direction * speed, 5.0 * delta)
	position += velocity * delta
	if _away != Vector3.ZERO:
		position = _on_walkway(position)
	position.y = move_toward(position.y, _ground, 0.8 * delta)
	if velocity.length() > 0.2:
		_turn_to(atan2(-velocity.x, -velocity.z), delta)
	_model.animate(velocity.length(), true, delta)


## Stops at the curb while the cars have green. This is New York, so some don't.
func _mind_the_light(direction: Vector3) -> void:
	_waits_for_light = false
	if position.y < 0.07 or panic > 0.0 or _waited > 32.0 or get_instance_id() % 11 == 0:
		return
	if _get_ground(position + direction * 0.95) > 0.07:
		return
	var traffic := _crowd.get_traffic()
	_waits_for_light = traffic != null and not traffic.may_walk(position, direction)


## Everyone steps to their own right, so two people walking toward each other pass.
func _look_for_others(direction: Vector3) -> void:
	_away = Vector3.ZERO
	_blocked = false
	var right := direction.cross(Vector3.UP)
	for other in _crowd.get_near(self, PERSONAL_SPACE):
		var offset := other - position
		offset.y = 0.0
		var distance := maxf(offset.length(), 0.01)
		if offset.dot(direction) < -0.1:
			continue # Behind us.
		var side := 1.0 if offset.dot(right) <= 0.15 else -1.0
		_away += right * side * (PERSONAL_SPACE - distance) * 1.4
		if distance < 0.62 and offset.normalized().dot(direction) > 0.85:
			_blocked = randf() < 0.5 # Not always, or two people could wait forever.


func _on_walkway(point: Vector3) -> Vector3:
	var nearest := _walkways.get_nearest(point)
	return Vector3(nearest.x, point.y, nearest.z)


## The road is lower than the sidewalk, so crossing a street needs a step down.
func _get_ground(point: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 0.6, point + Vector3.DOWN * 0.6, CityBuilder.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return maxf(hit.position.y, 0.0) if hit else point.y


func _face(target: Vector3, delta: float) -> void:
	if _before_talking == State.SITTING:
		return
	var offset := target - global_position
	_turn_to(atan2(-offset.x, -offset.z), delta)


func _turn_to(angle: float, delta: float) -> void:
	_facing = lerp_angle(_facing, angle, 1.0 - exp(-TURN_SPEED * delta))
	_model.rotation.y = _facing


# ---------- Meeting the player ----------

## People look at you when you come close, the way people do.
func _notice_player() -> void:
	_startled -= get_physics_process_delta_time()
	var close := (act == null and position.distance_to(_crowd.player.global_position) < 4.5) or _startled > 0.0
	_model.face.target = _crowd.player if close or state == State.TALKING else null


func can_talk() -> bool:
	return state in [State.WALKING, State.RESTING, State.SITTING, State.STANDING] and panic <= 0.0


func talk() -> void:
	_before_talking = state
	state = State.TALKING
	velocity = Vector3.ZERO
	_time_left = _say("greetings") + 0.4
	_model.show_move("sit_talk" if _before_talking == State.SITTING else ["greet", "talk", "talk_relaxed", "talk_excited"].pick_random())


## Keeps the talk going while there is something to say.
func stay_talking(seconds: float, move: String) -> void:
	if state != State.TALKING:
		return
	_time_left = maxf(seconds, 1.5)
	_model.show_move("sit_talk" if _before_talking == State.SITTING else move)


func set_umbrella(is_up: bool) -> void:
	if is_up and _umbrella == null:
		_umbrella = Umbrella.give_to(_model)
	elif not is_up and _umbrella:
		_umbrella.queue_free()
		_umbrella = null


## Gets up from a bench and goes on with the day.
func stand_up() -> void:
	if state != State.SITTING or act:
		return
	_crowd.leave_bench(self)
	position += global_basis.z * 0.55
	_facing = rotation.y + PI
	rotation = Vector3.ZERO
	_model.rotation.y = _facing
	_choose_destination()


func finish_talking() -> void:
	if state == State.TALKING:
		_stop_talking()


func get_talk() -> Conversation:
	if _talk == null:
		_talk = Conversation.new(self, _look)
	return _talk


func _stop_talking() -> void:
	if _before_talking == State.SITTING:
		state = State.SITTING
		_model.show_move("sit")
	elif _before_talking == State.STANDING:
		state = State.STANDING
		_time_left = 0.0
	else:
		_choose_destination()


## Someone ran into them. "push" is how fast and which way.
func bump(push: Vector3) -> void:
	if state in [State.BUMPED, State.SITTING, State.TRAINING, State.TROUBLE]:
		return
	_was_standing = state == State.STANDING or (state == State.TALKING and _before_talking == State.STANDING)
	state = State.BUMPED
	velocity = push.limit_length(2.2)
	_time_left = 1.6
	_time_left = maxf(_time_left, _say("complaints"))
	Sounds.play("hit_body", self, global_position + Vector3.UP * 1.2, -3.0)
	_model.show_move("annoyed")


## Someone hits them. "push" is which way and how hard it shoves them.
func hit(damage: float, push: Vector3, culprit: Node3D) -> void:
	get_trouble().take_hit(damage, push, culprit)


## Thrown through the air, by a car for example. They get up again. Everybody does, here.
func fling(velocity_now: Vector3, culprit: Node3D) -> void:
	get_trouble().be_flung(velocity_now, culprit)


func get_trouble() -> Trouble:
	if trouble == null:
		trouble = Trouble.new(self)
	return trouble


## Runs away from somewhere, as far as the sidewalks go.
func run_away(from: Vector3, seconds := 9.0) -> void:
	if state in [State.TROUBLE, State.TRAINING]:
		return
	_crowd.leave_bench(self)
	panic = seconds * randf_range(0.8, 1.3)
	walk_speed = randf_range(3.6, 5.0)
	_look_at = null
	var best := Vector3.INF
	var farthest := -INF
	for i in 5:
		var spot := _walkways.find_spot(position, 25.0, 80.0)
		if not spot.is_finite():
			continue
		# Far from the danger, and not past it.
		var score := spot.distance_to(from) + (spot - position).normalized().dot((position - from).normalized()) * 30.0
		if score > farthest:
			farthest = score
			best = spot
	_goal = best
	_on_arrival = Callable()
	_choose_destination()


## Out of the way of a car, quickly, with a shout.
func jump_aside(way: Vector3, distance: float) -> void:
	if state in [State.SITTING, State.TROUBLE]:
		return
	if state != State.BUMPED:
		_was_standing = state == State.STANDING or (state == State.TALKING and _before_talking == State.STANDING)
		if not is_speaking():
			_say("complaints")
		_model.show_move("sprint", 1.1)
	state = State.BUMPED
	_time_left = 1.2
	velocity = way * clampf(distance * 3.0, 2.0, 5.0)
	_facing = atan2(-way.x, -way.z)
	_model.rotation.y = _facing


## Stops, turns to something, and films it with a phone.
func stare(where: Vector3, seconds: float) -> void:
	var offset := where - position
	start_standing(position, atan2(-offset.x, -offset.z), ["photo", "photo", "phone", "annoyed"])
	_leaves_in = seconds * randf_range(0.7, 1.4)


func look_at_noise(seconds: float) -> void:
	_startled = seconds


## Says something while walking on, without stopping.
func call_out() -> void:
	_say("greetings")


func is_speaking() -> bool:
	return _speech_left > 0.0


## Says a random line of this kind, and returns how many seconds it takes.
func _say(kind: String) -> float:
	return _speak(Voices.pick(_voice, kind))


func _speak(line: Dictionary) -> float:
	_speaker.stream = Voices.get_sound(line)
	_speaker.play()
	_speech.text = line.text
	_speech.visible = true
	# The text stays a moment longer than the voice, so it is easy to read.
	_speech_left = _speaker.stream.get_length() / _speaker.pitch_scale + 0.8
	return _speech_left


func _play_step() -> void:
	if state == State.WALKING and position.distance_to(_crowd.player.global_position) < STEP_DISTANCE:
		Sounds.play("step_snow" if Seasons.get_cover(self) > 0.4 else "step_pavement", self, global_position, -19.0, STEP_DISTANCE + 3.0)
