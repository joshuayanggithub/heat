"""Four example movements: standing with a bar, on a bench, seated at a cable machine, on the floor."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

@movement("back-squat", seconds=(2.0, .3, 1.5, .7), things=barbell(), balance=True)
def back_squat(b, s):
    lean = mix(3, 34, s); b.hips((0, mix(-.004, .20, s), mix(.855, .375, s)), pitch=lean); b.spine(0); b.neck(-.4 * lean)
    b.shoulders(back=12)
    bar = b.chest((0, .127, 1.415)); c = b.chest().to_3x3()
    for i in SIDES:
        b.foot(i, (SX[i] * .185, .03), toe_out=22)
        b.hand(i, bar + V(SX[i] * .33, 0, 0), palm=c @ V(0, -.95, -.3), along=c @ V(0, -.3, .95), elbow=c @ V(SX[i] * .3, .55, -1))
    return {"bar": bar}

mistake("back-squat", 0, "The knees fall in", knees_in=38, view=0)
mistake("back-squat", 1, "The heels come up", heel=24, view=80)
mistake("back-squat", 2, "The lower back becomes round", round=42, view=80)

@movement("dumbbell-bench-press", seconds=(1.8, .3, 1.4, .6), things=bench() + dumbbell("dbL") + dumbbell("dbR"), view=50)
def dumbbell_bench_press(b, s):
    b.hips((0, 0, .43 + .118), pitch=-90); b.shoulders(back=10); r = {}
    for i in SIDES:
        b.foot(i, (SX[i] * .30, -.47), toe_out=12, knee=(SX[i] * .25, -.4, 1))
        th, o = rad(mix(7, 98, s)), rad(58); b._clavicle(i, 0)
        E = b.shoulder(i) + b.UPPER * (math.cos(th) * UP + math.sin(th) * V(SX[i] * math.sin(o), -math.cos(o), 0))
        b.hand(i, E + V(0, 0, b.FORE + .085) + V(0, -.027, 0), palm=FWD, along=UP, elbow=E - b.shoulder(i) + V(SX[i] * .002, 0, 0)); r["db" + i] = b.grip(i)
    return r

mistake("dumbbell-bench-press", 0, "The elbows point straight out", elbows_out=2.5, view=15)
mistake("dumbbell-bench-press", 2, "The shoulders roll forward at the top", shoulders_forward=(20, 0), view=90)
def dumbbell_bench_press_hips_up(b, s):
    """Mistake 3: the hips go up off the bench; the arched back keeps the shoulders on it."""
    b.hips((0, 0, .43 + .118 + .08 * s), pitch=-90); b.spine(-12 * s); b.shoulders(back=10); r = {}
    for i in SIDES:
        b.foot(i, (SX[i] * .30, -.47 + .12 * s), toe_out=12, knee=(SX[i] * .25, -.4, 1))
        th, o = rad(mix(7, 98, s)), rad(58); b._clavicle(i, 0)
        E = b.shoulder(i) + b.UPPER * (math.cos(th) * UP + math.sin(th) * V(SX[i] * math.sin(o), -math.cos(o), 0))
        b.hand(i, E + V(0, 0, b.FORE + .085) + V(0, -.027, 0), palm=FWD, along=UP, elbow=E - b.shoulder(i) + V(SX[i] * .002, 0, 0)); r["db" + i] = b.grip(i)
    return r
mistake("dumbbell-bench-press", 3, "The hips come off the bench", fn=dumbbell_bench_press_hips_up, view=90)

@movement("lat-pulldown", seconds=(1.5, .3, 1.8, .6), view=30, things=short_bar(half=.52) + line("cable") + pulley_post(y=-.16, height=2.3, pulley_z=2.2)[1:]
          + [Thing("machine", FRAME).box((.09, .09, 2.26), (0, -1.05, 1.13)).box((.07, .99, .07), (0, -.60, 2.28)).box((.09, 1.25, .05), (0, -.45, .025)).box((.05, .05, .60), (0, -.62, .30)).box((.05, .36, .04), (0, -.45, .66)),
             Thing("seat", PAD).box((.38, .36, .06), (0, .02, .425), solid=True).rod((-.27, -.29, .66), (.27, -.29, .66), .055), Thing("post", FRAME).box((.06, .06, .40), (0, .02, .20))])
def lat_pulldown(b, s):
    lean = mix(6, 16, s); b.hips((0, 0, .455 + .115), pitch=-lean); b.neck(.6 * lean); b.shoulders(up=mix(4, -4, s), back=mix(0, 8, s))
    bar = V(0, mix(-.14, -.125, s), mix(1.695, 1.12, s))
    for i in SIDES:
        b.foot(i, (SX[i] * .17, -.40), toe_out=5)
        b.hand(i, bar + V(SX[i] * .33, 0, 0), palm=FWD, along=UP, elbow=V(SX[i] * mix(1, .3, s), mix(.1, .25, s), mix(-.4, -1, s)))
    return {"bar": bar, "cable": (bar, V(0, -.16, 2.16))}

def lat_pulldown_behind_neck(b, s):
    """Mistake 1: the head goes forward and the bar comes down behind the neck."""
    lean = mix(6, 1, s); b.hips((0, 0, .455 + .115), pitch=-lean); b.spine(0, upper=mix(0, 10, s)); b.neck(mix(.6 * lean, 34, s)); b.shoulders(up=mix(4, 2, s), back=mix(0, 4, s))
    bar = V(0, mix(-.14, .11, min(1, s * 1.6)), mix(1.695, 1.22, s))
    for i in SIDES:
        b.foot(i, (SX[i] * .17, -.40), toe_out=5)
        b.hand(i, bar + V(SX[i] * .33, 0, 0), palm=FWD, along=UP, elbow=V(SX[i], mix(.1, .3, s), mix(-.4, -.6, s)))
    return {"bar": bar, "cable": (bar, V(0, -.16, 2.16))}

mistake("lat-pulldown", 0, "The trunk swings back", lean=-14, view=90)
mistake("lat-pulldown", 1, "The bar goes behind the neck", fn=lat_pulldown_behind_neck, view=150)
mistake("lat-pulldown", 2, "The shoulders go up to the ears", shrug=22, view=160)

@movement("dead-bug", seconds=(1.6, .4, 1.6, .4), things=mat(), view=65)
def dead_bug(b, s, arch=0, same_side=False):
    b.hips((0, .15, .118 + .0004 * arch * s), pitch=-90 + .5 * arch * s)
    if arch: b.spine(-arch * s, upper=.6 * arch * s); b.neck(.1 * arch * s)
    b.leg("L", flex=mix(90, 12, s) + .5 * arch * s, knee=mix(90, 6, s)); b.leg("R", flex=90 + .5 * arch * s, knee=90)
    far, still = ("L", "R") if same_side else ("R", "L")
    b.arm(far, flex=mix(90, 165, s), elbow=4); b.arm(still, flex=90, elbow=4)

mistake("dead-bug", 0, "The lower back arches", fn=lambda b, s: dead_bug(b, s, arch=36), view=90)
mistake("dead-bug", 1, "The movement goes too fast", seconds=(.35, .05, .35, .1))
mistake("dead-bug", 3, "The arm and the leg on the same side", fn=lambda b, s: dead_bug(b, s, same_side=True))

if __name__ == "__main__": main()
