extends Act
## A neighbor with the paper and one with coffee, complaining about both.

func set_up() -> void:
	cast(["male_adult_05", "male_adult_13", "business_male_05"].pick_random(), Vector3(0.0, 0.0, 0.55), Vector3(0.1, 0.0, -0.55), ["read", "read", "nod", "talk_relaxed"])
	cast(["female_adult_09", "business_female_01", "female_adult_14"].pick_random(), Vector3(0.1, 0.0, -0.55), Vector3(0.0, 0.0, 0.55), ["drink_idle", "drink", "drink", "laugh"])
