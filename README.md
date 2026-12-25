# One Good Ripple

**Milestone 3, in progress: a living neighborhood.** 500 by 500 meters of Greenwich
Village, New York, built from the city's own map data, with 20 buildings to explore,
neighbors who talk, a fountain you can wade in, and cars, motorcycles, bicycles and a
helicopter. See [ROADMAP.md](ROADMAP.md) for what is done and what comes next.

## Run it

1. Download **Godot 4.8 Standard** (not the .NET version) from
   <https://godotengine.org/download>. It is one file, with no installer.
2. Unzip this project somewhere easy to find.
3. Open Godot, click **Import**, choose the `project.godot` file in this folder,
   and confirm.
4. Press **F5** to play (on a Mac, **Cmd + B**), or click the play button at the
   top right.

## Controls

| Action | Key |
| --- | --- |
| Walk | W A S D or the arrow keys |
| Run | Hold Shift |
| Jump | Space |
| Look around | Mouse |
| Doors, saying hello, getting in and out of vehicles | E |
| Drive or ride | W gas, S brake, A D steer, Space handbrake, H horn, L lights |
| Fly the helicopter | W A S D, Space up, Shift down |
| Sound on or off | M |
| First-person view and back | V |
| Free the mouse | Esc, then click the window to go back |
| Hide or show the help text | F1 |
| Show frames per second | F3 |
| Graphics: low, medium, high | F4 |

## What to try

1. You start in the park, facing the Arch. Walk through it and up Fifth Avenue.
2. Find a door with a **dark green canopy, a house number and two small lamps**.
   Those are the 20 buildings you can enter. Press **E** to open the door.
3. Climb the stairs. Every floor has an apartment with a living room, kitchen,
   bathroom and one or two bedrooms. The fridge opens too.
4. Keep climbing until you reach the roof door.
5. Press **V** in small rooms. First-person view is easier there.
6. Press **F3** and run across the map. Aim for about 60. If it is lower, press
   **F4** until it is smooth.

The test level from milestone 1 is still here: open `scenes/test_level.tscn` and
press **F6** (on a Mac, **Cmd + R**).

## How the project fits together

Godot games are made of **nodes**, small parts that each do one job. A **scene**
is a saved tree of nodes. A **script** adds behavior to a node.

```
city.tscn                  the game
├── WorldEnvironment, Sun  sky, haze and light
├── Graphics               the F4 quality setting
├── Neighborhood           builds the whole city when the game starts
├── Interiors              loads the inside of buildings near you
├── Player                 an instance of player.tscn
│   ├── CollisionShape3D   the invisible capsule that bumps into things
│   ├── Model              the visible body
│   ├── Interactor         finds what E would use
│   └── CameraRig
│       └── Camera3D       what you see through
└── Hud                    the help text
```

| Script | Its one job |
| --- | --- |
| `scripts/player.gd` | Turns key presses into movement |
| `scripts/camera_rig.gd` | Follows the player and avoids walls |
| `scripts/character_model.gd` | Plays the walking, running and jumping animations |
| `scripts/graphics.gd` | The three graphics levels |
| `scripts/hud.gd` | The help text, the "E Open door" prompt and the F3 counter |
| `scripts/interaction/interactable.gd` | The base for anything you can use with E |
| `scripts/interaction/door.gd` | A door that swings open |
| `scripts/interaction/interactor.gd` | Picks the thing you are looking at |
| `scripts/city/city_builder.gd` | Turns `city/city.json` into a 3D city |
| `scripts/city/street_props.gd` | Shapes of lamps, benches, cars, trees |
| `scripts/city/enterable_building.gd` | The outside of a building you can enter |
| `scripts/city/interior_builder.gd` | Its floors, walls, stairs and rooms |
| `scripts/city/furniture.gd` | Shapes of the furniture |
| `scripts/city/interiors.gd` | Loads insides when you come close, removes them when you leave |
| `scripts/city/mesh_kit.gd` | Joins many small shapes into one fast one |
| `scripts/city/surfaces.gd` | Every material, by name |

The windows of the other 307 buildings are a trick: `shaders/facade.gdshader` works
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

## Run the automatic tests

The tests press the controls by themselves and measure the result, so they tell
you if a later change breaks something. Open one of these and press **F6** (on a
Mac, **Cmd + R**). Results appear in the **Output** panel. Leave the mouse and
keyboard alone while they run.

| Test | What it checks | Time in the editor |
| --- | --- | --- |
| `tests/movement_test.tscn` | Speeds, jumping, the camera | About 2 minutes |
| `tests/city_test.tscn` | Every roof and wall, and running across the map | About 5 minutes |
| `tests/interior_test.tscn` | Every door, room and staircase in all 20 buildings, up to the roof | About 15 minutes |

## Credits

- Map data: NYC Open Data. See `city/README.md`.
- The people and their movements: [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox),
  MIT License. See `assets/people/LICENSE.txt`.
- Sounds and voices were generated with ElevenLabs. See `tools/sounds`.
- The textures were made for this game by `tools/make_textures.py`.
