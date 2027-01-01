class_name Texts
## Everything people text you.
##
## from: who writes. texts: what they say, one bubble each.
## replies: what you can answer. Each has say (the button and your bubble), and then
## maybe: then (their answer), replies (it goes on), ripple (you helped someone), and
## start: "date" for a table with Maya, "gym" for the way to the nearest gym, or the
## name of a quest from scripts/life/acts.

## These arrive by themselves, in a random order, except that FIRST is always first.
const FIRST := {
	from = "Mom", texts = ["Did you eat?", "And did you say hello to your neighbors like I taught you"],
	replies = [
		{say = "Yes mom. Both.", then = ["Good. One hello goes further than you think \u2665"]},
		{say = "What counts as eating?", then = ["Not coffee.", "I can feel you holding a coffee."]},
		{say = "I love you", then = ["What happened. What did you break", "...I love you too \u2665"]},
	],
}

const ANY: Array[Dictionary] = [
	{
		from = "Maya", texts = ["hey, it's Maya from the fountain", "ok I'm just going to say it. do you want to get cake with me? today?"],
		replies = [
			{say = "Yes. A lot of yes.", then = ["!!!", "I'll get us a table on the sidewalk. look for the candle"], start = "date"},
			{say = "How do I know it's not a trap?", then = ["it is a trap. the trap is cake"], replies = [
				{say = "I'm walking in.", then = ["best trapped person ever. look for the candle"], start = "date"},
				{say = "Nice try, cake lady", then = ["respect. offer stands forever btw"]}]},
			{say = "That's so kind, but I'm not dating right now", then = ["thank you for just saying it. most people disappear", "friends who wave at each other?"], replies = [
				{say = "Friends who wave.", then = ["\u2665"], ripple = "An honest no is kind too."}]},
		],
	},
	{
		from = "Rosa", texts = ["it's Rosa! do you know Walter, who used to bring the mail?", "it's his birthday and he thinks everyone forgot", "nobody forgot. I have a cake and NO plan. help?"],
		replies = [
			{say = "I'm in. Where are you?", then = ["on the sidewalk, next to way too many balloons", "hurry, I can't hide a cake this big"], start = "surprise_party"},
			{say = "How big is the cake?", then = ["it has its own table"], replies = [
				{say = "On my way.", then = ["look for the balloons!!"], start = "surprise_party"},
				{say = "Save me a piece", then = ["of course. it's not like we'll run out"]}]},
			{say = "I can't today, sorry", then = ["no problem! wave at him if you see him"]},
		],
	},
	{
		from = "Ines", texts = ["hi, we met once at the library. I'm reading a poem on the street today", "my first time in front of people. and it is VERY windy"],
		replies = [
			{say = "I'll come and listen", then = ["really?? ok. ok! now I have to do it", "I'm holding the pages very tight"], start = "lost_pages"},
			{say = "Put a rock on the pages", then = ["I am a poet, I don't own a rock"]},
			{say = "You'll be great", then = ["I've read that text four times now. thank you"]},
		],
	},
	{
		from = "Dev", texts = ["yo", "you up? weird day", "I didn't get the job"],
		replies = [
			{say = "I'm sorry man. Want to talk about it?", then = ["yeah kind of", "I practiced for two weeks. they said 'we went another way'. what way??"], replies = [
				{say = "Two weeks of practice doesn't disappear.", then = ["...huh", "ok that actually helps", "thanks for asking and not just sending a meme"], ripple = "Dev will try again tomorrow."},
				{say = "Their loss. I'm bringing pizza.", then = ["you don't have to do that", "but if you do. pineapple"], ripple = "Pizza is also a kind of hug."}]},
			{say = "Their loss! Next one!", then = ["yeah. next one", "thanks"]},
			{say = "Sending you a meme", then = ["lol", "ok that one was good"]},
		],
	},
	{
		from = "Coach Rick", texts = ["CHAMP", "The iron misses you. It told me."],
		replies = [
			{say = "Which way is the gym?", then = ["Put it on your map. GO GO GO"], start = "gym"},
			{say = "The iron talks?", then = ["Only to those who listen.", "It says leg day."]},
			{say = "Rest day, coach", then = ["Rest is training too. PROUD OF YOU. Drink water."]},
		],
	},
	{
		from = "Unknown number", texts = ["Is this the pigeon guy"],
		replies = [
			{say = "Yes.", then = ["Thank god", "They listened. All of them.", "Tell Gerald we have a deal"]},
			{say = "Wrong number, sorry!", then = ["That's exactly what the pigeon guy would say"]},
			{say = "Who wants to know?", then = ["A bigger pigeon"]},
		],
	},
	{
		from = "Grandpa", texts = ["HELLO THIS IS GRANDPA", "HOW DO I TURN OFF THE BIG LETTERS"],
		replies = [
			{say = "Press the arrow on the left, Grandpa", then = ["LIKE THIS", "like this", "Oh! Now I am whispering. Thank you dear"], ripple = "Grandpa is whispering now."},
			{say = "Never turn them off", then = ["OK"]},
			{say = "ARE YOU YELLING AT ME", then = ["NO I AM VERY CALM"]},
		],
	},
	{
		from = "Nina (work)", texts = ["Hey, random, but the thing you said last week in the elevator", "'it's allowed to be hard'", "I wrote it on a sticky note. That's all. Have a nice day!"],
		replies = [
			{say = "You just made my whole week.", then = ["Good!! It goes in circles you know"], ripple = "It came back to you."},
			{say = "I say things in elevators?", then = ["Constantly. We take the stairs sometimes."]},
		],
	},
	{
		from = "Leo", texts = ["can I ask you something and you don't laugh", "how do you tell someone you miss them when it's been like two years"],
		replies = [
			{say = "Just like that. 'I miss you. It's been two years.'", then = ["that's it?", "ok. ok I sent it", "THEY'RE TYPING"], ripple = "Two years ended with one text."},
			{say = "Call them. Voices are better.", then = ["scary. but yeah", "ok calling. bye. wish me luck"], ripple = "Leo is calling right now."},
			{say = "Start with a dog picture", then = ["genius", "I don't have a dog", "I'll borrow one"]},
		],
	},
	{
		from = "Building 103", texts = ["Dear neighbors, someone keeps leaving homemade cookies at every door.", "Please do not stop."],
		replies = [
			{say = "It wasn't me!", then = ["That is what the last three people said. We are suspicious of everyone now."]},
			{say = "Any clues?", then = ["Cinnamon."]},
		],
	},
	{
		from = "Tasha", texts = ["first day at the new school tomorrow", "I'm 34 and I'm the TEACHER and I'm still scared"],
		replies = [
			{say = "They're all scared too. You'll know exactly how they feel.", then = ["oh", "oh that's good. I'm saying that to them tomorrow"], ripple = "Thirty kids will hear that tomorrow."},
			{say = "Wear the good shoes", then = ["THE GOOD SHOES. yes. thank you"]},
		],
	},
	{
		from = "Marco", texts = ["Quick question", "Is it weird to propose with a cannoli"],
		replies = [
			{say = "Put the ring NEXT to the cannoli", then = ["This is why I asked", "You saved a tooth today"], ripple = "One tooth and one wedding saved."},
			{say = "It would be weird without one", then = ["You understand me"]},
		],
	},
]

## These follow something you did. phone.gd sends them when a scene asks for it.
const AFTER := {
	"biscuit": {from = "Emma (Biscuit)", texts = ["He's asleep on my feet.", "He snores. I missed the snoring so much. Thank you."],
		replies = [{say = "Give him a scratch from me", then = ["Done. He sighed."]}, {say = "Tell him no more food trucks", then = ["He says he can't promise that."]}]},
	"nurse": {from = "The nurse", texts = ["Made it. First patient today: a boy with a broken arm and forty questions.", "He wanted to know who drove me. I said a superhero with a borrowed car."],
		replies = [{say = "Technically correct", then = ["He drew you. You have a cape and very big arms."]}, {say = "How's the arm?", then = ["Green cast. His choice. He'll be fine."]}]},
	"poem": {from = "Ines", texts = ["I did it. I read it out loud and nobody left", "someone asked for a copy. of MY poem"],
		replies = [{say = "Page three was my favorite", then = ["that was the one that hit you in the face", "mine too"]}, {say = "Get a stapler", then = ["I have bought a stapler."]}]},
	"walter": {from = "Rosa", texts = ["Walter is still telling everybody about it", "he kept the candles. all of them. in his coat pocket"],
		replies = [{say = "Best mailman ever", then = ["forty years and he never lost a letter", "he lost one. he still talks about it"]}, {say = "Is there cake left?", then = ["there will be cake left until spring"]}]},
	"after_date": {from = "Maya", texts = ["home safe", "I'm still smiling, it's getting annoying"],
		replies = [{say = "Same. My face hurts.", then = ["good", "next time the cake is on you"]}, {say = "Next time I get there first and eat two", then = ["you wouldn't dare"]}]},
	"after_bad_date": {from = "Maya", texts = ["hey, thanks for coming today", "I think we're more wave-at-each-other people. no hard feelings?"],
		replies = [{say = "None at all. Thank you for being honest.", then = ["see you around the fountain :)"]}]},
	"stood_up": {from = "Maya", texts = ["I waited a while. I guess today wasn't the day", "I ate the cake. no regrets about the cake"],
		replies = [{say = "I'm sorry. I should have told you.", then = ["that's ok. thank you for saying it"]}]},
	"pump": {from = "Coach Rick", texts = ["I SAW THAT.", "Your shirt is asking for help. Look in the mirror. You did that."],
		replies = [{say = "I can't put my arms down", then = ["Then wave at everyone. Two birds."]}, {say = "Thanks for cheering, coach", then = ["Always. Bring a friend next time."]}]},
}
