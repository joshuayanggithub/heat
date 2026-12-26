"""Shoulder external rotation (MobilityShoulderB.swift, list shoulderExternal). See shoulder_kit.py for the directions."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shoulder_kit import *

@movement("banded-shoulder-external-rotation", seconds=REP, view=-20, balance=True, things=[post(-.95, -.26)] + band("band") + towel())
def standing_er(b, s):
    stand(b); b.spine(0); b.neck(0); b.shoulders(back=6)
    low_turn(b, "L", mix(-54, 36, s)); hang(b, "R")
    return {"band": (b.grip("L"), V(-.92, -.26, 1.12)), "towel": under_arm(b)}

@movement("side-lying-shoulder-external-rotation", seconds=REP, view=10, things=mat_x() + small_db() + towel())
def side_er(b, s):
    # on the right side; the left arm is on top
    b.hips((0, 0, .175), roll=-90); b.spine(4, side=10); b.neck(0, side=8); b.shoulders(back=6)
    for i, f in (("L", 48), ("R", 40)): b.leg(i, flex=f, knee=80, ankle=-10)
    b.hand("R", (-.86, -.04, .05), palm=V(0, -.3, 1), along=V(-1, 0, 0), grip="open", elbow=V(0, -1, .3))
    low_turn(b, "L", mix(-50, 34, s))
    return {"db": b.hand_matrix("L"), "towel": under_arm(b)}

@movement("banded-shoulder-external-rotation-90", seconds=REP, view=40, things=[post(.42, -1.10, 1.5)] + band("band"))
def er_90(b, s):
    stand(b, fy=(.14, -.14), z=.845); b.spine(0); b.neck(0); b.shoulders(back=6)
    high_turn(b, "L", mix(0, 84, s)); hang(b, "R")
    return {"band": (b.grip("L"), V(.42, -1.07, 1.25))}

@movement("prone-shoulder-external-rotation-90", seconds=REP, view=55, skip=("float",),   # the body lies on the bench
          things=bench(top=.50, y0=-.62, y1=1.0) + small_db())
def prone_er(b, s):
    b.hips((0, .10, .618), pitch=90); b.spine(0); b.neck(-6); b.shoulders(back=8)
    for i in SIDES: b.leg(i, flex=0, abduct=3, knee=4, ankle=-45)
    high_turn(b, "L", mix(2, 80, s), ahead=0); b.arm("R", flex=78, abduct=4, elbow=20)
    return {"db": b.hand_matrix("L")}

TBL = 1.13
@movement("table-shoulder-external-rotation", seconds=REP, view=35,
          things=[Thing("seat", PAD).box((.38, .38, .06), (0, .02, .42), solid=True), Thing("seatpost", FRAME).box((.06, .06, .39), (0, .02, .195)).box((.44, .06, .04), (0, .02, .02)),
                  Thing("table", (.45, .38, .30), .8).box((.34, .46, .04), (.50, -.06, .930)), Thing("tableleg", FRAME).box((.06, .06, .91), (.56, -.02, .455)).box((.34, .30, .03), (.56, -.02, .015))] + small_db())
def table_er(b, s):
    b.hips((0, .02, .565), pitch=0); b.spine(0); b.neck(0); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (SX[i] * .14, -.40), toe_out=6)
    high_turn(b, "L", mix(2, 78, s), down=.62, ahead=.30); b.hand("R", (-.14, -.20, .665), palm=DOWN, along=FWD, grip="flat", elbow=V(-.6, .8, 0))
    if os.environ.get("DBG") and s in (0, 1): print("DBG", s, b.elbow("L"))
    return {"db": b.hand_matrix("L")}

@movement("banded-double-external-rotation", seconds=REP, view=15, balance=True, things=band("band"))
def double_er(b, s):
    stand(b); b.spine(0); b.neck(0); b.shoulders(back=mix(0, 12, s))
    for i in SIDES: low_turn(b, i, mix(-10, 44, s), palm_up=60)
    return {"band": (b.grip("L"), b.grip("R"))}

@movement("banded-diagonal-pull-up", seconds=REP, view=15, things=[post(-.85, -.12, .5)] + band("band"))
def diagonal_up(b, s):
    stand(b, fy=(-.04, .04)); b.spine(0, turn=mix(-10, 3, s)); b.neck(0); b.shoulders(back=mix(0, 8, s))
    at = mix(V(-.12, -.27, .93), V(.56, -.06, 1.72), s) + V(0, -.24 * math.sin(math.pi * s), 0)
    b.hand("L", at, palm=unit(mix(V(-.3, 1, .2), V(-.3, -1, 0), s)), along=unit(mix(V(-.6, -.3, -.8), V(.7, 0, .8), s)), elbow=V(.7, .3, -.6)); hang(b, "R")
    return {"band": (b.grip("L"), V(-.82, -.12, .18))}

WY = -.40
@movement("banded-wall-slide", seconds=(1.6, .5, 1.8, .4), view=140, balance=True, things=wall(WY) + band("band"))
def wall_slide(b, s):
    stand(b, fy=(-.02, -.02), pitch=2); b.spine(0); b.neck(mix(-2, -8, s)); b.shoulders(up=mix(0, 4, s), back=2)
    for i in SIDES:
        sx = SX[i]; b.hand(i, (sx * mix(.19, .24, s), WY + .030, mix(1.47, 1.86, s)), palm=V(-sx, 0, 0), along=unit(V(sx * mix(.06, .10, s), 0, 1)), grip="flat", elbow=V(sx * .25, -.7, -1))
    return {"band": (b.rig.head("wrist.L"), b.rig.head("wrist.R"))}

@movement("doorway-external-rotation-stretch", seconds=HOLD, view=-30, balance=True, things=[Thing("door", (.62, .55, .42)).box((.10, .12, 2.10), (.44, -.36, 1.05))])
def door_er(b, s):
    # the hand stays on the frame; the body turns away to the right
    a = mix(0, 34, s); b.hips((0, 0, .855), yaw=-a); b.spine(0, turn=-4 * s); b.neck(0); b.shoulders(back=4)
    for i in SIDES: b.foot(i, V(rot_z(rad(-a * .9)) @ V(SX[i] * .12, 0, 0))[:2], toe_out=8 - SX[i] * a * .9)
    b.hand("L", (.375, -.315, 1.13), palm=V(1, 0, 0), along=unit(V(.1, -1, .15)), grip="flat", elbow=V(.3, 1, -.6)); hang(b, "R")

@movement("stick-external-rotation-stretch", seconds=HOLD, view=60, things=mat() + [Thing("stick", (.62, .50, .34)).rod((-.52, 0, 0), (.14, 0, 0), .012)])
def stick_er(b, s):
    b.hips((0, .15, .118), pitch=-90); b.spine(0); b.neck(0); b.shoulders(back=6)
    for i in SIDES: b.foot(i, (SX[i] * .14, -.30), toe_out=5, knee=(SX[i] * .05, -.3, 1))
    low_turn(b, "L", mix(-10, 44, s), out_=.30); g = b.grip("L")
    h = g + V(-.40, 0, .0); b.hand("R", h, palm=V(0, 1, 0), along=UP, elbow=V(-1, .1, -.6))
    m = V(0, 0, 0); d = (g - b.grip("R")).normalized(); q = V(1, 0, 0).rotation_difference(d).to_matrix(); return {"stick": M4(q, g)}

if __name__ == "__main__": main()
