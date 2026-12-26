"""Athletes 18: A-skip, B-skip, C-skip (MobilityAthletes18.swift). In place, cycle=, one skip for each leg in turn
(the left leg works in the first half). Based on run_in_place / skips in mobility.py."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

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

Z = (0, 5, 0, 0, 0)
# working leg: (flex, knee, ankle, abduct, rotate) over one stride; p = 0 the foot leaves the floor, p = 1 it lands under the hip
A_KEYS = [(0, Z), (.15, (40, 80, 10, 0, 0)), (.42, (90, 98, 22, 0, 0)), (.58, (88, 96, 22, 0, 0)), (.85, (30, 32, 5, 0, 0)), (1, Z)]
B_KEYS = [(0, Z), (.14, (40, 80, 10, 0, 0)), (.32, (86, 98, 15, 0, 0)), (.50, (76, 14, 8, 0, 0)), (.56, (72, 12, 6, 0, 0)),
          (.68, (46, 10, 4, 0, 0)), (.80, (16, 8, 0, 0, 0)), (.92, (-4, 8, 0, 0, 0)), (1, Z)]
C_KEYS = [(0, Z), (.14, (40, 80, 10, 0, 0)), (.28, (78, 96, 12, 4, 4)), (.46, (64, 96, 12, 50, 45)), (.56, (64, 96, 12, 50, 45)),
          (.72, (80, 96, 12, 4, 4)), (.88, (30, 32, 5, 0, 0)), (1, Z)]

def skip_drill(b, t, table, pc, side_arms=0):
    """pc: the moment of the stride that the pictures show (t = 0 left leg, t = 0.5 right leg)."""
    q = t * 2 + pc; sw = "L" if int(q) % 2 == 0 else "R"; st = "R" if sw == "L" else "L"; p = q % 1
    flex, knee, ankle, abduct, rotate = keys(p, table)
    hop = .04 * math.sin(math.pi * min(1, max(0, (p - .04) / .38)))     # the small hop on the standing foot, while the knee goes up
    h = math.sin(math.pi * p)
    b.hips((SX[st] * .02 * h, 0, .846 + hop + .006 * h), pitch=3, roll=SX[st] * 1.5 * h); b.spine(0, turn=SX[sw] * 4 * h); b.neck(-2)
    b.foot(st, (SX[st] * .10, 0), toe_out=4, heel=8 * h + 160 * hop, z=hop, knee=FWD)
    swing_leg(b, sw, h, flex=flex, knee=knee, ankle=ankle, abduct=abduct, rotate=rotate)
    b.arm(st, flex=50 * h, elbow=88, abduct=6 + side_arms * h); b.arm(sw, flex=-35 * h, elbow=88, abduct=6 + side_arms * h)

# skip "float": a skip has a short time in the air (as "skips" in mobility.py)
@movement("a-skip", cycle=1.0, view=70, skip=("float",), path="kneeL")
def a_skip(b, t): skip_drill(b, t, A_KEYS, .5)

@movement("b-skip", cycle=1.3, view=75, skip=("float",), path="footL")
def b_skip(b, t): skip_drill(b, t, B_KEYS, .53)

@movement("c-skip", cycle=1.3, view=0, skip=("float",), path="kneeL")
def c_skip(b, t): skip_drill(b, t, C_KEYS, .51, side_arms=16)

if __name__ == "__main__": main()
