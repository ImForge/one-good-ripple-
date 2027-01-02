# How crashes work

Drive into a parked car, a bike, a wall, a lamp or a car in traffic, and both sides show it.
This folder does all of that, for every vehicle, without a hand-made "broken" version of anything.

## What happens, step by step

1. **Look ahead** (`crash_sense.gd`). Parked cars are only pictures with a solid box, parked bikes
   are frozen, and cars in traffic slide along a line. Hitting one of those is like hitting a
   wall. So every moving vehicle checks where it will be two frames from now. What it is about to
   touch becomes a real, loose body just in time.
2. **Push.** The physics engine (Jolt) shoves both away. A bike gets its own push: it is thrown
   forward and to the side, and its helping wheels let go, so it falls over.
3. **Feel.** The physics tells us where the two touched. How much our speed changed in that one
   frame says how hard it was.
4. **Show** (`damage.gd`). The hit becomes a dent and a mark with scratches.

| You see | How it works | Where |
| --- | --- | --- |
| Dents | A mesh is a list of corners. Corners near the hit move inward, less and less with distance, and a little noise crumples them. The normals turn too, so the light shows the folds. | `dents.gd` |
| Scratches, the other car's paint | A second, see-through layer is drawn over the paint. For every pixel it asks how far the nearest marks are, and draws stretched noise along the way things slid. | `shaders/crash/scratches.gdshader` |
| Cracked windows and holes | Lines around the hit, measured in angle (the legs) and in distance (the rings). Very hard hits leave out the pixels in the middle. | `shaders/crash/cracked_glass.gdshader` |
| Broken lamps, engine smoke | Hits near a lamp switch its light off. Hits on the nose take health from the engine: first white steam, then black smoke. Supercars have the engine in the back, so there it is the other way around. | `damage.gd` |
| Sparks, glass, a hubcap, trim | Particles and a few loose bodies. At most 24 lie around. | `crash_bits.gd` |
| A car alarm | The horn beeps and all turn signals blink for nine seconds. | `car_alarm.gd` |

People react too: the driver of a car you hit gets out and complains, bikers fly off and get up
again, and most people jump aside, but at high speed not everybody is quick enough. Hit something
hard on a bike and **you** fly off. Press **E** to pick up a bike that lies on the ground.

## Why it stays fast

- A car that was never hit costs nothing extra. The damage is made at the first hit.
- Bending 25,000 corners happens on another processor core (`WorkerThreadPool`). The dent shows
  up a few frames after the bang.
- Drawing a car from nothing takes about 55 ms on a computer. Cars close in front of you are drawn
  ahead of time (`knocked_car.gd`), which brings that down to about 10 ms.
- The main core waits for the others with `scripts/city/workers.gd`. Waiting any other way can hang the game.
- `wrecks.gd` clears cars you hit once you are 120 m away. Parked ones stand in their place again.

## Change it

- Softer or harder cars: `dent.depth` in `damage.gd`.
- More or fewer scratches: `limit` in `scratches.gdshader`.
- A new material outside on a car: add it to `METAL`, `GLASS` or `LAMPS` in `damage.gd`. Everything
  else counts as soft, like seats: it bends, but gets no scratches.
- Make something new leave a mark: `Damage.of(car).hit(where, way, speed)`, all in world space.
- Fix a car: `Damage.of(car).repair()`. Nothing in the game calls this yet.

Test it: `godot --headless --fixed-fps 60 res://tests/crash_test.tscn`
