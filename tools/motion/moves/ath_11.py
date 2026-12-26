"""Athletes 11: crunch, medicine-ball sit-up, sit-up with twist and throw (floor core, from dead-bug, glute-bridge, medicine-ball-throw)."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

def clamp01(x): return max(0., min(1., x))
def keyed(t, keys):
    """Values at time t from a list of (time, dict); smooth between two keys."""
    for (t0, a), (t1, c) in zip(keys, keys[1:]):
        if t <= t1: u = smooth(clamp01((t - t0) / (t1 - t0))); return {k: mix(a[k], c[k], u) for k in a}
    return dict(keys[-1][1])

HIP_Z = .118                                                    # hip joints above the floor when lying on the back
FEET_Y = -.40
BALL = lambda: [Thing("ball", (.55, .25, .15)).ball((0, 0, 0), .11)]
MB_WALL = [Thing("wall", (.30, .32, .36), .5).box((1.4, .06, 2.2), (0, -2.55, 1.1))]
CHEST, REACH, OVER = V(0, -.21, 1.28), V(0, -.52, 1.38), V(0, -.06, 1.98)   # ball centre, in the standing rest pose of the chest

def feet(b, lift=0):
    for i in SIDES:
        if lift: b.foot(i, (SX[i] * .12, FEET_Y + .05 * lift / .12, b.ANKLE_H + lift), toe_out=4, knee=V(SX[i] * .1, -.3, 1))
        else: b.foot(i, (SX[i] * .12, FEET_Y), toe_out=4, knee=V(SX[i] * .1, -.3, 1))

def sit(b, u, turn=0, lift=0, rnd=0):
    """u = 0: lying on the back; u = 1: sitting upright on the floor. The pelvis stays on the floor."""
    w = smooth(u); curl = 30 * math.sin(math.pi * clamp01(u * 1.15))
    b.s = u
    b.hips((0, 0, mix(HIP_Z, .088, w)), pitch=mix(-90, -22, w))
    b.spine(mix(0, 8, w) + .4 * curl + rnd * w, turn=turn, upper=mix(0, 10, w) + curl + rnd * w)
    b.neck(mix(14, 6, w) + .6 * curl - .5 * rnd * w); b.shoulders(back=4); feet(b, lift)

def ball_hands(b, local):
    """Both hands hold the ball at the sides; local = ball centre in the rest pose of the chest."""
    c3 = b.chest().to_3x3(); ball = b.chest(local); hi = clamp01((local.z - 1.40) / .5)
    for i in SIDES:
        x = c3 @ V(SX[i], 0, 0)
        b.hand(i, ball + .125 * x, palm=-x, along=c3 @ V(0, mix(-.45, 0, hi), mix(.9, 1, hi)),
               elbow=c3 @ V(SX[i] * mix(.5, 1, hi), mix(.3, 0, hi), mix(-1, -.1, hi)), grip="open")
    return ball

# ---------- crunch ----------
@movement("crunch", seconds=(1.2, 1.0, 1.4, .6), things=mat(), view=70)
def crunch(b, s):
    b.hips((0, 0, HIP_Z), pitch=-90); b.spine(3 * s, upper=mix(0, 40, s)); b.neck(mix(14, 22, s)); b.shoulders(back=mix(4, 0, s))
    feet(b)
    for i in SIDES: b.arm(i, flex=mix(6, 30, s), abduct=8, elbow=6, pronate=90)

mistake("crunch", 0, "The lower back comes off the floor", lean=34, view=90)
mistake("crunch", 1, "The chin pushes onto the chest", neck=48, view=90)
mistake("crunch", 2, "The movement goes too fast", seconds=(.35, .05, .35, .1))

# ---------- medicine-ball sit-up ----------
@movement("medicine-ball-sit-up", seconds=(2.2, .5, 2.4, .6), things=mat() + BALL(), view=70, path="ball")
def medicine_ball_sit_up(b, s, forward=False):
    u = clamp01(s / .65); p = smooth(clamp01((s - .65) / .35)); sit(b, u)
    top = V(0, -.50, 1.42) if forward else OVER
    return {"ball": ball_hands(b, mix(CHEST, top, p))}

mistake("medicine-ball-sit-up", 0, "The back drops to the floor fast", seconds=(2.2, .5, .7, .8))
mistake("medicine-ball-sit-up", 1, "The ball goes forward, not up", fn=lambda b, s: medicine_ball_sit_up(b, s, forward=True), view=90)
mistake("medicine-ball-sit-up", 2, "The lower back arches at the top", round=-12, view=90)

# ---------- sit-up, twist and throw ----------
def _k(u, turn, p): return dict(u=u, turn=turn, x=p.x, y=p.y, z=p.z)
SIDE_L = V(.12, -.27, 1.18); SIDE_R = V(-.12, -.27, 1.18)
TWT = [(0, _k(1, 0, REACH)), (.04, _k(1, 0, REACH)), (.12, _k(1, 0, CHEST)), (.30, _k(0, 0, CHEST)), (.36, _k(0, 0, CHEST)),
       (.52, _k(1, 0, CHEST)), (.60, _k(1, 40, SIDE_L)), (.70, _k(1, -40, SIDE_R)), (.78, _k(1, 0, CHEST)), (.86, _k(1, 0, REACH)), (1.0, _k(1, 0, REACH))]

@movement("sit-up-twist-throw", cycle=5.0, things=mat() + MB_WALL + BALL(), view=55, path="ball")
def sit_up_twist_throw(b, t, arms_only=False, feet_up=False, rnd=0):
    # the ball leaves the hands at t = 0.86, hits the wall in front and comes back into the hands at t = 0.04
    k = keyed(t, TWT); local = V(k["x"], k["y"], k["z"]); turn = k["turn"]
    if arms_only: local = local + V(.10 * turn / 40, 0, 0); turn *= .15
    lift = .12 * smooth(clamp01((k["u"] - .2) / .6)) if feet_up else 0
    sit(b, k["u"], turn=turn, lift=lift, rnd=rnd); ball = ball_hands(b, local)
    f = (t - .86) % 1
    if f < .18:
        u = f / .18; d = 1 - abs(2 * u - 1); w = V(0, -2.40, 1.05)
        ball = mix(ball, w, d) + V(0, 0, .35 * d * (1 - d) * 4 * (1 - d))
    return {"ball": ball}

mistake("sit-up-twist-throw", 0, "Only the arms move in the turn", fn=lambda b, t: sit_up_twist_throw(b, t, arms_only=True), view=20)
mistake("sit-up-twist-throw", 1, "The feet come off the floor", fn=lambda b, t: sit_up_twist_throw(b, t, feet_up=True), view=90)
mistake("sit-up-twist-throw", 2, "The back becomes very round at the top", fn=lambda b, t: sit_up_twist_throw(b, t, rnd=30), view=90)

if __name__ == "__main__": main()
