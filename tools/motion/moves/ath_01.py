"""Athletes 01: trap-bar-deadlift, one-leg-dumbbell-deadlift, box-squat."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

def shoulder_mid(b): return (b.shoulder("L") + b.shoulder("R")) / 2

# ---------- trap bar: hexagonal frame around the body, handles along Y at x = +-HX, plates on sleeves along X ----------
HX = .285
def trap_bar(name="tbar"):
    """Origin = middle between the two handles (at the height of the handles and of the sleeves)."""
    f = Thing(name, STEEL); p = Thing(name + ":Plate", BLACK, .35)
    hexa = [(-.20, -.30), (.20, -.30), (.40, 0), (.20, .30), (-.20, .30), (-.40, 0)]
    for k in range(6):
        (x0, y0), (x1, y1) = hexa[k], hexa[(k + 1) % 6]; f.rod((x0, y0, 0), (x1, y1, 0), .016)
    for k in (-1, 1):
        f.rod((k * HX, -.08, 0), (k * HX, .08, 0), .016)                             # handle
        f.rod((k * HX, -.08, 0), (k * .30, -.30 + .03, 0), .014).rod((k * HX, .08, 0), (k * .30, .30 - .03, 0), .014)
        f.rod((k * .40, 0, 0), (k * .46, 0, 0), .03).rod((k * .46, 0, 0), (k * .78, 0, 0), .025)   # collar and sleeve
        p.rod((k * .47, 0, 0), (k * .52, 0, 0), .225, sides=40)
    return [f, p]

def trunk(b, at, pitch, flex=0, neck=None, roll=0):
    b.hips(at, pitch=pitch, roll=roll); b.spine(flex); b.neck(-.5 * pitch if neck is None else neck)

def hinge_to(b, grip_y, grip_z, pitch, ahead, reach, neck, back=6, flex=0):
    """Put the hips so that the middle of the shoulders is `ahead` of the grip line and `reach` above it."""
    trunk(b, V(0, 0, 1), pitch, flex=flex, neck=neck); b.shoulders(back=back); rel = shoulder_mid(b) - V(0, 0, 1)
    sh = V(0, grip_y - ahead, grip_z + math.sqrt(max(reach ** 2 - ahead ** 2, .01))); at = sh - rel
    trunk(b, at, pitch, flex=flex, neck=neck); return at

@movement("trap-bar-deadlift", seconds=(1.6, .4, 1.9, .8), things=trap_bar(), balance=True, view=60)
def trap_bar_deadlift(b, s, rnd=0):
    # s = 0: plates on the floor, hips back and knees bent; s = 1: stand tall. The handles go straight up beside the middle of the foot.
    bar = V(0, -.03, mix(.225, .78, s)); k = smooth(s) ** 1.3
    hinge_to(b, bar.y, bar.z, mix(68, 0, k) - .6 * rnd * (1 - s) ** 2, ahead=mix(.08, -.04, s), reach=.575, neck=mix(-12, 0, s), back=8, flex=rnd * (1 - s) ** 2)
    for i in SIDES: b.foot(i, (SX[i] * .13, .0), toe_out=8)
    for i in SIDES: b.hand(i, bar + V(SX[i] * HX, 0, 0), palm=across(i), along=DOWN, elbow=V(SX[i] * .25, 1, 0))
    return {"tbar": bar}

mistake("trap-bar-deadlift", 0, "The lower back becomes round", fn=lambda b, s: trap_bar_deadlift(b, s, rnd=38), view=85)
mistake("trap-bar-deadlift", 1, "The knees fall in", knees_in=(32, 4), view=0)
mistake("trap-bar-deadlift", 2, "The heels come up", heel=(20, 0), view=85)

# ---------- one-leg dumbbell deadlift: stand on the LEFT leg, dumbbell in the RIGHT hand ----------
def tilt_hips(b, at, pitch, roll=0, open_=0):
    """Hips with an extra turn about the long axis of the trunk (open_ + = the right hip goes up)."""
    M = rot_x(rad(pitch)) @ rot_z(rad(open_)) @ rot_y(rad(roll)); e = M.to_euler('YXZ')
    b.hips(at, pitch=deg(e.x), roll=deg(e.y), yaw=deg(e.z))

@movement("one-leg-dumbbell-deadlift", seconds=(2.0, .3, 1.7, .5), things=dumbbell("db"), view=80, balance=True)
def one_leg_db_deadlift(b, s, open_=0, free_knee=0, rnd=0):
    p = mix(0, 74, s)
    tilt_hips(b, (.075, mix(0, .17, s), mix(.848, .79, s)), p, roll=2.5, open_=open_ * s)
    b.spine(mix(0, 4, s) + rnd * s, upper=mix(0, 4, s) + rnd * s); b.neck(-p * .45)
    b.shoulders(back=6)
    b.foot("L", (.10, 0), toe_out=4)
    b.leg("R", flex=mix(0, -4, s) + free_knee * .55 * s, knee=mix(3, 6, s) + free_knee * s, ankle=mix(0, -20, s))
    shR = b.shoulder("R"); g = shR + V(-.02, -.03, -.575)
    b.hand("R", g, palm=V(1, 0, 0), along=DOWN, elbow=V(-.3, 1, 0))
    b.arm("L", flex=p * .9, abduct=12, elbow=14)
    return {"db": b.hand_matrix("R")}

mistake("one-leg-dumbbell-deadlift", 0, "The hips turn open", fn=lambda b, s: one_leg_db_deadlift(b, s, open_=30), view=180)
mistake("one-leg-dumbbell-deadlift", 1, "The free leg bends and drops", fn=lambda b, s: one_leg_db_deadlift(b, s, free_knee=70), view=85)
mistake("one-leg-dumbbell-deadlift", 2, "The back becomes round", fn=lambda b, s: one_leg_db_deadlift(b, s, rnd=34), view=85)

# ---------- box squat: barbell on the back, sit lightly on a box ----------
BOX_TOP, BOX_Y = .40, .44
BOX = [Thing("box", (.30, .22, .14)).box((.46, .40, BOX_TOP), (0, BOX_Y, BOX_TOP / 2), solid=True)]

@movement("box-squat", seconds=(2.0, .5, 1.5, .7), things=barbell() + BOX, balance=True, view=60)
def box_squat(b, s):
    lean = mix(3, 40, s); b.hips((0, mix(-.004, .29, s), mix(.855, BOX_TOP + .115, s)), pitch=lean); b.spine(0); b.neck(-.4 * lean)
    b.shoulders(back=12)
    bar = b.chest((0, .127, 1.415)); c = b.chest().to_3x3()
    for i in SIDES:
        b.foot(i, (SX[i] * .21, .0), toe_out=24)
        b.hand(i, bar + V(SX[i] * .36, 0, 0), palm=c @ V(0, -.95, -.3), along=c @ V(0, -.3, .95), elbow=c @ V(SX[i] * .3, .55, -1))
    return {"bar": bar}

mistake("box-squat", 0, "The trunk rocks back on the box", lean=-26, view=85)
mistake("box-squat", 1, "The knees fall in", knees_in=34, view=0)
mistake("box-squat", 2, "The lower back becomes round on the box", round=28, view=85)

if __name__ == "__main__": main()
