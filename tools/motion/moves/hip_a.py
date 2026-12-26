"""Hip rotation with a band, part A (MobilityMoreHipA.swift, list hipBandA).
One-sided moves show the figure's LEFT side (+X); the app mirrors the figure for the right side.
Internal rotation of a bent leg moves the FOOT OUTWARD (away from the other leg)."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

HOLD = (1.5, 1.5, 1.5, .6)
KZ = .065            # knee joint centre above the floor when the figure kneels on the knee
AZ = .095            # ankle above the floor when the top of the foot is on the floor
DEBUG = os.environ.get("HIPA_DEBUG")
def dbg(s, *a):
    if DEBUG and s in (0.0, 1.0): print("DBG", round(s, 2), *a)

def hands_on_hips(b):
    c = b.chest().to_3x3()
    for i in SIDES:
        b.hand(i, b.pelvis(V(SX[i] * .155, -.01, .98)), palm=c @ V(-SX[i], .2, 0), along=c @ V(-SX[i] * .3, -.6, -.7), grip="flat", elbow=c @ V(SX[i], .4, 0))
def mat_(): return [Thing("mat", (.10, .16, .22)).box((.70, 1.9, .012), (0, 0, .002))]

# ======================================================================================== seated, band at the ankle
TOP = .52            # seat top: high enough that the working foot hangs free
def seat():
    return [Thing("seat", PAD).box((.60, .42, .06), (0, .04, TOP - .03), solid=True),
            Thing("seatframe", FRAME).box((.07, .07, TOP - .06), (0, .10, (TOP - .06) / 2)).box((.50, .40, .04), (0, .10, .02))]
POST_Z = .25         # the band height: the ankle height of the hanging foot (printed with HIPA_DEBUG)
ANKLE_Y = -.395
def band_post(x): return Thing("post", FRAME).rod((x, ANKLE_Y, 0), (x, ANKLE_Y, .45), .03).box((.30, .30, .03), (x, ANKLE_Y, .015))

def seated_rotation(b, s, rot):
    """rot: hip rotation of the left leg, + = outward (external), - = inward (internal)."""
    b.hips((0, .02, TOP + .115), pitch=-2); b.spine(2); b.neck(0); b.shoulders(back=4)
    b.leg("L", flex=90, abduct=2, rotate=rot, knee=90, ankle=-8)
    b.leg("R", flex=88, abduct=4, knee=128, ankle=-30)           # tucked back, away from the band
    hands_on_hips(b)
    dbg(s, "ankleL", tuple(round(x, 3) for x in b.ankle("L")), "ankleR", tuple(round(x, 3) for x in b.ankle("R")))

# the feet hang free; the seat carries the body ("float" does not fit)
@movement("banded-seated-hip-internal-rotation", seconds=(1.6, .4, 2.0, .5), view=-25, skip=("float",),
          things=seat() + [band_post(-.62)] + line("band", .008, RUBBER))
def seated_ir(b, s):
    seated_rotation(b, s, mix(0, -32, s))                   # the thigh turns in: the left foot moves out (+X)
    return {"band": (b.ankle("L") + V(-.03, -.01, .03), V(-.62 + .03, ANKLE_Y, POST_Z))}

# the feet hang free; the seat carries the body ("float" does not fit)
@movement("banded-seated-hip-external-rotation", seconds=(1.6, .4, 2.0, .5), view=-25, skip=("float",),
          things=seat() + [band_post(.70)] + line("band", .008, RUBBER))
def seated_er(b, s):
    seated_rotation(b, s, mix(0, 30, s))                    # the thigh turns out: the left foot moves in (-X)
    return {"band": (b.ankle("L") + V(.03, -.01, .03), V(.70 - .03, ANKLE_Y, POST_Z))}

# ======================================================================================== prone
@movement("prone-hip-internal-rotation", seconds=(1.6, .4, 2.0, .5), view=150, things=mat_() + line("band", .008, RUBBER))
def prone_ir(b, s):
    b.hips((0, .10, .115), pitch=90); b.spine(0, upper=-4); b.neck(-14); b.shoulders(up=6)
    ir = mix(0, 30, s)
    for i in SIDES: b.leg(i, flex=8, abduct=4, rotate=-ir, knee=90, ankle=-25)
    for i in SIDES: b.hand(i, V(SX[i] * .06, -.80, .02), palm=DOWN, along=V(-SX[i], -.2, 0), grip="flat", elbow=V(SX[i], .2, 0))
    dbg(s, "ankleL", tuple(round(x, 3) for x in b.ankle("L")), "kneeL", tuple(round(x, 3) for x in b.knee("L")), "ankleR", tuple(round(x, 3) for x in b.ankle("R")))
    return {"band": (b.ankle("L") + V(0, 0, .03), b.ankle("R") + V(0, 0, .03))}

# ======================================================================================== 90/90 back-foot lift
def solve(set_fn, measure, want, lo, hi, n=24):
    """x in lo..hi with measure() == want after set_fn(x); works for a rising or a falling measure."""
    set_fn(lo); m_lo = measure(); set_fn(hi); up = measure() > m_lo
    for _ in range(n):
        m = (lo + hi) / 2; set_fn(m)
        if (measure() < want) == up: lo = m
        else: hi = m
    set_fn((lo + hi) / 2); return (lo + hi) / 2

def sit_9090(b, ir=0.0):
    """Classic 90/90: the right leg in front (thigh forward, shin across, hip turned out), the left leg to the side and behind
    (thigh out to the left, shin back). ir: extra internal rotation of the left hip (the back foot lifts, the knee stays down)."""
    b.hips((0, .02, .118), pitch=-33, yaw=-14, roll=-2); b.spine(12, side=-1); b.neck(16)
    fl = solve(lambda x: b.leg("R", flex=x, abduct=34, rotate=60, knee=95, ankle=-10), lambda: b.knee("R").z, .085, 40, 100)
    solve(lambda r: b.leg("R", flex=fl, abduct=34, rotate=r, knee=95, ankle=-10), lambda: b.ankle("R").z, .07, 20, 95)
    ab = solve(lambda x: b.leg("L", flex=12, abduct=x, rotate=0, knee=95, ankle=-35), lambda: b.knee("L").z, .052, 30, 100)
    r0 = solve(lambda x: b.leg("L", flex=12, abduct=ab, rotate=x, knee=95, ankle=-35), lambda: b.ankle("L").z, .072, -90, 30)
    b.leg("L", flex=12, abduct=ab, rotate=r0 - ir, knee=95, ankle=-35)
    for i in SIDES:
        S = b.shoulder(i); b.hand(i, V(S.x + SX[i] * .03, S.y + .12, .018), palm=DOWN, along=V(SX[i] * .3, 1, 0), grip="flat", elbow=V(0, 1, 0))
    dbg(round(ir, 3) and 1.0 or 0.0, "fl", round(fl, 1), "ab", round(ab, 1), "r0", round(r0, 1))

@movement("hip-90-90-lift-off", seconds=(1.5, 1.5, 2.0, .5), view=160, things=mat_(), path="footL")
def lift_off(b, s):
    sit_9090(b, mix(0, 22, s))
    dbg(s, "kneeL", tuple(round(x, 3) for x in b.knee("L")), "ankleL", tuple(round(x, 3) for x in b.ankle("L")),
        "kneeR", tuple(round(x, 3) for x in b.knee("R")), "ankleR", tuple(round(x, 3) for x in b.ankle("R")))

# ======================================================================================== banded hip flexor
def kneel_leg(b, i, knee_xy, foot_down=32):
    k = V(knee_xy[0], knee_xy[1], KZ); dy = math.sqrt(b.SHANK ** 2 - (AZ - KZ) ** 2); a = V(k.x, k.y + dy, AZ)
    b.foot(i, a, tilt=rot_x(rad(180 - foot_down)), knee=k - (b.hip(i) + a) / 2)
FLEX_POST = V(.12, -.70, 0)
@movement("banded-hip-flexor-distraction", seconds=(1.6, .6, 1.6, .4), view=60,
          things=mat_() + [Thing("post", FRAME).box((.10, .10, .90), (FLEX_POST.x, FLEX_POST.y - .05, .45)).box((.40, .40, .03), (FLEX_POST.x, FLEX_POST.y - .05, .015))] + line("band", .010, RUBBER))
def hip_flexor_band(b, s):
    ky = .20; e = mix(0, 16, s)
    hip = V(0, ky - b.THIGH * math.sin(rad(e)), KZ + b.THIGH * math.cos(rad(e)))
    b.hips(hip, pitch=mix(0, -8, s)); b.spine(mix(0, 3, s)); b.neck(0); b.shoulders(back=4)
    kneel_leg(b, "L", (.10, ky))
    b.foot("R", (-.11, ky - .52), toe_out=5)
    hands_on_hips(b)
    H, K = b.hip("L"), b.knee("L"); d = (K - H).normalized(); front = d.cross(V(1, 0, 0)).normalized()
    if front.y > 0: front = -front
    P = H + d * .07 + front * .085
    return {"band": (P, V(FLEX_POST.x, FLEX_POST.y, .55))}

# ======================================================================================== external rotation, loaded with a band
PRONE_POST = V(.62, .56, 0)
@movement("prone-hip-external-rotation", seconds=(1.6, .4, 2.0, .5), view=150,
          things=mat_() + [Thing("post", FRAME).rod((PRONE_POST.x, PRONE_POST.y, 0), (PRONE_POST.x, PRONE_POST.y, .55), .03).box((.30, .30, .03), (PRONE_POST.x, PRONE_POST.y, .015))]
          + line("band", .008, RUBBER))
def prone_er(b, s):
    b.hips((0, .10, .115), pitch=90); b.spine(0, upper=-4); b.neck(-14); b.shoulders(up=6)
    b.leg("L", flex=8, abduct=5, rotate=mix(0, 32, s), knee=90, ankle=-25)      # the thigh turns out: the left foot moves in (-X)
    b.leg("R", flex=4, abduct=3, knee=4, ankle=-45)
    for i in SIDES: b.hand(i, V(SX[i] * .06, -.80, .02), palm=DOWN, along=V(-SX[i], -.2, 0), grip="flat", elbow=V(SX[i], .2, 0))
    dbg(s, "ankleL", tuple(round(x, 3) for x in b.ankle("L")))
    return {"band": (b.ankle("L") + V(.03, 0, .02), V(PRONE_POST.x - .03, PRONE_POST.y, .47))}

STAND_POST = V(.42, -.06, 0)
@movement("standing-banded-hip-external-rotation", seconds=(1.6, .4, 2.0, .5), view=-20, balance=True,
          things=[Thing("post", FRAME).rod((STAND_POST.x, STAND_POST.y, 0), (STAND_POST.x, STAND_POST.y, 1.25), .03).box((.34, .34, .03), (STAND_POST.x, STAND_POST.y, .015))]
          + line("band", .008, RUBBER))
def standing_er(b, s):
    # stand on the right leg; the left hand holds the post; the left hip and knee at 90 degrees
    b.hips((-.075, 0, .845), roll=-3); b.spine(0, side=2); b.neck(0)
    b.foot("R", (-.085, 0), toe_out=6)
    b.leg("L", flex=88, abduct=4, rotate=mix(0, 30, s), knee=90, ankle=-10)    # the thigh turns out: the left foot moves in (-X)
    b.hand("L", V(STAND_POST.x - .035, STAND_POST.y, 1.0), palm=V(1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("R", abduct=14, elbow=15)
    dbg(s, "ankleL", tuple(round(x, 3) for x in b.ankle("L")))
    return {"band": (b.ankle("L") + V(.03, 0, .02), V(STAND_POST.x - .03, STAND_POST.y, .45))}

if __name__ == "__main__": main()
