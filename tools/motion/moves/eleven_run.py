"""FIFA 11+ parts 1 and 3 (running drills) of MobilityElevenRun.swift. All drills stay in place (no travel), as in high-knees.
Partner drills show one figure. One-sided moments show the figure's LEFT leg (+X)."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

CONE = (.95, .45, .10)

def cone(name, x, y):
    return Thing(name, CONE).rod((x, y, 0), (x, y, .22), .085, .012, sides=16)

def keys(t, table):
    """table: [(t0, (a, b, ...)), ...] sorted, first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])

def swing_leg(b, i, h, **kw):
    """Leg by joint angles, blended at small h into the foot flat on the floor (so that the foot lands where it took off)."""
    b.leg(i, **kw); e = smooth(min(1, h / .3))
    A1 = b.ankle(i); M1 = b.rig.delta("foot." + i); A0 = V(SX[i] * .10, 0, b.ANKLE_H); M0 = rot_z(rad(SX[i] * 4))
    b.foot(i, mix(A0, A1, e), tilt=M0.to_quaternion().slerp(M1.to_quaternion(), e).to_matrix(), knee=FWD)

def run(b, t, flex, knee, arm, back_arm, hop=0.0, pitch=6, heel=12, elbow=85):
    """Running in place: the left leg swings in the first half, the right in the second."""
    p = (t * 2 + .5) % 1; sw = "L" if (t + .25) % 1 < .5 else "R"; st = "R" if sw == "L" else "L"; h = math.sin(math.pi * p)
    b.hips((SX[st] * .02 * h, 0, .848 + (.012 + hop) * h), pitch=pitch); b.spine(0, turn=SX[sw] * 4 * h)
    b.foot(st, (SX[st] * .10, 0), toe_out=4, heel=heel * h + 200 * hop * h, z=hop * h, knee=FWD)
    swing_leg(b, sw, h, flex=flex * h, knee=knee * h, ankle=-22 * h)
    b.arm(st, flex=arm * h, elbow=elbow, abduct=6); b.arm(sw, flex=-back_arm * h, elbow=elbow, abduct=6)

# ======================================================================================== part 1
@movement("eleven-run-straight", cycle=0.8, view=70)
def run_straight(b, t): run(b, t, 45, 75, 35, 25)            # an easy jog

def stand_right(b, roll=-2.5, side=0):
    b.hips((-.058, 0, .852), pitch=2, roll=roll); b.spine(0, side=side); b.foot("R", (-.085, 0), toe_out=6)

@movement("eleven-hip-out", cycle=2.6, view=20, balance=True)
def hip_out(b, t):
    # stand on the right leg: the left knee comes up to the front, turns out to the side, then the foot goes down
    fl, ab, ro, kn = keys(t, [(0, (0, 0, 0, 3)), (.22, (90, 4, 0, 95)), (.30, (90, 4, 0, 95)), (.48, (78, 50, 30, 95)), (.62, (78, 50, 30, 95)),
                              (.90, (6, 6, 0, 10)), (1, (0, 0, 0, 3))])
    stand_right(b, roll=-2.5 - 3 * ab / 50, side=2 * ab / 50)
    if fl < 4 and ab < 5: b.foot("L", (.10, 0), toe_out=4)
    else: b.leg("L", flex=fl, abduct=ab, rotate=ro, knee=kn, ankle=-10)
    for i in SIDES: b.arm(i, abduct=22, elbow=35, flex=8)

@movement("eleven-hip-in", cycle=2.6, view=20, balance=True)
def hip_in(b, t):
    # stand on the right leg: the left knee comes up out to the side, turns to the front, then the foot goes down
    fl, ab, ro, kn = keys(t, [(0, (0, 0, 0, 3)), (.22, (78, 50, 30, 95)), (.30, (78, 50, 30, 95)), (.48, (90, 2, -12, 95)), (.62, (90, 2, -12, 95)),
                              (.90, (6, 4, 0, 10)), (1, (0, 0, 0, 3))])
    stand_right(b, roll=-2.5 - 3 * ab / 50, side=2 * ab / 50)
    if fl < 4 and ab < 5: b.foot("L", (.10, 0), toe_out=4)
    else: b.leg("L", flex=fl, abduct=ab, rotate=ro, knee=kn, ankle=-10)
    for i in SIDES: b.arm(i, abduct=22, elbow=35, flex=8)

R_C = .70   # radius of the circle around the cone (the partner)
@movement("eleven-circle-partner", cycle=6.4, view=20, things=[cone("cone", 0, -R_C)], path="hips")
def circle_partner(b, t):
    # low side shuffle on a circle around a cone; the figure faces the cone all the time (8 shuffles to its left)
    n = 8; seg = min(n - 1, int(t * n)); u = t * n - seg
    a_lead = 2 * math.pi * (seg + smooth(min(1, u / .5))) / n        # the left foot leads in the first half of each shuffle
    a_trail = 2 * math.pi * (seg + smooth(max(0, (u - .5) / .5))) / n
    a_mid = (a_lead + a_trail) / 2
    C = V(0, -R_C, 0)
    def place(a, dx):
        # point at angle a on the circle (a = 0: the start, behind the cone; a grows to the figure's left), dx = offset to the figure's left
        r = rot_z(-a); return C + r @ V(0, R_C, 0) + r @ V(dx, 0, 0), -math.degrees(a)
    hb, yaw = place(a_mid, 0); hb = hb + rot_z(-a_mid) @ V(0, .05, 0)
    b.hips((hb.x, hb.y, .74), pitch=20, yaw=yaw); b.spine(4); b.neck(-16)
    for i, a, mv in (("L", a_lead, u < .5), ("R", a_trail, u >= .5)):
        p, y = place(a, SX[i] * .17)
        k = (u / .5) if i == "L" else ((u - .5) / .5)
        lift = .035 * math.sin(math.pi * min(1, max(0, k))) if mv else 0
        b.foot(i, (p.x, p.y), z=lift, toe_out=6, knee=rot_z(-a) @ FWD)
    for i in SIDES: b.arm(i, flex=35, abduct=14, elbow=70)

# the jump leaves the floor ("float" does not fit)
@movement("eleven-shoulder-contact", cycle=3.0, view=10, skip=("float",), path="hips")
def shoulder_contact(b, t):
    # two side shuffles to the figure's left, a side jump to the left (the right shoulder would meet the partner: here the left
    # side goes toward the partner), a soft landing on both feet, then shuffles back to the start
    T = [(0, (.14, -.14, .74, 0, 0)), (.10, (.36, -.14, .74, 0, 0)), (.20, (.36, .08, .74, 0, 0)), (.30, (.58, .08, .74, 0, 0)), (.38, (.58, .30, .74, 0, 0)),
         (.44, (.58, .30, .66, 0, 0)), (.53, (.84, .56, .97, .10, 15)), (.62, (1.08, .80, .66, 0, 0)), (.70, (1.08, .80, .74, 0, 0)),
         (.78, (.80, .80, .74, 0, 0)), (.85, (.80, .48, .74, 0, 0)), (.92, (.48, .48, .74, 0, 0)), (1, (.14, -.14, .74, 0, 0))]
    lx, rx, hz, air, roll = keys(t, T)
    cx = (lx + rx) / 2
    b.hips((cx, .06, hz), pitch=mix(22, 8, air * 10), roll=roll); b.spine(4, side=-roll * .5); b.neck(-15)
    jumping = .44 < t < .62
    for i, x in (("L", lx), ("R", rx)):
        nxt = keys(min(1, t + .01), T)[0 if i == "L" else 1]
        moving = abs(nxt - x) > 1e-4 and not jumping
        k = (t * 13.3) % 1
        z = air if jumping else (.03 * math.sin(math.pi * k) if moving else 0)
        b.foot(i, (x, 0), z=z, toe_out=6, heel=(25 * air * 10 if jumping else 0))
    for i in SIDES: b.arm(i, flex=35 - 20 * air * 10, abduct=14 + 60 * air * 10 * (1 if i == "L" else .3), elbow=70)

# footprints (y of the left foot, y of the right foot) after each step: 6 small quick steps forward, 6 back (a short form of
# "2 cones forward, 1 cone back"); one foot moves in each step, the other stays fixed on the floor
FB_STEPS = [(0, 0), (-.20, 0), (-.20, -.40), (-.60, -.40), (-.60, -.80), (-1.0, -.80), (-1.0, -1.0),
            (-.80, -1.0), (-.80, -.60), (-.40, -.60), (-.40, -.20), (0, -.20), (0, 0)]
@movement("eleven-forward-back", cycle=3.2, view=80, path="hips")
def forward_back(b, t):
    n = len(FB_STEPS) - 1; seg = min(n - 1, int(t * n)); u = t * n - seg; k = smooth(u); h = math.sin(math.pi * u)
    (l0, r0), (l1, r1) = FB_STEPS[seg], FB_STEPS[seg + 1]; fwd = seg < 6
    ly, ry = mix(l0, l1, k), mix(r0, r1, k)
    b.hips((0, (ly + ry) / 2 + .045, .80 + .01 * h), pitch=12); b.spine(2); b.neck(-6)
    for i, y0, y1 in (("L", l0, l1), ("R", r0, r1)):
        mv = abs(y1 - y0) > 1e-6
        b.foot(i, (SX[i] * .11, mix(y0, y1, k)), z=(.05 * h if mv else 0), toe_out=4, heel=(10 + (12 * h if mv else 0)))
    sw = "L" if abs(l1 - l0) > 1e-6 else "R"
    for i in SIDES: b.arm(i, flex=(-25 if i == sw else 25) * h * (1 if fwd else -1), elbow=85, abduct=8)

# ======================================================================================== part 3
@movement("eleven-run-across", cycle=0.7, view=70)
def run_across(b, t): run(b, t, 70, 100, 55, 40, pitch=8, heel=15)   # 75 to 80 % speed: bigger steps and arm swing

# a bound has a long time in the air ("float" does not fit)
@movement("eleven-bounding", cycle=1.4, view=75, skip=("float",))
def bounding(b, t): run(b, t, 85, 95, 60, 40, hop=.09, pitch=6, heel=10, elbow=90)

@movement("eleven-plant-cut", seconds=(.9, .5, .9, .4), view=0, balance=False, path="hips")
def plant_cut(b, s):
    # plant on the left (outside) foot out to the left side and push off to the right: hip and knee bent, the knee over the toes,
    # the trunk leans into the new direction (to the right)
    b.hips((mix(0, .12, s), mix(0, .02, s), mix(.82, .68, s)), pitch=mix(10, 22, s), roll=mix(0, -10, s), yaw=mix(0, -12, s))
    b.spine(mix(2, 4, s), side=mix(0, -6, s), turn=mix(0, -6, s)); b.neck(mix(-6, -12, s))
    b.foot("L", (mix(.11, .55, s), mix(0, -.05, s)), toe_out=mix(4, -10, s), heel=mix(0, 10, s))
    b.foot("R", (mix(-.11, -.02, s), mix(0, .10, s)), z=.06 * math.sin(math.pi * s), toe_out=6, heel=mix(0, 30, s))
    b.arm("L", flex=mix(0, -25, s), abduct=mix(8, 20, s), elbow=80); b.arm("R", flex=mix(0, 40, s), abduct=mix(8, 15, s), elbow=80)

if __name__ == "__main__": main()
