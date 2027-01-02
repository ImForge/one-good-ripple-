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

## The outfit

`tools/people/dress_player.py` paints it. Change `MAIN`, `PANEL`, `STRIPE` or `JEANS` at the
top, run it, and open Godot again.
