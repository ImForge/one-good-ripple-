class_name SmallTalk
## What people around here say: about themselves, their job, the street and you.
##
## Every line that depends on something has its own list, so adding more is easy.

## Who somebody is, by the clothes they wear. Anyone else gets a job from JOBS.
const BY_LOOK := {"business": "business", "delivery": "delivery", "gardener": "gardener", "medical": "medical", "sports": "coach"}
const JOBS: Array[String] = ["student", "artist", "teacher", "cook", "musician", "business"]

const WOMEN: Array[String] = ["Dana", "Rosa", "Priya", "Keisha", "Mei", "Olivia", "Fatima", "Nadia", "Lucia", "Grace", "Tess", "Imani", "Sofia", "June"]
const MEN: Array[String] = ["Marcus", "Theo", "Luis", "Omar", "Andre", "Kenji", "Sam", "Victor", "Eli", "Ravi", "Tony", "Malik", "Jonah", "Pete"]

const DAY := {
	"student": ["Three exams this week. I'm powered by coffee and fear.", "Pretty good! I only got lost on campus twice.", "I slept through my alarm and nobody noticed. So, great."],
	"artist": ["I painted the same pigeon nine times today. He's difficult.", "Slow. But slow is when the good ideas come.", "I sold a drawing this morning! To my mom. It counts."],
	"teacher": ["A kid asked me why the sky is blue and I panicked.", "Loud. Wonderful, but loud.", "I have forty essays to read. Please keep talking to me."],
	"cook": ["We ran out of basil at noon. Basil! At noon!", "Hot kitchen, long shift, good people. Can't complain.", "Somebody sent back a soup because it was too warm."],
	"musician": ["I finally got that one bridge right. Then a bus honked in tune.", "Rehearsal went great. Nobody quit the band.", "I have a song stuck in my head and I haven't written it yet."],
	"business": ["Six meetings. Every one of them could have been an email.", "Busy. I'm walking around the block so nobody can find me.", "I said 'let's circle back' and hated myself a little."],
	"delivery": ["Fifth floor, no elevator, forty pounds of cat litter. You?", "I know every doorbell in this neighborhood.", "Good! Nobody's dog bit me today."],
	"gardener": ["The roses came in early. Best news all week.", "Quiet. Trees don't argue, that's what I like about them.", "Somebody planted a tomato in the park. I'm not telling who."],
	"medical": ["Twelve hour shift. I'd like to sit down until Thursday.", "A patient told me a joke today. That was the best part.", "Long, but everyone went home smiling. That's the job."],
	"coach": ["Leg day. Ask me about stairs. Don't, actually.", "Good energy today! You should stretch, by the way.", "We won by one point. ONE. I aged ten years."],
	"elder": ["At my age, waking up is already good news.", "My knees say rain. My knees are wrong a lot.", "Fifty years on this block, and I still see something new every day."],
}

const WORK := {
	"student": "I study at the university right here. Well, 'study'.",
	"artist": "I paint. Mostly rooftops, mostly for people who don't have one.",
	"teacher": "I teach fourth grade. I have the patience of a mountain.",
	"cook": "I cook at a little place on Thompson. Come hungry.",
	"musician": "I play the trumpet. My neighbors know that very well.",
	"business": "I work with numbers. The numbers are fine. Everyone always asks.",
	"delivery": "I deliver packages. I've never dropped one. I've dropped two.",
	"gardener": "I look after the trees around the square. That one's called Harold.",
	"medical": "I'm a nurse. Drink some water, please. Everyone, drink more water.",
	"coach": "I coach a basketball team. Come by the court sometime!",
	"elder": "Retired! I drove a cab for thirty-one years. Ask me about traffic.",
}

const STREET: Array[String] = [
	"There's a man who argues with a pigeon named Gerald. The pigeon is winning.",
	"They say a helicopter lands around here sometimes and lets people fly it. Only in New York.",
	"A tiramisu gang runs this block. I'm serious. Don't ask for the recipe.",
	"People leave the strangest things on the sidewalk. The thrift shop pays good money for them.",
	"The guys at the basketball court always need one more player.",
	"If you help out at the shops, they pay you. In cash, right there.",
	"If your tank runs dry, the gas station sells cans. Learned that the hard way.",
	"Some folks here lend you their car if you ask nicely at a red light. Try that in New Jersey.",
]

const MORNING: Array[String] = ["Too early. Ask me again after my coffee.", "The street smells like fresh bagels right now. This is the best hour."]
const NIGHT: Array[String] = ["It's late, but I can't sleep. The city hums, you hear it?", "I love it out here at night. The arch looks like gold.", "Just heading home. Get some rest too, okay?"]
const RAIN: Array[String] = ["Well, I'm soaked. How are YOU?", "My umbrella flew to Brooklyn an hour ago.", "Everyone runs from the rain. I think it makes the street shine."]
const SNOW: Array[String] = ["Snow! The whole city goes quiet. Listen.", "Somebody built a snowman in the park. He looks like my landlord.", "My toes went numb an hour ago. Worth it.", "First one to the lawn gets the clean snow!"]
const FOG: Array[String] = ["Can't see the tops of the buildings. Like the city ends right there.", "In this fog, everybody looks like a movie detective."]

const SAW_GOOD: Array[String] = ["Hey, I heard what you did today. The neighborhood needs more of you.", "Wait, you're the one everyone's talking about! In a good way!", "People say you've been helping out. Thank you, really."]
const SAW_BAD: Array[String] = ["I saw what you did earlier. Not cool.", "You're the one who's been causing trouble. I'm keeping it short.", "My friend told me about you. Everyone deserves a second chance, I guess."]

const KNOWN: Array[String] = ["Oh, it's you again! Good to see you.", "Hey, my new friend!", "Twice in one day! We must be neighbors."]

const JOKES: Array[Array] = [
	["Why did the pigeon cross Fifth Avenue?", "It didn't. It took a cab."],
	["What do you call a quiet New Yorker?", "Asleep."],
	["How do trees get on the internet?", "They log in."],
	["Why do bagels never win?", "They always end up with nothing in the middle."],
	["What did one elevator say to the other?", "I think I'm coming down with something."],
]
const LAUGH: Array[String] = ["Ha! Okay. Okay, that's good.", "Oh no. I'm going to tell that one at dinner.", "HA! Get out of here."]
const NO_LAUGH: Array[String] = ["...I'm going to pretend I didn't hear that.", "Wow. That was terrible. Tell me another one.", "My uncle tells that one. Every year."]

const THANKS: Array[String] = ["For me? You don't even know me! Thank you!", "You just made my whole week.", "That is so kind. I'll pass it on, I promise."]
const SORRY_OK: Array[String] = ["...Okay. Thank you for saying that. We're good.", "It takes guts to come back and say sorry. Apology accepted."]
const SORRY_NO: Array[String] = ["Sorry doesn't fix my shoulder.", "I need some time. Just leave me alone, please."]
const COLD: Array[String] = ["You? You've got some nerve.", "Stay right there. That's close enough.", "What do you want now?"]
const BYES: Array[String] = ["Anyway, I've got to run. Take care!", "Nice talking to you! See you around.", "Alright, back to it. Be good!"]
const SMOKE_YES: Array[String] = ["Oh, thank you. Long day.", "You're a lifesaver. Just the one.", "Don't tell my sister. Thanks!"]
const SMOKE_NO: Array[String] = ["No thanks, I quit two years ago.", "I don't smoke. But it's nice of you to ask.", "Not for me. My lungs send their regards."]
const FINE: Array[String] = ["I'm good, but thanks for asking. Nobody ever asks.", "All set! Ask the shops, they always need a hand.", "Not me. But look around, somebody here always needs something."]

## What people ask for: the thing, and how they say it.
const WISHES := {
	"coffee": "I'd do anything for a coffee, but I can't leave. I'm waiting for someone.",
	"water": "Is there any water around here? I've been standing in the sun for an hour.",
	"sandwich": "I haven't eaten all day. If you pass a deli, a turkey sandwich would save me.",
	"rose": "I'm about to apologize to someone I love. I need a rose. Fast.",
	"newspaper": "My cousin is in today's paper! Could you find me one?",
	"novel": "My train is late and I finished my book. Know where I can get a mystery novel?",
	"first_aid": "I scraped my knee on the curb. Embarrassing. Do you have a first aid kit?",
	"donut": "Don't laugh. I really, really want a pink donut.",
}


static func get_job(look: Dictionary) -> String:
	if look.get("elder", false) and not (look.file as String).begins_with("gardener"):
		return "elder"
	var kind := (look.file as String).get_slice("_", 0)
	return BY_LOOK[kind] if BY_LOOK.has(kind) else JOBS.pick_random()


static func pick_name(look: Dictionary) -> String:
	return (WOMEN if Looks.is_woman(look) else MEN).pick_random()
