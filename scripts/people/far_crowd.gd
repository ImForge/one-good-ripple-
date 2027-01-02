class_name FarCrowd
extends Node3D
## Everybody who is too far away to talk to. They fill the streets ahead of you, so a
## street is never empty when you run or drive into it.
##
## A real Person needs a skeleton, a voice and a mind, and the game can only afford a few
## dozen. In the distance none of that shows. So here a person is only a few numbers, and
## the graphics card draws and walks all of them at once (shaders/far_person.gdshader).
## crowd.gd swaps them for a real Person when you come close, and back when you leave.

const FOLDER := "res://assets/crowd/"
const ROUND := 64.0            ## The clock starts over after this many seconds.
const LONGEST := 50.0          ## No piece of a walk may take longer than that, or the clock gets confused.
const SEATS := 26              ## Most people who can wear the same clothes at once.
const FARTHEST := 135.0        ## They live up to this far from you...
const GONE := 160.0            ## ...and past this, somewhere else.
const HIDDEN := 85.0           ## Nobody notices a person who appears this far away.
const CLOSEST := 30.0
const SIDEWALK := CityBuilder.CURB_HEIGHT

enum Does { WALKS, TALKS, WAITS, SITS }

## One person far away.
class Walker:
	var look := 0
	var slot := 0
	var does := Does.WALKS
	var path := PackedVector3Array() ## The corners they still have to reach.
	var legs: Array[Array] = []      ## The next straight pieces: [from, to, is it on the road].
	var from := Vector3.ZERO
	var way := Vector3.FORWARD
	var length := 0.0
	var speed := 0.0
	var pace := 1.3                  ## How fast they like to walk.
	var tall := 1.0
	var started := 0.0
	var until := 0.0                 ## When this piece of the way is over.
	var part := 0.0                  ## Where in the movement they are, from 0 to 1.
	var on_road := false
	var bench := -1
	var is_waiting := false          ## Somebody is looking for a way for them.

## Looking for a way through the city takes up to a hundredth of a second, which is a lot
## when it happens in the middle of a picture. So another processor core does it, a few
## ways at a time.
class Errand:
	var walkways: Walkways
	var map: RID               ## Other cores may ask the navigation, but not our nodes.
	var starts := PackedVector3Array()
	var who: Array[Walker] = []
	var goals := PackedVector3Array()
	var ways: Array[PackedVector3Array] = []
	var middle := Vector3.INF
	var area: Walkways.Area
	var task := -1

	func run() -> void:
		if middle.is_finite():
			area = walkways.survey(middle, FARTHEST)
		for i in goals.size():
			ways[i] = _find_way(starts[i], goals[i])

	func _find_way(from: Vector3, to: Vector3) -> PackedVector3Array:
		var way := NavigationServer3D.map_get_path(map, from, to, true)
		# Everybody would cut the same corner. So they all swing out a little differently.
		for i in range(1, way.size() - 1):
			way[i] = NavigationServer3D.map_get_closest_point(map, way[i] + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)))
		return way

const ERRANDS := 2             ## How many cores may look at once.
const WAYS_EACH := 8

var walkers: Array[Walker] = []
## Those who are crossing a street right now. Drivers look out for them.
var crossing: Array[Walker] = []

var clock := 0.0
var _crowd: Crowd
var _walkways: Walkways
var _roads: GroundMap
var _meshes: Array[MultiMeshInstance3D] = []
var _worn: Array[Array] = []   ## For every look: who wears it, in the order they are drawn.
var _strides := PackedFloat32Array()
var _turn := 0
var _area: Walkways.Area       ## Where new people can start.
var _area_wanted := Vector3.INF
var _waiting: Array[Walker] = []
var _errands: Array[Errand] = []
var _last_here := Vector3.INF
var _heading := Vector3.ZERO   ## Where you are going, and how fast.


func setup(crowd: Crowd, walkways: Walkways, city: Dictionary) -> void:
	name = "FarCrowd"
	_crowd = crowd
	_walkways = walkways
	_roads = GroundMap.new(city.ground.road)
	for look: Dictionary in Looks.ALL:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.use_colors = true
		many.mesh = load(FOLDER + look.file + ".res")
		many.instance_count = SEATS
		many.visible_instance_count = 0
		many.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0) # The shader moves them.
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Handheld.is_on() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
		_meshes.append(node)
		_worn.append([])
		_strides.append((many.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("stride"))


func _process(delta: float) -> void:
	clock += delta
	RenderingServer.global_shader_parameter_set("crowd_clock", fmod(clock, ROUND))


## Looks after a tenth of them every time. They walk on by themselves in between.
func _physics_process(_delta: float) -> void:
	_turn = (_turn + 1) % 10
	for i in range(walkers.size() - 1 - _turn, -1, -10):
		if i < walkers.size() and clock >= walkers[i].until:
			_next_leg(walkers[i])
	_run_errands()


func _exit_tree() -> void:
	for errand in _errands:
		WorkerThreadPool.wait_for_task_completion(errand.task)
	_errands.clear()


func _run_errands() -> void:
	for errand: Errand in _errands.duplicate():
		if not WorkerThreadPool.is_task_completed(errand.task):
			continue
		WorkerThreadPool.wait_for_task_completion(errand.task)
		_errands.erase(errand)
		if errand.area:
			_area = errand.area
			_area_wanted = Vector3.INF
		for i in errand.who.size():
			var walker := errand.who[i]
			walker.is_waiting = false
			if walker.slot >= 0: # Still here.
				_set_off(walker, errand.ways[i])
	if _errands.size() >= ERRANDS or _area == null or (_waiting.is_empty() and not _area_wanted.is_finite()):
		return
	var errand := Errand.new()
	errand.walkways = _walkways
	errand.map = _walkways.get_navigation_map()
	if _area_wanted.is_finite() and not _errands.any(func(other: Errand) -> bool: return other.middle.is_finite()):
		errand.middle = _area_wanted
	while errand.who.size() < WAYS_EACH and not _waiting.is_empty():
		var walker: Walker = _waiting.pop_front()
		if walker.slot < 0:
			continue
		var goal := Vector3.INF
		for attempt in 6:
			goal = _area.pick()
			var distance := goal.distance_to(walker.from)
			if distance > 25.0 and distance < 75.0:
				break
		errand.who.append(walker)
		errand.starts.append(walker.from)
		errand.goals.append(goal if goal.is_finite() else walker.from)
		errand.ways.append(PackedVector3Array())
	if not errand.who.is_empty() or errand.middle.is_finite():
		errand.task = WorkerThreadPool.add_task(errand.run)
		_errands.append(errand)


## Keeps this many people around you.
func fill(wanted: int, at_start: bool) -> void:
	var here := _crowd.player.global_position
	if _last_here.is_finite():
		_heading = _heading.lerp((here - _last_here) / Crowd.STEP, 0.3) if here.distance_to(_last_here) < 12.0 else Vector3.ZERO
	_last_here = here
	for i in range(walkers.size() - 1, -1, -1):
		var distance := get_place(walkers[i]).distance_to(here)
		if distance > GONE or wanted == 0 or (walkers.size() > wanted and distance > HIDDEN):
			drop(walkers[i])
	# New ones start ahead of you, because there you need them next.
	var middle := here + _heading.limit_length(14.0) * 3.5
	if _area == null or _area.middle.distance_to(middle) > FARTHEST: # The start, or a jump far away.
		_area = _walkways.survey(middle, FARTHEST)
	elif _area.middle.distance_to(middle) > 18.0:
		_area_wanted = middle
	for attempt in (wanted * 2 if at_start else 10):
		if walkers.size() >= wanted:
			return
		_add_someone(here, at_start)


func is_used() -> bool:
	return not walkers.is_empty()


func _add_someone(here: Vector3, at_start: bool) -> void:
	var spot := _area.pick()
	if not spot.is_finite():
		return
	var distance := spot.distance_to(here)
	# Half of them belong to the streets right around you, where you see them best.
	if distance > FARTHEST + 20.0 or (distance > 75.0 and randf() < 0.5) or distance < (8.0 if at_start else CLOSEST):
		return
	if not at_start and distance < HIDDEN and _crowd.is_seen(spot):
		return
	var luck := randf()
	if luck < 0.14 and not _crowd.is_wet():
		var bench := _crowd.find_bench(spot, 40.0)
		if bench >= 0 and (at_start or not _crowd.is_seen(_crowd.get_bench(bench).origin)):
			var sitter := _make(randf_range(0.94, 1.05))
			if sitter:
				_sit(sitter, bench)
			return
	elif luck < 0.24:
		var angle := randf() * TAU
		var half := Vector3.FORWARD.rotated(Vector3.UP, angle) * 0.52
		if not _has_room(spot + half) or not _has_room(spot - half):
			return
		for side: float in [1.0, -1.0]:
			var friend := _make(randf_range(0.94, 1.05))
			if friend:
				_stand(friend, spot + half * side, -half * side, Does.TALKS, randf_range(30.0, 90.0))
		return
	var walker := _make(randf_range(0.94, 1.05))
	if walker:
		walker.from = spot
		walker.way = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		_choose_way(walker)


func _has_room(spot: Vector3) -> bool:
	return _walkways.get_nearest(spot).distance_to(spot) < 0.1


# ---------- From far to close and back ----------

## The ones closest to you, nearest first, up to this distance.
func get_close(here: Vector3, distance: float, most: int) -> Array[Walker]:
	var found: Array[Array] = []
	for walker in walkers:
		var away := get_place(walker).distance_squared_to(here)
		if away < distance * distance:
			found.append([away, walker])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var close: Array[Walker] = []
	for pair in found.slice(0, most):
		close.append(pair[1])
	return close


## Turns into a real person, who goes on with exactly the same thing.
func become(walker: Walker, person: Person) -> void:
	person.get_model().scale = Vector3.ONE * walker.tall
	var place := get_place(walker)
	var facing := atan2(-walker.way.x, -walker.way.z)
	match walker.does:
		Does.SITS:
			person.start_sitting(_crowd.get_bench(walker.bench).translated_local(Vector3.RIGHT * walker.part))
		Does.TALKS:
			person.start_standing(place, facing, ["talk", "talk_relaxed", "listen", "laugh", "nod"])
			person.stay(maxf(walker.until - clock, 5.0))
		Does.WAITS:
			person.carry_on(place, facing, 0.0, _get_rest_of_way(walker))
		Does.WALKS:
			person.carry_on(place, facing, walker.pace, _get_rest_of_way(walker))
	drop(walker)


## The other way around: a real person is far away now. False if there is no room.
func take(person: Person, bench: int) -> bool:
	var look: int = person.get_meta("look")
	if look < 0 or _worn[look].size() >= SEATS:
		return false
	var walker := _make(person.get_model().scale.y, look)
	var place := person.global_position
	if bench >= 0:
		_sit(walker, bench)
	elif person.state == Person.State.STANDING:
		_stand(walker, place, person.get_direction(), Does.TALKS, randf_range(20.0, 60.0))
	else:
		walker.pace = clampf(person.walk_speed, 0.7, 1.8)
		walker.from = place
		walker.path = person.get_way()
		if walker.path.is_empty():
			_choose_way(walker)
		else:
			_next_leg(walker)
	return true


func drop(walker: Walker) -> void:
	var same := _worn[walker.look]
	# The last one moves into the free place, so there is never a gap.
	var last: Walker = same.pop_back()
	if last != walker:
		last.slot = walker.slot
		same[walker.slot] = last
		_draw(last)
	_meshes[walker.look].multimesh.visible_instance_count = same.size()
	walkers.erase(walker)
	crossing.erase(walker)
	walker.slot = -1
	_crowd.free_bench(walker)


func get_place(walker: Walker) -> Vector3:
	return walker.from + walker.way * minf((clock - walker.started) * walker.speed, walker.length)


func _get_rest_of_way(walker: Walker) -> PackedVector3Array:
	var rest := PackedVector3Array()
	if walker.does == Does.WALKS:
		rest.append(walker.from + walker.way * walker.length)
	for leg in walker.legs:
		rest.append(leg[1])
	rest.append_array(walker.path)
	return rest


# ---------- What they do ----------

func _make(tall: float, look := -1) -> Walker:
	if look < 0:
		for attempt in 4:
			var one := randi() % Looks.ALL.size()
			if look < 0 or _worn[one].size() < _worn[look].size():
				look = one
	if _worn[look].size() >= SEATS:
		return null
	var walker := Walker.new()
	walker.look = look
	walker.tall = tall
	walker.pace = randf_range(0.75, 0.95) if Looks.ALL[look].get("elder", false) else randf_range(1.05, 1.7)
	walker.part = randf()
	walker.slot = _worn[look].size()
	_worn[look].append(walker)
	walkers.append(walker)
	_meshes[look].multimesh.visible_instance_count = _worn[look].size()
	return walker


func _sit(walker: Walker, bench: int) -> void:
	_crowd.take_bench(walker, bench)
	var place := _crowd.get_bench(bench)
	walker.bench = bench
	walker.part = [-0.45, 0.45].pick_random()
	walker.does = Does.SITS
	_begin(walker, place * Vector3(walker.part, 0.0, 0.0), place.basis.z, 0.0, INF)


func _stand(walker: Walker, where: Vector3, way: Vector3, does: Does, seconds: float) -> void:
	walker.does = does
	_begin(walker, where, way, 0.0, seconds)


## Waits, and looks at the phone, until there is a new way to go.
func _choose_way(walker: Walker) -> void:
	walker.legs.clear()
	walker.path.clear()
	_stand(walker, walker.from, walker.way, Does.WAITS, INF)
	if not walker.is_waiting:
		walker.is_waiting = true
		_waiting.append(walker)


func _set_off(walker: Walker, way: PackedVector3Array) -> void:
	if way.size() < 2:
		_stand(walker, walker.from, walker.way, Does.WAITS, randf_range(4.0, 12.0))
		return
	walker.path = way
	walker.path.remove_at(0)
	_next_leg(walker)


## Goes on with the next straight piece. Before a street they look at the light.
func _next_leg(walker: Walker) -> void:
	if walker.does == Does.SITS:
		return
	if walker.does == Does.WALKS and walker.speed > 0.0:
		walker.part = fmod(walker.part + walker.length / (_strides[walker.look] * walker.tall), 1.0)
		walker.from += walker.way * walker.length
	while walker.legs.is_empty():
		if walker.path.is_empty():
			_choose_way(walker)
			return
		_cut_up(walker, walker.from, walker.path[0])
		walker.path.remove_at(0)
	var leg: Array = walker.legs[0]
	var way: Vector3 = leg[1] - leg[0]
	way.y = 0.0
	if leg[2] and not walker.on_road:
		var traffic := _crowd.get_traffic()
		if traffic and not traffic.may_walk(leg[0], way.normalized()):
			_stand(walker, walker.from, way.normalized(), Does.WAITS, randf_range(1.0, 2.0))
			return
	walker.legs.remove_at(0)
	if leg[2] and not walker.on_road:
		crossing.append(walker)
	elif walker.on_road and not leg[2]:
		crossing.erase(walker)
	walker.on_road = leg[2]
	walker.does = Does.WALKS
	var start: Vector3 = leg[0]
	start.y = 0.0 if leg[2] else SIDEWALK
	_begin(walker, start, way.normalized(), way.length(), way.length() / walker.pace)


## The road is lower than the sidewalk, so a way is cut into pieces where it changes.
func _cut_up(walker: Walker, from: Vector3, to: Vector3) -> void:
	var size := from.distance_to(to)
	if size < 0.05:
		return
	var steps := maxi(ceili(size), 1)
	var start := from
	var was_road := _roads.has(from.lerp(to, 0.5 / steps))
	for i in range(1, steps):
		var spot := from.lerp(to, (i + 0.5) / steps)
		var is_road := _roads.has(spot)
		if is_road != was_road or start.distance_to(spot) > LONGEST * walker.pace * 0.8:
			var edge := from.lerp(to, float(i) / steps)
			walker.legs.append([start, edge, was_road])
			start = edge
			was_road = is_road
	walker.legs.append([start, to, was_road])


func _begin(walker: Walker, from: Vector3, way: Vector3, length: float, seconds: float) -> void:
	walker.from = from
	walker.way = Vector3(way.x, 0.0, way.z).normalized() if way.length() > 0.001 else walker.way
	walker.length = length
	walker.speed = walker.pace if length > 0.0 else 0.0
	walker.started = clock
	walker.until = clock + seconds
	_draw(walker)


func _draw(walker: Walker) -> void:
	var many := _meshes[walker.look].multimesh
	var facing := Basis(Vector3.UP, atan2(-walker.way.x, -walker.way.z))
	many.set_instance_transform(walker.slot, Transform3D(facing.scaled(Vector3.ONE * walker.tall), walker.from))
	var part := clampf(walker.part if walker.does != Does.SITS else 0.3, 0.0, 0.98)
	# Nobody's clothes are exactly as bright as somebody else's.
	var bright := 0.86 + fmod(walker.tall * 97.0, 0.28)
	many.set_instance_custom_data(walker.slot, Color(fmod(walker.started, ROUND), walker.speed / walker.tall, float(walker.does) + part, 0.0))
	many.set_instance_color(walker.slot, Color(bright, bright, bright))
