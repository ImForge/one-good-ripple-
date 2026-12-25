# Roadmap

What works, what is half done, and what comes next. Update this with every milestone,
so nothing gets built twice and nothing gets forgotten.

**The rule for "done":** it works in the game, and a test in `tests/` checks it or
someone has looked at it. Something that only looks right is "partly done".

## Done

- **City:** 500 x 500 m of Greenwich Village from real map data, 327 buildings,
  20 of them with stairs, apartments and a roof.
- **People:** 29 different neighbors who walk, rest, sit, chat in pairs, step around
  each other, look at you, talk with a voice, and complain when you run into them.
- **Water:** a fountain with jets, ripples, wading and floating balls.
- **Loose things:** balls, boxes and bags with real physics and hit sounds.
- **Sound:** footsteps on three surfaces, doors, splashes, city, birds and voices.
- **Vehicles:** every parked car can be borrowed (sedan, SUV, hatchback, van, taxi),
  plus motorcycles, bicycles and a helicopter. Suspension, brakes, handbrake, horn,
  lights, engine sound, seats, dials, hands on the wheel. People jump aside.

## Partly done

- **Helicopter:** flies and is tested, but none is placed in the city yet.
- **Getting into vehicles:** you appear in the seat. No door opens yet.
- **Dials and mirrors:** they are there, but needles and reflections don't move.
- **Vehicle classes:** they look different, but mostly weigh the difference.
- **Interiors:** all 20 buildings are apartments. No shops, offices or gyms.

## Next, in this order (each step needs the one before it)

1. **Street life.** One reusable event system with rarity, place, stages, cooldowns
   and reactions. Then the first events: streamer, street makeup, a date, a star with
   photographers, smokers, music listeners, a dancer with a crowd, a movie-style mafia
   crew, someone trying their luck, deliveries, a helicopter landing, a pigeon argument.
2. **Animals:** dogs that bark, sparrows that fly off.
3. **The gym:** real mirrors, people training, your own workout and a pump.
4. **The phone:** texts from people, date invites, emotional messages, replies.
5. **First quests**, started by people and by the phone.
6. **Interaction framework:** sit, pick up, carry, throw, drawers, lights, TVs, taps,
   vending machines, with animation and sound for each.
7. **Movement:** crouching, landing, stopping, stairs, doors that open for real.
8. **Traffic:** lanes, lights, crossings, parking, buses.
9. **Day, night and weather:** rain, umbrellas, wet roads, street lights, shop hours.
10. **Buildings and shops:** air conditioners, posters, signs, wear, real shop insides.
11. **Vehicle depth:** damage, surfaces, indicators, windows, trunks, moving dials.
12. **NPC routines and memory:** homes, jobs, schedules, reacting to each other.
13. **Secrets.** Not listed here, because then they would not be secrets.
14. **More of New York**, block by block. Playing with friends comes last.

Always running alongside: speed on a GTX 1650, sound levels, and details on streets.

## Missing pieces

- Written consent from the Mayor before he can be in the game.
- No recorded movements for lifting weights, riding or driving. Hands and feet are
  placed by `scripts/people/hands.gd` instead.
