class_name ShopShelf
extends Interactable
## One kind of product on a shelf. E puts one in your basket.

const PIECES := 8

var item := ""
var room: ShopRoom
var stock := 0

var _pieces: Array[Node3D] = []


## "spots" are the places for each piece, measured from the shop.
func setup(new_item: String, new_room: ShopRoom, spots: Array[Transform3D], where: Vector3) -> void:
	item = new_item
	room = new_room
	focus = where
	var mesh := ShopFittings.make_item(item).mesh
	for spot in spots:
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.transform = spot
		piece.layers = EnterableBuilding.INDOOR_LAYER
		piece.visibility_range_end = 24.0
		add_child(piece)
		_pieces.append(piece)
	stock = _pieces.size()


func get_prompt() -> String:
	return "Take   %s   %s" % [Goods.ALL[item].name, Goods.write_price(Goods.get_price(item))]


func can_use(player: Player) -> bool:
	return stock > 0 and player.fighter.carried == null


func use(player: Player) -> void:
	stock -= 1
	_pieces[stock].visible = false
	Sounds.play("shelf", self, get_focus(), -6.0, 12.0)
	player.get_model().hands.reach_once("right_hand", get_focus())
	room.put_in_basket(item)


## Puts one back, or fills the shelf again.
func put_back(count := 1) -> void:
	for i in count:
		if stock < _pieces.size():
			_pieces[stock].visible = true
			stock += 1
