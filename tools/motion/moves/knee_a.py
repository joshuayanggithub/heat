"""Knee physiotherapy, first stage (MobilityMoreKneeA.swift). Low load: no deep loaded bend, no twisting.
One-sided moves show the figure's LEFT leg (+X); the app mirrors the figure for the right side (the text says "right")."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

TOWEL = (.86, .84, .78)
LIE_Y, LIE_Z = .15, .118           # middle of the hips when the figure lies on its back (as on_back in mobility.py)

def lie(b, neck=10):
    b.hips((0, LIE_Y, LIE_Z), pitch=-90); b.spine(0); b.neck(neck)
def arms_down(b):
    for i in SIDES: b.arm(i, abduct=14, elbow=6, pronate=180)
def roll(r, name="towel"):
    """A rolled towel along X. Its centre is at the origin; the pose puts it on the floor under the knee (see under_knee)."""
    return Thing(name, TOWEL).rod((-.11, 0, 0), (.11, 0, 0), r, sides=24)
def under_knee(b, i, r, up=.05):
    """lowerleg01 is the top of the shin bone; the back of the knee is a little toward the hip (+Y)."""
    k = b.knee(i); return Matrix.Translation(V(k.x, k.y + up, r))
def lying_leg(b, i, knee, ankle_z, ankle=0):
    """Leg of a figure on its back: knee bend given; the hip flexion is found so that the ankle is at height ankle_z."""
    lo, hi = -5.0, 120.0
    for _ in range(26):
        m = (lo + hi) / 2; b.leg(i, flex=m, knee=knee, ankle=ankle)
        lo, hi = (m, hi) if b.ankle(i).z < ankle_z else (lo, m)
    b.leg(i, flex=(lo + hi) / 2, knee=knee, ankle=ankle); return (lo + hi) / 2

A0 = K0 = None   # ankle and knee-joint heights of a straight lying leg (the back of the leg on the floor)
def straight(b):
    global A0, K0
    if A0 is None:
        lie(b); b.leg("L", flex=0, knee=3); A0, K0 = b.ankle("L").z, b.knee("L").z
    return A0, K0
def leg_on_roll(b, i, rise, ankle_z, ankle=0):
    """Lying leg with the knee joint `rise` above its straight place (a roll under it) and the ankle at height ankle_z."""
    a0, k0 = straight(b); lo, hi = -5.0, 60.0
    for _ in range(24):                                   # the thigh angle gives the knee height
        m = (lo + hi) / 2; b.leg(i, flex=m, knee=m)
        lo, hi = (m, hi) if b.knee(i).z < k0 + rise else (lo, m)
    fl = (lo + hi) / 2; lo, hi = 0.0, 120.0
    for _ in range(24):                                   # the knee bend gives the ankle height
        m = (lo + hi) / 2; b.leg(i, flex=fl, knee=m, ankle=ankle)
        lo, hi = (m, hi) if b.ankle(i).z > ankle_z else (lo, m)
    b.leg(i, flex=fl, knee=max(3, (lo + hi) / 2), ankle=ankle)
# ======================================================================================== quad set
QS_R = .028
@movement("quad-set", seconds=(1.2, 1.8, 1.0, .8), things=mat() + [roll(QS_R)], view=80, path=False)
def quad_set(b, s):
    a0, k0 = straight(b); b.start(); lie(b)
    b.leg("R", flex=0, knee=3, ankle=6)
    # the knee rests on the small roll; the squeeze pushes the knee down into it, the toes come up and the heel lifts a little
    leg_on_roll(b, "L", 2 * QS_R - mix(0, .016, s), a0 + mix(0, .022, s), ankle=mix(0, 14, s))
    arms_down(b)
    return {"towel": under_knee(b, "L", QS_R, .03)}

# ======================================================================================== heel slide
@movement("heel-slide", seconds=(1.8, .8, 1.8, .6), things=mat(), view=80)
def heel_slide(b, s):
    a0, k0 = straight(b); b.start(); lie(b)
    b.leg("R", flex=0, knee=3, ankle=6)
    lying_leg(b, "L", knee=mix(3, 95, s), ankle_z=a0, ankle=mix(4, -8, s))    # the heel stays on the floor; comfortable range only
    arms_down(b)

# ======================================================================================== short-arc quad
SA_R = .075
@movement("short-arc-quad", seconds=(1.4, 1.4, 2.0, .6), things=mat() + [roll(SA_R, "roll")], view=80)
def short_arc_quad(b, s):
    a0, k0 = straight(b); b.start(); lie(b)
    b.leg("R", flex=0, knee=3, ankle=6)
    # the thigh lies on the big roll and does not move; the heel goes from the floor up until the knee is straight
    leg_on_roll(b, "L", 2 * SA_R, mix(a0, 1.0, s), ankle=mix(0, 14, s))
    arms_down(b)
    return {"roll": under_knee(b, "L", SA_R)}

# ======================================================================================== straight-leg raise
@movement("straight-leg-raise-supine", seconds=(1.6, 1.2, 1.8, .6), things=mat(), view=75)
def slr(b, s):
    lie(b, neck=12)
    b.foot("R", (-.10, LIE_Y - .42), toe_out=4, knee=V(0, -.2, 1))      # the other knee is bent, the foot flat
    b.leg("L", flex=mix(0, 22, s), knee=3, ankle=14)                     # locked knee; up to the height of the other knee
    arms_down(b)

# ======================================================================================== standing band hamstring curl
POST = (.10, -.50)
@movement("standing-band-hamstring-curl", seconds=(1.2, .4, 2.4, .6), view=70, balance=True,
          things=[Thing("post", FRAME).box((.08, .08, .22), (POST[0], POST[1] - .03, .11)), Thing("wall", (.80, .80, .78), .35).box((.06, 1.4, 2.1), (-.53, 0, 1.05))]
          + line("band", .008, RUBBER))
def band_curl(b, s):
    b.hips((-.05, .0, .853), roll=-2, pitch=2); b.spine(0); b.neck(-4)
    b.foot("R", (-.09, 0), toe_out=5)
    b.leg("L", flex=mix(0, -3, s), knee=mix(6, 88, s), ankle=mix(0, -10, s))
    b.hand("R", (-.50 + .03, -.05, 1.15), palm=V(-1, 0, 0), along=UP, grip="flat", elbow=V(.2, .4, -1))
    b.arm("L", abduct=10, elbow=10, pronate=90)
    F = b.rig.delta("foot.L"); at = b.ankle("L") + F @ V(0, -.045, .0)   # the loop sits on the front of the ankle
    return {"band": (at, V(POST[0], POST[1], .17))}

if __name__ == "__main__": main()
