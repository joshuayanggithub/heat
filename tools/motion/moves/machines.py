"""Machines that use a movement of upper.py or lower.py with other equipment, and the ab crunch machine."""
import os, sys; sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")]
import upper as U, lower as L
from movekit import *
import movekit; movekit.REGISTRY.clear()                         # only the movements of this file

# ---------- pull-up and dip with help: the knees are on a pad that moves with the body ----------
MAST_Y = .92
def knee_pad(): return ([Thing("kneepad", PAD).box((.46, .42, .06), (0, 0, 0), solid=True), Thing("padarm", FRAME).box((.06, .60, .05), (0, .46, -.02)).box((.10, .10, .12), (0, .76, -.02))]
                        + [Thing("mast", FRAME).box((.08, .08, 2.1), (0, MAST_Y, 1.05)).box((.60, .40, .04), (0, MAST_Y, .02))])
def on_pad(b, lean):
    for i in SIDES: b.leg(i, flex=-lean, abduct=3, knee=88, ankle=-42)
    k = (b.knee("L") + b.knee("R")) / 2; at = V(0, k.y + .13, k.z - .095)
    return {"kneepad": at, "padarm": at}

@movement("assisted-pull-up", seconds=U.PULL, view=35, things=U.pull_frame() + knee_pad(), skip=("float",))   # the pad carries the body
def assisted_pull_up(b, s):
    U.hang(b, s, .42, FWD, 8); return on_pad(b, 8 * s)
mistake("assisted-pull-up", 0, "The movement stops before the arms are straight", short=(.20, .20), view=0)
mistake("assisted-pull-up", 1, "The shoulders go up to the ears", shrug=24, view=0)
mistake("assisted-pull-up", 2, "The body drops fast", seconds=(1.3, .3, .35, .8))

def dip_bars():
    x, z = U.DIP_X, U.DIP_Z
    return [Thing("dipbars", FRAME).rod((x, -.32, z), (x, .92, z), .022).rod((-x, -.32, z), (-x, .92, z), .022).box((.62, .06, .06), (0, .92, z))]
@movement("assisted-dip", seconds=U.LOWER, view=60, things=dip_bars() + knee_pad(), skip=("float",))          # the pad carries the body
def assisted_dip(b, s):
    U.dip(b, s); return on_pad(b, -mix(4, 24, s))
mistake("assisted-dip", 0, "The body goes down too low", range=1.3, shoulders_forward=18, view=90)
mistake("assisted-dip", 1, "The shoulders go up", shrug=24, view=0)
mistake("assisted-dip", 2, "The elbows point far out", elbows_out=2.5, view=0)

# ---------- hip thrust machine: a padded roller on two arms ----------
HT_PIVOT = V(0, .30, .36)
@movement("hip-thrust-machine", seconds=(1.4, .8, 1.8, .6), view=60, things=L.HT_BENCH
          + [Thing("bar", PAD).rod((-.19, 0, 0), (.19, 0, 0), .055, sides=24), Thing("axle", STEEL).rod((-.62, 0, 0), (.62, 0, 0), .014), Thing("plate", FRAME).box((.80, .42, .012), (0, -.62, -.006))]
          + L.line("armL", r=.02, color=FRAME) + L.line("armR", r=.02, color=FRAME)
          + [Thing("base", FRAME).box((.06, .5, .36), (.62, .34, .18)).box((.06, .5, .36), (-.62, .34, .18))])
def hip_thrust_machine(b, s, arch=0):
    bar = L.hip_thrust(b, s, arch)["bar"]
    return {"bar": bar, "axle": bar, "armL": (HT_PIVOT + V(.60, 0, 0), bar + V(.60, 0, 0)), "armR": (HT_PIVOT + V(-.60, 0, 0), bar + V(-.60, 0, 0))}
mistake("hip-thrust-machine", 0, "The lower back arches", fn=lambda b, s: hip_thrust_machine(b, s, arch=20), view=90)
mistake("hip-thrust-machine", 1, "The movement stops too low", range=.6, view=90)
mistake("hip-thrust-machine", 2, "The knees fall in", knees_in=28, view=0)

# ---------- ab crunch machine ----------
def crunch_arm():
    """Built in the standing rest pose of the chest: the pad behind the upper back, and the handles above the shoulders."""
    t = [Thing("armpad", PAD).box((.34, .06, .16), (0, .185, 1.33)), Thing("arm", FRAME)]
    for k in (-1, 1): t[1].rod((k * .17, .20, 1.33), (k * .25, .20, 1.33), .016).rod((k * .25, .20, 1.33), (k * .25, .16, 1.60), .016).rod((k * .25, .16, 1.60), (k * .25, -.10, 1.60), .016).rod((k * .25, .20, 1.33), (k * .27, .03, 1.08), .016)
    return t
@movement("ab-crunch-machine", seconds=(1.4, .6, 1.8, .6), view=65, things=L.seat_parts(top=.42, back=6, pad_len=.26, handles=False) + crunch_arm())
def ab_crunch_machine(b, s, flat=False):
    # the pelvis stays on the seat; the ribs come to the pelvis
    if flat: L.trunk(b, (0, 0, .535), mix(-5, 48, s), 0, neck=-6 * s)
    else: L.trunk(b, (0, 0, .535), mix(-5, 3, s), mix(0, 30, s), upper=mix(0, 36, s), neck=mix(0, 8, s))
    for i in SIDES: b.foot(i, (SX[i] * .13, -.42), toe_out=6)
    c = b.chest().to_3x3()
    for i in SIDES: b.hand(i, b.chest(V(SX[i] * .25, -.04, 1.60)), palm=c @ across(i), along=c @ UP, elbow=c @ V(SX[i] * .5, -1, -.6))
    return {"armpad": b.chest(), "arm": b.chest()}
mistake("ab-crunch-machine", 0, "The back stays straight", fn=lambda b, s: ab_crunch_machine(b, s, flat=True), view=80)
mistake("ab-crunch-machine", 1, "The weight goes back fast", seconds=(1.4, .4, .35, .8))
mistake("ab-crunch-machine", 2, "The head pushes forward", neck=42, view=80)

if __name__ == "__main__": main()
