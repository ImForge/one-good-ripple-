class_name Outfits
## Clothes the player can buy and change into.
##
## Every man in assets/people has the same skeleton, and his body and his head are two
## separate parts. So an outfit is simply somebody else's body under your own head.
##
##   from  whose body it is, a file in assets/people
##   bare  how much skin shows: 1 hands, 2 arms, 3 arms and legs, 0 none (gloves)
##   skin  the color of that man's hands, as amounts of light. It is swapped for yours.
##   nice  what people say when they see you in it
##
## To add one: add a line here, and a line with outfit = "..." to scripts/shops/goods.gd.

const YOUR_SKIN := Vector3(0.356, 0.153, 0.078)

const ALL := {
	"black_suit": {from = "business_male_01", bare = 1.0, skin = Vector3(0.527, 0.254, 0.162), nice = ["Sharp suit! Big meeting?", "Wow. Who's getting married?"]},
	"navy_suit": {from = "business_male_02", bare = 1.0, skin = Vector3(0.546, 0.270, 0.162), nice = ["Okay, Wall Street!", "That suit fits you perfectly."]},
	"tweed_jacket": {from = "male_adult_03", bare = 1.0, skin = Vector3(0.546, 0.254, 0.168), nice = ["You look like a professor. A cool one.", "Is that real tweed? Lovely."]},
	"denim_jacket": {from = "male_adult_12", bare = 1.0, skin = Vector3(0.140, 0.054, 0.030), nice = ["Denim on denim. Brave. I like it.", "Love the jacket!"]},
	"track_suit": {from = "male_adult_10", bare = 1.0, skin = Vector3(0.687, 0.309, 0.127), nice = ["Going for a run?", "Red is your color."]},
	"plaid_shirt": {from = "delivery_male_01", bare = 1.0, skin = Vector3(0.584, 0.246, 0.150), nice = ["Chopping wood later?", "Nice plaid!"]},
	"brown_hoodie": {from = "male_adult_20", bare = 2.0, skin = Vector3(0.558, 0.242, 0.165), nice = ["That hoodie looks so comfy."]},
	"argyle_cardigan": {from = "male_adult_13", bare = 1.0, skin = Vector3(0.485, 0.216, 0.144), nice = ["My grandpa has that cardigan. He's the coolest guy I know."]},
	"field_vest": {from = "male_adult_05", bare = 1.0, skin = Vector3(0.644, 0.296, 0.171), nice = ["How many pockets does that thing have?"]},
	"skull_tee": {from = "male_adult_09", bare = 2.0, skin = Vector3(0.610, 0.314, 0.198), nice = ["Cool shirt! What band is that?"]},
	"polo_shorts": {from = "male_adult_01", bare = 3.0, skin = Vector3(0.521, 0.246, 0.184), nice = ["Ready for the beach!", "Shorts! Somebody's optimistic."]},
	"basketball_kit": {from = "sports_male_04", bare = 3.0, skin = Vector3(0.617, 0.296, 0.212), nice = ["You play? The court always needs one more."]},
	"rain_work_suit": {from = "gardener_male_01", bare = 0.0, skin = Vector3(0.5, 0.25, 0.16), nice = ["Yellow boots! Now that's practical.", "Nothing gets through those boots, huh?"]},
}


static func get_scene(outfit: String) -> PackedScene:
	return load(CharacterModel.FOLDER + ALL[outfit].from + ".glb")
