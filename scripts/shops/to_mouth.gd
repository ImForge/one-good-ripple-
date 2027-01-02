class_name ToMouth
extends Node
## Brings the player's right hand to the mouth and back, with something in it: a
## sandwich, a can, a cigarette. Only the arm moves, so it also works while you walk.

const UP := 0.45               ## Seconds on the way up, and again on the way down.
## Where the wrist goes, measured from the head: +X is up, +Y the face and +Z the left ear.
const WRIST := Vector3(-0.06, 0.20, -0.10)
## The lips. The wrist moves until the thing in the hand touches them.
const LIPS := Vector3(0.036, 0.126, 0.0)
const FAR := 0.12              ## Meters the wrist may move for that.
## The elbow points down and out.
const ELBOW := Vector3(-0.6, -1.0, 0.0)

var _model: CharacterModel
var _anchor: Node3D
var _length := 0.0
var _time := INF
var _again := 0
var _thing: Node3D
var _tip: Node3D               ## This goes between the lips.
var _shift := Vector3.ZERO


func setup(model: CharacterModel) -> void:
	_model = model


## "seconds" is how long the hand stays up, and "times" how often it goes there.
func raise(seconds: float, tip: Node3D, times := 1) -> void:
	_tip = tip
	if _anchor == null:
		_anchor = _model.give(Node3D.new(), "Bip01 Head")
	_length = seconds + UP * 2.0
	_time = 0.0
	_again = times - 1


## True from the moment the hand starts to go up until it is back down.
func is_up() -> bool:
	return _time < _length or _again > 0


## From 0 (hanging down) to 1 (at the mouth).
func get_height() -> float:
	return smoothstep(0.0, UP, minf(_time, _length - _time)) if _time < _length else 0.0


## Eats or drinks something you can see.
func consume(item: String, times: int) -> void:
	_drop()
	if ShopFittings.get_width(item) < 0.25: # Nobody eats a whole pizza out of one hand.
		_thing = _model.give(put_in_hand(ShopFittings.make_item(item), item))
	raise(0.55, _thing, times)


## Products are drawn standing up. In a hand, up is the way of the thumb.
static func put_in_hand(thing: Node3D, item: String) -> Node3D:
	var half: float = {"bottle": 0.09, "pack": 0.08, "can": 0.06, "cup": 0.055}.get(Goods.ALL[item].look, 0.03)
	var small := 0.75 if Goods.ALL[item].look == "pack" else 1.0
	thing.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled(Vector3.ONE * small), Vector3(0.085, 0.045, -half))
	return thing


func stop() -> void:
	_time = INF
	_again = 0
	_drop()
	_model.hands.let_go("right_hand")


func _process(delta: float) -> void:
	if _time == INF:
		return
	_time += delta
	if _time >= _length:
		if _again > 0:
			_again -= 1
			_time = 0.0
		else:
			stop()
			return
	if is_instance_valid(_tip) and get_height() > 0.6:
		var miss := LIPS - _anchor.global_transform.affine_inverse() * _tip.global_position
		_shift = (_shift + miss * (1.0 - exp(-9.0 * delta))).limit_length(FAR)
	_model.hands.hold("right_hand", _anchor, WRIST + _shift, get_height(), ELBOW)


func _drop() -> void:
	if is_instance_valid(_thing):
		_thing.get_parent().queue_free()
	_thing = null
