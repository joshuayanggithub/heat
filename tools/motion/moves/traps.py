"""The trapezius: upper, middle and lower part (ExerciseCatalog group back, and MobilityShoulderB.swift). See shoulder_kit.py.
One-sided exercises show the figure's LEFT side. The mistakes are those of ExerciseGuideText.swift."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shoulder_kit import *
PULL = (1.2, .6, 1.8, .5)

def shrug_pose(b, up, side=0):
    """up: degrees for the left and the right shoulder blade. side: the trunk leans, the arms hang straight down."""
    r = {}
    for i, u in zip(SIDES, up):
        b.shoulders(up=u, back=4); b.arm(i, flex=2 + b.t("fwd"), abduct=7 + (.85 if i == "L" else -.85) * side, elbow=5 + b.t("bend"), pronate=90, grip="closed" if u is not None else "open")
        r["db" + i] = b.hand_matrix(i)
    return r

@movement("dumbbell-shrug", seconds=PULL, view=160, things=dumbbell("dbL") + dumbbell("dbR"), balance=True)
def shrug(b, s):
    stand(b); b.spine(0); b.neck(0); u = mix(-5, 24, s); return shrug_pose(b, (u, u))
mistake("dumbbell-shrug", 0, "The head goes forward", neck=34, view=90)
mistake("dumbbell-shrug", 1, "The elbows bend", bend=62, view=90)
mistake("dumbbell-shrug", 2, "The movement is short", range=.4)

@movement("one-arm-dumbbell-shrug", seconds=PULL, view=165, things=dumbbell("dbL"), balance=True)
def one_arm_shrug(b, s, side=0):
    stand(b); b.spine(0, side=side * s); b.neck(0); return shrug_pose(b, (mix(-5, 24, s), -2), side * s)
mistake("one-arm-dumbbell-shrug", 0, "The trunk leans to the side", fn=lambda b, s: one_arm_shrug(b, s, side=-26), view=180)
mistake("one-arm-dumbbell-shrug", 1, "The head tilts to the shoulder", fn=lambda b, s: (one_arm_shrug(b, s), b.neck(0, side=34 * s))[0], view=180)
mistake("one-arm-dumbbell-shrug", 2, "The elbow bends", bend=62, view=90)

PITCH = 48
@movement("incline-dumbbell-shrug", seconds=PULL, view=150, things=[Thing("cpad", PAD).box((.28, .07, .74), (0, -.175, 1.13), solid=True), Thing("frame", FRAME).box((.06, .06, .93), (0, -.10, .465)).box((.40, .06, .04), (0, -.10, .02)).box((.06, .60, .04), (0, -.10, .02))] + dumbbell("dbL") + dumbbell("dbR"))
def incline_shrug(b, s):
    tw, b.tw = b.tw, {}; at = V(0, .18, .72); b.hips(at, pitch=PITCH); pad = M4(rot_x(rad(PITCH)), at) @ Matrix.Translation(-b.hip0); b.tw = tw
    b.hips(at, pitch=PITCH); b.spine(0); b.neck(-14); b.shoulders(back=mix(-12, 20, s), up=mix(4, 2, s)); r = {"cpad": pad}
    for i in SIDES:
        b.foot(i, (SX[i] * .24, .42), heel=28, toe_out=6)
        b.arm(i, flex=PITCH + mix(4, -4, s), abduct=4 + b.t("open"), elbow=5 + b.t("bend"), pronate=90, grip="closed"); r["db" + i] = b.hand_matrix(i)
    return r
mistake("incline-dumbbell-shrug", 0, "The elbows bend and it becomes a row", bend=80, view=90)
mistake("incline-dumbbell-shrug", 1, "The shoulders go up to the ears", shrug=24, view=170)
mistake("incline-dumbbell-shrug", 2, "The chest comes off the pad", lean=-16, view=90)

def prone(b):
    b.hips((0, .10, .668), pitch=90 + 0); b.spine(0); b.neck(-6)
    for i in SIDES: b.leg(i, flex=0, abduct=3, knee=4, ankle=-45)
def raise_to(b, s, end, palm, back, up=0):
    """The left arm goes from hanging down to `end` on a round path, thumb up at the end."""
    prone(b); b.shoulders(back=mix(-6, back, s), up=mix(0, up, s)); b._clavicle("L", 0); S = b.shoulder("L"); r = .60 - b.t("near")
    a, e = V(.10, -.06, -1).normalized(), V(end).normalized(); q = a.rotation_difference(e); d = Quaternion((1, 0, 0, 0)).slerp(q, s) @ a
    p = unit(mix(V(-1, 0, 0), V(palm), s)); b.hand("L", S + d * r, palm=p, along=d, elbow=V(.5, .6, .2) if s > .5 else V(.4, .7, 0))
    b.shoulders(back=0); b.arm("R", flex=82, abduct=4, elbow=14); return {"db": b.hand_matrix("L")}
BN = dict(skip=("float",))                                             # the body lies on the bench
@movement("one-arm-prone-y-raise", seconds=PULL, view=140, things=bench(top=.55, y0=-.62, y1=1.0) + small_db(), **BN)
def y_raise(b, s): return raise_to(b, s, (.62, -.78, .10), (-.78, -.62, 0), 10)
mistake("one-arm-prone-y-raise", 0, "The shoulder goes up to the ear", shrug=26, view=160)
mistake("one-arm-prone-y-raise", 1, "The trunk turns to lift the arm", turn=-34, view=150)
mistake("one-arm-prone-y-raise", 2, "The elbow bends", near=.20, view=140)

@movement("one-arm-prone-t-raise", seconds=PULL, view=140, things=bench(top=.55, y0=-.62, y1=1.0) + small_db(), **BN)
def t_raise(b, s): return raise_to(b, s, (1, .02, .08), (0, -1, 0), 20)
mistake("one-arm-prone-t-raise", 0, "The shoulder goes up to the ear", shrug=26, view=160)
mistake("one-arm-prone-t-raise", 1, "The trunk turns to lift the arm", turn=-34, view=150)
mistake("one-arm-prone-t-raise", 2, "The elbow bends", near=.20, view=140)

def tower(y, h): return [Thing("tower", FRAME).box((.10, .10, h), (0, y - .12, h / 2)).box((.60, .40, .05), (0, y - .12, .025))]
HR = V(.10, -1.20, 1.72)
@movement("one-arm-high-cable-row", seconds=PULL, view=140, things=tower(-1.20, 2.0) + [Thing("pul", STEEL).rod(HR - V(.012, 0, 0), HR + V(.012, 0, 0), .05)] + short_bar("h", .055) + line("cable"))
def high_row(b, s):
    stand(b, z=.845, pitch=4, fy=(.16, -.14)); b.spine(0, turn=mix(-6, 4, s)); b.neck(-3); b.shoulders(back=mix(-14, 18, s))
    b._clavicle("L", 0); S = b.shoulder("L"); d = unit(HR - S)
    at = mix(S + d * .60, V(.27, -.06, 1.33 - b.t("low")), s); b.hand("L", at, palm=unit(mix(V(-1, 0, 0), V(-.6, .2, -.6), s)), along=unit(mix(d, V(-.1, -1, .45), s)), elbow=V(mix(.3, .9, s), .8, mix(-.6, -.2, s)))
    b.shoulders(back=0); hang(b, "R"); return {"h": b.hand_matrix("L"), "cable": (b.grip("L"), HR)}
mistake("one-arm-high-cable-row", 0, "The shoulder goes up to the ear", shrug=26, view=170)
mistake("one-arm-high-cable-row", 1, "The trunk turns open", turn=48, view=170)
mistake("one-arm-high-cable-row", 2, "The hand pulls down to the hip", low=.32, view=110)

YP = V(-.25, -1.05, .16)
@movement("one-arm-cable-y-raise", seconds=PULL, view=150, things=[Thing("tower", FRAME).box((.10, .10, 1.7), (-.25, -1.17, .85)).box((.60, .40, .05), (-.25, -1.17, .025)), Thing("pul", STEEL).rod(YP - V(.012, 0, 0), YP + V(.012, 0, 0), .05)] + short_bar("h", .055) + line("cable"))
def cable_y(b, s):
    stand(b, z=.850, pitch=3, fy=(.10, -.10)); b.spine(0); b.neck(-2); b.shoulders(back=mix(-4, 10, s)); b._clavicle("L", 0); S = b.shoulder("L")
    a, e = unit(V(-.28, -.62, -.70)), unit(V(.55, -.34, .80)); q = a.rotation_difference(e); d = Quaternion((1, 0, 0, 0)).slerp(q, s) @ a
    b.hand("L", S + d * (.60 - b.t("near")), palm=unit(mix(V(-.9, .3, 0), V(-.75, -.5, .3), s)), along=d, elbow=V(.6, .7, -.3)); b.shoulders(back=2); hang(b, "R")
    return {"h": b.hand_matrix("L"), "cable": (b.grip("L"), YP)}
mistake("one-arm-cable-y-raise", 0, "The shoulder goes up to the ear", shrug=26, view=170)
mistake("one-arm-cable-y-raise", 1, "The lower back arches", round=-24, view=90)
mistake("one-arm-cable-y-raise", 2, "The elbow bends", near=.20, view=150)

@movement("suitcase-carry", cycle=1.2, view=20, things=dumbbell("dbL"))
def suitcase(b, t, side=0, drop=0):
    # walking in place, two short steps in one cycle; the trunk stays upright
    b.hips((0, 0, .835 + .012 * math.cos(4 * math.pi * t)), yaw=3 * math.sin(2 * math.pi * t)); b.spine(0, side=side); b.neck(0, side=-.4 * side)
    for i, ph in (("L", t), ("R", (t + .5) % 1)):
        if ph < .6: y, z = mix(-.14, .14, ph / .6), b.ANKLE_H
        else: u = (ph - .6) / .4; y, z = mix(.14, -.14, smooth(u)), b.ANKLE_H + .06 * math.sin(math.pi * u)
        b.foot(i, (SX[i] * .11, y, z), toe_out=5)
    b.shoulders(back=8, up=2 - drop); b.arm("L", flex=2, abduct=10 + .85 * side, elbow=5, pronate=90, grip="closed"); b.shoulders(back=6); b.arm("R", abduct=8 - .85 * side, elbow=8); return {"dbL": b.hand_matrix("L")}
mistake("suitcase-carry", 0, "The trunk leans to the weight", fn=lambda b, t: suitcase(b, t, side=24), view=0)
mistake("suitcase-carry", 1, "The trunk leans away from the weight", fn=lambda b, t: suitcase(b, t, side=-24), view=0)
mistake("suitcase-carry", 2, "The shoulder hangs down", fn=lambda b, t: suitcase(b, t, drop=22), view=0)

BAR_Z = 2.42
def frame(): return [Thing("pbar", STEEL).rod((-.78, 0, BAR_Z), (.78, 0, BAR_Z), .016), Thing("pframe", FRAME).box((.07, .07, BAR_Z + .06), (.80, 0, (BAR_Z + .06) / 2)).box((.07, .07, BAR_Z + .06), (-.80, 0, (BAR_Z + .06) / 2))]
@movement("scapular-pull-up", seconds=(1.0, .8, 1.4, .5), view=165, things=frame(), skip=("float",), path="hips")       # hanging from the bar
def scap_pull(b, s):
    """The arms stay straight: the hips go to the height at which the hands reach the bar."""
    def pose(z): b.start(); b.hips((0, .02, z), pitch=mix(0, -5, s)); b.neck(mix(0, -4, s)); b.shoulders(up=mix(20, -10, s), back=mix(0, 8, s)); b._clavicle("L", 26); return (V(.30, 0, BAR_Z - .085) - b.shoulder("L")).length
    lo, hi = 1.0, 1.8
    for _ in range(20): m = (lo + hi) / 2; lo, hi = (m, hi) if pose(m) > .538 - b.t("near") else (lo, m)
    for i in SIDES: b.leg(i, flex=6 + b.t("kick"), knee=14 + b.t("kick"), ankle=-25)
    for i in SIDES: b.hand(i, V(SX[i] * .30, 0, BAR_Z), palm=FWD, along=UP, elbow=V(SX[i] * .8, .4, -1))
mistake("scapular-pull-up", 0, "The elbows bend and it becomes a pull-up", near=.20, view=165)
mistake("scapular-pull-up", 1, "The legs swing", kick=60, view=90)

@movement("upper-trap-stretch", seconds=HOLD, view=20, things=[Thing("seat", PAD).box((.40, .40, .06), (0, .02, .42), solid=True), Thing("seatpost", FRAME).box((.06, .06, .39), (0, .02, .195)).box((.44, .06, .04), (0, .02, .02))])
def trap_stretch(b, s):
    # the head goes to the right; the left hand holds the seat, so the left shoulder stays down
    b.hips((0, .02, .565)); b.spine(0, side=-3 * s); b.neck(8 * s, side=-46 * s, turn=10 * s); b.shoulders(up=-6)
    for i in SIDES: b.foot(i, (SX[i] * .14, -.40), toe_out=6)
    b.arm("L", flex=-6, abduct=8, elbow=8, grip="closed")
    m = b.rig.world("head") @ b.rig.rest["head"].inverted(); p = m @ V(.055, .0, 1.70); R = m.to_3x3()
    b.hand("R", p + R @ V(.02, 0, .03), palm=R @ V(-.5, 0, -1), along=R @ V(1, 0, -.5), grip="open", elbow=V(-1, -.1, .5))

if __name__ == "__main__": main()
