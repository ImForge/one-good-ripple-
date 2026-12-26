class_name Wallet
extends RefCounted
## Your money and everything in your pockets.

## "change" is how much money came in. It is negative when you pay.
signal changed(change: float)

## What people have in their pocket when the game starts.
var cash := 60.0
## item: how many.
var items := {}


func earn(amount: float) -> void:
	cash += amount
	changed.emit(amount)


## Returns false, and takes nothing, when there is not enough.
func pay(amount: float) -> bool:
	if amount > cash + 0.001:
		return false
	cash = maxf(cash - amount, 0.0)
	changed.emit(-amount)
	return true


func add(item: String, count := 1) -> void:
	items[item] = items.get(item, 0) + count
	changed.emit(0.0)


func take(item: String) -> bool:
	if items.get(item, 0) < 1:
		return false
	items[item] -= 1
	if items[item] == 0:
		items.erase(item)
	changed.emit(0.0)
	return true


func has(item: String) -> bool:
	return items.get(item, 0) > 0


## Everything that makes a good present.
func get_gifts() -> Array[String]:
	var gifts: Array[String] = []
	gifts.assign(items.keys().filter(func(item: String) -> bool: return Goods.ALL[item].get("gift", 0) > 0))
	return gifts
