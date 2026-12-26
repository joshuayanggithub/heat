"""Athlete moves 17 (MobilityAthletes17.swift): spider-man-crawl, knee-hug-lunge, wall-drive.
One-sided moves show the LEFT side as the working side. All three stay in place (cycle=)."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

WALL = (.80, .80, .78)
def mat(): return [Thing("mat", (.10, .16, .22)).box((.76, 2.0, .012), (0, -.15, .002))]
def wall_y(y, x0=-.8, x1=.8, alpha=.35):
    """A wall in the plane y = y (its face). y < 0: in front of the figure."""
    return Thing("wall", WALL, alpha).box((x1 - x0, .06, 2.1), ((x0 + x1) / 2, y + math.copysign(.03, y), 1.05))
def keys(t, table):
    """table: [(t0, (a, b, ...)), ...]; smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def fit(set_fn, measure, want, lo, hi, n=22):
    """x in lo..hi so that measure() == want after set_fn(x); measure must fall as x grows."""
    for _ in range(n):
        m = (lo + hi) / 2; set_fn(m)
        lo, hi = (m, hi) if measure() > want else (lo, m)
    set_fn((lo + hi) / 2); return (lo + hi) / 2
def mid(p, q): return (p + q) / 2
def flat_hand(b, i, at, along=FWD, elbow=None):
    b.hand(i, V(at[0], at[1], .018 + (at[2] if len(at) > 2 else 0)), palm=DOWN, along=along, grip="flat", elbow=elbow)
def toe(b, i): return b.ankle(i) + b.rig.delta("foot." + i) @ V(0, -.15, -.065)

# ======================================================================================== spider-man crawl
HY, HW = -.50, .22               # hands fixed on the floor (the opposite hand slides forward a little and comes back)
BL = .77                         # hip to the ankle of the long back leg
@movement("spider-man-crawl", cycle=6.0, things=mat(), view=55, path="footL")
def spider_crawl(b, t):
    # t = 0: left foot outside the left hand, hips low; t = .25: push-up position; t = .5: the right side; t = .75: push-up position.
    # The hands stay; so the back foot slides forward a little on its toes when the hips go forward (as in a real crawl step).
    aL = smooth(max(0., math.cos(2 * math.pi * t)) ** .7); aR = smooth(max(0., -math.cos(2 * math.pi * t)) ** .7)
    a = max(aL, aR); w = "L" if aL >= aR else "R"; o = "R" if w == "L" else "L"
    hip = V(SX[w] * .05 * a, mix(.22, -.10, a), mix(.60, .38, a))
    hands = {i: V(SX[i] * HW, HY - (.08 * a if i == o else 0), 0) for i in SIDES}
    hm = mid(hands["L"], hands["R"]) + V(0, 0, .05)
    def trunk(p): b.hips(hip, pitch=p, roll=-SX[w] * 5 * a, yaw=SX[w] * 4 * a); b.spine(mix(0, 4, a), side=-SX[w] * 3 * a); b.neck(mix(-30, -40, a))
    fit(trunk, lambda: (mid(b.shoulder("L"), b.shoulder("R")) - hm).length, .48, 20, 110)
    b.shoulders(back=-4)
    for i in SIDES:
        if i == w and a > 0: continue
        # the long back leg: the foot goes where the knee is nearly straight (8 degrees)
        fit(lambda y: b.foot(i, (SX[i] * .12, y), heel=62, knee=V(0, -.3, -1)), lambda: b.angles["knee" + i], 8, .2, 1.5)
    if a > 0:
        # the working foot travels from the back to the outside of the same hand; it lifts on the way
        y = mix(b.ankle(o).y + .05, hands[w].y + .03, a); x = SX[w] * mix(.12, HW + .14, a)
        z = .12 * math.sin(math.pi * min(1, a * 1.15))
        b.foot(w, (x, y), z=max(0, z), heel=mix(68, 0, smooth(min(1, a * 1.25))), toe_out=mix(0, 20, a), knee=V(SX[w], -.5, .3))
    for i in SIDES:
        flat_hand(b, i, (hands[i].x, hands[i].y, .03 * (a if i == o else 0) * (1 - a) * 4), elbow=V(SX[i] * .3, 1, 0))

# ======================================================================================== knee hug into a lunge
LUNGE_Y = -.72
@movement("knee-hug-lunge", cycle=5.0, view=70, path="kneeL", balance=False)
def knee_hug_lunge(b, t):
    # t = 0: left knee hugged to the chest, on the right toes; t = .5: deepest point of the long lunge
    T = [(0, (1, 0)), (.10, (1, 0)), (.22, (0, 0)), (.40, (0, 1)), (.58, (0, 1)), (.76, (0, 0)), (.86, (0, 0)), (1, (1, 0))]
    hug, lu = keys(t, T)
    # standing hip, the hug rises on the right toes; the lunge lowers the hip between the feet
    K = V(.10, LUNGE_Y, b.ANKLE_H); shin = 6; kb = 78
    Kn = V(0, LUNGE_Y - b.SHANK * math.sin(rad(shin)), b.ANKLE_H + b.SHANK * math.cos(rad(shin))); aa = rad(kb - shin)
    H1 = Kn + V(0, b.THIGH * math.sin(aa), b.THIGH * math.cos(aa))
    H0 = V(-.05 * hug, 0, .855 + .055 * hug)
    hip = V(mix(H0.x, 0, lu), mix(0, H1.y, lu), mix(H0.z, H1.z, lu ** 1.2))
    b.hips(hip, pitch=mix(2, 4, lu) + 4 * hug, roll=-2 * hug); b.spine(4 * hug); b.neck(-2 - 4 * hug)
    b.shoulders(back=6)
    # right foot: rises on the toes in the hug, heel up in the lunge (back leg)
    b.foot("R", (-.10, 0), toe_out=6, heel=max(40 * hug, 58 * lu))
    if hug > 0:
        b.leg("L", flex=118 * hug, knee=2 + 123 * hug, ankle=-10 * hug, abduct=3)
    else:
        # left foot steps forward into the lunge and back
        p = lu; b.foot("L", (.10, mix(0, LUNGE_Y, p), b.ANKLE_H + .06 * math.sin(math.pi * p)), toe_out=6)
    if hug > 0:
        # both hands hold the front of the left shin under the knee
        Kl = b.knee("L"); Al = b.ankle("L"); g = mix(Kl, Al, .25) + V(0, -.05, 0)
        c = b.chest().to_3x3()
        for i in SIDES:
            gi = g + V(SX[i] * .045, -.01, (.03 if i == "R" else -.01))
            gh = mix(b.chest(V(SX[i] * .21, -.04, .80)), gi, smooth(min(1, max(0, (hug - .55) / .4))))
            S = b.shoulder(i); d = gh - S; gh = S + d * min(1, .54 / d.length)      # the hands reach for the shin, but not farther than the arm
            b.hand(i, gh, palm=mix(V(-SX[i], 0, 0), BACK + V(-SX[i] * .3, 0, 0), hug), along=mix(DOWN, V(-SX[i] * .8, 0, -.6), hug),
                   grip="closed" if hug > .6 else "open", elbow=V(SX[i], .3, -.6))
    else:
        for i in SIDES: b.arm(i, abduct=8, elbow=12 + 10 * lu, flex=4 * lu)

# ======================================================================================== wall drive
WD_P = 45                        # the body leans at about 45 degrees
WD_WALL = None
def wd_body(b, hL, hR, arch=0, pike=0):
    h = V(0, -.50, .62)
    for _ in range(3):
        b.hips(h, pitch=WD_P - pike); b.spine(-arch, upper=-arch * .3); b.neck(-20)
        for i, hh in (("L", hL), ("R", hR)): drive_leg(b, i, hh, pike)
        tt = toe(b, "R" if hL >= hR else "L"); h = h + V(0, .0 - tt.y, .012 - tt.z)
    return h
def drive_leg(b, i, h, pike=0):
    # the heel comes up under the hip first (knee bend up to 145), then the knee drives forward and the shin opens a little
    kn = 4 + 141 * min(1, h / .15) ** .5 if h < .5 else mix(145, 115, (h - .5) / .5)
    b.leg(i, flex=pike - 12 + 137 * h, knee=kn, ankle=mix(2, 18, h), abduct=2)
@movement("wall-drive", cycle=2.0, view=75, path="kneeL", things=[wall_y(-1.64, -.7, .7)])
def wall_drive(b, t):
    # t = 0: left knee up; t = .5: right knee up. The change is fast; the body line stays still.
    p = (t * 2) % 1; up = smooth(min(1, abs(p - .5) * 2 / .85)) if abs(p - .5) > 0 else 0
    hL = up if t < .25 or t >= .75 else 0; hR = up if .25 <= t < .75 else 0
    wd_body(b, hL, hR)
    b.shoulders(back=-4)
    c = b.chest().to_3x3()
    for i in SIDES:
        S = b.shoulder(i); y = -1.64 + .035
        b.hand(i, V(SX[i] * .24, y, S.z + .06), palm=FWD, along=V(SX[i] * .1, 0, 1), grip="flat", elbow=V(SX[i] * .6, .3, -1))

if __name__ == "__main__": main()
