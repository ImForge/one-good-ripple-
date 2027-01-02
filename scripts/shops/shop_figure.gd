class_name ShopFigure
extends Interactable
## A figure in the window of a clothes shop, wearing something you can buy. So you see
## from the street how it looks on somebody, and not just a pile on a shelf.

var item := ""
var room: ShopRoom


func _ready() -> void:
	super()
	focus = Vector3(0.0, 0.6, -0.3)
	var model := CharacterModel.new()
	model.rotation.y = PI # People face -Z, and the street is at +Z.
	model.scale = Vector3.ONE * 0.98
	add_child(model)
	model.garments.make_dummy(Goods.ALL[item].outfit)
	# Just long enough to take a pose, and then it never moves again.
	model.face.queue_free()
	model._player.advance(0.5)
	model.set_process(false)
	model.garments.set_physics_process(false)


func get_prompt() -> String:
	return "Take   %s   %s" % [Goods.ALL[item].name, Goods.write_price(Goods.get_price(item))]


func can_use(player: Player) -> bool:
	return player.fighter.carried == null


func use(player: Player) -> void:
	Sounds.play("shelf", self, get_focus(), -6.0, 12.0)
	player.get_model().hands.reach_once("right_hand", get_focus())
	room.put_in_basket(item)
