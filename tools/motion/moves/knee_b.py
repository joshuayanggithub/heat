"""Knee physiotherapy, later stage (MobilityMoreKneeB.swift).
Moves with a left and a right side show the figure's LEFT side (+X); the app mirrors the figure for the right side.
The knee does not bend more than about 60 to 70 degrees under load, and there is no twist."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

REP = (1.2, .6, 1.8, .5)
HOLD = (1.6, 1.6, 1.6, .6)
WALLC = (.80, .80, .78)

def mat_x(): return [Thing("mat", (.10, .16, .22)).box((1.9, .70, .012), (-.35, -.15, .002))]
def band(*names): return sum((line(n, .008, RUBBER) for n in names), [])
def post_box(x, y, h): return Thing("post", FRAME).box((.10, .10, h), (x, y, h / 2)).box((.36, .36, .03), (x, y, .015))
def solve(f, lo, hi, n=26):
    """A root of f between lo and hi (f changes sign there)."""
    flo = f(lo)
    for _ in range(n):
        m = (lo + hi) / 2; fm = f(m)
        if (fm < 0) == (flo < 0): lo, flo = m, fm
        else: hi = m
    return (lo + hi) / 2
def legs_hip(b, ay, shin, knee, az=None):
    """Hip middle (y, z) from the ankle y, the forward tilt of the shin and the knee bend (degrees)."""
    az = b.ANKLE_H if az is None else az
    K = V(0, ay - b.SHANK * math.sin(rad(shin)), az + b.SHANK * math.cos(rad(shin))); a = rad(knee - shin)
    return K + V(0, b.THIGH * math.sin(a), b.THIGH * math.cos(a))
def knee_skin(b, side, toward, r=.055, up=.0):
    """A point on the skin of the knee, in the direction `toward` from the joint centre."""
    d = V(toward); return b.knee(side) + d.normalized() * r + V(0, 0, up)
def hang_arms(b, abduct=10, flex=4):
    for i in SIDES: b.arm(i, flex=flex, abduct=abduct, elbow=12, pronate=90)
def hands_on_hips(b):
    c = b.chest().to_3x3()
    for i in SIDES:
        b.hand(i, b.pelvis(V(SX[i] * .155, -.01, .98)), palm=c @ V(-SX[i], .2, 0), along=c @ V(-SX[i] * .3, -.6, -.7), grip="flat", elbow=c @ V(SX[i], .4, 0))

# ======================================================================================== terminal knee extension
TKE_POST = V(.10, -.78)
@movement("terminal-knee-extension-band", seconds=(1.0, 1.2, 1.4, .5), view=60,
          things=[post_box(TKE_POST.x, TKE_POST.y, .62)] + band("bandO", "bandI", "bandB"), path="kneeL")
def terminal_knee_extension(b, s):
    # the left leg is in front with the band behind its knee; the right foot is one step behind, the heel a little up
    A = V(.10, -.14, b.ANKLE_H); kb = mix(24, 5, s); hy = .06 + mix(-.012, 0, s)
    def bend(z):
        b.hips((0, hy, z), pitch=mix(3, 1, s)); b.spine(0); b.neck(-4)
        b.foot("L", (.10, A.y), toe_out=4); return b.angles["kneeL"]
    z = solve(lambda z: bend(z) - kb, .70, .90); bend(z)
    b.foot("R", (-.10, .32), toe_out=6, heel=24)
    hands_on_hips(b)
    K = b.knee("L"); a = V(TKE_POST.x, TKE_POST.y + .05, K.z + .01)
    o = knee_skin(b, "L", V(1, .9, 0), .062); i = knee_skin(b, "L", V(-1, .9, 0), .062)
    return {"bandO": (a + V(.025, 0, 0), o), "bandI": (a + V(-.025, 0, 0), i), "bandB": (o, i)}

# ======================================================================================== wall sit
WS_AY = -.20
WS_WALL = WS_AY + .19 + .135
@movement("wall-sit", seconds=HOLD, view=70, path="hips",
          things=[Thing("wall", WALLC, .35).box((1.6, .06, 2.1), (0, WS_WALL + .03, 1.05))])
def wall_sit(b, s):
    # the back stays on the wall; the hips slide down until the knees bend about 60 degrees
    k = mix(18, 60, s)
    sh = solve(lambda x: legs_hip(b, WS_AY, x, k).y - (WS_AY + .19), -20, 30)
    H = legs_hip(b, WS_AY, sh, k)
    b.hips((0, H.y, H.z), pitch=mix(-2, 2, s)); b.spine(mix(0, -2, s)); b.neck(0); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (SX[i] * .11, WS_AY), toe_out=6)
    for i in SIDES: b.arm(i, flex=mix(4, 20, s), abduct=12, elbow=mix(12, 30, s), pronate=90)

# ======================================================================================== low step-down
SD_Z = .10                                    # step height
SD_A = V(.10, .04, SD_Z + .073)               # the left ankle on the step
SD_POST = V(-.34, -.04)
TOE = V(0, -.15, -.06)                        # the tip of the toes from the ankle, in the foot's rest frame
# skip "float": at the start the figure stands on the step and nothing touches the floor
@movement("low-step-down", seconds=(2.4, .3, 1.4, .6), view=70, skip=("float",), path="footR",
          things=[Thing("step", PAD).box((.56, .32, SD_Z), (0, .06, SD_Z / 2), solid=True), post_box(SD_POST.x, SD_POST.y, 1.15)])
def low_step_down(b, s):
    # stand on the left leg on a low step; the right foot hangs in front and goes down until its toes touch the floor lightly
    def pose(k, s):
        H = legs_hip(b, SD_A.y, .55 * k, k, SD_A.z)
        pt = mix(2, 14, s)
        b.hips((.035, H.y, H.z), pitch=pt, roll=-2); b.spine(mix(0, 4, s)); b.neck(mix(-4, -14, s))
        b.foot("L", (SD_A.x, SD_A.y), z=SD_Z, toe_out=4)
        b.leg("R", flex=pt + mix(16, 22, s), knee=mix(10, 6, s), ankle=mix(-15, -32, s))     # flex is from the pelvis, which leans forward
        return (b.ankle("R") + b.rig.delta("foot.R") @ TOE).z
    k1 = solve(lambda k: pose(k, 1) - .012, 20, 75)
    pose(mix(5, k1, s), s)
    b.hand("R", (SD_POST.x + .035, SD_POST.y, 1.10), palm=V(-1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("L", abduct=12, elbow=15, flex=mix(4, 18, s))

# ======================================================================================== Spanish squat
SS_POST = V(0, -.85)
@movement("spanish-squat", seconds=HOLD, view=70, path="hips",
          things=[post_box(SS_POST.x, SS_POST.y, .62)] + band("bandL", "bandR", "bandB"))
def spanish_squat(b, s):
    # the band behind both knees pulls them forward; the shins stay nearly vertical and the hips sit back to about 60 degrees
    k = mix(4, 60, s); sh = mix(1, 6, s)
    H = legs_hip(b, 0, sh, k)
    b.hips((0, H.y, H.z), pitch=mix(2, 24, s)); b.spine(mix(0, 2, s)); b.neck(mix(-1, -12, s)); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (SX[i] * .11, 0), toe_out=4)
    for i in SIDES: b.arm(i, flex=mix(5, 70, s), abduct=8, elbow=mix(12, 20, s), pronate=90)
    r = {}
    pts = {}
    for i in SIDES: pts[i] = knee_skin(b, i, V(SX[i], 1.1, 0), .064)
    for i in SIDES:
        a = V(SS_POST.x + SX[i] * .03, SS_POST.y + .05, b.knee(i).z + .01)
        r["band" + i] = (a, pts[i])
    r["bandB"] = (pts["L"], pts["R"])
    return r

# ======================================================================================== side-lying hip abduction
@movement("side-lying-hip-abduction", seconds=(1.2, .8, 1.8, .5), view=15, things=mat_x(), path="footL")
def side_lying_hip_abduction(b, s):
    # lie on the right side, the right knee bent; the straight left leg lifts to about 40 degrees, the toes forward
    b.hips((0, 0, .175), roll=-90); b.spine(4, side=10); b.neck(0, side=8)
    b.hand("R", (-.86, -.04, .05), palm=V(0, -.3, 1), along=V(-1, 0, 0), grip="open", elbow=V(0, -1, .3))
    b.leg("R", flex=40, knee=70, ankle=-10)
    b.leg("L", flex=-4, abduct=mix(-10, 38, s), knee=4, ankle=-8, rotate=-3)
    g = b.chest(V(.02, -.26, 1.05)); g.z = .018
    b.hand("L", g, palm=DOWN, along=V(-.3, -1, 0), grip="flat", elbow=V(.3, .3, .8))

if __name__ == "__main__": main()
