class_name MountainBridge
extends Node3D
## The old iron bridge over the gorge, and how it breaks.
##
## It is twelve pieces long. When you are a little past its middle it starts to groan,
## and then one piece after another gives way behind you, always a bit slower than you
## drive. The road falls apart into random chunks (fracture.gd) and the girders tumble
## after them, all with real weight. A crew builds it up again when nobody is looking.

signal groaned
signal fell
signal rebuilt

enum State { WHOLE, GROANING, FALLING, GONE }

const PIECES := 12
const LONG := 6.0              ## Meters per piece.
const HALF := 36.0
const WIDE := 9.4
const TALL := 4.7
const THICK := 0.34
const MIDDLE := Vector3(0.0, 60.0, 40.0)
const PATTERNS := 3            ## Different ways the road can crack.
const WARNING := 0.9           ## Seconds of groaning before the first piece goes.
## How fast the collapse follows you, in meters per second.
const CHASE_CAR := 10.0
const CHASE_FOOT := 3.9
const AWAY := 75.0             ## The crew only works when you are this far away...
const REPAIR := 24.0           ## ...for this many seconds.

var state := State.WHOLE
## Everything that is falling or lies on the ice.
var rubble: Array[RigidBody3D] = []
var bolt_count := 0

var _player: Player
var _sections: Array[Section] = []
var _cracks: Array[Array] = [] ## For every pattern: [mesh, corners, middle, weight] per chunk.
var _from := -1.0              ## The end where the collapse starts: -1 or 1.
var _front := 0.0              ## How far it has come, in meters from that end.
var _speed := CHASE_CAR
var _time := 0.0
var _entered := 0.0            ## The end you came from, or 0 when you are not on it.
var _barriers: Array[Node3D] = []
var _powder: GPUParticles3D
var _groan: AudioStreamPlayer3D


## One of the twelve pieces while it still stands.
class Section:
	var at: float
	var solid: StaticBody3D
	var deck: MeshInstance3D
	var steel: Array[Node3D] = [] ## Left wall, right wall, roof.
	var is_down := false


static func is_over_gorge(spot: Vector3) -> bool:
	return absf(spot.x - MIDDLE.x) < HALF and absf(spot.z - MIDDLE.z) < 8.0 and absf(spot.y - MIDDLE.y) < 4.0


func build(player: Player) -> void:
	_player = player
	position = MIDDLE
	_crack()
	for i in PIECES:
		_sections.append(_build_section(i))
	_build_ends()
	_powder = _make_powder()
	_groan = AudioStreamPlayer3D.new()
	_groan.stream = load("res://assets/sounds/bridge_groan.ogg")
	_groan.bus = &"Effects"
	_groan.unit_size = 22.0
	_groan.max_distance = 320.0
	add_child(_groan)


# ---------- What it is made of ----------

func _build_section(number: int) -> Section:
	var section := Section.new()
	section.at = -HALF + (number + 0.5) * LONG
	var is_first := number == 0
	var is_last := number == PIECES - 1

	var kit := MeshKit.new()
	kit.box("concrete", Vector3(0.0, -THICK / 2.0, 0.0), Vector3(LONG, THICK, WIDE - 0.5), Color(0.42, 0.42, 0.44))
	for z: float in [-3.0, -1.0, 1.0, 3.0]:
		_beam(kit, Vector3(-LONG / 2.0, -THICK - 0.22, z), Vector3(LONG / 2.0, -THICK - 0.22, z), 0.42, 0.22, Color(0.30, 0.32, 0.32))
	for side: float in [-1.0, 1.0]:
		kit.block("concrete", Vector3(0.0, 0.0, side * (WIDE / 2.0 - 0.5)), Vector3(LONG - 0.04, 0.20, 0.42), Color(0.55, 0.54, 0.52))
	section.deck = kit.make_node("Deck")
	section.deck.position.x = section.at
	section.deck.add_child(_make_surface(section.at))
	add_child(section.deck)

	for side: float in [-1.0, 1.0]:
		section.steel.append(_build_wall(section.at, side, number % 2 == 0, is_first, is_last))
	section.steel.append(_build_roof(section.at, is_first, is_last))

	section.solid = StaticBody3D.new()
	section.solid.collision_layer = CityBuilder.LAYER_WORLD
	section.solid.position.x = section.at
	_add_box(section.solid, Vector3(0.0, -THICK / 2.0, 0.0), Vector3(LONG, THICK, WIDE))
	for side: float in [-1.0, 1.0]:
		_add_box(section.solid, Vector3(0.0, 0.7, side * WIDE / 2.0), Vector3(LONG, 1.4, 0.3))
	add_child(section.solid)
	return section


## The same road as on land, continued across this piece.
func _make_surface(at: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for x: float in [-LONG / 2.0, LONG / 2.0]:
		for z: float in [4.0, -4.0]:
			tool.set_normal(Vector3.UP)
			tool.set_tangent(Plane(Vector3.BACK, 1.0))
			tool.set_uv(Vector2(z / 8.0 + 0.5, at + x + 500.0))
			tool.add_vertex(Vector3(x, 0.025, z))
	var surface := MeshInstance3D.new()
	surface.mesh = tool.commit()
	surface.material_override = Land.get_road_material()
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return surface


## The iron lattice on one side: two long chords, a post, a diagonal, and the plates
## that hold them together, each with its own ring of rivets.
func _build_wall(at: float, side: float, leans_left: bool, is_first: bool, is_last: bool) -> Node3D:
	var kit := MeshKit.new()
	var rivets := Bolts.new()
	var green := Color(0.34, 0.45, 0.40)
	var left := -LONG / 2.0
	var right := LONG / 2.0
	var out := Vector3(0.0, 0.0, side)
	_beam(kit, Vector3(left, -0.1, 0.0), Vector3(right, -0.1, 0.0), 0.42, 0.34, green)
	if is_first or is_last:
		var low := left if is_first else right
		_beam(kit, Vector3(low, 0.0, 0.0), Vector3(-low, TALL, 0.0), 0.40, 0.34, green)
		_beam(kit, Vector3(-low, 0.0, 0.0), Vector3(-low, TALL, 0.0), 0.26, 0.26, green)
	else:
		_beam(kit, Vector3(left, TALL, 0.0), Vector3(right, TALL, 0.0), 0.40, 0.34, green)
		_beam(kit, Vector3(right, 0.0, 0.0), Vector3(right, TALL, 0.0), 0.26, 0.26, green)
		var foot := left if leans_left else right
		_beam(kit, Vector3(foot, 0.0, 0.0), Vector3(-foot, TALL, 0.0), 0.24, 0.20, green)
		_beam(kit, Vector3(-foot, 0.1, 0.05), Vector3(foot, TALL - 0.1, 0.05), 0.07, 0.07, green.darkened(0.2))
	# Plates at the joints.
	for spot: Vector3 in [Vector3(right, 0.05, 0.0), Vector3(right, TALL - 0.1, 0.0)]:
		if is_last:
			spot.x = left if spot.y > 1.0 else right - 0.3
		for face: float in [-1.0, 1.0]:
			kit.box("girder", spot + Vector3(-0.1 if not is_last else 0.1, 0.0, face * 0.19), Vector3(0.85, 0.72, 0.03), green.lightened(0.06))
			for i in 3:
				rivets.row(spot + Vector3(-0.42, -0.26 + i * 0.26, face * 0.205), spot + Vector3(0.24, -0.26 + i * 0.26, face * 0.205), Vector3(0, 0, face), 5, 0.028)
	# Lacing between the flanges of the lower chord.
	rivets.row(Vector3(left + 0.2, 0.06, 0.18), Vector3(right - 0.2, 0.06, 0.18), Vector3.BACK, 16, 0.022)
	rivets.row(Vector3(left + 0.2, 0.06, -0.18), Vector3(right - 0.2, 0.06, -0.18), Vector3.FORWARD, 16, 0.022)
	# A railing for people.
	for y: float in [0.55, 1.05]:
		kit.bar("girder", Vector3(left, y, -side * 0.22), Vector3(right, y, -side * 0.22), 0.03, 0.03, 6, green.lightened(0.1), false)
	for i in 4:
		kit.bar("girder", Vector3(left + 0.75 + i * 1.5, 0.1, -side * 0.22), Vector3(left + 0.75 + i * 1.5, 1.05, -side * 0.22), 0.025, 0.025, 5, green.lightened(0.1), false)
	var wall := kit.make_node("Wall")
	wall.position = Vector3(at, 0.0, 0.0) + out * WIDE / 2.0
	wall.add_child(rivets.make_node("girder", 45.0, true))
	bolt_count += rivets.size()
	wall.set_meta("boxes", [[Vector3(0.0, -0.1, 0.0), Vector3(LONG, 0.42, 0.34)], [Vector3(0.0, TALL / 2.0, 0.0), Vector3(1.2, TALL, 0.3)]])
	wall.set_meta("weight", 900.0)
	add_child(wall)
	return wall


## The beams overhead that keep both walls upright.
func _build_roof(at: float, is_first: bool, is_last: bool) -> Node3D:
	var kit := MeshKit.new()
	var green := Color(0.34, 0.45, 0.40)
	var half := WIDE / 2.0
	var x := LONG / 2.0 if not is_last else -LONG / 2.0
	_beam(kit, Vector3(x, TALL, -half), Vector3(x, TALL, half), 0.34, 0.26, green)
	for side: float in [-1.0, 1.0]:
		_beam(kit, Vector3(x, TALL - 1.1, side * half), Vector3(x, TALL - 0.1, side * (half - 1.1)), 0.14, 0.14, green)
	if not is_first and not is_last:
		kit.bar("girder", Vector3(-LONG / 2.0, TALL + 0.05, -half), Vector3(LONG / 2.0, TALL + 0.05, half), 0.05, 0.05, 6, green)
		kit.bar("girder", Vector3(-LONG / 2.0, TALL + 0.05, half), Vector3(LONG / 2.0, TALL + 0.05, -half), 0.05, 0.05, 6, green)
	var roof := kit.make_node("Roof")
	roof.position.x = at
	roof.set_meta("boxes", [[Vector3(x, TALL, 0.0), Vector3(0.34, 0.34, WIDE)]])
	roof.set_meta("weight", 350.0)
	add_child(roof)
	return roof


## An I-beam: a web with a flange on both sides.
static func _beam(kit: MeshKit, from: Vector3, to: Vector3, deep: float, wide: float, color: Color) -> void:
	var along := (to - from).normalized()
	var flat := Vector3.BACK if absf(along.z) < 0.9 else Vector3.RIGHT
	var up := flat.cross(along).normalized()
	var turn := Basis(along, up, along.cross(up))
	var middle := (from + to) / 2.0
	var long := from.distance_to(to)
	kit.box("girder", middle, Vector3(long, deep - 0.06, wide * 0.22), color, turn)
	for side: float in [-1.0, 1.0]:
		kit.box("girder", middle + up * side * (deep / 2.0 - 0.02), Vector3(long, 0.04, wide), color, turn)


## Stone towers where the iron rests, a warning sign, and barriers for when it is gone.
func _build_ends() -> void:
	var kit := MeshKit.new()
	kit.collide = true
	for end: float in [-1.0, 1.0]:
		kit.box("masonry", Vector3(end * (HALF + 1.6), -3.6, 0.0), Vector3(3.2, 7.1, WIDE + 1.6), Color(0.62, 0.60, 0.58))
		for side: float in [-1.0, 1.0]:
			kit.block("masonry", Vector3(end * (HALF + 1.2), -0.1, side * (WIDE / 2.0 + 0.45)), Vector3(1.5, 2.3, 1.1), Color(0.66, 0.64, 0.61))
			kit.block("masonry", Vector3(end * (HALF + 1.2), 2.2, side * (WIDE / 2.0 + 0.45)), Vector3(1.8, 0.22, 1.4), Color(0.72, 0.70, 0.67))
	kit.collide = false
	for end: float in [-1.0, 1.0]:
		var spot := Vector3(end * (HALF + 7.0), 0.0, end * -4.9)
		kit.bar("bright_steel", spot, spot + Vector3.UP * 2.0, 0.035, 0.035, 8, Color(0.6, 0.6, 0.6))
		kit.box("enamel", spot + Vector3(0.0, 1.9, 0.0), Vector3(0.04, 0.85, 0.85), Color(0.95, 0.72, 0.08), Basis(Vector3.RIGHT, PI / 4.0))
		var words := Label3D.new()
		words.text = "OLD BRIDGE\nDO NOT STOP"
		words.font_size = 34
		words.pixel_size = 0.0036
		words.modulate = Color(0.05, 0.05, 0.05)
		words.outline_size = 0
		words.position = spot + Vector3(end * 0.03, 1.9, 0.0)
		words.rotation.y = end * PI / 2.0
		words.visibility_range_end = 50.0
		add_child(words)
	add_child(kit.make_node("Towers"))
	add_child(kit.make_body("TowersSolid"))
	for end: float in [-1.0, 1.0]:
		_barriers.append(_build_barrier(end))


func _build_barrier(end: float) -> Node3D:
	var kit := MeshKit.new()
	kit.collide = true
	for y: float in [0.55, 1.0]:
		for i in 10:
			kit.box("enamel", Vector3(0.0, y, -3.6 + i * 0.8), Vector3(0.05, 0.26, 0.8), Color(0.85, 0.12, 0.08) if i % 2 else Color(0.92, 0.92, 0.90))
	for z: float in [-3.0, 0.0, 3.0]:
		kit.box("timber", Vector3(0.0, 0.55, z), Vector3(0.10, 1.15, 0.12), Color(0.55, 0.42, 0.28))
		kit.box("timber", Vector3(0.0, 0.05, z), Vector3(1.1, 0.10, 0.14), Color(0.55, 0.42, 0.28))
		kit.bar("amber_glow", Vector3(0.0, 1.2, z), Vector3(0.0, 1.36, z), 0.09, 0.07, 10)
	var barrier := Node3D.new()
	barrier.add_child(kit.make_node("Look"))
	barrier.add_child(kit.make_body("Solid"))
	barrier.position = Vector3(end * (HALF + 6.0), 0.02, 0.0)
	add_child(barrier)
	_show_barrier(barrier, false)
	return barrier


func _show_barrier(barrier: Node3D, shown: bool) -> void:
	barrier.visible = shown
	(barrier.get_node("Solid") as StaticBody3D).collision_layer = CityBuilder.LAYER_WORLD if shown else 0


# ---------- Breaking ----------

## Works out how the road will crack, before it does, so nothing stutters later.
func _crack() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 99
	var size := Vector2(LONG, WIDE - 0.5)
	for pattern in PATTERNS:
		var chunks := []
		for outline in Fracture.split(size, 5 if MountainLook.is_phone() else 11, dice):
			if Fracture.get_area(outline) < 0.15:
				continue
			var kit := MeshKit.new()
			var corners := Fracture.draw(kit, outline, THICK, "concrete", "concrete")
			var shape := ConvexPolygonShape3D.new()
			shape.points = corners
			chunks.append([kit.make_mesh(), shape, Fracture.get_middle(outline), Fracture.get_area(outline) * THICK * 2300.0])
		_cracks.append(chunks)


## Starts the collapse at one end: -1 is the west, 1 the east.
func collapse(from_end: float, speed := CHASE_CAR) -> void:
	if state != State.WHOLE:
		return
	state = State.GROANING
	_from = from_end
	_speed = speed
	_front = 0.0
	_time = 0.0
	_groan.play()
	groaned.emit()


func _physics_process(delta: float) -> void:
	_time += delta
	match state:
		State.WHOLE:
			_watch_player()
		State.GROANING:
			_shake(0.02)
			if _time > WARNING:
				state = State.FALLING
				_powder.emitting = true
		State.FALLING:
			_front += _speed * delta
			_shake(0.05)
			_powder.position = Vector3(_from * (HALF - _front), -0.5, 0.0)
			for section in _sections:
				if not section.is_down and absf(section.at - _from * HALF) - LONG / 2.0 < _front:
					_drop(section)
			if _front > HALF * 2.0:
				state = State.GONE
				_time = 0.0
				_powder.emitting = false
				for barrier in _barriers:
					_show_barrier(barrier, true)
				fell.emit()
		State.GONE:
			# The clock only runs while you are somewhere else.
			if _player.global_position.distance_to(global_position) < AWAY:
				_time = 0.0
			elif _time > REPAIR:
				rebuild()


## Which end did you come from, and are you past the middle?
func _watch_player() -> void:
	var spot := _player.global_position - global_position
	if absf(spot.x) > HALF or absf(spot.z) > WIDE / 2.0 or absf(spot.y) > 3.0:
		_entered = 0.0
		return
	if _entered == 0.0:
		_entered = signf(spot.x)
	elif spot.x * _entered < -3.0:
		collapse(_entered, CHASE_CAR if _player.vehicle else CHASE_FOOT)


func _shake(amount: float) -> void:
	for section in _sections:
		if not section.is_down:
			section.deck.position.y = randf_range(-amount, amount) * 0.5
			for steel in section.steel:
				steel.position.y = section.deck.position.y
	if _player.global_position.distance_to(global_position) < 60.0:
		(_player.get_node("CameraRig") as CameraRig).shake(amount * 0.9)


## This piece lets go: the road cracks, and every part becomes a loose thing.
func _drop(section: Section) -> void:
	section.is_down = true
	section.deck.visible = false
	_set_solid(section, false)
	var chunks: Array = _cracks[_sections.find(section) % PATTERNS]
	for chunk: Array in chunks:
		var middle: Vector2 = chunk[2]
		var body := _make_loose(chunk[3], Vector3(section.at + middle.x, -THICK / 2.0, middle.y))
		var look := MeshInstance3D.new()
		look.mesh = chunk[0]
		body.add_child(look)
		var collision := CollisionShape3D.new()
		collision.shape = chunk[1]
		body.add_child(collision)
		_let_go(body, 1.2)
	for steel in section.steel:
		var body := _make_loose(steel.get_meta("weight"), steel.position)
		for box: Array in steel.get_meta("boxes"):
			_add_box(body, box[0], box[1])
		steel.reparent(body, false)
		steel.position = Vector3.ZERO
		_let_go(body, 0.35)
	Sounds.play("crash", self, to_global(Vector3(section.at, 0.0, 0.0)), 2.0, 260.0, randf_range(0.45, 0.7))


func _make_loose(weight: float, where: Vector3) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.mass = weight
	body.collision_layer = CityBuilder.LAYER_LOOSE
	# Chunks don't bump into each other. Hundreds of those contacts would be slow.
	body.collision_mask = CityBuilder.LAYER_WORLD
	body.position = where
	body.linear_damp = 0.05
	rubble.append(body)
	return body


func _let_go(body: RigidBody3D, tumble: float) -> void:
	add_child(body)
	body.linear_velocity = Vector3(-_from * randf_range(0.0, 1.0), randf_range(-1.5, 0.3), randf_range(-0.8, 0.8))
	body.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * tumble


func _set_solid(section: Section, is_solid: bool) -> void:
	section.solid.collision_layer = CityBuilder.LAYER_WORLD if is_solid else 0


## Puts everything back where it was.
func rebuild() -> void:
	for section in _sections:
		for i in section.steel.size():
			var steel := section.steel[i]
			if steel.get_parent() != self:
				steel.reparent(self, false)
			steel.position = Vector3(section.at, 0.0, [-WIDE / 2.0, WIDE / 2.0, 0.0][i])
			steel.rotation = Vector3.ZERO
		section.deck.visible = true
		section.deck.position.y = 0.0
		section.is_down = false
		_set_solid(section, true)
	for body in rubble:
		body.queue_free()
	rubble.clear()
	for barrier in _barriers:
		_show_barrier(barrier, false)
	_powder.emitting = false
	_entered = 0.0
	state = State.WHOLE
	rebuilt.emit()


## Snow and concrete dust that trickle down where it breaks.
func _make_powder() -> GPUParticles3D:
	var powder := GPUParticles3D.new()
	powder.name = "Powder"
	powder.amount = 70 if MountainLook.is_phone() else 260
	powder.lifetime = 3.2
	powder.emitting = false
	powder.local_coords = false
	powder.visibility_aabb = AABB(Vector3(-40, -55, -12), Vector3(80, 60, 24))
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(3.0, 0.3, WIDE / 2.0)
	move.direction = Vector3.DOWN
	move.spread = 50.0
	move.initial_velocity_min = 0.5
	move.initial_velocity_max = 3.0
	move.gravity = Vector3(0.4, -4.0, 0.2)
	move.scale_min = 0.6
	move.scale_max = 2.2
	move.color = Color(0.92, 0.94, 0.97, 0.34)
	move.color_ramp = Puffs._fade()
	move.scale_curve = Puffs._grow()
	powder.process_material = move
	powder.draw_pass_1 = HelicopterParts.make_puff(0.8)
	add_child(powder)
	return powder


static func _add_box(body: PhysicsBody3D, middle: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collision := CollisionShape3D.new()
	collision.shape = box
	collision.position = middle
	body.add_child(collision)
