extends Act
## A small ice rink with lights over it. People skate around in circles, and you can just
## walk onto the ice: it is as slippery as it looks. Every lap you finish counts.

const HALF := Vector2(6.6, 5.2)    ## The ice is an oval, this far from its middle.
const TOP := 0.34                  ## Higher than the deepest snow around it.
const CORNERS := 30
const GATE := 1.0                  ## Half the width of the way in, which is at the front.
const SKATERS: Array[String] = ["female_adult_08", "male_adult_18", "female_adult_05", "male_adult_12", "female_adult_17", "male_adult_20", "female_adult_14"]
const LAPS: Array[String] = ["First lap! You did not fall. Much.", "Two laps! Your ankles have feelings about this.", "Three laps! People are starting to look.", "Four laps! Somebody get this person a trophy."]
const CHEERS: Array[String] = ["Bend your knees!", "Nice one!", "Don't look at your feet!", "Woohoo!"]

var laps := 0
var is_on_ice := false

var _ways: Array[Dictionary] = []  ## For every skater: {angle, speed, lane, sway}.
var _grip := 0.0                   ## What your shoes could do before the ice.
var _brakes := 0.0
var _turned := 0.0
var _last_angle := 0.0

var _glow: OmniLight3D


func set_up() -> void:
	_build()
	var amount := 4 if Handheld.is_on() else 7
	for i in amount:
		var person := life.crowd.make_actor(SKATERS[i], self)
		person.position = to_global(Vector3(0, TOP, 0))
		person.start_training() # We move them ourselves.
		if i % 3 != 2:
			person.get_model().give(HandThings.make_scarf(), "Bip01 Neck")
		actors.append(person)
		_ways.append({angle = TAU * i / amount, speed = randf_range(1.9, 3.3), lane = 0.48 + 0.14 * (i % 4), sway = randf() * TAU})
	# Two who only watch, and say what they think.
	for side: float in [-1.0, 1.0]:
		var watcher := cast(["female_adult_12", "male_adult_13"][int(side > 0)], Vector3(side * 2.6, 0.05, -HALF.y - 1.3), Vector3(side, 0, 0), ["clap", "look_around", "laugh", "drink"])
		watcher.get_model().give(HandThings.make_scarf(), "Bip01 Neck")
	var speaker := add_music("music_box" if Sounds.get_files().any(func(file: String) -> bool: return "music_box" in file) else "guitar_slow", Vector3(HALF.x, 2.4, 0), -15.0, 38.0)
	speaker.bus = &"Outdoors"


func beat(_number: int) -> float:
	if _glow: # Brighter at night, when you need it.
		_glow.light_energy = 0.6 + 3.0 * DayTime.get_night(self)
	if is_on_ice or get_player_distance() < 12.0:
		actors[-1 - randi() % 2].say_silently(CHEERS.pick_random())
	return randf_range(6.0, 11.0)


func _physics_process(delta: float) -> void:
	super(delta)
	for i in _ways.size():
		_skate(actors[i], _ways[i], delta)
	_mind_the_player()


func _skate(person: Person, way: Dictionary, delta: float) -> void:
	if not is_instance_valid(person) or person.state != Person.State.TRAINING:
		return
	# A real skater pushes, glides, and pushes again.
	way.sway += delta * 2.6
	var pace: float = way.speed * (0.82 + 0.18 * sin(way.sway * 2.0))
	var around := Vector2(HALF.x, HALF.y) * (way.lane as float)
	var angle: float = way.angle
	var here := Vector3(cos(angle) * around.x, TOP, sin(angle) * around.y)
	var along := Vector3(-sin(angle) * around.x, 0.0, cos(angle) * around.y)
	way.angle = fmod(angle + pace * delta / along.length(), TAU)
	along = along.normalized()
	var outward := Vector3(along.z, 0.0, -along.x)
	person.global_position = to_global(here + outward * sin(way.sway) * 0.16)
	var direction := global_basis * (along + outward * cos(way.sway) * 0.22)
	var model := person.get_model()
	model.rotation.y = atan2(-direction.x, -direction.z) - person.rotation.y
	# Long, slow strides, bent forward and into the turn.
	model.show_move("run", 0.30)
	model.lean = Vector2(0.10, clampf(pace * pace / around.length() * 0.06, 0.0, 0.16))


## The ice only changes how well your feet hold on. Everything else stays your own walk.
func _mind_the_player() -> void:
	var spot := to_local(player.global_position)
	var is_here := player.vehicle == null and player.is_on_floor() and absf(spot.y - TOP) < 0.3 \
			and Vector2(spot.x / HALF.x, spot.z / HALF.y).length() < 1.0
	if is_here and not is_on_ice:
		is_on_ice = true
		_grip = player.ground_acceleration
		_brakes = player.braking
		player.ground_acceleration = 3.2
		player.braking = 3.2
		_last_angle = atan2(spot.z, spot.x)
		_turned = 0.0
	elif is_on_ice and not is_here and (player.is_on_floor() or player.vehicle):
		_let_go()
	if is_on_ice:
		var angle := atan2(spot.z, spot.x)
		if Vector2(spot.x, spot.z).length() > 1.5: # Turning on the spot is not a lap.
			_turned += angle_difference(_last_angle, angle)
		_last_angle = angle
		if absf(_turned) >= TAU:
			_turned = 0.0
			laps += 1
			var hud := Hud.find(self)
			if hud:
				hud.announce(LAPS[mini(laps, LAPS.size()) - 1])
			Sounds.play("cheer", self, global_position + Vector3.UP, -8.0, 40.0)


func _let_go() -> void:
	is_on_ice = false
	player.ground_acceleration = _grip
	player.braking = _brakes


func _exit_tree() -> void:
	if is_on_ice and is_instance_valid(player):
		_let_go()


# ---------- Wood, ice and lights ----------

func _build() -> void:
	var kit := MeshKit.new()
	var ice := MeshKit.new()
	var wood := Color(0.62, 0.45, 0.29)
	var walls := StaticBody3D.new()
	walls.name = "Boards"
	walls.collision_layer = CityBuilder.LAYER_PEOPLE
	var outline := PackedVector2Array()
	for i in CORNERS:
		var a := _edge(i)
		var b := _edge(i + 1)
		ice.corners("ice", Vector3(0, TOP, 0), a, b, Vector3(0, TOP, 0), Color(0.80, 0.90, 0.96))
		kit.corners("slats", b + Vector3.DOWN * TOP, a + Vector3.DOWN * TOP, a, b, wood.darkened(0.3))
		kit.corners("slats", a + Vector3.DOWN * TOP, b + Vector3.DOWN * TOP, b, a, wood.darkened(0.3))
		outline.append(Vector2(a.x, a.z))
		var middle := (a + b) / 2.0
		if absf(middle.x) < GATE and middle.z < 0.0:
			continue
		# Boards all around, with a rail on top.
		var turn := Basis.looking_at(b - a, Vector3.UP)
		var long := a.distance_to(b) + 0.03
		kit.box("painted_metal", middle + Vector3.UP * 0.30, Vector3(0.06, 0.60, long), Color(0.93, 0.94, 0.95), turn)
		kit.box("painted_metal", middle + Vector3.UP * 0.10, Vector3(0.07, 0.16, long), Color(0.16, 0.34, 0.60), turn)
		kit.box("slats", middle + Vector3.UP * 0.63, Vector3(0.14, 0.06, long), wood, turn)
		var box := BoxShape3D.new()
		box.size = Vector3(0.12, 1.1, long)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(turn, middle + Vector3.UP * 0.45)
		walls.add_child(shape)
	# A ramp through the gate, because the ice lies higher than the lawn.
	var start := Vector3(0, 0.0, -HALF.y - 2.2)
	var end := Vector3(0, TOP, -HALF.y + 0.15)
	var slope := atan2(end.y - start.y, end.z - start.z)
	kit.box("slats", (start + end) / 2.0 + Vector3.DOWN * 0.03, Vector3(GATE * 2.0, 0.07, start.distance_to(end)), wood, Basis(Vector3.RIGHT, -slope))
	_add_floor(walls, outline, (start + end) / 2.0, slope, start.distance_to(end))
	add_child(walls)
	# Poles with strings of bulbs, across and around.
	var tips: Array[Vector3] = []
	for i in 6:
		var angle := TAU * (i + 0.5) / 6.0
		var foot := Vector3(cos(angle) * (HALF.x + 0.5), 0, sin(angle) * (HALF.y + 0.5))
		kit.bar("painted_metal", foot, foot + Vector3.UP * 3.5, 0.045, 0.035, 8, Color(0.13, 0.20, 0.17))
		tips.append(foot + Vector3.UP * 3.45)
	for i in 6:
		LightString.hang(kit, tips[i], tips[(i + 1) % 6])
	for i in 3:
		LightString.hang(kit, tips[i], tips[i + 3], 0.5)
	_add_bench(kit, Vector3(-4.6, 0, -HALF.y - 1.2), 0.5)
	_add_bench(kit, Vector3(4.6, 0, -HALF.y - 1.2), -0.5)
	add_mesh(kit)
	if not Surfaces._made.has("ice"):
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(0.74, 0.86, 0.93)
		look.roughness = 0.12
		look.metallic_specular = 0.7
		look.cull_mode = BaseMaterial3D.CULL_DISABLED
		Surfaces.add("ice", look)
	add_mesh(ice)
	add_sign("ICE RINK", Vector3(0, TOP + 2.55, -HALF.y + 0.1), 0.34, Color(0.70, 0.90, 1.0))
	add_sign("free for everyone", Vector3(0, TOP + 2.25, -HALF.y + 0.1), 0.15, Color(0.90, 0.95, 1.0))
	if not Handheld.is_on():
		_glow = OmniLight3D.new()
		_glow.position = Vector3(0, 3.0, 0)
		_glow.light_color = Color(1.0, 0.80, 0.55)
		_glow.omni_range = 11.0
		add_child(_glow)


func _edge(number: int) -> Vector3:
	var angle := TAU * number / CORNERS
	return Vector3(cos(angle) * HALF.x, TOP, sin(angle) * HALF.y)


func _add_floor(body: StaticBody3D, outline: PackedVector2Array, ramp: Vector3, slope: float, long: float) -> void:
	var points := PackedVector3Array()
	for point in outline:
		points.append(Vector3(point.x, TOP, point.y))
		points.append(Vector3(point.x, 0.0, point.y))
	var slab := ConvexPolygonShape3D.new()
	slab.points = points
	var ice := CollisionShape3D.new()
	ice.shape = slab
	body.add_child(ice)
	var plank := BoxShape3D.new()
	plank.size = Vector3(GATE * 2.0, 0.07, long)
	var way_up := CollisionShape3D.new()
	way_up.shape = plank
	way_up.transform = Transform3D(Basis(Vector3.RIGHT, -slope), ramp + Vector3.DOWN * 0.03)
	body.add_child(way_up)


func _add_bench(kit: MeshKit, where: Vector3, turn: float) -> void:
	var before := kit.place
	kit.place = before * Transform3D(Basis(Vector3.UP, turn), where)
	for i in 3:
		kit.box("slats", Vector3(0, 0.46, -0.14 + i * 0.14), Vector3(1.7, 0.05, 0.12), Color(0.55, 0.38, 0.24))
	for x: float in [-0.7, 0.7]:
		kit.box("slats", Vector3(x, 0.22, 0), Vector3(0.08, 0.44, 0.38), Color(0.42, 0.30, 0.20))
	kit.place = before
