class_name Gauges
extends Control
## Your money and health at the bottom left, and the speed and the gas at the bottom
## right while you drive.

const GOLD := Color(1.0, 0.88, 0.62)
const SHADOW := Color(0, 0, 0, 0.45)

var player: Player

var _shown_cash := 0.0
var _change := 0.0
var _change_left := 0.0
var _health_left := 0.0
var _last := []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func watch(new_player: Player) -> void:
	player = new_player
	_shown_cash = player.wallet.cash
	player.wallet.changed.connect(func(change: float) -> void:
		if change != 0.0:
			_change = change
			_change_left = 2.5)
	player.fighter.health_changed.connect(func(_health: float) -> void: _health_left = 5.0)


func _process(delta: float) -> void:
	if player == null:
		return
	_change_left -= delta
	_health_left -= delta
	_shown_cash = move_toward(_shown_cash, player.wallet.cash, maxf(absf(player.wallet.cash - _shown_cash) * 6.0, 4.0) * delta)
	# Only draws again when a number changed.
	var vehicle := player.vehicle
	var now := [roundi(_shown_cash * 100.0), roundi(player.fighter.health), _health_left > 0.0, maxf(snappedf(_change_left, 0.05), 0.0), size,
		roundi(absf(vehicle.get_forward_speed()) * 2.237) if vehicle else -1, roundi(vehicle.fuel * 200.0) if vehicle else -1]
	if now != _last:
		_last = now
		queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var font := get_theme_default_font()
	var corner := Vector2(26.0, size.y - 30.0)
	_write(font, corner, "$%.2f" % _shown_cash, 28, GOLD)
	if _change_left > 0.0:
		var color := Color(0.55, 0.95, 0.55) if _change > 0.0 else Color(1.0, 0.55, 0.45)
		color.a = clampf(_change_left, 0.0, 1.0)
		_write(font, corner + Vector2(0, -34.0), "%s$%.2f" % ["+" if _change > 0.0 else "-", absf(_change)], 20, color)
	var health := player.fighter.health / Fighter.FULL
	if health < 0.995 or _health_left > 0.0:
		var bar := Rect2(corner + Vector2(150.0, -16.0), Vector2(170.0, 12.0))
		draw_rect(bar.grow(3.0), SHADOW)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * health, bar.size.y)), Color(0.90, 0.25, 0.22).lerp(Color(0.45, 0.85, 0.45), health))
	if player.vehicle and player.vehicle.is_driven():
		_draw_dash(font, player.vehicle)


func _draw_dash(font: Font, vehicle: Vehicle) -> void:
	var middle := Vector2(size.x - 130.0, size.y - 112.0)
	var speed := absf(vehicle.get_forward_speed()) * 2.237
	# The dial goes up to what this one can do.
	var most := maxf(80.0, ceilf(float(vehicle.get("top_speed")) * 2.237 / 20.0) * 20.0) if vehicle is Car else 80.0
	const FROM := PI * 0.75
	const TO := PI * 2.25
	draw_circle(middle, 88.0, Color(0, 0, 0, 0.38))
	draw_arc(middle, 76.0, FROM, TO, 48, Color(1, 1, 1, 0.18), 7.0, true)
	draw_arc(middle, 76.0, FROM, lerpf(FROM, TO, clampf(speed / most, 0.002, 1.0)), 48, GOLD, 7.0, true)
	for i in 9:
		var way := Vector2.from_angle(lerpf(FROM, TO, i / 8.0))
		draw_line(middle + way * 62.0, middle + way * 69.0, Color(1, 1, 1, 0.6), 2.0, true)
	_center(font, middle + Vector2(0, 14.0), str(roundi(speed)), 40, Color.WHITE)
	_center(font, middle + Vector2(0, 34.0), "mph", 14, Color(1, 1, 1, 0.65))
	if vehicle.has_tank:
		var bar := Rect2(middle + Vector2(-34.0, 58.0), Vector2(68.0, 8.0))
		var is_low := vehicle.fuel < 0.15
		draw_rect(bar.grow(2.0), SHADOW)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * vehicle.fuel, bar.size.y)), Color(1.0, 0.35, 0.25) if is_low else Color(0.75, 0.90, 1.0))
		_center(font, middle + Vector2(0, 84.0), "LOW GAS" if is_low else "Gas %.1f gal" % (vehicle.fuel * vehicle.gallons), 14, Color(1.0, 0.5, 0.4) if is_low else Color(1, 1, 1, 0.75))


func _write(font: Font, where: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(font, where + Vector2(2, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, color.a * 0.7))
	draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _center(font: Font, where: Vector2, text: String, font_size: int, color: Color) -> void:
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_write(font, where - Vector2(wide / 2.0, 0.0), text, font_size, color)
