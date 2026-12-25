extends Act
## Quest: a nurse is late for a shift. Borrow any car and drive them there.

enum Step { ASKING, WAITING, RIDING, ARRIVED }

const SLOW := 1.5
const TALK: Array[String] = [
	"Thirteen hours yesterday. And I'd still pick this job again.",
	"You know what people say most, when they wake up? They ask who brought them in.",
	"A kid gave me this sticker. I'm never taking it off.",
	"I wasn't sure anyone would stop. Thanks for stopping.",
]

var step := Step.ASKING
var nurse: Person
var car: Car
var goal := Vector3.ZERO


func set_up() -> void:
	duration = 260.0
	nurse = cast("medical_male_01", Vector3.ZERO, Vector3.FORWARD, ["look_around", "nervous", "text", "look_around"])


func get_middle() -> Vector3:
	return nurse.global_position if is_instance_valid(nurse) else global_position


func beat(number: int) -> float:
	match step:
		Step.ASKING:
			if get_player_distance() < 10.0:
				nurse.keep_facing(player)
				return nurse.say_silently("Excuse me! My shift starts in ten minutes and the subway is stuck.") + 14.0
		Step.WAITING:
			if get_player_distance() < 14.0 and player.vehicle == null:
				return nurse.say_silently("Any parked car is fine. The keys are always inside around here.") + 16.0
		Step.RIDING:
			return nurse.say_silently(TALK[number % TALK.size()]) + randf_range(7.0, 11.0)
	return 2.0


func get_prompt(_someone: Person) -> String:
	return "Offer a ride" if step == Step.ASKING else ""


func use(_someone: Person, who: Player) -> void:
	goal = life.find_spot(global_position, 150.0, 270.0)
	if not goal.is_finite():
		goal = life.find_spot(global_position, 70.0, 270.0)
	step = Step.WAITING
	must_stay = true
	duration = INF
	who.perform("greet", 1.6, nurse.global_position)
	_next_beat = nurse.say_silently("Really? You're a lifesaver. Well, technically I am. But today it's you.") + 1.0


func _physics_process(delta: float) -> void:
	super(delta)
	if step == Step.WAITING:
		var near := player.vehicle as Car
		if near and near.linear_velocity.length() < SLOW and near.global_position.distance_to(nurse.global_position) < 9.0:
			car = near
			step = Step.RIDING
			nurse.start_training()
			nurse.get_model().rotation.y = 0.0
			nurse.get_model().show_move("sit")
			Sounds.play("door_close", self, car.global_position, -4.0, 25.0)
			_next_beat = 2.0
	elif step == Step.RIDING:
		if not is_instance_valid(car):
			step = Step.WAITING
			_put_down(nurse.global_position)
			return
		# The passenger seat mirrors the driver's.
		var seat := car.seat * Vector3(-1, 1, 1)
		nurse.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, PI), seat)
		if car.global_position.distance_to(goal) < 15.0 and car.linear_velocity.length() < SLOW:
			_arrive()


func _put_down(near: Vector3) -> void:
	var spot := life.get_sidewalk(near)
	nurse.global_transform = Transform3D.IDENTITY
	nurse.start_standing(spot, 0.0, ["cheer", "greet", "clap"])


func _arrive() -> void:
	step = Step.ARRIVED
	must_stay = false
	duration = age + 12.0
	Sounds.play("door_open", self, car.global_position, -4.0, 25.0)
	_put_down(goal)
	nurse.keep_facing(player)
	nurse.say_silently("Four minutes early! Somebody's going to get their medicine on time because of you.")
	life.make_ripple("Someone will be in good hands tonight.")
	Phone.tell(self, "nurse")


func get_goal() -> Dictionary:
	match step:
		Step.WAITING:
			if player.vehicle is Car:
				return {text = "Pick up the nurse", spot = nurse.global_position}
			return {text = "Borrow a parked car", spot = Vector3.INF}
		Step.RIDING:
			if player.vehicle != car:
				return {text = "The nurse is waiting in the car", spot = car.global_position}
			return {text = "Drive to work, and stop there", spot = goal}
	return {}
