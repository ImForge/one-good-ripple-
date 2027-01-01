# The eleven techniques, all over the city

[Ripple Pass](../mountain/README.md) was the place to try out eleven graphics techniques.
This folder brings every one of them to the whole city. This page says what each one is, where
you can see it, which file does it, and what a phone gets.

One rule holds for all of them: **the city is big, and a phone is small.** So each technique only
works around you. When you walk on, it moves along. `craft.gd` starts everything.

## Try it in five minutes

1. Walk up to a fire hydrant or a mailbox and look at the **bolts**.
2. Get into a car and drive into that **hydrant**. Water shoots up for 40 seconds.
3. Throw a trash bag at a **shop window**. Or punch a **bench** until it breaks.
4. Press **F7** until it is winter, walk across a lawn, and look back at your **tracks**.
5. Press **F6** until the **blizzard** comes.
6. Look for **steam** over the manholes and **smoke** over the roofs.
7. Sit on a bench and hold Space until evening: the lamps light up the **air**.

## The techniques

### 1. Procedural modeling: bolt by bolt
Code makes the shape, and nobody draws it. `ironwork.gd` has a small plan for every kind of
thing: a hydrant gets 6 bolts around its foot and 8 around its hat, a bench has a screw in
every slat. Together that would be about 58,000 bolts. Only those within 15 m (phone: 9 m)
really exist.

### 2. Displacement: flat ground gets a shape
The ground of the map is flat triangles. `lawns.gd` lays a net of small squares over every lawn near
you, and the graphics card moves the corners of that net up and down (`pile()` in
`shaders/surface.gdshader`, in the part called `LAWN`). In summer these are soft bumps, in
winter drifts up to about 30 cm deep.

Your tracks use the same trick. There is a small picture (256 × 256 dots) of the ground around
you. Every step and every wheel paints a dot into it, and where the picture is bright, the snow is
pushed down. *Phone: the squares are 1.2 m wide instead of 0.8 m.*

### 3. GPU instancing: draw one thing many times
Telling the graphics card "draw this" costs time, no matter how small the thing is. With a
`MultiMesh` you say it once and add a list of places. All bolts are one such job, so are all
soft shadows, and all cones of light under the lamps.

### 4. PBR materials: plastic turns into iron
PBR means "physically based rendering". A material gets numbers that describe a real surface.
- **metallic**: does light bounce off as from metal, or as from paint?
- **roughness**: is that reflection sharp or blurry?
- **normal map**: tiny bumps, here the grain of cast iron.

`surfaces.gd` has three new ones: `iron` (lamps, fire escapes, bins), `enamel` (painted things
like mailboxes) and `steel` (bolts). The setting `rust` eats into all three in different
places on every object. Rust is rough and no metal anymore, just like in real life.

### 5. Shadow mapping, and shade where things touch
The sun looks at the city from its side and remembers what it sees first (the shadow map).
Everything behind that is in shadow. The game already had this, but it is expensive, so phones only have it
close by. `contact_shade.gd` adds a soft dark patch under people, cars, benches
and lamps. That patch is what makes your eyes believe that something stands on the ground.

### 6. Image-based lighting: the sky is a lamp
Things in the shade aren't black, because the sky lights them. By day, two thirds of that light
now come from the picture of the sky itself (it was 40 percent), so a red evening turns every shady wall a
little red. It is one line in `day_time.gd`: `ambient_light_sky_contribution`.

### 7. Slope masking: snow lies only where it can
The shader asks every dot of a surface which way it faces. Up: snow can lie here. Sideways or down: it
can't. Snow used to lie on the ground, on roofs and on cars. Now it also lies on benches,
mailboxes, lamps, awnings, fire escapes, stone ledges and chimneys. In the other seasons the
same question decides where **moss** grows on roofs and old stone.

### 8. Volumetric light: air you can see
On a computer `city_air.gd` fills the streets with very thin fog, and the sun and the lamps shine into
it. Medium graphics have it now too, and mornings and evenings have more of it. *Phones can't do that.
They get soft sheets of light between the trees and a cone under every lamp close by.* Indoors, dust
floats in the daylight.

### 9. Ray marching: smoke you could fly through
For every dot of the picture a ray walks through the smoke in small steps, and adds up how thick it is.
It is the same shader as on the mountain. It costs the most of all eleven, so `city_smoke.gd`
only has five clouds (phone: two) and moves them to the chimneys and manholes closest to you.

### 10. GPU particles: the blizzard
The graphics card moves every flake by itself. `gale.gd` brings the blizzard of the
mountain to the city, as a new kind of weather in winter. Sparks, dust and the water of a
broken hydrant are in `bursts.gd`.

### 11. Procedural destruction: it breaks by itself
Nobody made the broken pieces. `shatter.gd` puts random points into a thing. Every point owns the
space closest to it, and the shape is cut along the borders (Voronoi cells). Then real physics takes
over. `breakables.gd` knows what can break and how hard you have to hit it:

| Thing | Punching | Driving |
|---|---|---|
| Shop window | 1 punch | yes |
| Trash bin, planter, newspaper boxes | 2 to 5 | yes |
| Bench, parking meter, mailbox | 4 to 8 | yes |
| Hydrant, lamps | no | yes, when fast enough |

Breaking things costs a ripple, because people see it. Everything is repaired when you are more than
105 m away for a while.

## What it costs

Measured with the phone renderer on a computer without a graphics card, before and after, in
the same four places (night street, evening corner, snowy park, shop window):

| | Before | After |
|---|---|---|
| Draw calls | 759 to 1,304 | 755 to 1,316 |
| Triangles | 387,000 to 641,000 | 381,000 to 658,000 |
| Memory | 463 to 504 MB | 472 to 512 MB |

People and cars walk in and out of the picture, so small differences are chance. These numbers say
nothing about how long the graphics card needs for one dot of smoke. **That can only be
tried on a real phone.**

## How to add something

- **Another thing that can break:** add its name to `KINDS` in `breakables.gd`, and call
  `breakables.add(...)` where it is built. `_scatter` in `city_builder.gd` shows how.
- **Bolts for it:** add its plan to `_plan` in `ironwork.gd`.
- **Snow on a material:** give it `"gets_snow": 0.9` in `surfaces.gd`. Only for things outside!

Test: `godot --headless --fixed-fps 60 res://tests/craft_test.tscn` (add `-- --phone` for the phone version).
