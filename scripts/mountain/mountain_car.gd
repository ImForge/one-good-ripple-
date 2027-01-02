class_name MountainCar
extends Car
## The old 4x4 you drive over Ripple Pass. It drives like every other car (car.gd), with
## bigger wheels and more grip. rugged_parts.gd builds it, bolt by bolt.

const WHEEL := 0.42

var bolt_count := 0

var _spray: Array[GPUParticles3D] = []
var _contact: MeshInstance3D


func _init() -> void:
	label = "mountain car"
	type = "suv"
	paint = Color(0.66, 0.13, 0.08)


func _ready() -> void:
	MountainLook.prepare()
	super()
	mass = 1750.0
	power = 14000.0 # The pass is steep.
	top_speed = 22.0
	endurance = 900.0
	camera_distance = 6.8
	camera_height = 2.1
	for wheel in _wheels:
		wheel.suspension_stiffness = 36.0
		if wheel.position.z < 0.0:
			_spray.append(_make_spray(wheel.position))
	if MountainLook.is_simple():
		_contact = _make_contact()


func _make_body() -> Node3D:
	var body := RuggedParts.make_body(paint)
	bolt_count = body.get_meta("bolts")
	return body


## Its back is full of luggage and jerry cans.
func _make_lid() -> Node3D:
	return null


func _make_door(side: float) -> Node3D:
	return RuggedParts.make_door(paint, side)


func _make_wheel(side: float, radius: float) -> Node3D:
	return RuggedParts.make_wheel(side, radius)


func _make_signals() -> Array[Node3D]:
	return RuggedParts.make_signals()


func _make_brake_lights() -> MeshInstance3D:
	return RuggedParts.make_brake_lights()


func _make_headlights() -> Node3D:
	return RuggedParts.make_headlights()


func _get_wheel_size() -> float:
	return WHEEL


## Winter tires. Fresh snow still makes it slide a little.
func _feel_road() -> void:
	if Engine.get_physics_frames() % 30 == 0:
		_road_grip = 1.05 - 0.22 * Weather.get_wet(self)


func _physics_process(delta: float) -> void:
	super(delta)
	var speed := linear_velocity.length()
	for i in _spray.size():
		var wheel := _wheels[_wheels.size() - 2 + i]
		_spray[i].emitting = speed > 3.0 and wheel.is_in_contact()
		_spray[i].amount_ratio = clampf(speed / 16.0, 0.1, 1.0)
	if _contact:
		# Lies on the ground, wherever the springs are.
		var low := 0.0
		for wheel in _wheels:
			low += (wheel.position.y - WHEEL) / _wheels.size()
		_contact.position.y = low + 0.03
		_contact.visible = _wheels[0].is_in_contact() or _wheels[3].is_in_contact()


## Snow thrown up by the back wheels: GPU particles.
func _make_spray(where: Vector3) -> GPUParticles3D:
	var spray := GPUParticles3D.new()
	spray.amount = 24 if MountainLook.is_phone() else 80
	spray.lifetime = 0.9
	spray.local_coords = false
	spray.emitting = false
	spray.visibility_range_end = 70.0
	spray.visibility_aabb = AABB(Vector3(-4, -2, -14), Vector3(8, 6, 16))
	var move := ParticleProcessMaterial.new()
	move.direction = Vector3(0.0, 0.55, -1.0)
	move.spread = 22.0
	move.initial_velocity_min = 1.0
	move.initial_velocity_max = 4.5
	move.gravity = Vector3(0.0, -5.0, 0.0)
	move.scale_min = 0.5
	move.scale_max = 1.6
	move.color = Color(0.90, 0.93, 0.97, 0.38)
	move.color_ramp = Puffs._fade()
	move.scale_curve = Puffs._grow()
	spray.process_material = move
	spray.draw_pass_1 = HelicopterParts.make_puff(0.22)
	spray.position = Vector3(where.x, 0.08, where.z - 0.25)
	add_child(spray)
	return spray


## Phones have no soft shade in corners (ambient occlusion). Without it the car looks as
## if it floats, so they get a soft dark patch under it.
func _make_contact() -> MeshInstance3D:
	var soft := Gradient.new()
	soft.offsets = [0.0, 0.55, 1.0]
	soft.colors = [Color(0, 0, 0, 0.78), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0)]
	var dot := GradientTexture2D.new()
	dot.gradient = soft
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_texture = dot
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.7, 5.3)
	sheet.material = look
	var contact := MeshInstance3D.new()
	contact.name = "ContactShade"
	contact.mesh = sheet
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)
	return contact
