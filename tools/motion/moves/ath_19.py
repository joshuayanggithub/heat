"""Athlete footwork drills of MobilityAthletes19.swift: carioca, fast-feet, band-footwork. All are cycles (cycle=)."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

def keys(t, table):
    """table: [(t0, (a, b, ...)), ...] sorted, first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])

# ---------------------------------------------------------------- carioca (from crossover-steps in mobility.py)
@movement("carioca", cycle=3.2, view=10)
def carioca(b, t):
    # moving to the figure's left: the trailing R foot crosses in front, L out, R behind, L out; then the same back to the right.
    # The hips turn (yaw), the spine turns back so that the shoulders stay square.
    T = [(0, (.11, 0, -.11, 0, 0)), (.125, (.11, 0, .17, -.10, 24)), (.25, (.42, 0, .17, -.10, 0)), (.375, (.42, 0, .55, .11, -24)), (.5, (.70, 0, .55, .11, 0)),
         (.625, (.45, -.10, .55, .11, -24)), (.75, (.45, -.10, .18, 0, 0)), (.875, (.11, .07, .18, 0, 24)), (1, (.11, 0, -.11, 0, 0))]
    t = (t + .125) % 1   # so that the pictures (t = 0 and 0.5) show a foot that crosses in front
    lx, ly, rx, ry, yaw = keys(t, T)
    seg = min(7, int(t * 8)); k = (t * 8) % 1; mover = "RLRLLRLR"[seg]
    b.hips(((lx + rx) / 2, (ly + ry) / 2 + .03, .80 + .015 * math.sin(math.pi * k)), pitch=8, yaw=yaw); b.spine(2, turn=-yaw * .95); b.neck(-6)
    lift = .05 * math.sin(math.pi * k)
    b.foot("L", (lx, ly), toe_out=4, z=(lift if mover == "L" else 0), heel=10)
    b.foot("R", (rx, ry), toe_out=4, z=(lift if mover == "R" else 0), heel=10)
    for i in SIDES: b.arm(i, abduct=40, elbow=20)

# ---------------------------------------------------------------- fast feet: very fast small steps in place
@movement("fast-feet", cycle=0.6, view=60)
def fast_feet(b, t):
    # one step of each foot in 0.6 s: about 3.3 steps each second. The feet stay low, the heels stay up.
    t = (t + .125) % 1   # the pictures (t = 0 and 0.5) show a foot in the air
    h = {}
    for i, ph in (("L", 0), ("R", .5)):
        p = (t + ph) % 1; h[i] = math.sin(math.pi * p / .5) if p < .5 else 0   # this foot is in the air in its half
    b.hips((.012 * (h["R"] - h["L"]), .04, .835 + .006 * (h["L"] + h["R"])), pitch=9); b.spine(3); b.neck(-10)
    for i in SIDES:
        b.foot(i, (SX[i] * .12, 0), toe_out=6, heel=16 + 12 * h[i], z=.04 * h[i])
    for i in SIDES:   # short arm swing, opposite to the leg
        o = "R" if i == "L" else "L"; sw = h[o] - h[i]
        b.arm(i, flex=20 + 18 * sw, abduct=8, elbow=85)

# ---------------------------------------------------------------- band footwork: sideways over two low bands and back
BAND_X = (.24, .62); BAND_Z = .05; BAND_Y = .65
def peg(x, y): return Thing("peg", FRAME).rod((x, y, 0), (x, y, BAND_Z + .015), .012)
@movement("band-footwork", cycle=2.2, view=15,
          things=[peg(x, y) for x in BAND_X for y in (-BAND_Y, BAND_Y)] + line("band1", .006, RUBBER) + line("band2", .006, RUBBER))
def band_footwork(b, t):
    # 8 steps: L over band 1, R over band 1, L over band 2, R over band 2; then back to the right with R first.
    T = [(0, (.10, -.10)), (.125, (.50, -.10)), (.25, (.50, .32)), (.375, (.88, .32)), (.5, (.88, .72)),
         (.625, (.88, .32)), (.75, (.50, .32)), (.875, (.50, -.10)), (1, (.10, -.10))]
    t = (t + .0625) % 1   # the pictures show a foot over a band
    lx, rx = keys(t, T); seg = min(7, int(t * 8)); k = (t * 8) % 1; mover = "LRLRRLRL"[seg]
    lift = .13 * math.sin(math.pi * k)
    b.hips(((lx + rx) / 2, .05, .80 + .012 * math.sin(math.pi * k)), pitch=12, roll=SX[mover] * -3 * math.sin(math.pi * k)); b.spine(3); b.neck(-14)
    b.foot("L", (lx, 0), toe_out=4, z=(lift if mover == "L" else 0), heel=14)
    b.foot("R", (rx, 0), toe_out=4, z=(lift if mover == "R" else 0), heel=14)
    for i in SIDES: b.arm(i, flex=25, abduct=14, elbow=75)
    return {f"band{n + 1}": (V(x, -BAND_Y, BAND_Z), V(x, BAND_Y, BAND_Z)) for n, x in enumerate(BAND_X)}

if __name__ == "__main__": main()
