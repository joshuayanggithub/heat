"""GOATA moves, part B (MobilityGoataB.swift).
Moves with a left and a right side show the figure's LEFT side (+X); the app mirrors the figure for the right side.
For a painful knee the split squat stays short (front knee about 55 degrees), with a hand on a post and no trunk turn.
GOATA cues that the figure shows: feet about one fist apart with the second toe straight (toe_out 0), the inner ankle bone high
(the foot rolls a little onto its outer edge), the knee a little out over the little toes, and the hips behind the ribs."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

FX = .085            # ankle x: the inner edges of the feet are about one fist (9 to 10 cm) apart
INV = 7              # degrees that each foot rolls onto its outer edge (inner ankle bone high)
LIFT = .004          # the ankle goes up a little, so that the rolled foot does not go into the floor
BALL = V(0, -.105, -.061)   # the ball of the foot from the ankle, in the foot's rest frame (as in movekit.foot)

def keys(t, table):
    """table: [(t0, (a, b, ...)), ...] sorted, first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def legs_hip(b, ay, shin, knee, az=None):
    """Hip middle (y, z) from the ankle y, the forward tilt of the shin and the knee bend (degrees)."""
    az = b.ANKLE_H if az is None else az
    K = V(0, ay - b.SHANK * math.sin(rad(shin)), az + b.SHANK * math.cos(rad(shin))); a = rad(knee - shin)
    return K + V(0, b.THIGH * math.sin(a), b.THIGH * math.cos(a))
def solve(f, lo, hi, n=26):
    flo = f(lo)
    for _ in range(n):
        m = (lo + hi) / 2; fm = f(m)
        if (fm < 0) == (flo < 0): lo, flo = m, fm
        else: hi = m
    return (lo + hi) / 2
def post_box(x, y, h): return Thing("post", FRAME).box((.10, .10, h), (x, y, h / 2)).box((.36, .36, .03), (x, y, .015))
def hands_on_hips(b):
    c = b.chest().to_3x3()
    for i in SIDES:
        b.hand(i, b.pelvis(V(SX[i] * .155, -.01, .98)), palm=c @ V(-SX[i], .2, 0), along=c @ V(-SX[i] * .3, -.6, -.7), grip="flat", elbow=c @ V(SX[i], .4, 0))
def knee_dir(i, out=0, down=0):
    """Direction for the knee: forward, `out` degrees toward the little toes (- = in)."""
    return rot_z(rad(SX[i] * out)) @ V(0, -1, -down)

def gfoot(b, i, x, y, toe=0, inv=INV, heel=0, z=0, knee_out=0):
    """Foot on the floor with GOATA cues: toe = degrees the toes turn out (- = in, heel away), inv = degrees onto the outer edge,
    heel = degrees the heel is up (the foot turns about the ball), z = lift of the whole foot. The knee goes `knee_out` degrees out."""
    F = rot_z(rad(SX[i] * toe)) @ rot_y(rad(SX[i] * inv)); A = V(x, y, b.ANKLE_H + LIFT + z)
    E = F @ rot_x(rad(heel)); A = A + F @ BALL - E @ BALL
    b.foot(i, A, tilt=E, knee=rot_z(rad(SX[i] * toe)) @ knee_dir(i, knee_out))

def stand_trunk(b, at, pitch=2, side=0, neck=0, nside=0):
    b.hips(at, pitch=pitch); b.spine(0, side=side); b.neck(neck, side=nside)

# ======================================================================================== foot rock
# Source: ARC. The pressure goes from the middle of the heel to the outer midfoot; the arch (inner ankle bone) lifts a little and the
# knees open a little. Pressure cannot be seen, so the figure shows the small shift of the body and the roll of the foot.
@movement("goata-foot-rock", seconds=(1.5, .5, 1.5, .5), view=20, balance=True, path="kneeL")
def foot_rock(b, s):
    stand_trunk(b, (0, mix(.018, -.008, s), .857), pitch=mix(0, 3, s))
    for i in SIDES: gfoot(b, i, SX[i] * FX, 0, inv=mix(2, INV + 2, s), knee_out=mix(0, 6, s))
    hands_on_hips(b)

# ======================================================================================== waddle and weight shift
# Source: ARC. Load one foot: head over that foot, its knee turns a little out; the free heel comes up and turns out.
@movement("goata-waddle-transfer", cycle=4.0, view=10, balance=True, path="hips")
def waddle(b, t):
    w = math.cos(2 * math.pi * t)                    # +1 = all weight on the left foot (t = 0), -1 = on the right (t = 0.5)
    b.hips((.065 * w, 0, .856 - .004 * abs(w)), pitch=2, roll=-2.5 * w); b.spine(0, side=6 * w); b.neck(0, side=3 * w)
    for i in SIDES:
        load = max(0., SX[i] * w); free = max(0., -SX[i] * w)
        gfoot(b, i, SX[i] * FX, 0, toe=-8 * free, inv=mix(3, INV + 1, load), heel=24 * free, knee_out=8 * load - 6 * free)
    for i in SIDES: b.arm(i, abduct=10, elbow=14, flex=4)

# ======================================================================================== march
# Source: ARC. The lifted foot: toes a little in, heel away (hip turns in); it lands again with the second toe straight.
def swing_leg(b, i, h, **kw):
    """Leg by joint angles, blended at small h into the flat GOATA foot (so that it lands where it took off)."""
    b.leg(i, **kw); e = smooth(min(1, h / .3))
    A1 = b.ankle(i); M1 = b.rig.delta("foot." + i)
    A0 = V(SX[i] * FX, 0, b.ANKLE_H + LIFT); M0 = rot_y(rad(SX[i] * INV))
    if e >= 1: return
    K1 = b.knee(i); hint = K1 - (b.hip(i) + A1) / 2
    b.foot(i, mix(A0, A1, e), tilt=M0.to_quaternion().slerp(M1.to_quaternion(), e).to_matrix(), knee=mix(FWD, hint.normalized(), e))
@movement("goata-march-step", cycle=1.8, view=30, balance=True)
def march(b, t):
    p = (t * 2 + .5) % 1; sw = "L" if (t + .25) % 1 < .5 else "R"; st = "R" if sw == "L" else "L"; h = math.sin(math.pi * p)   # top at t = 0 and 0.5
    b.hips((SX[st] * .050 * math.sqrt(h), 0, .856), pitch=1, roll=-SX[st] * 2 * h); b.spine(0, side=-SX[st] * 1.5 * h)
    gfoot(b, st, SX[st] * FX, 0, knee_out=3 * h)
    swing_leg(b, sw, h, flex=68 * h, knee=78 * h, rotate=-10 * h, abduct=2 * h, ankle=-6 * h)
    b.arm(st, flex=28 * h, elbow=20 + 15 * h, abduct=6); b.arm(sw, flex=-18 * h, elbow=20, abduct=6)

# ======================================================================================== hinge
# Source: FORUM steps (weak), DECK and ARC cues. Feet close, arches up, knees soft and a little out; the hips go back behind
# the ribs with a long back and nearly vertical shins.
@movement("goata-iabh-hinge", seconds=(2.0, .3, 1.5, .6), view=70, balance=True, path="hips")
def iabh_hinge(b, s):
    P = mix(2, 52, s); H = legs_hip(b, 0, mix(2, 4, s), mix(6, 20, s), b.ANKLE_H + LIFT)
    b.hips((0, H.y, H.z), pitch=P); b.spine(0, upper=-6 * s); b.neck(-.45 * P); b.shoulders(back=6)
    for i in SIDES: gfoot(b, i, SX[i] * FX, 0, knee_out=mix(3, 7, s))
    hands_on_hips(b)

# ======================================================================================== short split squat
# Source: FORUM steps (weak), DECK and ARC for bow and corner. SAFER form: the left (front) knee bends to about 55 degrees
# only, the right hand holds a post, the trunk does not turn. The front knee moves a little out (bow); the back heel is up
# and a little out (heel away, corner).
SQ_FY, SQ_BY = -.25, .26             # front ankle y, back foot (flat ankle place) y
SQ_POST = V(-.40, -.02)
@movement("goata-bow-corner-split-squat", seconds=(1.8, .3, 1.5, .6), view=25, path="kneeL",
          things=[post_box(SQ_POST.x, SQ_POST.y, 1.0)])
def split_squat(b, s):
    k = mix(8, 55, s); hy = mix(-.02, -.05, s)
    sh = solve(lambda x: legs_hip(b, SQ_FY, x, k, b.ANKLE_H + LIFT).y - hy, -25, 30)
    H = legs_hip(b, SQ_FY, sh, k, b.ANKLE_H + LIFT)
    b.hips((0, H.y, H.z), pitch=mix(2, 6, s)); b.spine(0); b.neck(mix(0, -4, s)); b.shoulders(back=4)
    gfoot(b, "L", .10, SQ_FY, knee_out=mix(2, 9, s))
    gfoot(b, "R", -.10, SQ_BY, toe=-8, inv=0, heel=mix(35, 62, s), knee_out=-4)
    b.hand("R", (SQ_POST.x + .035, SQ_POST.y, .97), palm=V(-1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("L", abduct=10, elbow=15, flex=4)

# ======================================================================================== baby crawl
# Source: FORUM only (weak). Hands under the shoulders, narrow knees about 3 to 4 cm off the floor, toes tucked, heels a little out.
# One hand and the opposite foot move together. The figure crawls two steps forward and two steps back, so that the loop closes.
CR_HZ = .505          # hip height: thighs about vertical, knees about 4 cm off the floor
CR_S = .15            # step length
CR_HEEL = 72          # degrees the heels are up (toes tucked)
def pitch_for(b, set_trunk, z_want, lo=40, hi=120):
    """The hip pitch that puts the middle of the shoulders at height z_want."""
    for _ in range(22):
        m = (lo + hi) / 2; set_trunk(m)
        z = (b.shoulder("L").z + b.shoulder("R").z) / 2
        lo, hi = (m, hi) if z > z_want else (lo, m)
    return (lo + hi) / 2
def crawl_trunk(b, hy):
    def trunk(p): b.hips((0, hy, CR_HZ), pitch=p); b.spine(0); b.neck(-55)
    return trunk
_cr = {}
def crawl_base(b):
    """Hand y and ball-of-foot y for the start, from a reference pose (computed once)."""
    if not _cr:
        b.start(); t = crawl_trunk(b, 0); pitch = pitch_for(b, t, .55)
        sh = (b.shoulder("L") + b.shoulder("R")) / 2; _cr.update(hand=sh.y - .045, ball=.40, pitch=pitch); b.start()
    return _cr
@movement("goata-baby-crawl", cycle=5.0, view=70, things=mat(), path="wristL")
def baby_crawl(b, t):
    base = crawl_base(b); tt = (t + .125) % 1         # the pictures (t = 0 and 0.5) show a hand and a foot in the air
    S = -CR_S
    # offsets (forward = -Y) of: hand L, hand R, foot L, foot R; and which pair moves
    T = [(0, (0, 0, 0, 0)), (.25, (S, 0, 0, S)), (.5, (S, S, S, S)), (.75, (S, 0, 0, S)), (1, (0, 0, 0, 0))]
    hl, hr, fl, fr = keys(tt, T)
    seg = min(3, int(tt * 4)); k = (tt * 4) % 1; up = math.sin(math.pi * k)
    movers = [("hL", "fR"), ("hR", "fL"), ("hR", "fL"), ("hL", "fR")][seg]
    hy = (hl + hr + fl + fr) / 4
    trunk = crawl_trunk(b, hy); trunk(base["pitch"])
    for i, o in (("L", hl), ("R", hr)):
        lift = .04 * up if "h" + i in movers else 0
        b.hand(i, V(SX[i] * .17, base["hand"] + o, .018 + lift), palm=DOWN, along=FWD, grip="flat", elbow=V(SX[i] * .4, .6, 0))
    for i, o in (("L", fl), ("R", fr)):
        lift = .035 * up if "f" + i in movers else 0
        y = base["ball"] + o + .105                  # flat ankle place, so that the ball of the foot is at base + o
        F = rot_z(rad(SX[i] * -10)); E = F @ rot_x(rad(CR_HEEL)); A = V(SX[i] * .13, y, b.ANKLE_H + lift) + F @ BALL - E @ BALL
        b.foot(i, A, tilt=E, knee=V(SX[i] * .05, -.7, -.7))

if __name__ == "__main__": main()
