# Ripple Pass

A snowy mountain road for the cars, with an old bridge over a gorge and a small steam
train. It was built to try out eleven graphics techniques. This page explains every one
of them: what it is, how it works here, where the code is, and what a phone gets.

## How to get there and what to do

1. In the park, a few steps ahead of where you start, stands a wooden signpost. Press **E**.
   Your cash, pockets, health, ripples and the time of day come along.
2. Three mountain cars stand on the road. Get in, and drive down the road.
3. The road leads to the **old bridge**. Drive onto it and keep going. A little past the
   middle it starts to groan, and then it falls apart behind you.
4. If you stop, you fall. After a few seconds the mountain rescue puts you back on the road.
5. Barriers close the road afterwards. Drive around the north end of the gorge instead.
   When you are more than 75 m away for 24 seconds, a crew builds the bridge up again.
6. Near the west end of the bridge is a lookout with a red box. Its **plunger** breaks the
   bridge while you watch.
7. The **train** waits 16 seconds at Gorge Halt. Take a seat and ride once around.
8. **F6** shows the next weather: snow, then a blizzard. By itself it changes every few
   minutes.
9. Warm your hands at the **campfire** near the cars: sitting there makes you healthier. Climb the
   **sled hill** behind it and ride down. **W** leans forward, **S** brakes. Say hello to the
   hikers, and see how close you get to the **deer** along the road before they run.
10. The red cans next to the signpost fill the tanks. The same signpost takes you home.

## The eleven techniques

### 1. Procedural modeling: building it bolt by bolt
"Procedural" means that code makes the shape, and nobody draws it by hand. A function adds
boxes, bars and plates to a list of triangles, one part after another. A loop can then
place twenty bolts in a row just as easily as one.
- Code: `rugged_parts.gd` (the car), `mountain_bridge.gd`, `mountain_train.gd`, `bolts.gd`
- Phone: the same shapes.

### 2. Displacement: pushing flat ground into mountains
The land starts as flat squares made of a grid of points. A picture, the *height map*,
stores one height per spot. The graphics card moves every point up by that height.
- Code: `vertex()` in `shaders/mountain/land.gdshader`. `tools/mountain/bake_land.gd`
  invents the heights once and saves them, so the game does not have to.
- What you drive on uses the same heights, and a test measures that both match.
- Phone: squares far away switch to fewer points sooner.

### 3. GPU instancing: 9,000 pines
Asking the graphics card to draw something costs time, even for a small thing. Instancing
sends one tree and a list of places, and says: draw this at all of them. The trees are
grouped in squares, and a whole square takes one request.
- Code: `pines.gd` (a `MultiMeshInstance3D` for every 64 m square) and `bolts.gd`
- Far trees have fewer branches. Only the 14 trunks nearest to you are solid.
- Phone: all 9,000 pines. The simpler tree starts nearer.

### 4. PBR materials: plastic turns into iron
PBR means *physically based rendering*. Two numbers describe a surface: **metal** (does it
reflect like a mirror, in its own color?) and **roughness** (how blurry is that mirror?).
Polished steel is metal 1.0 and roughness 0.2. A tire is 0.0 and 0.9.
- Code: the table in `mountain_look.gd` and `shaders/mountain/iron.gdshader`, which adds
  rust, dirt and snow
- The city: car paint has a clear layer of lacquer now (`scripts/city/surfaces.gd`).
- Phone: the same numbers, but no lacquer on the city's cars. It costs a second reflection.

### 5. Shadow mapping: so the car does not float
The world is drawn a second time, from the sun, and only the distances are kept. When a
spot is farther from the sun than that picture says, something stands in between: shadow.
- Code: the `Sun` in `scenes/mountain.tscn`, and `_fit_shadows()` in `mountain.gd`
- Phone: shadows reach less far. Under the car lies a soft dark patch that replaces the
  finer shading (SSAO) of the PC version.

### 6. Image-based lighting: noon turns into evening
Light does not only come from the sun, but from the whole sky. The sky is used as a
picture that lights everything. When it turns orange, the shadows and the chrome do too.
- Code: the `Environment` in `scenes/mountain.tscn`, moved by `scripts/city/day_time.gd`
- Phone: the same, mixed with some even light, because shade came out too dark.

### 7. Slope masking: snow only where it can rest
For every dot, the shader looks which way the ground faces. Flat ground gets snow, steep
ground stays rock. Noise makes the edge ragged.
- Code: `fragment()` in `land.gdshader`. `iron.gdshader` uses the same rule, so snow also
  lies on roofs and girders, and more of it after a blizzard.
- Phone: the same rule.

### 8. Volumetric light: air in the gorge
Air with mist in it catches light. The PC version divides the space in front of the camera
into small boxes and works out how much light each one catches.
- Code: `gorge_air.gd`
- **Phone: a simpler version.** Its renderer has no volumetric fog. Soft see-through
  sheets of light hang in the gorge instead. Low graphics on a PC have less of it too.

### 9. Ray marching: smoke that is not balloons
For each dot on the screen, a ray walks through a box of air in small steps and adds up how
thick the smoke is there. At each step it also looks toward the sun, so the smoke shades
itself.
- Code: `shaders/mountain/smoke.gdshader` and `ray_smoke.gd`, for the train, the chimney
  and the dust cloud of the bridge
- **Phone: 10 steps, not 28.** It is the same smoke, but grainier.

### 10. GPU particles: the blizzard
The graphics card moves every flake by itself. Flakes that leave the box around you come
back in on the other side, so there is always snow, without millions of flakes.
- Code: `shaders/mountain/blizzard_wind.gdshader` and `mountain_weather.gd`
- PC: 2,600, 6,000 or 11,000 flakes, by graphics level. **Phone: 900, 1,600 or 2,600**, and
  each a bit bigger.

### 11. Procedural destruction: the bridge breaks
Random points are thrown onto the road. Each one owns the area that is closer to it than to
any other point. Those areas (*Voronoi cells*) look like broken concrete. Every chunk gets
its real weight, and the physics engine does the rest.
- Code: `fracture.gd` and `mountain_bridge.gd`
- The cracks are worked out while loading, so the game does not stutter when it breaks.
- **Phone: 5 chunks for each piece of road, not 11.**

## The other files

| File | What it does |
| --- | --- |
| `mountain.gd` | Puts all parts together, and rescues you |
| `land_map.gd`, `land.gd` | The saved heights, and the land, road and ice made from them |
| `mountain_car.gd` | The mountain car: a normal car with another body, and snow spray |
| `mountain_places.gd` | Railway, viaducts, lodge, halt, lookout, poles |
| `mountain_stop.gd`, `trip.gd` | The signpost, and the way between the two scenes |
| `mountain_life.gd` | The campfire, the sled hill, the hikers and the cabins |
| `sled_ride.gd`, `deer.gd` | The sled you can ride, and the herd |
| `train_seat.gd`, `use_spot.gd` | Things you use with E |

To change the shape of the land, edit `tools/mountain/bake_land.gd` and run
`godot --headless --path . --script res://tools/mountain/bake_land.gd`.

## What is not perfect

- The city starts fresh when you come back: chats, favors and parked cars are not kept,
  because the game cannot save yet.
- Nobody has measured the speed on a real phone or on a GTX 1650. In a phone-sized test
  the computer drew up to about 550,000 triangles in up to about 700 requests per picture.
  If that is too slow, press F4 first.
