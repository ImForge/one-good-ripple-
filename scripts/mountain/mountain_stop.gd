class_name MountainStop
extends Node3D
## A signpost in the park. E takes you to Ripple Pass.


func _ready() -> void:
	MountainLook.prepare(["timber", "bare_iron"])
	make_sign(self, "RIPPLE PASS", "snow road, old bridge, steam train")
	var player := get_parent().get_node("Player") as Player
	add_child(UseSpot.make("Go to Ripple Pass", func(who: Player) -> void: Trip.go(who, Trip.PASS), 1.2))
	_welcome.call_deferred(player)


func _welcome(player: Player) -> void:
	if Trip.arrive(player, Trip.CITY):
		player.global_position = global_transform * Vector3(0.0, 0.1, 1.5)
		player.reset_physics_interpolation()


## A wooden post with two boards that point the way.
static func make_sign(parent: Node3D, name_of_place: String, small: String) -> void:
	var kit := MeshKit.new()
	var bolts := Bolts.new()
	var wood := Color(0.44, 0.37, 0.30)
	kit.collide = true
	kit.block("timber", Vector3.ZERO, Vector3(0.14, 2.5, 0.14), wood.darkened(0.2))
	kit.collide = false
	kit.box("timber", Vector3(0.1, 2.15, 0.09), Vector3(1.7, 0.34, 0.05), wood)
	kit.box("timber", Vector3(0.96, 2.15, 0.09), Vector3(0.24, 0.24, 0.05), wood, Basis(Vector3.BACK, PI / 4.0))
	kit.box("timber", Vector3(0.1, 1.80, 0.09), Vector3(1.7, 0.20, 0.05), wood.lightened(0.08))
	for y: float in [1.80, 2.06, 2.24]:
		bolts.add(Vector3(0.0, y, 0.115), Vector3.BACK, 0.016)
	parent.add_child(kit.make_node("Sign"))
	parent.add_child(kit.make_body("SignSolid"))
	parent.add_child(bolts.make_node("bare_iron", 30.0))
	for line: Array in [[name_of_place, 2.15, 46], [small, 1.80, 20]]:
		var text := Label3D.new()
		text.text = line[0]
		text.font_size = line[2]
		text.pixel_size = 0.0045
		text.outline_size = 0
		text.modulate = Color(0.95, 0.92, 0.84)
		text.position = Vector3(0.1, line[1], 0.118)
		text.visibility_range_end = 45.0
		text.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		parent.add_child(text)
