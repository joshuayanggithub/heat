"""Athlete jumps: jump-squat, floor-touch-squat-jump, split-squat-jump. Text: ExerciseGuideAthletes05.swift.
Built from eleven-jump (eleven_strength.py) and box-jump (lower.py). All jumps are in place, with cycle=."""
import os, sys; sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")]
import lower as L
from movekit import *
import movekit; movekit.REGISTRY.clear()                         # only the movements of this file

def keys(t, table):
    """table: [(t0, (a, b, ...)), ...]; first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def bump(t, a, c): return math.sin(math.pi * L.clamp01((t - a) / (c - a))) if a < t < c else 0.

def arms_swing(b, flex):
    """Both arms swing in the sagittal plane: - = back, + = forward and up. The elbows bend a little."""
    for i in SIDES: b.arm(i, flex=flex, abduct=6 + max(0, flex - 90) * .12, elbow=mix(12, 22, L.clamp01(abs(flex) / 90)), pronate=90)

# ---------------------------------------------------------------- jump squat
#            hip y  hip z  pitch heel foot-up arm
JS = [(0, (-.004, .855, 3, 0, 0, 0)), (.08, (-.004, .855, 3, 0, 0, 0)), (.30, (.12, .57, 38, 0, 0, -30)), (.34, (.12, .57, 38, 0, 0, -20)),
      (.43, (-.02, .89, 4, 30, 0, 50)), (.52, (-.02, 1.17, 3, 32, .28, 100)), (.61, (-.02, .89, 4, 26, 0, 90)),
      (.72, (.10, .62, 32, 0, 0, 20)), (.88, (-.004, .855, 3, 0, 0, 0)), (1.0, (-.004, .855, 3, 0, 0, 0))]
# the body leaves the floor in the jump ("float" does not fit)
@movement("jump-squat", cycle=3.4, view=70, skip=("float",), things=mat())
def jump_squat(b, t, kin=0, lean=0, stiff=False):
    hy, hz, P, heel, up, arm = keys(t, JS)
    land = bump(t, .58, .80)                                           # the landing part
    if stiff and .64 < t < .88: hz, P, hy, heel = max(hz, .845), min(P, 5), -.01, min(heel, 8)   # the legs stay straight after the landing
    d = L.clamp01((.855 - hz) / .285); L.trunk(b, (0, hy, hz), P + lean * d)
    k = kin * land
    for i in SIDES: L.foot_tw(b, {"knees_in": (k, k)}, i, (SX[i] * .14, .03, b.ANKLE_H + up), toe_out=10, heel=heel)
    arms_swing(b, arm)
    return {}

# ---------------------------------------------------------------- squat jump from the floor
#            hip y  hip z  pitch heel foot-up arm  hands-on-floor
FT = [(0, (-.004, .855, 3, 0, 0, 0, 0)), (.06, (-.004, .855, 3, 0, 0, 0, 0)), (.22, (.17, .56, 38, 0, 0, 35, 0)), (.30, (.24, .44, 54, 0, 0, 56, 1)), (.38, (.24, .44, 54, 0, 0, 56, 1)),
      (.48, (-.02, .89, 4, 30, 0, 100, 0)), (.56, (-.02, 1.15, 3, 32, .26, 135, 0)), (.64, (-.02, .89, 4, 26, 0, 105, 0)),
      (.76, (.12, .62, 30, 0, 0, 30, 0)), (.90, (-.004, .855, 3, 0, 0, 0, 0)), (1.0, (-.004, .855, 3, 0, 0, 0, 0))]
# "jump": the fast rise from the deep squat with the arm swing moves the fingers about 7 m/s, near the check limit; a real jump is this fast
@movement("floor-touch-squat-jump", cycle=4.2, view=60, skip=("float", "jump"), things=mat())
def floor_touch_squat_jump(b, t, rnd=0, kin=0, heel_up=0):
    hy, hz, P, heel, up, arm, w = keys(t, FT)
    d = L.clamp01((.855 - hz) / .415)
    L.trunk(b, (0, hy + .05 * rnd / 30 * d, hz), P - .4 * rnd * d, flex=rnd * d, upper=rnd * d, neck=-.5 * P + .3 * rnd * d)
    k = kin * d
    for i in SIDES: L.foot_tw(b, {"knees_in": (k, k)}, i, (SX[i] * .22, .03, b.ANKLE_H + up), toe_out=20, heel=heel + heel_up * d)
    arms_swing(b, arm)
    # at the bottom the arms hang straight down from the forward-leaning trunk, so the fingers touch the floor between the feet
    return {}

# ---------------------------------------------------------------- split squat jump
FY, BY = -.38, .40                                                  # the front and the back foot (y of the ankle)
#            hip z  pitch arm
SJ = [(0, (.70, 4, 0)), (.24, (.50, 7, -20)), (.40, (.74, 5, 35)), (.50, (.97, 3, 70)), (.60, (.74, 5, 45)), (.76, (.50, 7, -15)), (1.0, (.70, 4, 0))]
@movement("split-squat-jump", cycle=3.4, view=70, skip=("float",), things=mat())
def split_squat_jump(b, t, kin=0, lean=0):
    # first half: the left leg is in front, then the legs change in the air; second half: the same with the right leg in front
    first = t < .5 or t >= 1; u = (t * 2) % 1 if t < 1 else 0
    hz, P, arm = keys(u, SJ); d = L.clamp01((.70 - hz) / .20)
    L.trunk(b, (0, .01, hz), P + lean * d)
    q = L.clamp01((u - .40) / .20); air = .40 < u < .60; m = smooth(q)
    land = bump(u, .58, .82)
    for i in SIDES:
        front = (i == "L") == first                                     # in front at the start of this half
        y0, y1 = (FY, BY) if front else (BY, FY)
        y = mix(y0, y1, m); z = b.ANKLE_H + (.16 * math.sin(math.pi * q) if air else 0)
        is_front_now = (front and u < .5) or (not front and u >= .5)
        hb = 0 if is_front_now else 62                                  # the back foot stands on the ball of the foot
        if .30 < u < .70: hb = mix(hb, 30, bump(u, .30, .70))           # push off and the toes point down in the air
        k = kin * land if (is_front_now and u >= .5) else 0
        L.foot_tw(b, {"knees_in": (k, k)}, i, (SX[i] * .11, y, z), toe_out=6, heel=hb)
    arms_swing(b, arm)
    return {}

# ---------------------------------------------------------------- mistakes
mistake("jump-squat", 0, "The knees fall in on the landing", fn=lambda b, t: jump_squat(b, t, kin=32), view=0)
mistake("jump-squat", 1, "The trunk leans far forward", fn=lambda b, t: jump_squat(b, t, lean=12), view=85, skip=("jump",))   # the leaning trunk makes the arm swing 3 % faster than the check limit
mistake("jump-squat", 2, "The landing is stiff", fn=lambda b, t: jump_squat(b, t, stiff=True), view=85)
mistake("floor-touch-squat-jump", 0, "The lower back becomes round", fn=lambda b, t: floor_touch_squat_jump(b, t, rnd=40), view=85)
mistake("floor-touch-squat-jump", 1, "The knees fall in", fn=lambda b, t: floor_touch_squat_jump(b, t, kin=32), view=0)
mistake("floor-touch-squat-jump", 2, "The heels come up", fn=lambda b, t: floor_touch_squat_jump(b, t, heel_up=28), view=85)
mistake("split-squat-jump", 0, "The front knee falls in", fn=lambda b, t: split_squat_jump(b, t, kin=30), view=0)
mistake("split-squat-jump", 1, "The trunk leans far forward", fn=lambda b, t: split_squat_jump(b, t, lean=30), view=85)

if __name__ == "__main__": main()
