# How to write a movement

Each movement is a short function in `moves/<file>.py` that poses the figure for one moment. The library is `movekit.py`
(read it completely; it is short). Four working examples are in `moves/examples.py`.

    ./move.sh -p moves/legs.py goblet-squat front-squat      # builds, checks, and makes out/check/<id>.png

The picture has two rows (start, peak) and three views (your `view`, the left side, the back). **Look at each picture** with the
Read tool; the checks do not see everything.

## Rules

1. The id is the id in the catalog (`ExerciseCatalog.swift`, or `MobilityCatalog.swift`). Muscle colours come from the catalog.
2. The movement must agree with the text of the exercise in the app: `ExerciseGuide.swift`, `ExerciseGuideText.swift`, or the
   `steps` in `MobilityCatalog.swift`. `s = 0` is the start position, `s = 1` the end of the working part (or the deepest point).
3. What does not move in real life does not move here: feet flat and fixed, back on the bench, hands fixed on the floor, a bar with a fixed distance
   between the hands. Compute such points one time, outside `s`, or from the thing they hold.
4. A bar, handle or dumbbell must be in the closed hands. Give the hand the grip point (`b.hand(side, at, ...)`) or give the thing
   the place of the hand (`b.grip(side)` or `b.hand_matrix(side)`).
5. Machines: only the parts that touch the body or explain the movement (seat, back pad, roller, foot plate, handles, cable, one column). Simple boxes and rods.
   Parts that would hide the body from the main view: put them behind or give them `alpha=.35`. Mark seats and pads that carry the body with `solid=True`.
6. Seats: the hip joint is about 0.115 above a seat and 0.118 above a bench or floor on which the figure lies on its back.
   Standing hip height is 0.861 (`b.HIP_H`), thigh 0.41, shank 0.38, upper arm 0.29, forearm 0.25, ankle 0.073 above the sole. The figure is 1.70 m tall.
7. Joint angles must be human. The library reports limits, but a normal range is smaller: do not lock elbows or knees at 0 with force (use 3 to 6), keep a neutral
   spine in lifts, no rounded back in hinges.
8. Tempo: 1.5 to 2 s down, short pause, 1 to 1.5 s up, 0.4 to 0.7 s rest. Holds and stretches: 1.5 s into the position, 1.5 s hold, 1.5 s out.
   Walking, jumping, skipping: use `cycle=` with `pose(b, t)`, t from 0 to 1, and the last pose must be the first.
   For a movement with left and right in turn, show one side only, unless the change of sides is the exercise.
9. Print must be `OK`. Use `skip=("name",)` only if the check does not fit (for example `float` in a jump) and say why in a comment.
10. Edit only your own file. If you need something in `movekit.py`, put a helper in your own file; report library faults at the end.
11. Do not run other heavy programs, no simulators, no Blender windows, no git commands. `move.sh` waits if another author builds.

Tips: `b.hips` first, then `b.spine`, `b.neck`, `b.shoulders`, then legs and arms. `b.leg` and `b.arm` use joint angles and fit hanging or free limbs; `b.foot`
and `b.hand` fit limbs with a fixed place. `b.chest(p)` tells where a point of the standing rest pose is now. Hands on the floor: `b.hand(i, (x, y, .018), palm=DOWN,
along=FWD, grip="flat")`. Lying face down is `pitch=90`: then the feet point backward (`b.leg(..., ankle=-50)`), or stand on the toes with `b.foot(..., heel=..)`.
A foot on the toes with the body horizontal (plank, push-up): use `b.leg` with `ankle=` about 0 and put the hips so that the toes touch the floor.

## Mistakes

`mistake("back-squat", 0, "The knees fall in", knees_in=35)` after the correct movement writes `back-squat~0.motion`. The app shows it next to mistake 0 of
the guide. The names of the sizes are in `movekit.mistake`. Make the fault clear (a user must see it in one second), but possible for a body. Choose the
`view` that shows the fault. Not each mistake can be seen (grip pressure, breathing): then make none.
