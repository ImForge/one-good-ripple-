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
- **Street life:** 18 scenes that start and end by themselves, with rarity and
  cooldowns: streamer, street makeup, dates, a star with photographers, a movie-style
  mafia crew, a dancer, a workout class, someone arguing with a pigeon, and more.
- **Animals:** dogs on leashes that sniff and bark, sparrows that fly off.
- **Helicopter:** lands near you after about a minute, and you may fly it.
- **Gyms:** three, with a real mirror, six exercises, regulars and a coach. Training
  gives you a visible pump that fades over ten minutes.
- **Phone:** 10 people text you, with 41 different ways to answer. Some answers start
  something: a date, the way to the gym.
- **Quests:** Biscuit the lost beagle, a nurse who is late for work, a date with Maya.
- **Benches:** sit on any free bench, and hold Space to watch the day go by.
- **Day and night:** one day takes 48 minutes. Sun, moon, stars, rooms that light up,
  street and park lamps, a lit arch and fountain, quieter streets at night.
- **Traffic:** cars with drivers on the real one-way streets, traffic lights,
  indicators, turns, braking for people, honking.

## Partly done

- **Voices:** Maya, the nurse, and a few quest lines only have text, no voice yet.
- **Pigeons** are gray, enlarged sparrows, until there is a real pigeon model.
- **Getting into vehicles:** you appear in the seat. No door opens yet.
- **Dials and mirrors in cars:** they are there, but needles and reflections don't move.
- **Vehicle classes:** they look different, but mostly weigh the difference.
- **Indicators:** cars in traffic have them, the car you drive does not.
- **Interiors:** apartments and gyms only. No shops or offices.
- **Traffic lights:** cars obey them. People cross whenever they like, and cars stop.
- **Speed:** measured on a server without a graphics card only. It still has to be
  tried on a GTX 1650, most of all the gym mirror and the streets at night.
- **Sound levels:** nobody has listened to all of it together yet.

## Next, in this order

1. **Interaction framework:** pick up, carry, throw, drawers, lights, TVs, taps,
   vending machines, with animation and sound for each.
2. **Movement:** crouching, landing, stopping, stairs, car doors that open for real.
3. **Weather:** rain, umbrellas, wet roads. Then shop hours.
4. **Buildings and shops:** air conditioners, posters, signs, wear, real shop insides.
5. **Vehicle depth:** damage, surfaces, windows, trunks, moving dials.
6. **NPC routines and memory:** homes, jobs, schedules, reacting to each other.
7. **More quests and texts**, a taxi you can hail, buses, parking.
8. **Secrets.** Not listed here, because then they would not be secrets.
9. **More of New York**, block by block. Playing with friends comes last.

Always running alongside: speed, sound levels, and details on streets.

## Missing pieces

- Written consent from the Mayor before he can be in the game.
- No recorded movements for lifting weights, riding or driving. Hands and feet are
  placed by `scripts/people/hands.gd` instead.
