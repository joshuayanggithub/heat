"""Hip rotation with a band, part B (MobilityMoreHipB.swift).
Moves with a left and a right side show the figure's LEFT side (+X); the app mirrors the figure for the right side."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

KZ = .065            # knee joint centre above the floor when the figure kneels on the knee
AZ = .095            # ankle above the floor when the top of the foot is on the floor
REP = (1.2, .6, 1.8, .5)

def mat_x(): return [Thing("mat", (.10, .16, .22)).box((1.9, .70, .012), (-.35, -.15, .002))]
def post(x, y, h=1.1): return Thing("post", FRAME).rod((x, y, 0), (x, y, h), .03).box((.30, .30, .03), (x, y, .015))
def band(*names): return sum((line(n, .008, RUBBER) for n in names), [])
def axis_rot(axis, a):
    return Quaternion(V(axis).normalized(), rad(a)).to_matrix()
def fit(set_fn, measure, want, lo, hi, n=22):
    for _ in range(n):
        m = (lo + hi) / 2; set_fn(m)
        lo, hi = (m, hi) if measure() > want else (lo, m)
    set_fn((lo + hi) / 2); return (lo + hi) / 2
def mid_shoulder(b): return (b.shoulder("L") + b.shoulder("R")) / 2
def kneel_leg(b, i, knee_xy, toe_in=0, foot_down=32):
    k = V(knee_xy[0], knee_xy[1], KZ); dy = math.sqrt(b.SHANK ** 2 - (AZ - KZ) ** 2)
    a = k + V(-SX[i] * toe_in, 0, 0); a = V(a.x, k.y + math.sqrt(max(.01, dy ** 2 - (a.x - k.x) ** 2)), AZ)
    b.foot(i, a, tilt=rot_x(rad(180 - foot_down)), knee=k - (b.hip(i) + a) / 2)
def flat_hand(b, i, at, along=FWD, elbow=None):
    b.hand(i, V(at[0], at[1], .018), palm=DOWN, along=along, grip="flat", elbow=elbow)
def around(b, side, joint_from, joint_to, k, r, up):
    """Two points on the skin of a limb segment, k of the way from joint_from to joint_to: on the side `up` and on the other side."""
    A, B = joint_from, joint_to; ax = (B - A).normalized(); u = V(up); u = (u - u.dot(ax) * ax).normalized(); c = A + (B - A) * k
    return c + u * r, c - u * r

# ---------- side lying (on the right side, the left leg on top) ----------
def side_lying(b):
    b.hips((0, 0, .175), roll=-90); b.spine(4, side=10); b.neck(0, side=8)
    b.hand("R", (-.86, -.04, .05), palm=V(0, -.3, 1), along=V(-1, 0, 0), grip="open", elbow=V(0, -1, .3))
def top_hand(b):
    P = b.pelvis().to_3x3(); g = b.hip("L") + P @ V(.06, -.02, .0)
    b.hand("L", g, palm=P @ V(-1, 0, 0), along=P @ V(0, -.4, -1), grip="flat", elbow=P @ V(.3, .6, .2))

@movement("banded-clamshell", seconds=REP, view=20, things=mat_x() + band("bandF", "bandB"))
def banded_clamshell(b, s):
    side_lying(b); P = b.pelvis().to_3x3()
    b.leg("R", flex=45, knee=90, ankle=-10)
    b.leg("L", flex=45, knee=90, ankle=-10)
    H, A0, F0 = b.hip("L"), b.ankle("L"), b.rig.delta("foot.L").to_3x3()
    # the knee turns up about the line from the hip to the ankle; the feet stay together
    R = axis_rot(A0 - H, -mix(0, 38, s))
    K0 = b.knee("L"); K = H + R @ (K0 - H)
    b.foot("L", A0, tilt=R @ F0, knee=K - (H + A0) / 2)
    top_hand(b)
    up = P @ FWD
    fl = around(b, "L", b.hip("L"), b.knee("L"), .82, .062, up); fr = around(b, "R", b.hip("R"), b.knee("R"), .82, .062, up)
    return {"bandF": (fl[0], fr[0]), "bandB": (fl[1], fr[1])}

@movement("reverse-clamshell", seconds=(1.2, 1.2, 2.0, .5), view=20, things=mat_x() + band("bandF", "bandB"))
def reverse_clamshell(b, s):
    side_lying(b); P = b.pelvis().to_3x3()
    b.leg("R", flex=45, knee=90, ankle=-10)
    b.leg("L", flex=45, knee=90, ankle=-10, rotate=-mix(0, 30, s))      # rotate - = the thigh turns in: the foot goes up
    top_hand(b)
    up = P @ FWD
    fl = around(b, "L", b.knee("L"), b.ankle("L"), .80, .045, up); fr = around(b, "R", b.knee("R"), b.ankle("R"), .80, .045, up)
    return {"bandF": (fl[0], fr[0]), "bandB": (fl[1], fr[1])}

# ---------- standing ----------
def keys(t, table):
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])

@movement("banded-lateral-walk", cycle=4.8, view=0, things=band("bandF", "bandB"))
def banded_lateral_walk(b, t):
    # quarter squat; the left foot steps out, the right foot follows; then the same to the right (the walk goes to both sides)
    d = .25
    xl, = keys(t, [(0, (.12,)), (.22, (.12 + d,)), (.75, (.12 + d,)), (.97, (.12,)), (1, (.12,))])
    xr, = keys(t, [(0, (-.12,)), (.25, (-.12,)), (.47, (-.12 + d,)), (.50, (-.12 + d,)), (.72, (-.12,)), (1, (-.12,))])
    def lift(t0, t1): return .045 * math.sin(math.pi * min(1, max(0, (t - t0) / (t1 - t0))))
    zl = lift(0, .22) + lift(.75, .97); zr = lift(.25, .47) + lift(.50, .72)
    # the hips move smoothly: a little over the standing foot first, then between the feet
    hx, = keys(t, [(0, (0,)), (.09, (-.025,)), (.22, (.11,)), (.35, (.175,)), (.47, (.25,)), (.60, (.265,)), (.72, (.13,)), (.86, (.05,)), (1, (0,))])
    b.hips((hx, .06, .775), pitch=20, roll=0); b.spine(2); b.neck(-14)
    b.foot("L", (xl, 0, b.ANKLE_H + zl)); b.foot("R", (xr, 0, b.ANKLE_H + zr))
    for i in SIDES: b.arm(i, flex=35, abduct=8, elbow=75, pronate=90, grip="closed")
    fl = around(b, "L", b.knee("L"), b.ankle("L"), .84, .046, FWD); fr = around(b, "R", b.knee("R"), b.ankle("R"), .84, .046, FWD)
    return {"bandF": (fl[0], fr[0]), "bandB": (fl[1], fr[1])}

SIR_POST = V(-.395, -.265, 0)
@movement("standing-banded-hip-internal-rotation", seconds=REP, view=10, balance=True,
          things=[post(SIR_POST.x, SIR_POST.y)] + band("band"))
def standing_banded_hip_ir(b, s):
    # stand on the right leg, the right hand on the post; the left hip and knee at 90; the band pulls the left ankle across the body.
    # the thigh turns in (rotate -): the left foot moves OUT (+X), away from the post
    b.hips((-.076, .012, .850), roll=2.5, pitch=2); b.spine(0, side=-2); b.neck(-4)
    b.foot("R", (-.085, 0), toe_out=6)
    b.leg("L", flex=88, knee=90, rotate=mix(8, -30, s), ankle=-5)
    b.hand("R", (SIR_POST.x + .035, SIR_POST.y, 1.0), palm=V(-1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("L", abduct=22, elbow=25, flex=5)
    A = b.ankle("L"); P = b.pelvis().to_3x3()
    return {"band": (A + V(-.035, 0, .02), V(SIR_POST.x + .03, SIR_POST.y, .49))}

# ---------- on hands and knees ----------
RB_POST = V(.80, .02, 0)
@movement("banded-hip-rock-back", seconds=(1.6, 1.0, 1.4, .4), view=150,
          things=[Thing("mat", (.10, .16, .22)).box((.70, 1.9, .012), (0, -.15, .002)),
                  Thing("post", FRAME).box((.10, .10, .40), (RB_POST.x + .05, RB_POST.y, .20))] + band("bandF", "bandB"))
def banded_hip_rock_back(b, s):
    # the band high on the left thigh pulls the hip out (+X); the hips rock back toward the heels with a flat back
    HY = -.52; hand = V(0, HY, .05); a = mix(4, 52, s)
    hip = V(0, 0, KZ) + (b.THIGH - .006) * V(0, math.sin(rad(a)), math.cos(rad(a))) + V(.015, 0, 0)
    def trunk(p): b.hips(hip, pitch=p); b.spine(mix(0, 4, s)); b.neck(-12)
    fit(trunk, lambda: (mid_shoulder(b) - hand).length, .50, 30, 115)
    for i in SIDES: kneel_leg(b, i, (SX[i] * .11, 0))
    for i in SIDES: flat_hand(b, i, (SX[i] * .19, HY), elbow=V(SX[i] * .2, 1, 0))
    up = b.pelvis().to_3x3() @ FWD
    f = around(b, "L", b.hip("L"), b.knee("L"), .22, .075, up); anchor = V(RB_POST.x, RB_POST.y, .30)
    return {"bandF": (f[0], anchor), "bandB": (f[1], anchor)}

if __name__ == "__main__": main()
