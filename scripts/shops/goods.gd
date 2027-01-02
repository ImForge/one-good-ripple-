class_name Goods
## Everything money can buy, and everything you can find and sell.
##
## look: how it is drawn, see shop_fittings.gd. What it does when you use it:
##   heal    gives back this much health
##   energy  run faster for this many seconds
##   wear    you put it on
##   gift    you can give it to someone you talk to, and it means this much to them
##   gas     fills this part of a tank
##   smoke   you can light it, see smoking.gd. "pack" is what is in it and how many.
##   dust    a pinch of it makes you light for this many seconds, see moon_dust.gd
##   prizes  scratch it: [chance, dollars], see pockets.gd

const ALL := {
	# Food and drinks
	"coffee": {name = "Coffee", price = 3.5, look = "cup", color = Color(0.93, 0.91, 0.86), heal = 5, energy = 60, gift = 1},
	"cocoa": {name = "Hot cocoa", price = 4.0, look = "cup", color = Color(0.55, 0.22, 0.20), heal = 12, energy = 20, gift = 1},
	"tea": {name = "Mint tea", price = 3.0, look = "cup", color = Color(0.55, 0.72, 0.50), heal = 10, energy = 25, gift = 1},
	"water": {name = "Water", price = 1.5, look = "bottle", color = Color(0.55, 0.75, 0.88), heal = 8, energy = 15, gift = 1},
	"soda": {name = "Orange soda", price = 2.0, look = "can", color = Color(0.95, 0.50, 0.10), heal = 4, energy = 30},
	"juice": {name = "Apple juice", price = 2.5, look = "bottle", color = Color(0.86, 0.66, 0.22), heal = 12, energy = 20},
	"apple": {name = "Apple", price = 1.0, look = "fruit", color = Color(0.75, 0.13, 0.12), heal = 10, gift = 1},
	"orange": {name = "Orange", price = 1.0, look = "fruit", color = Color(0.96, 0.55, 0.12), heal = 10},
	"sandwich": {name = "Turkey sandwich", price = 8.5, look = "pack", color = Color(0.84, 0.70, 0.48), heal = 45, gift = 2},
	"bagel": {name = "Bagel with cream cheese", price = 4.0, look = "ring", color = Color(0.80, 0.58, 0.32), heal = 25, gift = 1},
	"donut": {name = "Pink donut", price = 2.5, look = "ring", color = Color(0.94, 0.55, 0.66), heal = 14, energy = 25, gift = 1},
	"muffin": {name = "Blueberry muffin", price = 3.5, look = "muffin", color = Color(0.55, 0.40, 0.45), heal = 18, gift = 1},
	"slice": {name = "Slice of pizza", price = 3.5, look = "slice", color = Color(0.93, 0.70, 0.28), heal = 30, gift = 1},
	"whole_pizza": {name = "Whole pizza", price = 19.0, look = "flat_box", color = Color(0.90, 0.86, 0.78), heal = 80, gift = 3},
	"hotdog": {name = "Hot dog", price = 4.0, look = "bar", color = Color(0.72, 0.40, 0.18), heal = 28, gift = 1},
	"pretzel": {name = "Soft pretzel", price = 3.0, look = "ring", color = Color(0.55, 0.32, 0.12), heal = 20, gift = 1},
	"falafel": {name = "Falafel wrap", price = 7.0, look = "pack", color = Color(0.66, 0.56, 0.30), heal = 42, gift = 2},
	"chips": {name = "Potato chips", price = 2.0, look = "pack", color = Color(0.90, 0.75, 0.15), heal = 8},
	"chocolate": {name = "Chocolate bar", price = 2.0, look = "bar", color = Color(0.36, 0.18, 0.12), heal = 8, energy = 30, gift = 1},
	"dog_treats": {name = "Dog treats", price = 5.0, look = "pack", color = Color(0.45, 0.62, 0.30), gift = 1},
	# Gifts and things to read
	"rose": {name = "Rose", price = 4.0, look = "flower", color = Color(0.80, 0.07, 0.14), gift = 3},
	"tulips": {name = "Bunch of tulips", price = 11.0, look = "bouquet", color = Color(0.96, 0.62, 0.20), gift = 4},
	"bouquet": {name = "Big bouquet", price = 24.0, look = "bouquet", color = Color(0.88, 0.40, 0.62), gift = 6},
	"succulent": {name = "Little succulent", price = 7.0, look = "plant", color = Color(0.36, 0.56, 0.38), gift = 3},
	"newspaper": {name = "Newspaper", price = 2.0, look = "bar", color = Color(0.85, 0.84, 0.80), gift = 1},
	"novel": {name = "Mystery novel", price = 14.0, look = "book", color = Color(0.20, 0.28, 0.45), gift = 3},
	"poems": {name = "Book of poems", price = 11.0, look = "book", color = Color(0.62, 0.24, 0.22), gift = 3},
	"cookbook": {name = "Cookbook", price = 22.0, look = "book", color = Color(0.90, 0.72, 0.30), gift = 3},
	"comic": {name = "Comic book", price = 5.0, look = "book", color = Color(0.92, 0.32, 0.20), gift = 2},
	"portrait": {name = "Portrait of you", price = 15.0, look = "record", color = Color(0.86, 0.66, 0.50), gift = 4},
	# To wear
	"sunglasses": {name = "Sunglasses", price = 18.0, look = "glasses", color = Color(0.05, 0.05, 0.06), wear = "sunglasses"},
	"headphones": {name = "Headphones", price = 59.0, look = "small_box", color = Color(0.16, 0.17, 0.20), wear = "headphones"},
	"backpack": {name = "Backpack", price = 45.0, look = "bag", color = Color(0.62, 0.24, 0.14), wear = "backpack"},
	"scarf": {name = "Wool scarf", price = 16.0, look = "cloth", color = Color(0.72, 0.18, 0.20), wear = "scarf", gift = 3},
	"tshirt": {name = "I love NY shirt", price = 12.0, look = "cloth", color = Color(0.93, 0.93, 0.92), gift = 2},
	"beanie": {name = "Beanie", price = 14.0, look = "cloth", color = Color(0.20, 0.36, 0.42), gift = 2},
	"black_suit": {name = "Black suit", price = 140.0, look = "cloth", color = Color(0.07, 0.07, 0.08), outfit = "black_suit"},
	"navy_suit": {name = "Navy suit", price = 120.0, look = "cloth", color = Color(0.12, 0.13, 0.24), outfit = "navy_suit"},
	"tweed_jacket": {name = "Tweed jacket", price = 75.0, look = "cloth", color = Color(0.36, 0.32, 0.27), outfit = "tweed_jacket"},
	"denim_jacket": {name = "Denim jacket and jeans", price = 55.0, look = "cloth", color = Color(0.20, 0.30, 0.44), outfit = "denim_jacket"},
	"track_suit": {name = "Red track suit", price = 42.0, look = "cloth", color = Color(0.52, 0.11, 0.11), outfit = "track_suit"},
	"plaid_shirt": {name = "Plaid shirt and boots", price = 38.0, look = "cloth", color = Color(0.66, 0.12, 0.13), outfit = "plaid_shirt"},
	"brown_hoodie": {name = "Brown hoodie", price = 32.0, look = "cloth", color = Color(0.27, 0.16, 0.13), outfit = "brown_hoodie"},
	"argyle_cardigan": {name = "Argyle cardigan", price = 36.0, look = "cloth", color = Color(0.44, 0.44, 0.47), outfit = "argyle_cardigan"},
	"field_vest": {name = "Vest with pockets", price = 48.0, look = "cloth", color = Color(0.80, 0.66, 0.46), outfit = "field_vest"},
	"skull_tee": {name = "Skull T-shirt", price = 18.0, look = "cloth", color = Color(0.15, 0.15, 0.19), outfit = "skull_tee"},
	"polo_shorts": {name = "Polo shirt and shorts", price = 24.0, look = "cloth", color = Color(0.86, 0.80, 0.72), outfit = "polo_shorts"},
	"basketball_kit": {name = "Basketball kit", price = 28.0, look = "cloth", color = Color(0.12, 0.25, 0.52), outfit = "basketball_kit"},
	"rain_work_suit": {name = "Work suit and rubber boots", price = 34.0, look = "cloth", color = Color(0.30, 0.20, 0.14), outfit = "rain_work_suit"},
	"suitcase": {name = "Suitcase", price = 30.0, look = "suitcase", color = Color(0.34, 0.19, 0.10)},
	"wet_wipes": {name = "Wet wipes", price = 3.0, look = "small_box", color = Color(0.45, 0.72, 0.80)},
	# Useful
	"gas_can": {name = "Gas can", price = 16.0, look = "gas_can", color = Color(0.78, 0.10, 0.08), gas = 0.3},
	"umbrella": {name = "Umbrella", price = 12.0, look = "umbrella", color = Color(0.10, 0.16, 0.30), wear = "umbrella"},
	"first_aid": {name = "First aid kit", price = 15.0, look = "small_box", color = Color(0.92, 0.92, 0.90), heal = 100},
	"motor_oil": {name = "Motor oil", price = 9.0, look = "bottle", color = Color(0.12, 0.13, 0.16)},
	"phone_charger": {name = "Phone charger", price = 13.0, look = "small_box", color = Color(0.90, 0.91, 0.93)},
	"camera": {name = "Used camera", price = 85.0, look = "small_box", color = Color(0.12, 0.12, 0.13)},
	"record": {name = "Jazz record", price = 20.0, look = "record", color = Color(0.18, 0.36, 0.44), gift = 3},
	# Found on the street, worth more to someone else
	"cans": {name = "Bag of empty cans", price = 4.0, look = "bag", color = Color(0.70, 0.74, 0.78)},
	"old_coin": {name = "Old silver coin", price = 28.0, look = "coin", color = Color(0.75, 0.75, 0.78)},
	"brass_key": {name = "Brass key", price = 12.0, look = "coin", color = Color(0.80, 0.62, 0.25)},
	"toy_car": {name = "Old toy car", price = 18.0, look = "small_box", color = Color(0.20, 0.42, 0.72), gift = 2},
	"pocket_watch": {name = "Pocket watch", price = 60.0, look = "coin", color = Color(0.86, 0.68, 0.30), gift = 4},
	# From behind the counter. Moon powder is made up: it glitters, and you jump like an astronaut.
	"cigarettes": {name = "Pack of cigarettes", price = 12.0, look = "cigarettes", color = Color(0.72, 0.10, 0.10), pack = ["cigarette", 10]},
	"cigarette": {name = "Cigarette", price = 1.0, look = "cigarette", color = Color(0.95, 0.95, 0.93), smoke = 1.0},
	"cigar": {name = "Cigar", price = 9.0, look = "cigar", color = Color(0.36, 0.20, 0.11), smoke = 1.6},
	"lighter": {name = "Lighter", price = 2.5, look = "lighter", color = Color(0.10, 0.42, 0.72)},
	"gum": {name = "Mint gum", price = 1.5, look = "bar", color = Color(0.30, 0.72, 0.62), heal = 2, energy = 10, gift = 1},
	"energy_drink": {name = "Energy drink", price = 4.0, look = "can", color = Color(0.22, 0.75, 0.30), heal = 2, energy = 90},
	"scratch_card": {name = "Scratch card", price = 3.0, look = "card", color = Color(0.90, 0.62, 0.12), prizes = [[0.01, 100.0], [0.03, 20.0], [0.08, 5.0], [0.18, 3.0]]},
	"moon_powder": {name = "Moon powder", price = 9.0, look = "jar", color = Color(0.45, 0.62, 1.0), dust = 45.0, gift = 2},
}

## sells: what is on the shelves. buys: what else they take, for part of its price.
const SHOPS := {
	"deli": {name = "DELI & GROCERY", trim = Color(0.10, 0.30, 0.18), sells = ["sandwich", "bagel", "coffee", "water", "soda", "juice", "apple", "orange", "chips", "chocolate", "newspaper", "cigarettes", "lighter", "dog_treats", "wet_wipes"], buys = ["cans"], keeper = ["male_adult_08", "male_adult_13"]},
	"coffee": {name = "COFFEE", trim = Color(0.24, 0.15, 0.10), sells = ["coffee", "cocoa", "tea", "muffin", "donut", "bagel", "water"], buys = [], keeper = ["female_adult_14", "male_adult_10"]},
	"pizza": {name = "PIZZA", trim = Color(0.60, 0.10, 0.08), sells = ["slice", "whole_pizza", "soda", "water", "juice"], buys = [], keeper = ["male_adult_06", "female_adult_03"]},
	"flowers": {name = "FLOWERS", trim = Color(0.34, 0.44, 0.30), sells = ["rose", "tulips", "bouquet", "succulent"], buys = [], keeper = ["female_adult_09", "gardener_male_01"]},
	"books": {name = "BOOKS", trim = Color(0.13, 0.20, 0.34), sells = ["novel", "poems", "cookbook", "comic", "newspaper", "record"], buys = ["novel", "poems", "cookbook", "comic", "record"], keeper = ["business_female_02", "male_adult_05"]},
	"clothes": {name = "CLOTHES", trim = Color(0.10, 0.10, 0.11), sells = ["black_suit", "navy_suit", "tweed_jacket", "denim_jacket", "track_suit", "plaid_shirt", "brown_hoodie", "argyle_cardigan", "field_vest", "skull_tee", "polo_shorts", "basketball_kit", "rain_work_suit", "suitcase", "scarf", "beanie", "tshirt", "sunglasses", "backpack", "umbrella", "headphones"], buys = [], keeper = ["female_adult_01", "female_adult_07"]},
	"hardware": {name = "HARDWARE", trim = Color(0.55, 0.36, 0.06), sells = ["gas_can", "umbrella", "first_aid", "motor_oil", "phone_charger", "water", "wet_wipes"], buys = ["brass_key", "cans"], keeper = ["male_adult_03", "male_adult_14"]},
	"thrift": {name = "THRIFT & PAWN", trim = Color(0.34, 0.16, 0.36), sells = ["camera", "record", "backpack", "sunglasses", "novel", "toy_car", "scarf"], buys = ["*"], keeper = ["male_adult_12", "female_adult_12"]},
	"smokes": {name = "SMOKES & MORE", trim = Color(0.12, 0.24, 0.30), sells = ["cigarettes", "lighter", "cigar", "moon_powder", "scratch_card", "energy_drink", "gum", "soda", "water", "chips", "newspaper"], buys = [], keeper = ["male_adult_09", "female_adult_08"]},
	"gas": {name = "MINI MART", trim = Color(0.08, 0.26, 0.44), sells = ["gas_can", "motor_oil", "water", "soda", "coffee", "chips", "chocolate", "sandwich", "cigarettes", "lighter", "energy_drink", "first_aid", "umbrella"], buys = ["cans"], keeper = ["male_adult_20", "male_adult_01"]},
}
## The short word on the sign over the sidewalk.
const SIGNS := {
	"deli": "DELI", "coffee": "COFFEE", "pizza": "PIZZA", "flowers": "FLOWERS", "books": "BOOKS", "clothes": "CLOTHES",
	"hardware": "TOOLS", "thrift": "PAWN", "smokes": "SMOKES", "gas": "MINI MART",
}
## Shops give you this much of what a thing costs.
const RESALE := 0.6


static func get_price(item: String) -> float:
	return ALL[item].price


## What this shop pays for something of yours, or 0 when it doesn't want it.
static func get_offer(shop: String, item: String) -> float:
	var buys: Array = SHOPS[shop].buys
	return snappedf(ALL[item].price * RESALE, 0.25) if item in buys or "*" in buys else 0.0


static func write_price(price: float) -> String:
	return "$%.2f" % price
