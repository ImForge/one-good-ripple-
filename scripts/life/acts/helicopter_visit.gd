extends Act
## A helicopter comes down on the plaza, everyone films it, and the pilot lets
## you have a go. "Just bring her back with some fuel."

const START_HEIGHT := 115.0
const ROOM := 6.5

var helicopter: Helicopter
var pilot: Person

var _dummy: CharacterModel     ## The pilot while still in the seat.
var _landed_for := 0.0
var _has_landed := false
var _is_yours := false


func set_up() -> void:
	duration = INF
	helicopter = Helicopter.new()
	var from := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	add_child(helicopter)
	helicopter.global_transform = Transform3D(Basis(Vector3.UP, atan2(-from.x, -from.z)),
		global_position + from * 130.0 + Vector3.UP * START_HEIGHT)
	helicopter.reset_physics_interpolation()
	helicopter.is_taken = true
	helicopter.start_in_the_air()
	_dummy = CharacterModel.new()
	_dummy.person = Looks.get_scene(Looks.find("pilot_male_01"))
	_dummy.transform = Transform3D(Basis(Vector3.UP, PI), helicopter.seat)
	helicopter.add_child(_dummy)
	_dummy.show_move("sit")
	for limb: String in helicopter.grips:
		_dummy.hands.hold(limb, helicopter, helicopter.grips[limb])


func _physics_process(delta: float) -> void:
	super(delta)
	if _has_landed:
		return
	var way := global_position - helicopter.global_position
	way.y = 0.0
	helicopter.wish = (way * 0.45).limit_length(17.0)
	if way.length() > 12.0:
		helicopter.wish_facing = atan2(way.x, way.z)
	helicopter.wish.y = -helicopter.climb_speed if way.length() < 2.5 else 0.0
	if helicopter.global_position.y < 30.0:
		_clear_the_ground()
	_landed_for = _landed_for + delta if helicopter.get_height() < 0.35 and helicopter.linear_velocity.length() < 1.0 else 0.0
	if _landed_for > 1.0:
		_has_landed = true
		helicopter.engine_on = false
		helicopter.wish = Vector3.ZERO
		_next_beat = 3.4
		_beat = 100


## Everyone under it walks back to where it is safe, and then of course films it.
func _clear_the_ground() -> void:
	for person in life.crowd.people:
		var offset := person.position - global_position
		if person.act or offset.length() > ROOM or person.state not in [Person.State.WALKING, Person.State.RESTING, Person.State.STANDING]:
			continue
		var spot := global_position + offset.normalized() * (ROOM + 2.0)
		if life.is_walkable(spot):
			person.watch(spot, helicopter, ["photo", "look_around", "photo"], randf_range(14.0, 26.0))
			person.walk_speed = maxf(person.walk_speed, 1.6)


func beat(number: int) -> float:
	if number < 100:
		if helicopter.global_position.y < 70.0:
			invite(2, ROOM + 2.0, ["photo", "photo", "text", "look_around"], 26.0, helicopter)
		return 2.0
	if number == 100:
		_step_out()
		return 1.5
	if number == 101:
		if player.global_position.distance_to(pilot.global_position) > 9.0:
			_beat = 100 # He waits for you to come closer.
			return 0.5
		pilot.keep_facing(player)
		_hand_over()
		return 6.0
	return 10.0


func _step_out() -> void:
	_dummy.queue_free()
	Sounds.play("car_door", self, helicopter.global_position, -7.0, 25.0)
	var side := helicopter.global_transform * Vector3(2.0, 0.0, 0.9)
	pilot = cast("pilot_male_01", to_local(Vector3(side.x, global_position.y, side.z)), to_local(player.global_position), ["idle", "look_around", "wait"])


func _hand_over() -> void:
	if _is_yours:
		return
	_is_yours = true
	helicopter.is_taken = false
	pilot.say("bring_her_back")
	pilot.set_moves(["greet", "idle"])


func get_prompt(someone: Person) -> String:
	return "Ask for a ride" if someone == pilot and not _is_yours else ""


func use(_someone: Person, who: Player) -> void:
	who.perform("talk", 2.0, pilot.global_position)
	_hand_over()


func get_middle() -> Vector3:
	return helicopter.global_position if _has_landed else global_position


## Is there enough open sky above this spot? Trees and lamps don't like rotors.
static func has_open_sky(spot: Vector3, city: Dictionary, space: PhysicsDirectSpaceState3D) -> bool:
	for i in range(0, city.trees.size(), 3):
		if Vector2(city.trees[i] - spot.x, city.trees[i + 1] - spot.z).length() < 9.0:
			return false
	for i in range(0, city.lamps.size(), 3):
		if Vector2(city.lamps[i] - spot.x, city.lamps[i + 1] - spot.z).length() < 6.5:
			return false
	var column := CylinderShape3D.new()
	column.radius = 5.5
	column.height = START_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = column
	query.collision_mask = CityBuilder.LAYER_WORLD
	query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * (START_HEIGHT / 2.0 + 0.4))
	return space.intersect_shape(query, 1).is_empty()
