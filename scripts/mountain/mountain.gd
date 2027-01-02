class_name Mountain
extends Node3D
## Ripple Pass: a snowy mountain road, an old iron bridge over a gorge, and a small steam
## train. This script puts all the parts together, and brings you back when you fall.
##
## Where each of the eleven techniques lives:
##   1  procedural modeling      rugged_parts.gd, mountain_train.gd, mountain_bridge.gd
##   2  displacement             shaders/mountain/land.gdshader, vertex()
##   3  GPU instancing           pines.gd, bolts.gd
##   4  PBR materials            shaders/mountain/iron.gdshader, mountain_look.gd
##   5  shadow mapping           the Sun in mountain.tscn, and _fit_shadows() below
##   6  image-based lighting     the sky in mountain.tscn, moved by day_time.gd
##   7  slope masking            land.gdshader, fragment(), and the snow in iron.gdshader
##   8  volumetric light         gorge_air.gd
##   9  ray marching             shaders/mountain/smoke.gdshader
##  10  GPU particles            shaders/mountain/blizzard_wind.gdshader
##  11  procedural destruction   fracture.gd, mountain_bridge.gd

const GROUP := "mountain"
const LOST := 34.0             ## Below this height you are at the bottom of the gorge.
const RESCUE := 4.0            ## Seconds down there before somebody helps.

var map: LandMap
var land := Land.new()
var pines := Pines.new()
var bridge := MountainBridge.new()
var train := MountainTrain.new()
var places := MountainPlaces.new()
var life := MountainLife.new()
var cars: Array[MountainCar] = []

var _lost_for := 0.0
var _last_road := 0            ## The last piece of road you were on.
var _dust: RaySmoke
var _dust_left := 0.0

@onready var _player: Player = $Player
@onready var _environment: Environment = $WorldEnvironment.environment
@onready var _graphics: Graphics = $Graphics


func _enter_tree() -> void:
	add_to_group(GROUP)
	MountainLook.prepare()
	# The phone's buttons and its speed settings, in versions of the game that have them.
	for file: String in ["light_load", "touch_controls"]:
		var path := "res://scripts/mobile/%s.gd" % file
		if ResourceLoader.exists(path) and not has_node(file):
			var helper: Node = (load(path) as GDScript).new()
			helper.name = file
			add_child(helper)


func _ready() -> void:
	RenderingServer.global_shader_parameter_set("wet", 0.0)
	RenderingServer.global_shader_parameter_set("rain", 0.0)
	map = load(LandMap.FILE)
	for part: Node3D in [land, pines, places, bridge, train]:
		add_child(part)
	land.build(map)
	pines.build(map)
	places.build(map)
	bridge.build(_player)
	train.build(map)
	places.build_lookout(_push_plunger, func() -> bool: return bridge.state == MountainBridge.State.WHOLE)
	var air := GorgeAir.new()
	add_child(air)
	air.build(self)
	life.name = "Life"
	add_child(life)
	life.build(map, _player)
	_park_cars()
	_add_way_home()
	_dust = RaySmoke.make_cloud(Vector3(38, 20, 17), 0.0, Color(0.90, 0.92, 0.95))
	_dust.position = MountainBridge.MIDDLE + Vector3(0, -30, 0)
	_dust.climb = 0.5
	_dust.speed = 0.6
	_dust.visible = false
	add_child(_dust)
	bridge.groaned.connect(func() -> void: _tell("The bridge is giving way! Keep going!"))
	bridge.fell.connect(func() -> void: _tell("The bridge is gone. The road around the north still works."))
	bridge.rebuilt.connect(func() -> void: _tell("The crew has put the old bridge back up."))
	_graphics.changed.connect(func(_name: String) -> void: _fit_shadows())
	_fit_shadows()
	_start.call_deferred()


func _start() -> void:
	Trip.arrive(_player, Trip.PASS)
	_player.global_position = places.get_ground(-252.0, 214.0) + Vector3.UP * 0.1
	(_player.get_node("CameraRig") as CameraRig).yaw = deg_to_rad(-62.0)
	_player.reset_physics_interpolation()
	_tell("Ripple Pass. Take a mountain car and drive to the old bridge.")


## Shadow mapping: the sun's view of the world, drawn into a picture. The closer it has to
## reach, the sharper it is. This puts the car and the train on the ground.
func _fit_shadows() -> void:
	var sun: DirectionalLight3D = $Sun
	if MountainLook.is_phone():
		sun.directional_shadow_max_distance = [32.0, 50.0, 80.0][_graphics.level]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if _graphics.level == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		return
	sun.directional_shadow_max_distance = [70.0, 170.0, 260.0][_graphics.level]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if _graphics.level == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


func _park_cars() -> void:
	var colors: Array[Color] = [Color(0.66, 0.13, 0.08), Color(0.16, 0.34, 0.30), Color(0.80, 0.58, 0.16)]
	for i in colors.size():
		var car := MountainCar.new()
		car.paint = colors[i]
		# In a row in front of the lodge, looking down the road toward the bridge.
		var place := LandMap.get_place(map.road, 4 + i * 5)
		var spot := place * Vector3(2.9, 0.0, 0.0)
		spot.y = map.get_height(spot.x, spot.z) + 0.15
		car.transform = Transform3D(place.basis * Basis(Vector3.UP, PI), spot)
		add_child(car)
		cars.append(car)


func _add_way_home() -> void:
	var post := Node3D.new()
	post.name = "WayHome"
	post.position = places.get_ground(-243.0, 219.0)
	post.rotation.y = PI * 0.9
	add_child(post)
	MountainStop.make_sign(post, "THE CITY", "back to Washington Square")
	post.add_child(UseSpot.make("Go back to the city", func(who: Player) -> void: Trip.go(who, Trip.CITY), 1.2))
	var can := MeshKit.new()
	for i in 3:
		var at := Vector3(1.5 + i * 0.3, 0, 0)
		can.block("enamel", at, Vector3(0.18, 0.46, 0.36), Color(0.60, 0.12, 0.08))
		can.bar("enamel", at + Vector3(0, 0.50, -0.1), at + Vector3(0, 0.50, 0.1), 0.014, 0.014, 6, Color(0.60, 0.12, 0.08))
	post.add_child(can.make_node("GasCans"))
	var gas := UseSpot.make("Fill up the mountain cars", func(_who: Player) -> void:
		for car in cars:
			car.refuel(1.0)
		Sounds.play("gulp", self, post.global_position, -2.0, 15.0, 0.6)
		_tell("All tanks are full."), 0.5)
	gas.position = Vector3(1.8, 0, 0)
	post.add_child(gas)


func _push_plunger(_who: Player) -> void:
	Sounds.play("click", self, _player.global_position, 0.0, 15.0, 0.5)
	bridge.collapse(-1.0, MountainBridge.CHASE_CAR)


func _physics_process(delta: float) -> void:
	var here := _player.global_position
	var soon := here + (_player.vehicle.linear_velocity * 0.5 if _player.vehicle else Vector3.ZERO)
	pines.stand_near(soon, delta)
	_look_after_player(here, delta)
	_show_dust(delta)
	# Snow is never quite black at night. And the plain renderer makes shade too dark.
	var from_sky := lerpf(0.72 if MountainLook.is_simple() else 1.0, 0.62, DayTime.get_night(self))
	_environment.ambient_light_sky_contribution = from_sky


## Remembers where you left the road, and puts you back there after a fall.
func _look_after_player(here: Vector3, delta: float) -> void:
	if _player.station:
		return
	if Engine.get_physics_frames() % 20 == 0 and here.y > LOST and not MountainBridge.is_over_gorge(here):
		var nearest := LandMap.find_nearest(map.road, here)
		if Vector2(map.road[nearest].x - here.x, map.road[nearest].z - here.z).length() < 7.0:
			_last_road = nearest
	var is_lost := here.y < LOST or (_player.vehicle != null and _player.vehicle.global_basis.y.y < 0.25)
	_lost_for = _lost_for + delta if is_lost else 0.0
	if _lost_for > RESCUE and not (_player.vehicle and not _player.vehicle.is_driven()):
		rescue()


func rescue() -> void:
	_lost_for = 0.0
	var index := _last_road
	# Not right at the edge that you just fell off.
	while absf(map.road[index].x) < 58.0 and absf(map.road[index].z - 40.0) < 15.0:
		index = posmod(index + (1 if map.road[index].x > 0.0 else -1), map.road.size())
	var place := LandMap.get_place(map.road, index)
	place.origin.y = map.get_height(place.origin.x, place.origin.z) + 0.3
	var thing: Node3D = _player.vehicle if _player.vehicle else _player
	if _player.vehicle:
		_player.vehicle.linear_velocity = Vector3.ZERO
		_player.vehicle.angular_velocity = Vector3.ZERO
		thing.global_transform = Transform3D(place.basis * Basis(Vector3.UP, PI), place.origin)
	else:
		_player.velocity = Vector3.ZERO
		_player.global_position = place.origin
	thing.reset_physics_interpolation()
	_tell("The mountain rescue pulled you out.")


## The cloud of snow and dust that stands in the gorge after the bridge comes down.
func _show_dust(delta: float) -> void:
	if bridge.state == MountainBridge.State.FALLING:
		_dust_left = 14.0
	_dust_left -= delta
	if _dust_left > 0.0 or _dust.visible:
		_dust.set_thickness(0.16 * smoothstep(0.0, 9.0, _dust_left) * smoothstep(14.5, 12.0, _dust_left) if bridge.state != MountainBridge.State.FALLING else move_toward(_dust.thickness, 0.05, delta * 0.009))


func _unhandled_input(event: InputEvent) -> void:
	# In the city, StreetSounds does this.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		var is_muted := not AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, is_muted)
		_tell("Sound: %s" % ("off" if is_muted else "on"))


func _tell(words: String) -> void:
	var hud := Hud.find(self)
	if hud:
		hud.announce(words)
