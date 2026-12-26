"""Stretches, mobility drills, balance and warm-up drills of MobilityCatalog.swift.
Moves with a left and a right side show the figure's LEFT side (+X); the app mirrors the figure for the right side."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

HOLD = (1.5, 1.5, 1.5, .6)
KZ = .065            # knee joint centre above the floor when the figure kneels on the knee
AZ = .095            # ankle above the floor when the top of the foot is on the floor
WALL = (.80, .80, .78)

def mat_x(): return [Thing("mat", (.10, .16, .22)).box((1.9, .70, .012), (0, 0, .002))]
def wall_x(x, y0=-.8, y1=.8, alpha=.35):
    """A wall in the plane x = x (its face)."""
    return Thing("wall", WALL, alpha).box((.06, y1 - y0, 2.1), (x + math.copysign(.03, x), (y0 + y1) / 2, 1.05))
def wall_y(y, x0=-.8, x1=.8, alpha=.35):
    """A wall in the plane y = y (its face). y < 0: in front of the figure."""
    return Thing("wall", WALL, alpha).box((x1 - x0, .06, 2.1), ((x0 + x1) / 2, y + math.copysign(.03, y), 1.05))
def post(x, y, h=1.3):
    return Thing("post", FRAME).rod((x, y, 0), (x, y, h), .03)

def fit(set_fn, measure, want, lo, hi, n=22):
    """Find x in lo..hi so that measure() == want after set_fn(x); measure must fall as x grows."""
    for _ in range(n):
        m = (lo + hi) / 2; set_fn(m)
        lo, hi = (m, hi) if measure() > want else (lo, m)
    set_fn((lo + hi) / 2); return (lo + hi) / 2
def foot_frame(f, u):
    """tilt matrix for b.foot: the foot points along f (heel to toes), u = out of the top of the foot."""
    f = V(f).normalized(); u = V(u); u = (u - u.dot(f) * f).normalized()
    return Matrix((-(f.cross(u)), -f, u)).transposed()
def mid_shoulder(b): return (b.shoulder("L") + b.shoulder("R")) / 2

def pitch_for(b, set_trunk, z_want, lo=40, hi=110):
    """The hip pitch that puts the middle of the shoulders at height z_want. set_trunk(pitch) poses hips and spine."""
    for _ in range(22):
        m = (lo + hi) / 2; set_trunk(m)
        z = (b.shoulder("L").z + b.shoulder("R").z) / 2
        lo, hi = (m, hi) if z > z_want else (lo, m)
    set_trunk((lo + hi) / 2); return (lo + hi) / 2

# ---------- legs ----------
def kneel_leg(b, i, knee_xy, toe_in=0, foot_down=32):
    """Kneel on this knee; the shin goes back on the floor and the top of the foot lies on the floor."""
    k = V(knee_xy[0], knee_xy[1], KZ); dy = math.sqrt(b.SHANK ** 2 - (AZ - KZ) ** 2)
    a = k + V(-SX[i] * toe_in, 0, 0); a = V(a.x, k.y + math.sqrt(max(.01, dy ** 2 - (a.x - k.x) ** 2)), AZ)
    hint = k - (b.hip(i) + a) / 2
    b.foot(i, a, tilt=rot_x(rad(180 - foot_down)), knee=hint)
def hip_over_knee(b, knee_y, ext=0, x=0):
    """Hip middle for a thigh from a knee on the floor: ext = degrees that the thigh leans back (hip in front of the knee)."""
    return V(x, knee_y - b.THIGH * math.sin(rad(ext)), KZ + b.THIGH * math.cos(rad(ext)))
def flat_hand(b, i, at, along=FWD, elbow=None):
    b.hand(i, V(at[0], at[1], .018), palm=DOWN, along=along, grip="flat", elbow=elbow)

# ---------- bases ----------
def all_fours(b, flex=0, neck=0, knee_w=.11, hand_w=.20, hand_y=None, shoulder_z=.555):
    """Hands and knees: knees under the hips, hands under the shoulders (fixed on the floor). Returns the hand y."""
    hip = V(0, 0, KZ + b.THIGH - .004)
    def trunk(p): b.hips(hip, pitch=p); b.spine(flex); b.neck(neck)
    pitch_for(b, trunk, shoulder_z)
    for i in SIDES: kneel_leg(b, i, (SX[i] * knee_w, 0))
    return hip

def on_back(b, y=.15, z=.118, roll=0):
    b.hips((0, y, z), pitch=-90, roll=roll)

# ======================================================================================== back and trunk
@movement("cat-cow", seconds=(1.8, .3, 1.8, .2), things=mat(), view=80)
def cat_cow(b, s):
    HY = -.50; hand = V(0, HY, .05)
    hip = V(0, .0, KZ + b.THIGH - .004); f = mix(-24, 30, s)
    def trunk(p): b.hips(hip, pitch=p); b.spine(f, upper=f * .9); b.neck(mix(-34, 38, s))
    fit(trunk, lambda: (mid_shoulder(b) - hand).length, .50, 55, 115)
    b.shoulders(back=mix(6, -10, s))
    for i in SIDES: kneel_leg(b, i, (SX[i] * .11, 0))
    for i in SIDES: flat_hand(b, i, (SX[i] * .19, HY), elbow=V(SX[i] * .2, 1, 0))

@movement("childs-pose", seconds=HOLD, things=mat(), view=80)
def childs_pose(b, s):
    ky = .15
    k = smooth(min(1, s * 1.6)); a = rad(mix(6, 60, k)); hip = V(0, ky + (b.THIGH - .006) * math.sin(a), KZ + (b.THIGH - .006) * math.cos(a))
    b.hips(hip, pitch=mix(80, 88, s)); b.spine(mix(5, 16, s), upper=mix(5, 8, s)); b.neck(mix(20, 18, s)); b.shoulders(up=mix(0, 10, s))
    for i in SIDES: kneel_leg(b, i, (SX[i] * .15, ky), toe_in=.08)
    for i in SIDES: flat_hand(b, i, (SX[i] * .17, mix(-.42, -.69, s)), elbow=V(SX[i] * .5, 0, 1))

# ======================================================================================== hip
@movement("half-kneeling-hip-flexor", seconds=HOLD, things=mat(), view=70)
def half_kneeling_hip_flexor(b, s):
    # left knee down (the stretched side), right foot in front
    ky = .20; e = mix(0, 18, s); hip = hip_over_knee(b, ky, e, x=0)
    b.hips(hip, pitch=mix(0, -6, s)); b.spine(0); b.shoulders(back=4)
    kneel_leg(b, "L", (.10, ky))
    b.foot("R", (-.11, ky - .50 - b.THIGH * math.sin(rad(e)) * .4), toe_out=5)
    for i in SIDES: b.arm(i, flex=8, abduct=8, elbow=20, pronate=90)

@movement("figure-4-stretch", seconds=HOLD, things=mat(), view=60)
def figure_4(b, s):
    on_back(b); b.neck(mix(15, 30, s)); b.spine(0, upper=mix(0, 16, s))
    # the left ankle lies on the right thigh (the left buttock is stretched); the hands pull the right thigh in
    fl = mix(62, 112, s)
    b.leg("R", flex=fl, knee=mix(95, 92, s), abduct=2)
    K, H = b.knee("R"), b.hip("R"); thigh = (K - H).normalized()
    top = thigh.cross(V(1, 0, 0)).normalized()
    if top.z < 0: top = -top
    A = H + thigh * (b.THIGH - .09) + top * .085 + V(-.02, 0, 0)
    b.foot("L", A, tilt=rot_z(rad(-90)) @ rot_x(rad(-30)), knee=V(1, -.3, .4))
    sh = (A - b.knee("L")).normalized()                # the foot is pulled up (flexed), across the right thigh
    b.foot("L", A, tilt=foot_frame(top - top.dot(sh) * sh + V(-.3, 0, 0), -sh), knee=V(1, -.3, .4))
    for i in SIDES:
        g = H + thigh * (b.THIGH * .70) - top * .07 + V(SX[i] * .06, 0, 0)
        rest = b.chest(V(SX[i] * .26, .02, .78)); rest.z = .03
        k = smooth(max(0, (s - .3) / .7)); b.hand(i, mix(rest, g, k), palm=mix(DOWN, top, k), along=mix(FWD, V(-SX[i], 0, 0), k), grip="flat" if k < .5 else "closed", elbow=V(SX[i], .3, -.2))

# ======================================================================================== thigh
@movement("standing-quad-stretch", seconds=HOLD, things=[wall_x(-.50)], view=60, balance=True)
def standing_quad(b, s):
    # stand on the right leg, right hand on the wall; left knee bends, left hand holds the left ankle
    b.hips((-.06, .0, .852), roll=-2, pitch=mix(2, -2, s)); b.spine(0, side=mix(2, 6, s))
    b.foot("R", (-.09, 0), toe_out=6)
    kb = smooth(min(1, s / .7)); b.leg("L", flex=mix(0, -4, kb), knee=mix(5, 155, kb), ankle=mix(0, -45, kb))
    b.hand("R", (-.49, -.12, 1.25), palm=V(-1, 0, 0), along=UP, grip="flat")
    A = b.ankle("L"); g = A + V(.035, .035, .045); g = g + (b.shoulder("L") - g).normalized() * .035
    hang = b.chest(V(.24, .02, .80)); k = smooth(max(0, min(1, (s - .3) / .7)))
    b.hand("L", mix(hang, g, k), palm=mix(V(-1, 0, 0), V(-1, -.4, 0), k), along=mix(DOWN, V(0, 1, .3), k), elbow=V(.4, .3, -1), grip="open" if k < .6 else "closed")

@movement("butterfly-stretch", seconds=HOLD, things=mat(), view=25)
def butterfly(b, s):
    b.hips((0, 0, .112), pitch=mix(10, 26, s)); b.spine(mix(4, 6, s)); b.neck(mix(-4, -10, s))
    for i in SIDES:
        b.foot(i, V(SX[i] * .075, -.30, .062), tilt=rot_y(rad(SX[i] * 72)) @ rot_z(rad(SX[i] * 8)), knee=V(SX[i], -.1, .22))
    for i in SIDES:
        A = b.ankle(i); g = A + V(-SX[i] * .01, -.06, .04)
        b.hand(i, g, palm=V(-SX[i], 0, -.2), along=V(-SX[i] * .4, -.2, -1), elbow=V(SX[i], .2, -.2))

@movement("deep-squat-hold", seconds=HOLD, things=mat(), view=30, balance=True)
def deep_squat(b, s):
    lean = mix(2, 38, s)
    b.hips((0, mix(0, .13, s), mix(.855, .32, s)), pitch=lean); b.spine(mix(0, 6, s)); b.neck(-.5 * lean)
    for i in SIDES: b.foot(i, (SX[i] * .21, .02), toe_out=25)
    c = b.chest().to_3x3()
    for i in SIDES:
        g = b.chest(V(SX[i] * .016, -.24, 1.20)); k = smooth(s)
        g = mix(b.chest(V(SX[i] * .21, -.04, .80)), g, k)
        b.hand(i, g, palm=c @ mix(V(-SX[i], 0, 0), V(-SX[i], 0, 0), k), along=c @ mix(DOWN, V(0, -.4, 1), k), grip="flat", elbow=c @ V(SX[i] * .6, -.2, -1))

# ---------- more helpers ----------
def keys(t, table):
    """table: [(t0, (a, b, ...)), ...] sorted, first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def stand_on(b, i, z=.852, lean=0, roll=None, yaw=0):
    """Stand on leg i: the hips go over that foot a little."""
    b.hips((SX[i] * .045, 0, z), pitch=lean, roll=(-SX[i] * 2.5 if roll is None else roll), yaw=yaw)
    b.foot(i, (SX[i] * .085, 0), toe_out=6)
def prayer(b, k=1.0, z=1.18, y=-.24, rest_z=.80):
    """Both hands from the sides (k = 0) to palms together in front of the chest (k = 1)."""
    c = b.chest().to_3x3()
    for i in SIDES:
        g = mix(b.chest(V(SX[i] * .21, -.04, rest_z)), b.chest(V(SX[i] * .016, y, z)), k)
        b.hand(i, g, palm=c @ V(-SX[i], 0, 0), along=c @ mix(DOWN, V(0, -.4, 1), k), grip="flat", elbow=c @ V(SX[i] * .6, -.2, -1))
def hands_on_hips(b):
    c = b.chest().to_3x3()
    for i in SIDES:
        b.hand(i, b.pelvis(V(SX[i] * .155, -.01, .98)), palm=c @ V(-SX[i], .2, 0), along=c @ V(-SX[i] * .3, -.6, -.7), grip="flat", elbow=c @ V(SX[i], .4, 0))

# ======================================================================================== hip (2)
@movement("hip-90-90-switch", seconds=(1.4, .2, 1.4, .2), things=mat(), view=10)
def hip_90_90(b, s):
    th = mix(80, -80, s)                       # + = knees fall to the figure's left
    b.hips((0, 0, .113), pitch=-34, roll=th * .02); b.spine(8, side=-th * .03); b.neck(22)
    for i in SIDES:
        b.foot(i, V(SX[i] * .30, -.44, .075), tilt=rot_y(rad(th * .55)), knee=V(math.sin(rad(th)), -.15, math.cos(rad(th))))
    for i in SIDES: flat_hand(b, i, (SX[i] * .21, .30), along=V(SX[i] * .3, 1, 0), elbow=V(0, 1, 0))

@movement("adductor-rock-back", seconds=(1.5, .5, 1.3, .4), things=mat(), view=150)
def adductor_rock_back(b, s):
    HY = -.50; hand = V(.0, HY, .05); a = mix(4, 50, s); kn = V(-.11, 0, KZ)
    hr = kn + (b.THIGH - .006) * V(0, math.sin(rad(a)), math.cos(rad(a))); hip = hr + V(.09, 0, 0)
    def trunk(p): b.hips(hip, pitch=p); b.spine(mix(0, -4, s)); b.neck(-12)
    fit(trunk, lambda: (mid_shoulder(b) - hand).length, .50, 30, 115)
    kneel_leg(b, "R", (-.11, 0))
    b.foot("L", (.74, .02), toe_out=0, knee=V(0, -.2, 1))
    for i in SIDES: flat_hand(b, i, (SX[i] * .19, HY), elbow=V(SX[i] * .2, 1, 0))

@movement("cossack-squat", seconds=(2.0, .3, 1.5, .4), things=mat(), view=15, balance=True)
def cossack(b, s):
    # mirrored text: the left knee bends, the right leg stays straight (the right adductors stretch)
    b.hips((mix(0, .33, s), mix(0, .14, s), mix(.75, .40, s)), pitch=mix(2, 30, s), roll=mix(0, -6, s)); b.spine(mix(0, 4, s), side=mix(0, 6, s)); b.neck(mix(0, -20, s))
    b.foot("L", (.46, 0), toe_out=20)
    b.foot("R", (-.46, 0), toe_out=20, heel=0)
    prayer(b, smooth(s), z=1.15, y=-.26)

@movement("couch-stretch", seconds=HOLD, things=mat() + [wall_y(.20, -.7, .7)], view=75)
def couch_stretch(b, s):
    ky = -.045; e = mix(34, 28, s); hip = hip_over_knee(b, ky, e, x=0) + V(0, 0, 0)
    b.hips(hip, pitch=mix(42, -4, s)); b.spine(mix(6, 0, s)); b.neck(mix(-20, 0, s))
    # the left shin goes up the wall, the top of the foot on the wall
    k = V(.10, ky, KZ); A = V(.10, .09, KZ + math.sqrt(b.SHANK ** 2 - (.09 - ky) ** 2))
    b.foot("L", A, tilt=foot_frame(V(0, .78, .62), V(0, 1, -.6)), knee=k - (b.hip("L") + A) / 2)
    b.foot("R", (-.12, hip.y - .50), toe_out=6)
    K = b.knee("R")
    for i in SIDES:
        g = K + V(SX[i] * .055, .07, .055) if s < 1.1 else None
        g = mix(g, (K + b.hip("R")) / 2 + V(SX[i] * .06 + .02, 0, .08), s)
        b.hand(i, g, palm=DOWN, along=V(0, -1, -.3), grip="flat", elbow=V(SX[i], .5, 0))

@movement("hip-cars", cycle=6.0, things=[post(-.42, -.05)], view=40, balance=True)
def hip_cars(b, t):
    # stand on the right leg, the right hand on a post; the left knee draws a big slow circle
    fl, ab, ro, kn = keys(t, [(0, (0, 0, 0, 4)), (.25, (100, 5, 10, 110)), (.45, (75, 60, 25, 110)), (.6, (40, 55, -35, 110)),
                              (.8, (-10, 12, -10, 60)), (.92, (-5, 3, -3, 25)), (1, (0, 0, 0, 4))])
    b.hips((-.085 - .02 * ab / 55, .0, .852), pitch=1, roll=-2.5 - 5 * ab / 55); b.foot("R", (-.085, 0), toe_out=6); b.spine(0, side=3 + 4 * ab / 55)
    b.leg("L", flex=fl, abduct=ab, rotate=ro, knee=kn, ankle=-10)
    b.hand("R", (-.42 + .035, -.05, 1.0), palm=V(-1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("L", abduct=25, elbow=20, flex=5)

@movement("leg-swing-front", cycle=1.5, things=[post(-.40, 0)], view=80, balance=True)
def leg_swing_front(b, t):
    w = -math.cos(2 * math.pi * t)
    stand_on(b, "R", lean=-w * 4); b.hips((-.06, .02 * w, .852), pitch=-w * 4, roll=-3); b.foot("R", (-.085, 0), toe_out=6); b.spine(0); b.neck(w * 3)
    b.leg("L", flex=18 + 44 * w, knee=8 + 10 * max(0, -w), ankle=-5 - 15 * max(0, -w))
    b.hand("R", (-.40 + .035, 0, 1.02), palm=V(-1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("L", abduct=30, elbow=25, flex=-5 * w)

@movement("leg-swing-side", cycle=1.5, things=[wall_y(-.50, -.8, .8)], view=200, balance=True)
def leg_swing_side(b, t):
    w = -math.cos(2 * math.pi * t)
    b.hips((-.065 - .035 * max(0, w), 0, .852), pitch=6, roll=-3 - 4 * w); b.foot("R", (-.085, 0), toe_out=6); b.spine(0)
    b.leg("L", flex=12 + 10 * max(0, -w), abduct=12 + 34 * w, knee=8, ankle=-5)
    for i in SIDES: b.hand(i, (SX[i] * .20 - .04, -.50 + .035, 1.22), palm=FWD, along=UP, grip="flat", elbow=V(SX[i], .3, -1))

@movement("worlds-greatest-stretch", seconds=(3.0, .8, 2.4, .6), things=mat(), view=60)
def worlds_greatest(b, s):
    # mirrored text: the left foot is in front; both hands inside it, then the chest turns left and the left hand goes up
    ka = smooth(min(1, s / .4)); kb = smooth(max(0, (s - .4) / .6))
    HL, HR = V(-.02, -.62, .05), V(-.30, -.62, .05)
    hip = V(.02, .0, .52)
    def trunk(p): b.hips(hip, pitch=p, yaw=-4); b.spine(mix(10, 4, kb), turn=mix(0, 55, kb), side=0); b.neck(mix(-10, -15, kb), turn=mix(0, 30, kb))
    fit(trunk, lambda: (b.shoulder("R") - HR).length, .51, 30, 110)
    b.foot("L", (.12, -.50), toe_out=6)
    b.foot("R", (-.12, .80), heel=70, knee=V(0, -.2, -1))
    flat_hand(b, "R", HR, elbow=V(-.2, 1, 0))
    c = b.chest().to_3x3()
    if kb <= 0:
        # the left elbow goes down to the inside of the left foot
        g = mix(HL, V(.02, -.50, .30), ka)
        b.hand("L", g, palm=mix(DOWN, V(1, .2, 0), ka), along=mix(FWD, DOWN, ka), grip="flat" if ka < .5 else "closed", elbow=V(.2, .3, -1))
    else:
        S = b.shoulder("L"); g0 = V(.02, -.50, .30); d0 = (g0 - S).normalized(); d1 = (c @ V(1, 0, 0)).normalized()
        d = (d0 * (1 - kb) + d1 * kb).normalized(); g = S + d * mix((g0 - S).length, .60, kb)
        b.hand("L", g, palm=c @ mix(V(1, 0, 0), V(0, -1, 0), kb), along=mix(DOWN, c @ V(1, 0, 0), kb), grip="closed" if kb < .4 else "open", elbow=c @ V(0, .3, -1) if kb < .5 else c @ V(0, 1, 0))

# ======================================================================================== ankle and calf
def wall_hands(b, wy, z, w=.22, elbow_out=.6):
    for i in SIDES: b.hand(i, (SX[i] * w, wy + .035, z), palm=FWD, along=V(SX[i] * .15, 0, 1), grip="flat", elbow=V(SX[i] * elbow_out, .3, -1))
def hip_for_knee(b, knee, hy, hx=0):
    """Hip middle at y = hy so that the left thigh reaches this knee."""
    d = V(hx + .09, hy, 0) - V(knee.x, knee.y, 0)
    return V(hx, hy, knee.z + math.sqrt(max(.01, (b.THIGH - .004) ** 2 - d.length ** 2)))
def knee_from_ankle(b, ankle, dorsi, x_in=0):
    """Knee over a flat foot, with the shank tilted forward by `dorsi` degrees."""
    return ankle + b.SHANK * V(x_in, -math.sin(rad(dorsi)), math.cos(rad(dorsi)))

@movement("knee-to-wall", seconds=(1.2, .8, 1.0, .3), things=[wall_y(-.29, -.7, .7)], view=70)
def knee_to_wall(b, s):
    A = V(.10, .0, b.ANKLE_H); d = mix(8, 38, s); K = knee_from_ankle(b, A, d)
    hip = hip_for_knee(b, K, mix(.12, .02, s))
    b.hips(hip, pitch=mix(4, 10, s)); b.spine(0); b.neck(-6)
    b.foot("L", (.10, .0), knee=K - (b.hip("L") + A) / 2)
    b.foot("R", (-.12, .42), heel=mix(10, 25, s))
    wall_hands(b, -.29, 1.12)

@movement("calf-stretch-straight", seconds=HOLD, things=[wall_y(-.50, -.7, .7)], view=75)
def calf_straight(b, s):
    ay = .46; hy = mix(.20, .08, s); z = b.ANKLE_H + math.sqrt(.772 ** 2 - (ay - hy) ** 2)
    b.hips((0, hy, z), pitch=deg(math.atan2(ay - hy, z)) * .9); b.spine(0); b.neck(-8)
    b.foot("L", (.11, ay), toe_out=0)
    b.foot("R", (-.11, -.08), toe_out=4)
    wall_hands(b, -.50, 1.30)

@movement("calf-stretch-bent", seconds=HOLD, things=[wall_y(-.42, -.7, .7)], view=75)
def calf_bent(b, s):
    A = V(.11, .24, b.ANKLE_H); K = knee_from_ankle(b, A, mix(6, 30, s))
    hip = hip_for_knee(b, K, mix(.10, .04, s))
    b.hips(hip, pitch=mix(6, 12, s)); b.spine(0); b.neck(-6)
    b.foot("L", (.11, .24), knee=K - (b.hip("L") + A) / 2)
    b.foot("R", (-.11, -.04), toe_out=4)
    wall_hands(b, -.42, 1.18)

@movement("ankle-circles", cycle=2.0, things=[post(-.42, -.05)], view=40, balance=True)
def ankle_circles(b, t):
    b.hips((-.085, 0, .852), roll=-3); b.foot("R", (-.085, 0), toe_out=6); b.spine(0, side=2)
    b.leg("L", flex=35, knee=55, abduct=3)
    ph = 2 * math.pi * t; dorsi, inv = 22 * math.cos(ph), 20 * math.sin(ph)
    Sh = b.rig.delta("lowerleg02.L"); A = b.ankle("L"); K = b.knee("L")
    b.foot("L", A, tilt=Sh @ rot_y(rad(inv)) @ rot_x(rad(-dorsi + 10)), knee=K - (b.hip("L") + A) / 2)
    b.hand("R", (-.42 + .035, -.05, 1.0), palm=V(-1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("L", abduct=12, elbow=15)

@movement("banded-ankle-mobilisation", seconds=(1.2, .8, 1.0, .3), view=60,
          things=mat() + [Thing("post", FRAME).box((.10, .10, .60), (.12, .80, .30))] + line("band", .008, RUBBER))
def banded_ankle(b, s):
    ky = .20; kn = V(-.10, ky, KZ)
    A = V(.10, -.36, b.ANKLE_H); K = knee_from_ankle(b, A, mix(12, 38, s))
    hy = mix(.04, -.03, s); hr = V(-.09, hy, 0)
    hip = V(0, hy, KZ + math.sqrt((b.THIGH - .005) ** 2 - (hy - ky) ** 2))
    b.hips(hip, pitch=mix(4, 12, s)); b.spine(0); b.neck(-10)
    kneel_leg(b, "R", (-.10, ky))
    b.foot("L", (.10, -.36), knee=K - (b.hip("L") + A) / 2)
    for i in SIDES:
        g = b.knee("L") + V(SX[i] * .045, .02, .07)
        b.hand(i, g, palm=V(-SX[i], 0, -.5), along=V(0, -.6, -.8), grip="flat", elbow=V(SX[i], .2, 0))
    return {"band": (b.ankle("L") + V(.035, -.03, .0), V(.12, .75, .10))}

# skip "float": the feet stand on the step, not on the floor
@movement("slow-heel-raise", seconds=(2.0, .3, 3.0, .3), view=70, balance=True, skip=("float",),
          things=[Thing("step", PAD).box((.80, .34, .18), (0, -.135, .09), solid=True), post(-.40, -.08, 1.36)])
def slow_heel_raise(b, s):
    h = mix(-16, 30, s); z = .18
    b.hips((0, mix(.05, -.02, s), .852 + z + mix(-.02, .05, s)), pitch=2); b.spine(0)
    for i in SIDES: b.foot(i, (SX[i] * .10, .085), toe_out=4, heel=h, z=z)
    b.hand("R", (-.40 + .035, -.08, 1.30), palm=V(-1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("L", abduct=8, elbow=10)

# ======================================================================================== thigh
@movement("side-lying-quad-stretch", seconds=HOLD, things=mat_x(), view=15)
def side_lying_quad(b, s):
    # lie on the right side; the left (top) knee bends and the left hand holds the left ankle
    b.hips((0, 0, .175), roll=-90); b.spine(mix(0, 12, s), side=14, turn=mix(0, 22, s)); b.neck(0, side=6)
    b.leg("R", flex=50, knee=70)
    kb = smooth(min(1, s / .7))
    def lg(f): b.leg("L", flex=mix(10, f, kb), knee=mix(15, 150, kb), ankle=mix(-10, -40, kb))
    lg(0)
    b.hand("R", (-.88, -.06, .05), palm=V(0, -.3, 1), along=V(-1, 0, 0), grip="open", elbow=V(0, -1, .3))
    A = b.ankle("L"); g = A + b.pelvis().to_3x3() @ V(.0, .045, .03); g = g + (b.shoulder("L") - g).normalized() * .05
    hang = b.chest(V(.24, -.10, .85)); k = smooth(max(0, min(1, (s - .25) / .75)))
    S = b.shoulder("L"); P3 = b.pelvis().to_3x3()
    b.hand("L", mix(hang, g, k), palm=mix(P3 @ V(-1, 0, 0), P3 @ V(0, -1, 0), k), along=mix(P3 @ DOWN, (g - S).normalized(), k),
           grip="open" if k < .6 else "closed", elbow=P3 @ V(.4, .5, -.6))

@movement("strap-hamstring-stretch", seconds=HOLD, things=mat() + line("strapL", .006, RUBBER) + line("strapR", .006, RUBBER), view=70)
def strap_hamstring(b, s):
    on_back(b); b.spine(0, upper=4); b.neck(12)
    b.leg("R", flex=0, knee=3, ankle=0)
    b.leg("L", flex=mix(25, 78, s), knee=mix(14, 8, s), ankle=mix(0, 12, s), abduct=2)
    F = b.rig.delta("foot.L"); P = b.ankle("L") + F @ V(0, -.085, -.07); r = {}
    for i in SIDES:
        S = b.shoulder(i); q = P + V(SX[i] * .035, 0, 0); g = S + (q - S).normalized() * .44 + V(SX[i] * .02, 0, 0)
        b.hand(i, g, palm=V(-SX[i], 0, 0), along=(q - S).normalized(), grip="closed", elbow=V(SX[i], 0, -.5))
        r["strap" + i] = (b.grip(i), q)
    return r

@movement("active-straight-leg-raise", seconds=(1.4, 1.0, 1.4, .4), things=mat(), view=70)
def active_slr(b, s):
    on_back(b); b.spine(0); b.neck(10)
    b.leg("R", flex=0, knee=3, ankle=10)
    b.leg("L", flex=mix(0, 72, s), knee=3, ankle=15)
    for i in SIDES: b.arm(i, abduct=14, elbow=6, pronate=180)

@movement("standing-side-stretch", seconds=HOLD, things=[wall_x(.62)], view=-15)   # no balance check: the left hand leans on the wall
def standing_side(b, s):
    # left side to the wall, left hand on the wall; the left leg crosses behind the right; the right arm reaches over toward the wall
    b.hips((mix(.02, .08, s), .03, mix(.845, .825, s)), roll=mix(0, 5, s)); b.spine(0, side=mix(2, 16, s)); b.neck(0, side=mix(0, 8, s))
    b.foot("R", (-.02, -.02), toe_out=6)
    b.foot("L", (-.08, .13), toe_out=-4, heel=8)
    b.hand("L", (.62 - .03, -.02, 1.22), palm=V(1, 0, 0), along=UP, grip="flat", elbow=V(.2, .4, -1))
    b.arm("R", abduct=mix(10, 165, smooth(s)), elbow=mix(10, 12, s), rotate=0)

# ======================================================================================== groin
@movement("side-lunge-stretch", seconds=HOLD, things=mat(), view=15, balance=True)
def side_lunge(b, s):
    # mirrored text: the left knee bends, the right leg stays straight (the right inner thigh stretches)
    b.hips((mix(0, .22, s), mix(0, .12, s), mix(.73, .50, s)), pitch=mix(2, 26, s), roll=mix(0, -4, s)); b.spine(mix(0, -4, s), side=mix(0, 4, s)); b.neck(mix(0, -16, s))
    for i in SIDES: b.foot(i, (SX[i] * .50, 0), toe_out=6)
    prayer(b, smooth(s), z=1.15, y=-.26)

@movement("standing-adductor-stretch", seconds=HOLD, things=mat(), view=-10, balance=True)
def standing_adductor(b, s):
    # mirrored text: the right foot turns out and the right knee bends; the hips go right (the left inner thigh stretches)
    b.hips((mix(0, -.15, s), mix(0, .02, s), mix(.76, .69, s)), roll=mix(0, 3, s)); b.spine(0, side=mix(0, -3, s))
    b.foot("L", (.42, 0), toe_out=4)
    b.foot("R", (-.42, 0), toe_out=mix(10, 45, smooth(min(1, s * 2))))
    hands_on_hips(b)

# ======================================================================================== back (2)
@movement("open-book", seconds=(1.8, .4, 1.6, .2), view=10,
          things=mat_x() + [Thing("cushion", (.55, .45, .40)).box((.30, .30, .10), (-.78, -.02, .05), solid=True)])
def open_book(b, s):
    # mirrored text: lie on the right side, hips and knees at 90 degrees; the top (left) arm opens back to the floor
    b.hips((0, 0, .175), roll=-90); b.spine(0, side=14, turn=mix(0, 62, s)); b.neck(0, side=10, turn=mix(0, 55, s))
    for i in SIDES: b.leg(i, flex=90, knee=90, abduct=(-3 if i == "R" else 3))
    SR = b.shoulder("R")
    b.hand("R", (SR.x + .02, -.50, .045), palm=V(-.2, 0, 1), along=V(0, -1, 0), grip="flat", elbow=V(0, -.3, 1))
    S = b.shoulder("L"); ph = rad(mix(-34, 196, s)); g = S + .60 * V(0, -math.cos(ph), math.sin(ph))
    if g.z < .04: g.z = .04
    b.hand("L", g, palm=V(0, -math.sin(ph), -math.cos(ph)) * -1, along=V(0, -math.cos(ph), math.sin(ph)), grip="flat", elbow=V(1, 0, 0))

@movement("thread-the-needle", seconds=HOLD, things=mat(), view=40)
def thread_the_needle(b, s):
    # mirrored text: the left arm slides under the body to the right, palm up; the left shoulder and the head go down
    HY = -.50; hip = V(0, 0, KZ + b.THIGH - .004); hand = V(-.19, HY, .05)
    def trunk(p): b.hips(hip, pitch=p, roll=mix(0, 6, s)); b.spine(mix(0, 10, s), turn=mix(0, -48, s), side=0); b.neck(mix(-10, 15, s), turn=mix(0, -35, s))
    fit(trunk, lambda: (b.shoulder("R") - hand).length, mix(.50, .38, s), 40, 130)
    for i in SIDES: kneel_leg(b, i, (SX[i] * .11, 0))
    flat_hand(b, "R", hand, elbow=V(-.6, 1, .2))
    g = mix(V(.19, HY, .05), V(-.40, -.30, .045), smooth(s))
    b.hand("L", g, palm=mix(DOWN, V(.2, 0, 1), smooth(s)), along=mix(FWD, V(-1, -.1, 0), smooth(s)), grip="flat", elbow=V(.3, .2, 1))

# ======================================================================================== shoulder
@movement("doorway-chest-stretch", seconds=HOLD, view=25, things=[Thing("door", (.62, .55, .42)).box((.12, .12, 2.10), (.56, .0, 1.05)).box((.12, .12, 2.10), (-.56, .0, 1.05)).box((1.24, .12, .10), (0, 0, 2.10))])
def doorway_chest(b, s):
    # mirrored text: the left forearm on the frame, elbow at shoulder height; the left foot steps forward; the chest turns right
    b.hips((mix(.03, .05, s), mix(.0, -.12, s), .835), yaw=mix(0, -8, s), pitch=mix(0, 4, s)); b.spine(0, turn=mix(0, -22, s)); b.neck(0, turn=mix(0, -10, s))
    b.foot("L", (.12, mix(-.05, -.26, smooth(min(1, s * 2.2)))), toe_out=4)
    b.foot("R", (-.12, .05), toe_out=8)
    b.hand("L", (.47, .065, 1.66), palm=V(0, -1, 0), along=UP, grip="flat", elbow=V(1, .3, -.2))
    b.arm("R", abduct=8, elbow=10)

@movement("shoulder-circles", cycle=2.0, view=60)
def shoulder_circles(b, t):
    up, back = keys(t, [(0, (0, 0)), (.25, (16, 4)), (.5, (3, 15)), (.7, (-6, 3)), (.85, (0, -10)), (1, (0, 0))])
    b.hips((0, 0, .855)); b.spine(0); b.shoulders(up=up, back=back)
    for i in SIDES: b.foot(i, (SX[i] * .12, 0), toe_out=8)
    for i in SIDES: b.arm(i, abduct=6, elbow=8)

# ======================================================================================== balance
@movement("one-leg-stand", seconds=HOLD, view=30, balance=True)
def one_leg_stand(b, s):
    # mirrored text: stand on the left leg, the right foot comes up
    b.hips((mix(.0, .075, s), 0, mix(.855, .848, s)), roll=mix(0, 2.5, s)); b.spine(0, side=mix(0, -2, s))
    b.foot("L", (.10, 0), toe_out=6)
    k = smooth(max(0, (s - .25) / .75))
    if k <= 0: b.foot("R", (-.10, 0), toe_out=6)
    else: b.leg("R", flex=mix(0, 25, k), knee=mix(2, 60, k), ankle=mix(0, -15, k))
    for i in SIDES: b.arm(i, abduct=mix(6, 18, s), elbow=12)

@movement("one-leg-hinge-reach", seconds=(2.0, .3, 1.7, .4), view=80, balance=True)
def one_leg_hinge(b, s):
    # mirrored text: stand on the left leg; the right leg goes back in line with the trunk
    p = mix(0, 72, s)
    b.hips((.075, mix(0, .16, s), mix(.848, .80, s)), pitch=p, roll=2.5); b.spine(mix(0, 4, s)); b.neck(-p * .45)
    b.foot("L", (.10, 0), toe_out=4)
    b.leg("R", flex=mix(0, -4, s), knee=mix(3, 6, s), ankle=mix(0, -20, s))
    for i in SIDES: b.arm(i, flex=mix(5, p + 6, s), elbow=8, abduct=4)

@movement("one-leg-reach-three", cycle=7.5, view=20, balance=True)
def one_leg_reach_three(b, t):
    # mirrored text: stand on the left leg, hands on the hips; the right toes touch forward, to the side, then back and across
    T = [(0, (-.10, .0, .0, .852, 0)), (.08, (-.10, .0, .06, .85, 0)), (.18, (-.08, -.42, .0, .73, 10)), (.30, (-.10, -.02, .07, .84, 0)),
         (.42, (-.48, .02, .0, .74, 6)), (.55, (-.10, .0, .07, .84, 0)), (.68, (.12, .40, .0, .74, 18)), (.82, (-.08, .02, .06, .85, 0)), (.92, (-.10, .0, .0, .852, 0)), (1, (-.10, .0, .0, .852, 0))]
    fx, fy, fz, hz, pitch = keys(t, T)
    b.hips((.06, 0, hz), pitch=pitch, roll=2.5); b.spine(0)
    b.foot("L", (.10, 0), toe_out=6)
    b.foot("R", (fx, fy), z=fz, heel=(25 if fz < .01 and abs(fy) + abs(fx + .10) > .1 else 0), toe_out=6)
    hands_on_hips(b)

# ======================================================================================== warm-up drills (in place)
def swing_leg(b, i, h, **kw):
    """Leg by joint angles, blended at small h into the foot flat on the floor (so that the foot lands where it took off)."""
    b.leg(i, **kw); e = smooth(min(1, h / .3))
    A1 = b.ankle(i); M1 = b.rig.delta("foot." + i); A0 = V(SX[i] * .10, 0, b.ANKLE_H); M0 = rot_z(rad(SX[i] * 4))
    b.foot(i, mix(A0, A1, e), tilt=M0.to_quaternion().slerp(M1.to_quaternion(), e).to_matrix(), knee=FWD)
def run_in_place(b, t, knee_up, hop=0.0):
    """One stride each half cycle: the left leg works in the first half, the right in the second."""
    p = (t * 2 + .5) % 1; sw = "L" if (t + .25) % 1 < .5 else "R"; st = "R" if sw == "L" else "L"; h = math.sin(math.pi * p)   # peaks at t = 0 and 0.5
    b.hips((SX[st] * .02 * h, 0, .848 + (.012 + hop) * h), pitch=4 if knee_up else 6); b.spine(0, turn=SX[sw] * 4 * h)
    b.foot(st, (SX[st] * .10, 0), toe_out=4, heel=12 * h + 200 * hop * h, z=hop * h, knee=FWD)
    if knee_up: swing_leg(b, sw, h, flex=(80 if not hop else 70) * h, knee=(95 if not hop else 80) * h, ankle=-22 * h)
    else: swing_leg(b, sw, h, flex=6 * h, knee=128 * h, ankle=-35 * h)
    big = 70 if hop else 45
    b.arm(st, flex=big * h, elbow=85, abduct=6); b.arm(sw, flex=-32 * h, elbow=85, abduct=6)

@movement("high-knees", cycle=0.8, view=70)
def high_knees(b, t): run_in_place(b, t, True)

@movement("heel-kicks", cycle=0.8, view=80)
def heel_kicks(b, t): run_in_place(b, t, False)

# skip "float": a skip has a short time in the air
@movement("skips", cycle=1.2, view=70, skip=("float",))
def skips(b, t): run_in_place(b, t, True, hop=.045)

def step_track(b, t, T, lift=.05):
    """T: [(t, (Lx, Ly, Rx, Ry, yaw)), ...]. A foot that moves lifts a little."""
    a = keys(t, T); dt = .01
    n = keys(min(1, t + dt), T)
    return a, [abs(n[0] - a[0]) + abs(n[1] - a[1]) > 1e-4, abs(n[2] - a[2]) + abs(n[3] - a[3]) > 1e-4]

@movement("side-shuffle", cycle=2.4, view=15)
def side_shuffle(b, t):
    # two shuffles to the figure's left (+X), then two back: each leg leads once
    T = [(0, (.15, 0, -.15, 0, 0)), (.12, (.40, 0, -.15, 0, 0)), (.25, (.40, 0, .10, 0, 0)), (.37, (.62, 0, .10, 0, 0)), (.50, (.62, 0, .32, 0, 0)),
         (.62, (.62, 0, .07, 0, 0)), (.75, (.37, 0, .07, 0, 0)), (.87, (.37, 0, -.15, 0, 0)), (1, (.15, 0, -.15, 0, 0))]
    (lx, ly, rx, ry, _), mv = step_track(b, t, T)
    cx = keys(t, [(k, ((v[0] + v[2]) / 2,)) for k, v in T])[0]
    b.hips((cx, .06, .74), pitch=22); b.spine(4); b.neck(-18)
    for i, x, m in (("L", lx, mv[0]), ("R", rx, mv[1])):
        k = (t * 8) % 1
        b.foot(i, (x, 0), toe_out=6, z=(.035 * math.sin(math.pi * k) if m else 0))
    for i in SIDES: b.arm(i, flex=35, abduct=14, elbow=70)

@movement("crossover-steps", cycle=3.2, view=10)
def carioca(b, t):
    # moving to the figure's left: R crosses in front, L out, R behind, L out; then the same back to the right
    T = [(0, (.11, 0, -.11, 0, 0)), (.125, (.11, 0, .17, -.10, 22)), (.25, (.42, 0, .17, -.10, 0)), (.375, (.42, 0, .55, .11, -22)), (.5, (.70, 0, .55, .11, 0)),
         (.625, (.45, -.10, .55, .11, -22)), (.75, (.45, -.10, .18, 0, 0)), (.875, (.11, .07, .18, 0, 22)), (1, (.11, 0, -.11, 0, 0))]
    t = (t + .125) % 1   # so that the pictures (t = 0 and 0.5) show a foot crossing in front
    a = keys(t, T); lx, ly, rx, ry, yaw = a
    seg = min(7, int(t * 8)); k = (t * 8) % 1
    mover = "RLRLLRLR"[seg]
    b.hips(((lx + rx) / 2, (ly + ry) / 2 + .02, .82 + .015 * math.sin(math.pi * k)), yaw=yaw); b.spine(0, turn=-yaw * .9)
    lift = .05 * math.sin(math.pi * k)
    b.foot("L", (lx, ly), toe_out=4, z=(lift if "L" in mover else 0), heel=8)
    b.foot("R", (rx, ry), toe_out=4, z=(lift if "R" in mover else 0), heel=8)
    for i in SIDES: b.arm(i, abduct=38, elbow=20)

@movement("walking-lunge-turn", seconds=(1.6, .3, 1.6, .3), view=40)
def walking_lunge_turn(b, s):
    # mirrored text: the left foot steps forward into the lunge and the chest turns left (over the front leg)
    k = smooth(min(1, s * 1.5)); r = smooth(max(0, (s - .55) / .45))
    b.hips((.0, mix(0, -.33, k), mix(.85, .49, k)), pitch=mix(0, -2, k)); b.spine(0, turn=mix(0, 42, r)); b.neck(0, turn=mix(0, 15, r))
    b.foot("R", (-.11, .04), toe_out=4, heel=mix(0, 70, k))
    b.foot("L", (.11, mix(0, -.74, k)), toe_out=2, z=.05 * math.sin(math.pi * min(1, s * 1.5)))
    prayer(b, smooth(min(1, s * 2)), z=1.22, y=-.28)

@movement("inchworm", cycle=8.0, view=75, things=mat())
def inchworm(b, t):
    # stand, hands to the floor, walk the hands out to a high plank, hold, walk the hands back, stand up
    # (the feet stay in place so that the loop has no travel)
    fold = smooth(min(1, t / .14)) if t < .5 else smooth(min(1, (1 - t) / .14))
    H = [(0, (-.30, -.30, 0, 0)), (.16, (-.30, -.30, 0, 0)), (.22, (-.55, -.30, 1, 0)), (.28, (-.55, -.80, 0, 1)), (.34, (-1.00, -.80, 1, 0)), (.40, (-1.00, -1.22, 0, 1)), (.43, (-1.22, -1.22, 1, 0)),
         (.57, (-1.22, -1.22, 0, 0)), (.60, (-1.00, -1.22, 1, 0)), (.66, (-1.00, -.80, 0, 1)), (.72, (-.55, -.80, 1, 0)), (.78, (-.55, -.30, 0, 1)), (.84, (-.30, -.30, 1, 0)), (1, (-.30, -.30, 0, 0))]
    hl, hr, ul, ur = keys(t, H); Y0 = .50   # the feet stand .5 m back, so that the plank is in the middle of the picture
    w = ((.65 * max(hl, hr) + .35 * min(hl, hr)) + .30) / -.92   # the body follows the hand that is behind
    ph = (t * 16.67) % 1
    def trunk(p, f=1.0):
        hy = mix(.07, -.80, w); hz = min(.78, .12 + math.sqrt(max(0, .795 ** 2 - (hy + .05) ** 2)))   # legs nearly straight
        b.hips((0, hy * f + Y0, mix(.85, hz, f)), pitch=p); b.spine(mix(0, mix(42, 2, w), f), upper=mix(0, 10 * (1 - w), f)); b.neck(mix(0, mix(-5, 18, w), f))
    target = mix(.51, .535, smooth(max(0, (w - .9) / .1)))   # straight arms in the plank
    hand = {"L": V(.15, hl + Y0, .045), "R": V(-.15, hr + Y0, .045)}
    p = fit(lambda q: trunk(q), lambda: max((b.shoulder("L") - hand["L"]).length, (b.shoulder("R") - hand["R"]).length), target, 20, 140)
    if fold < 1: trunk(p * fold, fold)
    for i in SIDES: b.foot(i, (SX[i] * .12, Y0), toe_out=4, heel=mix(0, 52, w * fold))
    for i, u in (("L", ul), ("R", ur)):
        g = hand[i] + V(0, 0, .06 * math.sin(math.pi * min(1, u)) if u > .01 else 0)
        if fold < 1:
            S = b.shoulder(i); g = S + .54 * mix(V(SX[i] * .12, -.05, -1).normalized(), (g - S).normalized(), fold).normalized()
        b.hand(i, g, palm=DOWN if fold > .5 else V(-SX[i], 0, 0), along=FWD if fold > .5 else DOWN, grip="flat", elbow=V(SX[i] * .3, 1, 0))

if __name__ == "__main__": main()
