class_name Looks
## The different people you can meet, and whose voice each of them has.
##
## The files are made by tools/people/build_people.mjs. "elder" people walk slowly.

const ALL: Array[Dictionary] = [
	{file = "female_adult_01", voice = "jessica"},
	{file = "female_adult_03", voice = "jessica"},
	{file = "female_adult_05", voice = "emma"},
	{file = "female_adult_06", voice = "emma"},
	{file = "female_adult_07", voice = "emma"},
	{file = "female_adult_08", voice = "jessica"},
	{file = "female_adult_09", voice = "elise", elder = true},
	{file = "female_adult_12", voice = "jessica"},
	{file = "female_adult_14", voice = "emma"},
	{file = "female_adult_17", voice = "jessica"},
	{file = "business_female_01", voice = "emma"},
	{file = "business_female_02", voice = "elise", elder = true},
	{file = "male_adult_01", voice = "will"},
	{file = "male_adult_03", voice = "grampa", elder = true},
	{file = "male_adult_04", voice = "will"},
	{file = "male_adult_05", voice = "grampa", elder = true},
	{file = "male_adult_06", voice = "chris"},
	{file = "male_adult_08", voice = "chris"},
	{file = "male_adult_09", voice = "will"},
	{file = "male_adult_10", voice = "will"},
	{file = "male_adult_12", voice = "chris"},
	{file = "male_adult_13", voice = "eric"},
	{file = "male_adult_14", voice = "eric"},
	{file = "male_adult_18", voice = "will"},
	{file = "male_adult_20", voice = "will"},
	{file = "business_male_05", voice = "eric"},
	{file = "delivery_male_01", voice = "chris"},
	{file = "gardener_male_01", voice = "grampa", elder = true},
	{file = "medical_male_01", voice = "eric"},
]

## People with a part to play in scripts/life. They never walk by at random.
const CAST: Array[Dictionary] = [
	{file = "female_party_01", voice = "emma"},
	{file = "female_party_02", voice = "jessica"},
	{file = "business_male_01", voice = "eric"},
	{file = "business_male_02", voice = "chris"},
	{file = "business_male_03", voice = "eric"},
	{file = "sports_female_02", voice = "emma"},
	{file = "sports_male_02", voice = "will"},
	{file = "sports_male_03", voice = "will"},
	{file = "sports_male_04", voice = "chris"},
	{file = "pilot_male_01", voice = "chris"},
	{file = "chef_female_01", voice = "elise"},
]


## The look with this file name.
static func find(file: String) -> Dictionary:
	for look: Dictionary in ALL + CAST:
		if look.file == file:
			return look
	push_error("There is no person called " + file)
	return ALL[0]


static func get_scene(look: Dictionary) -> PackedScene:
	return load("res://assets/people/%s.glb" % look.file)


static func is_woman(look: Dictionary) -> bool:
	return "female" in (look.file as String)
