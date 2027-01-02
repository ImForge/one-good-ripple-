# Roadmap

What works, what is half done, and what comes next. Update this with every milestone,
so nothing gets built twice and nothing gets forgotten.

**The rule for "done":** it works in the game, and a test in `tests/` checks it or
someone has looked at it. Something that only looks right is "partly done".

## Done

**The neighborhood**
- 1.2 x 1.2 km of Greenwich Village from real map data, 2,387 buildings: from Houston
  Street up to Union Square, and from Seventh Avenue to the Bowery. 130 have stairs,
  apartments and a roof, 64 have a real shop, 6 have a gym.
- Landmarks at their real spots: the Jefferson Market clock tower, Washington on his
  horse in Union Square, the Astor Place cube you can spin, and the West 4th Street courts.
- 1,826 more real buildings past the edge, so no street ends in front of nothing.
- Shop windows show what the sign above them says they sell.
- Curtains in every apartment window. They sway, more when it is windy, and E draws them.
- Day and night (48 minutes), with rooms, street lamps and headlights that go on.
- Weather: sunny, cloudy, rain, thunderstorms and fog, with wet roads, puddles, wind in
  the trees, umbrellas, and tires that slip more in the wet. F6 shows the next one.
- Streets that look used: patched and cracked roads, lane lines, steaming manholes, tree
  beds, mailboxes, newspaper boxes, parking signs, trash bags, litter. Houses with air
  conditioners, flower boxes, drainpipes, round shop signs, flags, posters and graffiti,
  and machines on the roofs. Real blades of grass in the park, except on low graphics.
- Four seasons of 15 minutes each: blossoms, green, falling leaves, and winter with snow
  that covers the streets and piles up in corners. People wear scarves, build snowmen and
  throw snowballs, and you can join. F7 shows the next season.
- A fountain, balls and boxes with real physics, dogs, sparrows, pigeons.

**You**
- Walking, running, jumping, landing and crouching with recorded movements.
- Punching, blocking, kicking, grabbing, carrying and throwing, with sounds. You can be
  knocked out, which costs some cash.
- Pockets, cash, food that heals, and things you can give away.
- A phone with 12 people and more than 50 ways to answer, five quests, a date. The two
  newest quests are a poem lost in the wind and a surprise party for the old mailman.

**Vehicles**
- Every parked car, motorcycle and bicycle can be used, and so can the helicopter.
- Cars in traffic too: stop one and ask. Some drivers say no.
- Nine types of car, from a hatchback to a hypercar with 172 mph. Each has its own inside,
  paint, wheels and way of driving.
- Doors that open, getting in and out, dashboard screens with a real map, working mirrors.
- Trunks that open, with things in them. Some of it you may take.
- Fuel that runs out, gas cans, and six gas stations with pumps and a mini mart.
- Turn signals, radio, horn, lights.

**People**
- 39 different neighbors with names, jobs and moods. They remember what you did, tell
  each other, ask for favors, give directions, and like some presents more than others.
- They fall, run away, fight back or shout, depending on who they are.
- 31 street scenes, among them a hot dog cart you can buy from and an argument that
- 23 street scenes, among them a hot dog cart you can buy from and an argument that
  becomes a fight unless you calm them down.
- Ten of them are things to join: bet on a cup game, solve five chess puzzles, have your
  portrait painted, play frisbee, haggle at a stoop sale, pick up litter, tip a guitarist,
  blow giant bubbles, take a photo for tourists, draw with chalk. Rain ends them.
- Nine kinds of shops with cashiers, and mini marts at the gas stations. You can buy, sell,
  get caught stealing, and make up for it. Signs over the sidewalk, yellow doors that open by
  themselves and a list in your pockets help you find them.
- Cigarettes you light, smoke and share, moon powder that makes you jump high, and scratch
  cards. You see what you eat and drink in your hand.

**Ripple Pass**
- A snowy mountain road with 9,000 pines, three detailed mountain cars, a bridge that breaks
  behind you, a train you can ride and a blizzard. A signpost in the park takes you there.

**Traffic and basketball**
- Cars, taxis, motorcycles and cyclists that follow the real one-way streets, stop at
  red lights, signal, and drive around abandoned cars. They come past where you are.
- People wait at the curb until it is safe to cross.
- Six basketball courts with three against three. Watch, or join a team.

**On a phone**
- Touch controls for everything a key does: walking, fighting, shops, texts, basketball,
  driving and flying. They press the same keys, so new things with E, questions and lists
  work on a phone without extra work.

## Partly done

- **Most buildings are only a front.** The 130 homes, 64 shops and 6 gyms are real
- **Speed on a phone:** the first view needs about half the drawing work of the computer's
  low setting (about 755 instead of 1,381 draw calls), and the sharpness follows the speed. It
  has not been tried on a real phone yet.
- **iPhone:** nobody has exported it yet. That needs a Mac.
- **New conversations are text only.** Greetings, complaints and older scenes have voices.
- **Speed:** measured without a graphics card. Everything the processor does takes 3 to
  5 of the 16.7 milliseconds that 60 pictures a second allow. What a GTX 1650 makes of
  the rain, the mirrors and the streets at night still has to be tried.
- **Quiet corners:** the paths inside the park are far from any road, so few cars are
  seen there.
- **Clothes** are for the player, who is a man, so they come from the men. Women's clothes need a woman to play.
- **Winter clothes** for the neighbors are only scarves. Some neighbors still walk through the snow in shorts.
- **Seasons on a phone:** checked in the phone renderer on a computer, not on a real phone.
- **The new graphics on a real phone:** smoke costs the most. If it is too slow, lower `steps` in
  `scripts/mountain/ray_smoke.gd` or the number of clouds in `scripts/craft/city_smoke.gd`.
- **Cars don't get dented.** They crash and stop, but keep their shape.
- **No police.** People run, shout and remember, but nobody comes to arrest you.
- **Nothing is saved.** Cash, pockets and ripples start over with every game.
- **Pigeons** are gray, enlarged sparrows, until there is a real pigeon model.
- **Sound levels:** nobody has listened to all of it together yet.

## Next, in this order

1. **Saving** cash, things, ripples and what people think of you.
2. **Speed on a GTX 1650**, once it has been tried there.
3. **Homes and daily routines** for neighbors, and shop hours.
4. **More real insides:** a diner to sit in, a laundromat.
5. **Dents, scratches and broken lights.**
6. **Voices** for shopkeepers and conversations.
7. **More quests**, a taxi you can hail, buses.
8. **Secrets.** Not listed here, because then they would not be secrets.
9. **Even more of New York**, block by block. Playing with friends comes last.

## Missing pieces

- Written consent from the Mayor before he can be in the game.
- No recorded movements for lifting weights, riding or driving. Hands and feet are
  placed by `scripts/people/hands.gd` instead.
