# How a person moves, looks and fights

This explains the parts behind the character, so you can change them yourself.

## Walking and running

`player.gd` decides **where** the body goes. `character_model.gd` decides **how it looks**.

- Each walk and run is a recording of a real person, and we know how fast that person went
  (`assets/people/paces.json`, in meters per second). If you go faster than the recording,
  it plays faster by the same amount. That is why the feet don't slide.
- `walk` is used up to 2.6 m/s, `run` up to 4.2 and `sprint` above that. Every recording
  puts its feet down at the same part of the step, so one can fade into the next.
- A body has weight: `ground_acceleration` (getting going) is lower than `braking`
  (stopping). Higher numbers feel snappier, lower ones heavier. Try them in the Inspector.

## Fighting

The punches are recordings of boxers. Boxers hop all over the mat, but in the game the
hips stay above one spot, so the feet used to skate. Now `tools/people/build_motions.gd`
does this for every fight move:

1. The **upper body** follows the recording.
2. The **feet stand still** on two spots (`FEET`). Hips, knee and ankle make a triangle
   whose three sides we know, so the law of cosines says how far the knee must bend. This
   is called *inverse kinematics*, or IK.
3. Every move **begins and ends in the same guard**, so any punch can follow any other.

Left click, clicked again and again: jab, cross, hook, uppercut. F: a front kick, then a
high one. When a hit lands, both people freeze for 0.05 to 0.09 seconds
(`CharacterModel.freeze`). Almost every fighting game does this, and it makes a hit feel heavy.

To look at any movement without playing:

    godot res://tools/people/motion_sheet.tscn -- sheet.png punch_left kick_high

## Not getting stuck

All in `player.gd`:

| Function | What it solves |
| --- | --- |
| `_climb_step` | Curbs and steps up to 0.36 m are climbed by walking |
| `_find_detour` | Push against a bench or a tree for 0.2 s and you walk around it. A wall still stops you |
| `_get_unstuck` | Every direction blocked at once? You are put on the nearest free spot |

## The player's body, hair and outfit

The player starts as one of the Rocketbox people. That model is made of 7,000 flat triangles,
which shows at the shoulders. Two scripts make him better, in this order:

1. `tools/people/sculpt_player.py` changes the **shape**, with Blender as a Python library:
   - The cap comes off. There was no head under it, so a skull closes the hole.
   - Jeans, sleeves and waist get narrower. Every point knows which bone it follows, so we
     measure how far it is from that bone and make that distance smaller.
   - Every triangle is divided in four and rounded. Now there are 30,000 of them.
   - 1,500 small cards are planted on the head. Each one is a strip with painted hair on it,
     see-through between the hairs. Many cards together look like real hair.
   - It measures how much sky every spot can see. A spot in a fold sees little.
2. `tools/people/dress_player.py` paints the **pictures**: colors, the logo, the weave of the
   cloth, and darker folds where little sky is seen. Change `MAIN`, `PANEL`, `LOGO`, `JEANS`
   or `HAIR` at the top, run it, and open Godot again.

Farther away, Godot shows him with fewer triangles by itself, so the extra detail costs
something only up close.

To start all over: in `tools/people`, run `npm run build -- player`, then the two scripts.
To look at the result: `godot res://tools/people/portrait.tscn -- OUT.png player`.
