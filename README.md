# One Good Ripple

**Milestone 4: a neighborhood you can really use.** 1.2 by 1.2 kilometers of
Greenwich Village, New York, built from the city's own map data. Drive any car, shop with real
money, talk to neighbors who remember you, play basketball, get caught in the rain, and
leave the place a little better than you found it. See [ROADMAP.md](ROADMAP.md) for
what is done, what is only partly done, and what comes next.

## Run it

1. Download **Godot 4.8 Standard** (not the .NET version) from
   <https://godotengine.org/download>. It is one file, with no installer.
2. Unzip this project somewhere easy to find.
3. Open Godot, click **Import**, choose the `project.godot` file in this folder,
   and confirm.
4. Press **F5** to play (on a Mac, **Cmd + B**), or click the play button at the
   top right.

## Controls

Press **F1** at any time: the game shows the keys for what you are doing right now.

**On foot**

| Action | Key |
| --- | --- |
| Walk, run, jump, crouch | W A S D, hold Shift, Space, C |
| Use what the screen says: doors, curtains, people, shelves, cars, seats | E |
| Choose an answer | 1, 2, 3 and so on |
| Show me the way to a door or a lift | N |
| Phone, next chat | P, Tab |
| Your pockets: eat, drink, give, see what you carry | I |
| Punch, block, kick | Left click, hold right click, F |
| Grab somebody or something, carry it, throw it | G |
| First-person view and back | V |

**In vehicles**

| Action | Key |
| --- | --- |
| Gas, brake and reverse, steer | W, S, A D |
| Handbrake | Space |
| Horn, lights, radio | H, L, R |
| Turn signals | Z, X |
| Look from the inside | V |
| Open the trunk, look what is in it (stand behind the car, or in front of a supercar) | E |
| Fly the helicopter | W A S D, Space up, Shift down |

**Basketball** (press E at the court to join)

| Action | Key |
| --- | --- |
| Shoot | Hold left click, let go in the green |
| Pass, or ask for the ball | Right click |
| Steal, block | Left click, Space |
| Leave the game | E |

**Everything else**

| Action | Key |
| --- | --- |
| Hide or show the help | F1 |
| Frames per second | F3 |
| Graphics: low, medium, high | F4 |
| Next weather | F6 |
| Next season | F7 |
| Sound on or off | M |
| Free the mouse | Esc, then click the window to go back |

## On a phone

The same game runs on a phone, held sideways. The keys become buttons:

- **Left thumb:** a stick appears wherever you touch. Push it all the way to run. In a car
  it only steers, and the gas and the brake are on the right.
- **Right thumb:** drag to look around, and tap the round buttons.
- **The yellow button** in the middle is E. It always says what it will do.
- Questions, shops and texts are answered by tapping them. **Menu** has the view, the
  weather, the sound, the graphics, the help and the frames per second.

**Try it on the computer first.** In Godot, open **Debug > Customize Run Instances**, write
`-- --phone` into **Main Run Args** and press F5. The mouse is now one finger.

**Put it on an Android phone.**

1. In Godot, open **Editor > Manage Export Templates** and download them (once).
2. Install [Android Studio](https://developer.android.com/studio). Godot needs the Android
   SDK that comes with it. Then open **Editor > Editor Settings > Export > Android** and
   choose the folders of the **Java SDK** and the **Android SDK**.
3. Open **Project > Export**, pick **Android** and click **Export Project**. The settings are
   already in `export_presets.cfg`.
4. Copy the `.apk` file to the phone and open it. Android asks once whether you allow it.

An iPhone needs a Mac with Xcode and an Apple account. The controls are the same there, but
there is no iPhone export setting yet.

If the phone gets slow, the 3D picture becomes a little less sharp by itself.

## What to try

1. You start in the park, facing the Arch. Walk through it and up Fifth Avenue.
2. Follow the sign on the screen to the closest **yellow door**. Every yellow door opens,
   in 234 buildings, and the other doors are only painted (you can knock). Press **E** to
   open it. **N** shows the way to another one: a lift, a tower, a high roof, the gym.
3. Climb the stairs. Every floor has an apartment with a living room, kitchen,
   bathroom and one or two bedrooms. The fridge opens too.
4. Or take the **lift**, under the lit **LIFT** sign. Press **E** at the call button, step in,
   press **E** for the list of floors and choose one. Typing a floor's number works too, and
   **0** is the roof. 26 of the buildings are **towers**
   with a front desk, offices, a canteen and flats.
5. Press **V** in small rooms. First-person view is easier there.
6. Wait for your **phone** to buzz and press **P**. If Coach Rick writes, ask him for the
   way to the gym. If Maya writes, well, that is up to you.
7. At the gym, look for the **RIPPLE GYM** sign. Go in, open the first door on the
   right, and stand in front of the mirror.
8. Press **I** and choose **Find a shop**. Follow the words on the screen to a shop: it has a
   bright sign over the sidewalk, and its yellow door opens by itself. Take something off a shelf
   with **E** and pay the cashier, or talk to the cashier to buy from a list. Then find out what
   happens if you don't pay.
   In **SMOKES & MORE**, buy cigarettes and a lighter. Go outside, press **I**, choose the pack,
   and press the numbers: light it, take a drag, or offer one to somebody close to you.
   **Moon powder** is made up: throw it in the air and jump.
9. Borrow a car, press **V**, and drive to a gas station. The closest parked cars are a
   supercar, a hypercar, a GT, a muscle car and a pickup.
10. Stop a car in traffic by standing in front of it, and ask the driver for it.
11. Two small quests: if someone's pages fly off in the wind, run after them. If Rosa
   whispers about a birthday, help her. They also text you.
12. Look for two people arguing. You have a few seconds to calm them down.
13. Look for people you can join: a cup game, a chess table, a portrait painter, a guitarist,
    a frisbee in the park, a stoop sale, or neighbors picking up litter.
14. Press **F6** until it rains, and **F7** until it is winter. Then look for people building
   a snowman on the grass, and help them with **E**.
15. Sit on a bench, hold **Space** until it is dark, and look at the Arch.
16. Go sightseeing. The **clock tower** of the old Jefferson Market courthouse is north-west
   of the park, and its clocks are right. **Washington on his horse** stands in Union Square,
   far to the north-east. On Astor Place, east of the park, **push the big black cube**.
17. Press **F3** and run across the map. Aim for about 60. If it is lower, press
   **F4** until it is smooth.

**Find the life:** in winter (**F7**) there is an **ice rink** in the park, left of the Arch. Walk in
through the gate and skate a lap. Next to it is a **winter market** that sells cocoa, pretzels and
scarves. In the other seasons look for a fruit market and picnics on the same lawns.

**Break things, look closely:** hydrants, lamps, benches, mailboxes and shop windows break when you
drive into them, punch them or throw something. Lawns have deep snow in winter that keeps your tracks, and
there is a blizzard. [scripts/craft/README.md](scripts/craft/README.md) explains the eleven
graphics techniques behind it, with a tour that takes five minutes.

**Crash:** drive into a parked car, a bike or a lamp. Metal bends, paint scratches, windows crack, bikes
fall over (pick them up with **E**), and the other driver has something to say about it.
[scripts/crash/README.md](scripts/crash/README.md) explains how.

**Ripple Pass:** use the wooden signpost near the start to visit a snowy mountain road with
an old bridge and a steam train. [scripts/mountain/README.md](scripts/mountain/README.md)
explains what to do there and how its eleven graphics techniques work.

The test level from milestone 1 is still here: open `scenes/test_level.tscn` and
press **F6** (on a Mac, **Cmd + R**).

## How the project fits together

Godot games are made of **nodes**, small parts that each do one job. A **scene**
is a saved tree of nodes. A **script** adds behavior to a node.

```
city.tscn                  the game
├── WorldEnvironment, Sun  sky, haze and light
├── Graphics               the F4 quality setting
├── LightLoad              makes the city lighter on a phone
├── Neighborhood           builds the whole city when the game starts
├── Interiors              loads the floors around you in buildings near you
├── Player                 an instance of player.tscn
│   ├── CollisionShape3D   the invisible capsule that bumps into things
│   ├── Model              the visible body
│   ├── Interactor         finds what E would use
│   └── CameraRig
│       └── Camera3D       what you see through
├── Hud                    the help text, goals and what you can say
├── Phone                  texts and answers
├── Crowd                  the neighbors around you
├── ParkScenes             the ice rink, the markets and the picnics
├── StreetLife             scenes and quests on the street
├── Traffic                moving cars and traffic lights
├── DayTime                the sun, the lamps and the clock
└── TouchControls          the stick and the buttons on a phone
```

| Script | Its one job |
| --- | --- |
| `scripts/player.gd` | Turns key presses into movement |
| `scripts/camera_rig.gd` | Follows the player and avoids walls |
| `scripts/character_model.gd` | Plays the walking, running and jumping animations |
| `scripts/people/README.md` | Explains walking, fighting, the player's body, hair and outfit, and how you never get stuck |
| `scripts/graphics.gd` | The three graphics levels |
| `scripts/mobile/handheld.gd` | Knows whether this is a phone |
| `scripts/mobile/touch_controls.gd` | Turns fingers into the same keys a keyboard has |
| `scripts/mobile/light_load.gd` | Keeps a phone fast |
| `scripts/hud.gd` | The help text, the "E Open door" prompt and the F3 counter |
| `scripts/interaction/interactable.gd` | The base for anything you can use with E |
| `scripts/interaction/door.gd` | A door that swings open |
| `scripts/interaction/interactor.gd` | Picks the thing you are looking at |
| `scripts/interaction/station.gd` | The base for things that hold you: seats and gym machines |
| `scripts/people/crowd.gd` | The real neighbors around you: who appears, and who goes |
| `scripts/people/far_crowd.gd` | Everybody farther away: hundreds of simple figures, which turn into real people when you come close |
| `scripts/life/park_scenes.gd` | The ice rink, the markets and the picnics, which are always at the same place |
| `scripts/life/street_life.gd` | Picks which scene plays where. Each scene is a file in `scripts/life/acts` |
| `scripts/phone/texts.gd` | Everything people text you. The easiest file to add your own ideas to |
| `scripts/gym/workout.gd` | Moves a body through each exercise |
| `scripts/gym/mirror.gd` | The real mirror |
| `scripts/vehicles/car_shape.gd` | Every type of car in a few lines each, and how it drives. Add your own here |
| `scripts/vehicles/car_inside.gd`, `car_screen.gd` | Seats, dashboards, and the screens with a working map |
| `scripts/vehicles/car_trim.gd`, `car_trunk.gd` | Lamps, grilles and wings. What lies in the trunks |
| `scripts/vehicles/car.gd`, `bike.gd` | How cars and bikes drive |
| `scripts/vehicles/traffic.gd` | Lanes, crossings and traffic lights |
| `scripts/city/day_time.gd` | The time of day |
| `scripts/weather/weather.gd` | Sun, clouds, rain, storms, fog and falling snow |
| `scripts/weather/seasons.gd` | The four seasons, and how much snow lies on the ground |
| `scripts/weather/snow_heaps.gd` | Snow piled up in corners, along walls and next to the road |
| `scripts/shops/goods.gd` | Everything you can buy and every kind of shop |
| `scripts/shops/smoking.gd` | Taking out, lighting, smoking and sharing. `to_mouth.gd` moves the arm, for food too |
| `scripts/people/small_talk.gd` | Names, jobs and everything people say |
| `scripts/people/conversation.gd` | What you can answer, and what they think of you |
| `scripts/fight/fighter.gd` | Your punches, kicks and grabs. `trouble.gd` is their side of it |
| `scripts/court/hoop_game.gd` | The rules of a basketball game. `baller.gd` is one player |
| `scripts/preloader.gd` | Reads files in the background, so the picture never stops |
| `scripts/city/city_builder.gd` | Turns `city/city.json` into a 3D city |
| `scripts/city/facade_details.gd` | Cornices, signs and fire escapes, only for the blocks around you |
| `scripts/city/landmark.gd`, `spinning_cube.gd` | The clock tower, the rider and the cube |
| `scripts/city/backdrop.gd` | The buildings past the edge of the map |
| `scripts/city/nearby.gd` | Finds what is close to you without checking the whole map |
| `scripts/city/street_props.gd` | Shapes of lamps, benches, cars, trees |
| `scripts/city/street_details.gd` | Lane lines, manholes, tree beds, mailboxes, trash, litter and grass |
| `scripts/city/house_details.gd` | Air conditioners, flower boxes, shop signs, flags, graffiti, rooftop machines |
| `scripts/city/detail_shapes.gd` | The shapes of all those small things |
| `scripts/city/detail_batch.gd` | Joins thousands of small things into a few fast meshes |
| `scripts/city/detail_stream.gd` | Builds them only around you, and removes them again |
| `scripts/city/ground_map.gd` | Answers "is this spot road, sidewalk or grass?" |
| `scripts/city/enterable_building.gd` | The outside of a building you can enter |
| `scripts/city/interior_builder.gd` | Its floors, walls, stairs and rooms |
| `scripts/city/open_houses.gd` | Picks which other buildings get a real inside |
| `scripts/towers/tower_building.gd` | A tower. `tower_interior.gd` furnishes it, `office_crew.gd` are the people in it |
| `scripts/lifts/lift.gd` | A lift. `lift_landing.gd` are the doors on each floor, `lift_panel.gd` the buttons |
| `scripts/city/furniture.gd` | Shapes of the furniture |
| `scripts/city/curtains.gd` | Curtains for any window. `shaders/curtain.gdshader` makes them sway |
| `scripts/city/interiors.gd` | Loads insides when you come close, removes them when you leave |
| `scripts/city/mesh_kit.gd` | Joins many small shapes into one fast one |
| `scripts/city/surfaces.gd` | Every material, by name |

The windows of the ordinary buildings are a trick: `shaders/facade.gdshader` works
out what a room behind the glass would look like, without building one. How the map
was made is explained in `city/README.md`.

A good reading order is `player.gd` first, starting at `_physics_process`. It is
the list of everything that happens to the player, 60 times a second.

## Make it feel right

You can change these without writing code:

1. Open `scenes/player.tscn` and click the **Player** node.
2. In the **Inspector** on the right, change a value.
3. Press F5 and feel the difference.

| If it feels... | Try changing |
| --- | --- |
| Too slow or too fast | `Walk Speed`, `Run Speed` |
| Slippery | Raise `Ground Acceleration` |
| Floaty when jumping | Raise `Fall Gravity` |
| Too close or too far | `Distance`, on the **CameraRig** node |
| Too twitchy when looking | Lower `Mouse Sensitivity`, on **CameraRig** |

## If it runs slowly

1. Press **F4** until the corner says **low**. It is remembered for next time.
2. Update your graphics driver.
3. If the game does not start or looks broken, your graphics card may not support
   the modern renderer. In Godot, switch **Forward+** to **Compatibility** at the
   top right. It looks a little simpler but runs on almost anything.

## Clothes, dirt and the suitcase

| What you want | How |
|---|---|
| Buy clothes | A shop with the sign **CLOTHES**. Take something from a shelf or from a figure in the window with E, and pay at the counter |
| Change | I for your pockets, then the number of the outfit. The same number again puts your own clothes back on |
| Get clean | Stand in the rain, wade through the fountain, or use **wet wipes** (deli and hardware store, $3) |
| Look after bruises | A **first aid kit** from the hardware store, or wait a few minutes |
| Carry a suitcase | Buy one in the clothes shop. Put it down from your pockets, and use E to pick it up or to change |

How it works, and which file does it:

- `scripts/people/garments.gd`: everybody has one. It counts how much snow, water, mud and
  blood is on them, from 0 to 1. Snow piles up in snowfall, melts indoors and leaves you damp.
- `shaders/person.gdshader` draws it. Stains use the place a point had while the person stood
  still, so they stick to the cloth when the body bends.
- `scripts/people/outfits.gd`: the list of outfits. All the men share one skeleton, so an outfit
  is somebody else's body under your head, with the skin changed to yours.
- `scripts/people/wardrobe.gd`: what you own and wear, and what people say about it.
- `scripts/people/suitcase.gd`: the suitcase, for you and for some of the neighbors.
- `scripts/fight/blood.gd`: the drops of a hit, and the spots on the ground. Both are limited in number.

To add an outfit, add one line to `outfits.gd` and one to the "To wear" part of `goods.gd`,
and put its name in the list of the clothes shop there.

## Run the automatic tests

The tests press the controls by themselves and measure the result, so they tell
you if a later change breaks something. Open one of these and press **F6** (on a
Mac, **Cmd + R**). Results appear in the **Output** panel. Leave the mouse and
keyboard alone while they run.

| Test | What it checks | Time in the editor |
| --- | --- | --- |
| `tests/craft_test.tscn` | The eleven graphics techniques in the city: bolts, snow tracks, smoke, breaking and repairing | |
| `tests/mountain_test.tscn` | Ripple Pass: driving, the breaking bridge, the train, the trip there and back | |
| `tests/clothes_test.tscn` | Snow, mud and blood on clothes, washing, every outfit, the suitcase | About half a minute |
| `tests/movement_test.tscn` | Speeds, jumping, the camera | About 2 minutes |
| `tests/city_test.tscn` | Every roof and wall, running across the map, and the landmarks | About 5 minutes |
| `tests/interior_test.tscn` | Every door, room and staircase in a sample of 30 buildings, up to the roof. Add `-- 0 234` for all of them | About 20 minutes |
| `tests/lift_test.tscn` | Every lift: calling it, riding, the buttons, the doors. Takes numbers too | |
| `tests/door_test.tscn` | The way from the start to a yellow door and up a lift, the N list, knocking, and that nothing blocks a door | Half a minute |
| `tests/detail_test.tscn` | Nothing small stands in the way, and no tree grows into a house | |
| `tests/curtain_test.tscn` | Curtains in every window, and opening and closing them | Under a minute |
| `tests/drive_test.tscn` | Measures every car and bike on an empty field: speed, brakes, corners, slides | A few seconds |
| `tests/vehicle_test.tscn` | Driving, riding, flying, trunks, getting in and out | |
| `tests/alive_test.tscn` | Full streets wherever you go, the ice rink, the markets, and the people and deer on Ripple Pass | |
| `tests/liveliness_probe.tscn` | No test, but a count: how many people and cars you see while you stand, walk, run and drive | |
| `tests/people_test.tscn` | The crowd, talking, bumping into people | |
| `tests/life_test.tscn` | Every street scene, from start to end | |
| `tests/gym_test.tscn` | Every machine in all six gyms | |
| `tests/phone_test.tscn` | Every answer to every text, benches and the quests | |
| `tests/quest_test.tscn` | The lost poem and the surprise party, from start to end | |
| `tests/day_test.tscn` | The clock, the sun and the lamps | |
| `tests/season_test.tscn` | The whole year: leaves, snow, snowmen and the thaw | |
| `tests/traffic_test.tscn` | Crashes, jams, red lights, and cars that pass by you | |
| `tests/shop_test.tscn` | Every shop, buying, selling, stealing, gas | |
| `tests/smoking_test.tscn` | Finding a shop, cigarettes, sharing, moon powder, scratch cards | |
| `tests/talk_test.tscn` | Conversations, moods, favors | |
| `tests/fight_test.tscn` | Punching, kicking, grabbing, throwing | |
| `tests/court_test.tscn` | Games on every court | |
| `tests/touch_test.tscn` | The phone version, played with pretend fingers | |

## Film a trailer

`tools/trailer` makes a trailer of the game by itself: `trailer.gd` films 21 shots inside the real
game, `make_music.py` writes and plays the music, and `edit.py` cuts everything on the beat. The
first lines of each file explain how to run it. To change the order of the shots or the words on
the screen, change the lists at the top of `edit.py`.

## Credits

- Map data: NYC Open Data. See `city/README.md`.
- The people and their movements: [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox),
  MIT License. See `assets/people/LICENSE.txt`. The small ones for the distance, in
  `assets/crowd`, are made from them by `tools/people/bake_far_people.gd`.
- The boxing, kicking, jumping and falling were recorded for the Carnegie Mellon Motion Capture
  Database, mocap.cs.cmu.edu, created with funding from NSF EIA-0196217. Free for any use.
- The textures were made for this game by `tools/make_textures.py`, and the signs, posters
  and graffiti by `tools/make_decals.py`. Every name on them is made up.
- Sounds and voices were generated with ElevenLabs. See `tools/sounds`. The guitar is pure
  math: `tools/sounds/make_guitar.py`.
