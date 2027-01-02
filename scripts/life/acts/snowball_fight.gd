extends Act
## Three friends throw snowballs at each other. Join with E, but they throw back.

const SPEED := 11.0
const THROW := "throw_ball"

var _balls: Array[Dictionary] = [] ## {node, speed, from}: snowballs in the air.
var _throws := {}              ## person: [seconds until the ball leaves, target].
var _joined := false
var _next_player_throw := INF
var _hits := 0


func set_up() -> void:
	duration = 120.0
	var files: Array = ["male_adult_12", "male_adult_18", "male_adult_20", "female_adult_07", "male_adult_06"] # Nobody in shorts.
	files.shuffle()
	for i in 3:
		var person := cast(files[i], Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 3.0) * 2.9, Vector3.ZERO, ["laugh", "silly", "cheer", "laugh_loud"])
		person.get_model().give(HandThings.make_scarf(), "Bip01 Neck")


func beat(number: int) -> float:
	var ready_ones := actors.filter(_is_fine)
	if ready_ones.size() < 2:
		return 2.0
	var thrower: Person = ready_ones.pick_random()
	if _throws.has(thrower):
		return 0.4
	var others: Array = ready_ones.filter(func(other: Person) -> bool: return other != thrower)
	var target: Node3D = others.pick_random()
	if _joined and get_player_distance() < 9.0 and randf() < 0.45:
		target = player
	thrower.keep_facing(target)
	thrower.get_model().do(THROW, 1.5)
	_throws[thrower] = [thrower.get_model().get_hit_time(THROW) / 1.5, target]
	if number % 4 == 1 and get_player_distance() < 20.0:
		thrower.say_silently(["Take THAT!", "You can't hide!", "Incoming!", "That was my GOOD coat!"].pick_random())
	return randf_range(0.9, 2.2)


func _physics_process(delta: float) -> void:
	super(delta)
	for person: Variant in _throws.keys():
		if not _is_fine(person) or not is_instance_valid(_throws[person][1]):
			_throws.erase(person)
			continue
		_throws[person][0] -= delta
		if _throws[person][0] <= 0.0:
			_launch(person.get_model(), person, _throws[person][1])
			_throws.erase(person)
	if _next_player_throw < INF:
		_next_player_throw -= delta
		if _next_player_throw <= 0.0:
			_next_player_throw = INF
			_launch(player.get_model(), player, _get_target())
	for ball: Dictionary in _balls.duplicate():
		_fly(ball, delta)


func _launch(model: CharacterModel, from: Node3D, target: Node3D) -> void:
	if target == null:
		return
	var node := Snowman.make_ball()
	add_child(node)
	node.scale = Vector3.ONE * 0.055
	node.global_position = model.get_hand("R")
	var offset := target.global_position + Vector3.UP * randf_range(0.9, 1.5) - node.global_position
	var seconds := maxf(offset.length() / SPEED, 0.1)
	# School physics again: aim higher by what gravity takes away on the way.
	var speed := offset / seconds + Vector3.UP * 4.9 * seconds
	_balls.append({node = node, speed = speed + Vector3(randfn(0, 0.35), randfn(0, 0.3), randfn(0, 0.35)), from = from})
	Sounds.play("whoosh", self, node.global_position, -14.0, 14.0, 1.2)


func _fly(ball: Dictionary, delta: float) -> void:
	var node: MeshInstance3D = ball.node
	ball.speed += Vector3.DOWN * 9.8 * delta
	node.global_position += ball.speed * delta
	var spot := node.global_position
	# A new list, because a list of persons takes no player.
	var bodies: Array[Node3D] = [player]
	for person: Variant in actors:
		if _is_fine(person):
			bodies.append(person)
	for body: Node3D in bodies:
		var middle := body.global_position + Vector3.UP * 0.95
		if body != ball.from and Vector2(spot.x - middle.x, spot.z - middle.z).length() < 0.32 and absf(spot.y - middle.y) < 0.9:
			_hit(body, ball)
			return
	if spot.y < global_position.y + 0.03 or spot.distance_to(global_position) > 30.0:
		_burst(ball)


func _hit(body: Node3D, ball: Dictionary) -> void:
	_hits += 1
	var model: CharacterModel = body.get_model()
	var from_front := (ball.speed as Vector3).dot(-model.global_basis.z) < 0.0
	model.garments.add_snow(0.22)
	model.hands.flinch(0.35 if from_front else -0.35, randf_range(-0.3, 0.3))
	if body is Person:
		if body.state == Person.State.STANDING:
			body.set_moves(["laugh", "laugh_loud", "silly", "annoyed"])
		if ball.from == player:
			body.say_silently(["HEY! Good arm!", "Oh, it is ON!", "Right down my collar!"].pick_random())
	elif is_instance_valid(ball.from) and ball.from is Person:
		ball.from.say_silently(["Got you!", "Ha! Bullseye!"].pick_random())
	_burst(ball)


## The ball falls apart into powder.
func _burst(ball: Dictionary) -> void:
	var node: MeshInstance3D = ball.node
	var puff := Puffs.make(Color(0.92, 0.95, 1.0, 0.8), 0.10, 1.6)
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.lifetime = 0.7
	var move: ParticleProcessMaterial = puff.process_material
	move.spread = 90.0
	move.gravity = Vector3.DOWN * 4.0
	add_child(puff)
	puff.global_position = node.global_position
	puff.finished.connect(puff.queue_free)
	puff.emitting = true
	Sounds.play("step_snow", self, node.global_position, -6.0, 18.0, 1.3)
	_balls.erase(ball)
	node.queue_free()


func _is_fine(person: Variant) -> bool:
	return is_instance_valid(person) and person.act == self and person.state == Person.State.STANDING


## Whoever is most in front of you.
func _get_target() -> Node3D:
	var best: Node3D = null
	var closest := -INF
	for person: Variant in actors:
		if _is_fine(person):
			var score := player.get_view_direction().dot((person.global_position - player.global_position).normalized())
			if score > closest:
				closest = score
				best = person
	return best


func get_prompt(_person: Person) -> String:
	return "Throw a snowball"


func use(person: Person, who: Player) -> void:
	if _next_player_throw < INF:
		return
	var offset := person.global_position - who.global_position
	who.get_model().rotation.y = atan2(-offset.x, -offset.z)
	who.get_model().do(THROW, 1.7)
	_next_player_throw = who.get_model().get_hit_time(THROW) / 1.7
	if not _joined:
		_joined = true
		duration += 40.0
		life.make_ripple("You joined a snowball fight. Duck!")
