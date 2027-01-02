class_name CarScreen
extends SubViewport
## The two screens in the dashboard of the car you drive: the gauges behind the wheel, and
## a tablet with a real map of the streets, the clock, the radio and the gas.
##
## Both are one flat picture, drawn a few times a second and only while somebody is in the
## car. car_inside.gd says where the glass of each one is.

const SIZE := Vector2i(768, 760)
const GAUGES := Rect2(0, 0, 768, 294)
const TABLET := Rect2(0, 312, 768, 441)
const METERS := 0.42               ## How many meters one pixel of the map is.
const ROADS := Color(0.42, 0.47, 0.54)
const LAND := Color(0.085, 0.105, 0.13)
const HOUSES := Color(0.15, 0.175, 0.21)

## The streets as one flat drawing, made once and used by every car.
static var _map: ArrayMesh
static var _map_of: int

var car: Car
var look: Dictionary

var _canvas: Control
var _map_view: Control
var _land: MeshInstance2D
var _wait := 0.0
var _trip := 0.0


func _init(new_car: Car) -> void:
	car = new_car
	look = CarInside.get_look(car.type)
	size = SIZE
	disable_3d = true
	transparent_bg = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_canvas = Control.new()
	_canvas.size = SIZE
	_canvas.draw.connect(_draw_all)
	add_child(_canvas)
	_map_view = Control.new()
	_map_view.position = TABLET.position + Vector2(8, 8)
	_map_view.size = Vector2(500, TABLET.size.y - 16)
	_map_view.clip_contents = true
	add_child(_map_view)
	_land = MeshInstance2D.new()
	_land.position = _map_view.size * Vector2(0.5, 0.68)
	_map_view.add_child(_land)
	var arrow := Control.new()
	arrow.position = _land.position
	arrow.draw.connect(func() -> void:
		arrow.draw_circle(Vector2.ZERO, 30.0, Color(look.glow, 0.22))
		arrow.draw_colored_polygon(PackedVector2Array([Vector2(0, -24), Vector2(17, 18), Vector2(0, 9), Vector2(-17, 18)]), Color.WHITE)
		arrow.draw_colored_polygon(PackedVector2Array([Vector2(0, -17), Vector2(11, 12), Vector2(0, 5), Vector2(-11, 12)]), look.glow))
	_map_view.add_child(arrow)


func _ready() -> void:
	# Two sheets of glass show their part of the picture. The car's own front is +Z.
	for spot: Array in [[CarInside.CLUSTER, GAUGES], [CarInside.TABLET, TABLET]]:
		var glass := MeshInstance3D.new()
		var sheet := QuadMesh.new()
		sheet.size = spot[0][1]
		glass.mesh = sheet
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_texture = get_texture()
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		var part: Rect2 = spot[1]
		material.uv1_scale = Vector3(part.size.x / SIZE.x, part.size.y / SIZE.y, 1.0)
		material.uv1_offset = Vector3(part.position.x / SIZE.x, part.position.y / SIZE.y, 0.0)
		glass.material_override = material
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glass.visibility_range_end = 9.0
		var where: Vector3 = spot[0][0]
		glass.position = Vector3(-where.z, where.y + CarShape.TYPES[car.type].seat_lift, where.x - 0.0015)
		# A sheet looks along +Z, and the driver sits behind it at -Z, a little higher.
		glass.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -float(spot[0][2]))
		car.add_child.call_deferred(glass)
	_draw_streets.call_deferred()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if car.driver == null:
		return
	_trip += car.linear_velocity.length() * delta
	_wait -= delta
	if _wait > 0.0:
		return
	# Fifteen times a second while you look at them, and once from behind the car.
	var camera := car.get_viewport().get_camera_3d()
	var rig := camera.get_parent() as CameraRig if camera else null
	_wait = 1.0 / 15.0 if rig and rig.first_person else 1.0
	refresh()


func refresh() -> void:
	_canvas.queue_redraw()
	# The map turns around you, so that forward is always up.
	var front := car.global_basis.z
	var here := Vector2(car.global_position.x, car.global_position.z)
	var turn := Transform2D(-PI / 2.0 - atan2(front.z, front.x), _map_view.size * Vector2(0.5, 0.68))
	_land.transform = turn.scaled_local(Vector2.ONE / METERS).translated_local(-here)
	render_target_update_mode = SubViewport.UPDATE_ONCE


## Roads, lawns and paths from the city's own map data. There is none on the mountain.
func _draw_streets() -> void:
	var builder := car.get_tree().get_first_node_in_group("city_builder") as CityBuilder
	if builder == null or not builder.city.has("ground"):
		return
	if _map == null or _map_of != builder.city.ground.road.size():
		_map_of = builder.city.ground.road.size()
		var corners := PackedVector2Array()
		var colors := PackedColorArray()
		for kind: Array in [["lot", HOUSES], ["pavement", HOUSES.lightened(0.06)], ["grass", Color(0.13, 0.27, 0.17)], ["path", Color(0.25, 0.30, 0.27)], ["road", ROADS]]:
			var points: Array = builder.city.ground.get(kind[0], [])
			for i in range(0, points.size() - 1, 2):
				corners.append(Vector2(points[i], points[i + 1]))
				colors.append(kind[1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = corners
		arrays[Mesh.ARRAY_COLOR] = colors
		_map = ArrayMesh.new()
		_map.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_land.mesh = _map
	refresh()


# ---------- What is on the screens ----------

func _draw_all() -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.012, 0.014, 0.018))
	_draw_gauges(font)
	_draw_tablet(font)


func _draw_gauges(font: Font) -> void:
	var speed := absf(car.get_forward_speed()) * 2.237
	var fastest: float = ceilf(car.top_speed * 2.237 / 20.0 + 1.0) * 20.0
	var is_on := car.driver != null and car.can_run()
	_draw_dial(font, Vector2(152, 152), speed / fastest, fastest, "%d" % roundi(speed), "mph")
	_draw_dial(font, Vector2(616, 152), car.get_revs() * 0.92 + 0.08 if is_on else 0.0, 8.0, car.get_gear_name(), "x1000", 0.84)
	var middle := 384.0
	_write(font, Vector2(middle, 62), DayTime.get_clock(car), 34, Color.WHITE)
	_write(font, Vector2(middle, 100), "%.1f mi" % (_trip / 1609.0), 22, Color(0.62, 0.66, 0.72))
	# The car from behind, between two lines that move with your speed.
	var road := Rect2(middle - 70, 122, 140, 82)
	for side: float in [1.0, -1.0]:
		_canvas.draw_line(Vector2(middle + side * 22, road.position.y), Vector2(middle + side * 68, road.end.y), Color(look.glow, 0.75), 3.0, true)
	for i in 3:
		var part := fposmod(i / 3.0 + _trip * 0.08, 1.0)
		_canvas.draw_line(Vector2(middle, lerpf(road.position.y, road.end.y, part * part)), Vector2(middle, lerpf(road.position.y, road.end.y, minf(part * part + 0.10 * part + 0.02, 1.0))), Color(1, 1, 1, 0.5 * part), 4.0 * part + 1.0, true)
	# Gas on the left and water on the right.
	for bar: Array in [[Vector2(middle - 92, 238), car.fuel, "E", "F", car.fuel < 0.15], [Vector2(middle + 12, 238), 0.52, "C", "H", false]]:
		var box := Rect2(bar[0], Vector2(80, 9))
		_canvas.draw_rect(box, Color(1, 1, 1, 0.16))
		_canvas.draw_rect(Rect2(box.position, Vector2(box.size.x * float(bar[1]), 9)), Color(1.0, 0.25, 0.15) if bar[4] else Color(0.85, 0.90, 0.95))
		_write(font, box.position + Vector2(5, 32), bar[2], 20, Color(0.6, 0.64, 0.7))
		_write(font, box.position + Vector2(75, 32), bar[3], 20, Color(0.6, 0.64, 0.7))
	# Arrows for the turn signals, and a small sign for the lights.
	for side: float in [1.0, -1.0]:
		var lit := car.is_signal_lit(-int(side))
		var tip := Vector2(middle + side * 118, 44)
		_canvas.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 22, -17), tip + Vector2(-side * 22, -6), tip + Vector2(-side * 38, -6), tip + Vector2(-side * 38, 6), tip + Vector2(-side * 22, 6), tip + Vector2(-side * 22, 17)]), Color(0.2, 1.0, 0.35) if lit else Color(1, 1, 1, 0.10))


func _draw_dial(font: Font, middle: Vector2, value: float, most: float, words: String, unit: String, red_from := 2.0) -> void:
	const FROM := PI * 0.78
	const TO := PI * 2.22
	value = clampf(value, 0.0, 1.0)
	_canvas.draw_circle(middle, 138.0, Color(0.03, 0.034, 0.042))
	_canvas.draw_arc(middle, 136.0, 0.0, TAU, 72, Color(0.42, 0.45, 0.50), 3.0, true)
	_canvas.draw_arc(middle, 126.0, FROM, lerpf(FROM, TO, maxf(value, 0.004)), 64, Color(look.glow, 0.9), 9.0, true)
	if red_from < 1.0:
		_canvas.draw_arc(middle, 126.0, lerpf(FROM, TO, red_from), TO, 16, Color(1.0, 0.12, 0.08, 0.8), 9.0, true)
	var steps := int(most / 20.0) if most > 10.0 else int(most)
	for i in steps * 2 + 1:
		var way := Vector2.from_angle(lerpf(FROM, TO, i / (steps * 2.0)))
		_canvas.draw_line(middle + way * (102.0 if i % 2 == 0 else 110.0), middle + way * 117.0, Color(1, 1, 1, 0.85 if i % 2 == 0 else 0.4), 3.0, true)
		if i % 2 == 0 and (steps <= 8 or i % 4 == 0):
			_write(font, middle + way * 82.0 + Vector2(0, 8), str(roundi(most * i / (steps * 2.0))), 23, Color(0.86, 0.89, 0.93))
	var needle := Vector2.from_angle(lerpf(FROM, TO, value))
	_canvas.draw_line(middle + needle * 50.0, middle + needle * 116.0, Color(1.0, 0.22, 0.12), 6.0, true)
	_canvas.draw_circle(middle, 50.0, Color(0.055, 0.06, 0.072))
	_write(font, middle + Vector2(0, 15), words, 48, Color.WHITE)
	_write(font, middle + Vector2(0, 38), unit, 18, Color(0.6, 0.64, 0.7))


func _draw_tablet(font: Font) -> void:
	var at := TABLET.position
	_canvas.draw_rect(TABLET, LAND.darkened(0.4))
	_canvas.draw_rect(Rect2(_map_view.position, _map_view.size), LAND)
	var left := at.x + 524.0
	var middle := left + 118.0
	_write(font, Vector2(middle, at.y + 56), DayTime.get_clock(car), 46, Color.WHITE)
	# The radio: a cover, a name, and bars that dance while it plays.
	var plays := car.is_radio_on()
	_canvas.draw_rect(Rect2(left, at.y + 82, 236, 196), Color(1, 1, 1, 0.07))
	_canvas.draw_rect(Rect2(left + 14, at.y + 96, 78, 78), (look.glow as Color).darkened(0.25))
	_canvas.draw_circle(Vector2(left + 53, at.y + 135), 27, Color(0.05, 0.05, 0.06))
	_canvas.draw_circle(Vector2(left + 53, at.y + 135), 8, Color.WHITE)
	_write(font, Vector2(left + 164, at.y + 128), "RIPPLE", 26, Color.WHITE)
	_write(font, Vector2(left + 164, at.y + 158), "97.3 FM" if plays else "radio off", 21, Color(0.65, 0.70, 0.76))
	for i in 14:
		var tall := 8.0 + 58.0 * absf(sin(Time.get_ticks_msec() * 0.004 * (1.0 + i * 0.13) + i)) if plays else 5.0
		_canvas.draw_rect(Rect2(left + 15 + i * 15, at.y + 264 - tall, 10, tall), Color(look.glow, 0.95 if plays else 0.35))
	# Gas, and how far it still gets you.
	_canvas.draw_rect(Rect2(left, at.y + 292, 236, 134), Color(1, 1, 1, 0.07))
	_write(font, Vector2(middle, at.y + 330), "Gas %d%%" % roundi(car.fuel * 100.0), 30, Color(1.0, 0.4, 0.3) if car.fuel < 0.15 else Color.WHITE)
	_canvas.draw_rect(Rect2(left + 20, at.y + 346, 196, 14), Color(1, 1, 1, 0.14))
	_canvas.draw_rect(Rect2(left + 20, at.y + 346, 196 * car.fuel, 14), look.glow)
	_write(font, Vector2(middle, at.y + 400), "%.1f gallons" % (car.fuel * car.gallons), 24, Color(0.65, 0.70, 0.76))


## Writes centered around a spot on the line.
func _write(font: Font, where: Vector2, words: String, tall: int, color: Color) -> void:
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	_canvas.draw_string(font, where - Vector2(wide / 2.0, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, color)
