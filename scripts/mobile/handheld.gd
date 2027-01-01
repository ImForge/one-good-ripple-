class_name Handheld
## Answers one question: are we on a phone or tablet?
##
## To try the phone version on a computer, start the game with "-- --phone":
##   godot --path . -- --phone
## Then the mouse plays the part of one finger.

## Tests set this to true to get the phone version on any computer.
static var pretend := false


static func is_on() -> bool:
	return pretend or is_real() or "--phone" in OS.get_cmdline_user_args()


## False when a computer only plays the part of a phone.
static func is_real() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
