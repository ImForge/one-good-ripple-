class_name GasPump
extends Interactable
## Park next to it, get out, and fill up. It counts the gallons and your dollars.

const FLOW := 0.62             ## Gallons per second. Real ones are slower.
const REACH := 4.8

var gallons := 0.0
var paid := 0.0

var _vehicle: Vehicle
var _player: Player
var _display: Array[Label3D] = []
var _hose: MeshInstance3D
var _hum: AudioStreamPlayer3D
var _last_filled := ""


func _ready() -> void:
	super()
	focus = Vector3(0, 1.1, 0)
	var kit := MeshKit.new()
	kit.collide = true
	kit.block("painted_metal", Vector3.ZERO, Vector3(0.62, 1.75, 0.46), Color(0.94, 0.95, 0.96))
	kit.collide = false
	kit.box("painted_metal", Vector3(0, 0.55, 0), Vector3(0.63, 0.62, 0.47), GasStation.BLUE)
	kit.box("painted_metal", Vector3(0, 1.80, 0), Vector3(0.66, 0.14, 0.50), GasStation.BLUE)
	for side: float in [-1.0, 1.0]:
		kit.box("plain", Vector3(0, 1.38, side * 0.232), Vector3(0.46, 0.28, 0.01), Color(0.05, 0.06, 0.06))
		kit.box("plain", Vector3(-0.12, 1.10, side * 0.232), Vector3(0.14, 0.12, 0.012), Color(0.2, 0.2, 0.22))
		for i in 3:
			kit.box("plain", Vector3(0.05 + i * 0.075, 1.10, side * 0.234), Vector3(0.06, 0.10, 0.012), [Color(0.85, 0.75, 0.1), Color(0.75, 0.1, 0.1), Color(0.1, 0.5, 0.25)][i])
		# The nozzle in its holder.
		kit.box("car_dark", Vector3(0.335, 1.02, side * 0.10), Vector3(0.05, 0.22, 0.09))
		kit.bar("car_chrome", Vector3(0.37, 1.05, side * 0.10), Vector3(0.37, 0.88, side * 0.10), 0.014, 0.012, 8)
		var label := Label3D.new()
		label.font_size = 48
		label.outline_size = 0
		label.pixel_size = 0.0017
		label.shaded = false
		label.modulate = Color(0.45, 1.0, 0.60)
		label.double_sided = false
		label.position = Vector3(0, 1.38, side * 0.24)
		label.rotation.y = 0.0 if side > 0.0 else PI
		label.visibility_range_end = 14.0
		add_child(label)
		_display.append(label)
	add_child(kit.make_node("Look"))
	add_child(kit.make_body("Body"))
	_hose = MeshInstance3D.new()
	add_child(_hose)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sounds.get_loop("fuel")
	_hum.bus = &"Effects"
	_hum.volume_db = -14.0
	_hum.unit_size = 3.0
	_hum.max_distance = 22.0
	_hum.position.y = 1.0
	add_child(_hum)
	_show()


func is_filling() -> bool:
	return _vehicle != null


## The vehicle closest to this pump that has a tank.
func find_vehicle() -> Vehicle:
	var best: Vehicle = null
	var best_distance := REACH
	for vehicle: Vehicle in get_tree().get_nodes_in_group(Vehicle.GROUP):
		var distance := vehicle.global_position.distance_to(global_position)
		if vehicle.has_tank and vehicle.driver == null and distance < best_distance:
			best = vehicle
			best_distance = distance
	return best


func get_prompt() -> String:
	if is_filling():
		return "Stop filling up"
	var vehicle := find_vehicle()
	if vehicle == null:
		return "Park next to the pump first"
	if vehicle.fuel > 0.985:
		return "The tank is full"
	return "Fill up the %s   (about %s)" % [vehicle.label, Goods.write_price((1.0 - vehicle.fuel) * vehicle.gallons * GasStation.PRICE)]


func can_use(player: Player) -> bool:
	return player.fighter.carried == null


func use(player: Player) -> void:
	if is_filling():
		stop()
		return
	var vehicle := find_vehicle()
	if vehicle == null or vehicle.fuel > 0.985:
		return
	if player.wallet.cash < 0.05:
		Hud.find(self).announce("You have no money for gas. Shops sometimes need help with a delivery.")
		return
	_vehicle = vehicle
	_player = player
	gallons = 0.0
	paid = 0.0
	Sounds.play("click", self, get_focus(), 0.0, 12.0, 0.7)
	_hum.play()
	_draw_hose()


func stop() -> void:
	_vehicle = null
	_hum.stop()
	_hose.mesh = null
	Sounds.play("click", self, get_focus(), 2.0, 12.0, 0.6)
	if paid > 0.0:
		Sounds.play("cash", self, get_focus(), -9.0, 15.0)
		Hud.find(self).announce("%.1f gallons for %s." % [gallons, Goods.write_price(paid)])


func _physics_process(delta: float) -> void:
	if not is_filling():
		return
	if not is_instance_valid(_vehicle) or _vehicle.driver or _vehicle.global_position.distance_to(global_position) > REACH + 1.0:
		stop()
		return
	var amount := minf(FLOW * delta, (1.0 - _vehicle.fuel) * _vehicle.gallons)
	amount = minf(amount, _player.wallet.cash / GasStation.PRICE)
	if amount <= 0.0005 * FLOW:
		_show()
		stop()
		return
	_player.wallet.cash -= amount * GasStation.PRICE
	_vehicle.fuel += amount / _vehicle.gallons
	gallons += amount
	paid += amount * GasStation.PRICE
	_show()


func _show() -> void:
	var text := "%s\n%.2f gal" % [Goods.write_price(paid), gallons]
	if text != _last_filled:
		_last_filled = text
		for label in _display:
			label.text = text


## A hose that hangs from the pump to the car, in a curve.
func _draw_hose() -> void:
	var kit := MeshKit.new()
	var to_local_space := global_transform.affine_inverse()
	var side := signf((to_local_space * _vehicle.global_position).z)
	var from := Vector3(0.30, 1.55, side * 0.20)
	# The fuel cap is at the back, on whichever side is closer.
	var best := Vector3.INF
	for x: float in [-0.93, 0.93]:
		var cap := to_local_space * (_vehicle.global_transform * Vector3(x if _vehicle is Car else 0.0, 0.92, -1.6 if _vehicle is Car else 0.0))
		if cap.length() < best.length():
			best = cap
	var last := from
	for i in range(1, 15):
		var part := i / 14.0
		var next := from.lerp(best, part) + Vector3.DOWN * sin(part * PI) * 0.75
		kit.bar("car_dark", last, next, 0.019, 0.019, 7, Color.WHITE, false)
		last = next
	kit.bar("car_chrome", last, last + (last - from).normalized() * 0.10, 0.016, 0.014, 8)
	_hose.mesh = kit.make_mesh()
