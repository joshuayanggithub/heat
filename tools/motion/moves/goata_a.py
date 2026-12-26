"""GOATA moves, part A (MobilityGoataA.swift, list goataA). Forms that are easier for an injured knee:
rock only until the hips are just behind the knees (knee bend about 90 to 100 degrees), a block under the seat in the
heel-out sit, a cushion under the front hip in the bow hip stretch, pads under the knees and a small range in kneeling turns.
Heels out = the heels are farther from the middle than the knees and the toes point in.
One-sided moves show the figure's LEFT side (+X); the app mirrors the figure for the right side (the text says "right")."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

DEBUG = os.environ.get("GOATA_DEBUG")
def dbg(s, *a):
    if DEBUG and s in (0.0, 1.0): print("DBG", round(s, 2), *a)

KZ = .065            # knee joint centre above the floor when the figure kneels on the knee
PT = .015            # thickness of the knee pad
KP = KZ + PT         # knee joint centre on a pad
AZ = .095            # ankle above the floor when the top of the foot is on the floor
AZT = .118           # ankle above the floor when the toes are tucked under (the sole is about vertical)
PADC = (.30, .34, .40)
CUSH = (.55, .42, .30)
HOLD = (1.5, 1.5, 1.5, .6)

def mat(): return [Thing("mat", (.10, .16, .22)).box((.76, 2.0, .012), (0, -.10, .002))]
def knee_pad(y=0, w=.44, d=.16): return Thing("pad", PADC).box((w, d, PT), (0, y, PT / 2 + .004))
def foot_frame(f, u):
    """tilt matrix for b.foot: the foot points along f (heel to toes), u = out of the top of the foot."""
    f = V(f).normalized(); u = V(u); u = (u - u.dot(f) * f).normalized()
    return Matrix((-(f.cross(u)), -f, u)).transposed()
def fit(set_fn, measure, want, lo, hi, n=22):
    """x in lo..hi so that measure() == want after set_fn(x); measure must fall as x grows."""
    for _ in range(n):
        m = (lo + hi) / 2; set_fn(m)
        lo, hi = (m, hi) if measure() > want else (lo, m)
    set_fn((lo + hi) / 2); return (lo + hi) / 2
def mid(p, q): return (p + q) / 2
def flat_hand(b, i, at, along=FWD, elbow=None):
    b.hand(i, V(at[0], at[1], .018), palm=DOWN, along=along, grip="flat", elbow=elbow)

def kneel(b, i, knee, heel_out=.06, toes_in=22, tucked=False, foot_down=32):
    """Kneel on this knee (x, y, z of the knee joint). The shin goes back to the floor. heel_out: the ankle is this much
    farther from the middle than the knee; toes_in: degrees that the toes turn toward the middle (heels out).
    tucked: the toes are tucked under and the heel is up."""
    k = V(knee); az = AZT if tucked else AZ; sx = SX[i]
    dy = math.sqrt(b.SHANK ** 2 - (az - k.z) ** 2 - heel_out ** 2)
    a = V(k.x + sx * heel_out, k.y + dy, az)
    yaw = rot_z(rad(sx * toes_in))
    if tucked: F = yaw @ foot_frame(V(0, .30, -1), V(0, -1, 0))        # sole to the back, toes on the floor
    else: F = yaw @ rot_x(rad(180 - foot_down))                          # top of the foot on the floor
    b.foot(i, a, tilt=F, knee=k - (b.hip(i) + a) / 2)
    return a

# ======================================================================================== rockers
HY = -.60          # the hands are fixed on the floor, in front of the shoulders
KX = .085          # knees about a fist apart
def rocker(b, s, tucked):
    a = mix(-20, 10, s)                                   # thigh angle from vertical: - = hips in front of the knees
    hip = V(0, (b.THIGH - .004) * math.sin(rad(a)), KP + (b.THIGH - .004) * math.cos(rad(a)))
    hand = V(0, HY, .05)
    def trunk(p): b.hips(hip, pitch=p); b.spine(-4, upper=-6); b.neck(-55)          # long back, head and chest up
    fit(trunk, lambda: (mid(b.shoulder("L"), b.shoulder("R")) - hand).length, .50, 30, 115)
    for i in SIDES: kneel(b, i, (SX[i] * KX, 0, KP), heel_out=.09, toes_in=30, tucked=tucked)
    for i in SIDES: flat_hand(b, i, (SX[i] * .19, HY), elbow=V(SX[i] * .2, 1, 0))
    dbg(s, "kneeL", round(b.angles["kneeL"]), "ankleL", tuple(round(x, 3) for x in b.ankle("L")), "kneeLpos", tuple(round(x, 3) for x in b.knee("L")))

# heels and back line are seen best from behind and to the side
@movement("goata-child-rocker", seconds=(1.6, .3, 1.4, .4), things=mat() + [knee_pad()], view=140)
def child_rocker(b, s): rocker(b, s, False)

@movement("goata-rocker-toes-tucked", seconds=(1.6, .3, 1.4, .4), things=mat() + [knee_pad()], view=140)
def rocker_tucked(b, s): rocker(b, s, True)

# ======================================================================================== side-to-side rocker
@movement("goata-side-rocker", cycle=4.0, things=mat() + [knee_pad()], view=160, path="hips")
def side_rocker(b, t):
    w = -math.cos(2 * math.pi * t)                        # + = to the figure's left knee (peak), - = right knee (start)
    a = 6; L = b.THIGH - .004
    hip = V(.075 * w, L * math.sin(rad(a)), KP + math.sqrt(L ** 2 - (.075 * w) ** 2) * math.cos(rad(a)) - .01 * abs(w))
    hand = V(0, HY, .05)
    def trunk(p): b.hips(hip, pitch=p, roll=-7 * w, yaw=4 * w); b.spine(-4, side=6 * w, upper=-6); b.neck(-55, side=2 * w)
    fit(trunk, lambda: (mid(b.shoulder("L"), b.shoulder("R")) - hand).length, .50, 30, 115)
    for i in SIDES: kneel(b, i, (SX[i] * KX, 0, KP), heel_out=.09, toes_in=30)
    for i in SIDES: flat_hand(b, i, (SX[i] * .19, HY), elbow=V(SX[i] * .2, 1, 0))
    dbg(t, "kneeL", round(b.angles["kneeL"]))

# ======================================================================================== heel-out sit on a block
BT = .23           # block height (one yoga block on its end)
BY = .31           # block centre y
KXS = .12
@movement("goata-heel-out-seiza", seconds=HOLD, view=150,
          things=mat() + [Thing("block", (.62, .48, .80)).box((.15, .20, BT), (0, BY, BT / 2 + .008), solid=True)])
def heel_out_seiza(b, s):
    L = b.THIGH - .004
    a_end = math.degrees(math.acos((BT + .008 + .135 - KZ) / L))         # hip joint 0.115 above the block
    a = mix(4, a_end, s)                                                # from tall kneeling down onto the block
    hip = V(0, L * math.sin(rad(a)), KZ + L * math.cos(rad(a)))
    b.hips(hip, pitch=mix(2, 14, s)); b.spine(mix(0, -3, s), upper=-2); b.neck(mix(8, 10, s))
    for i in SIDES: kneel(b, i, (SX[i] * KXS, 0, KZ), heel_out=.07, toes_in=30)
    for i in SIDES:                                       # hands rest on the thighs
        K, H = b.knee(i), b.hip(i); g = mix(H, K, .50) + V(0, 0, .075); k = smooth(max(0, (s - .25) / .75))
        hang = b.chest(V(SX[i] * .21, -.04, .80))           # from hanging arms to the hands on the thighs
        b.hand(i, mix(hang, g, k), palm=mix(V(-SX[i], 0, 0), DOWN, k), along=mix(DOWN, (K - H).normalized(), k), grip="flat", elbow=V(SX[i], .4, 0))
    dbg(s, "kneeL", round(b.angles["kneeL"]), "hip", tuple(round(x, 3) for x in hip), "ankleL", tuple(round(x, 3) for x in b.ankle("L")))

# ======================================================================================== bow hip stretch (left leg in front)
CX, CYc, CT = .13, .10, .085     # cushion under the front (left) hip: centre x, y and its height
FK = V(.20, -.30, .055)          # front knee on its outer side
BKX = -.11                       # back knee x; its y follows the hips so that the thigh reaches the floor
@movement("goata-bow-hip", seconds=HOLD, view=20,
          things=mat() + [Thing("cushion", CUSH).box((.28, .30, CT), (CX, CYc, CT / 2 + .008), solid=True)])
def bow_hip(b, s):
    hz = mix(.27, .205, s)
    hl = V(.26, mix(-.36, -.40, s), .05)                  # left hand on the floor beside the front knee
    def trunk(p):
        b.hips((.02, mix(.0, .05, s), hz), pitch=p, roll=mix(-4, -9, s), yaw=mix(6, 14, s))
        b.spine(mix(6, 4, s), turn=mix(4, 16, s), upper=-2); b.neck(mix(-14, -10, s), turn=mix(0, 6, s))
    fit(trunk, lambda: (b.shoulder("L") - hl).length, .48, 10, 90)
    # front shin lies on its outer side; the foot is near the other hip, the foot at 90 degrees to the shin
    H = b.hip("L"); d = (FK - H); A = V(-.06, -.10, .048)
    sh = (A - FK).normalized(); f = V(-sh.y, sh.x, 0).normalized()
    if f.y > 0: f = -f
    b.foot("L", A, tilt=foot_frame(f, V(-sh.x, -sh.y, 0)), knee=FK - (H + A) / 2)
    HR = b.hip("R"); dz = HR.z - KZ; BK = V(BKX, HR.y + math.sqrt(max(.01, (b.THIGH - .006) ** 2 - dz ** 2 - (HR.x - BKX) ** 2)), KZ)
    kneel(b, "R", BK, heel_out=.09, toes_in=30)
    # the hands are at the two sides of the front knee; the head comes over the knee
    for i, at in (("L", (hl.x, hl.y)), ("R", (.02, mix(-.42, -.48, s)))):
        flat_hand(b, i, at, elbow=V(SX[i] * .3, 1, 0))
    dbg(s, "kneeL", round(b.angles["kneeL"]), "kneeLpos", tuple(round(x, 3) for x in b.knee("L")), "kneeR", tuple(round(x, 3) for x in b.knee("R")), "hipL", tuple(round(x, 3) for x in H), "shR", round((b.shoulder("R") - V(.02, -.45, .05)).length, 3))

# ======================================================================================== half crawl (one step: left knee in front -> right knee in front)
D = .18                          # the body moves this much forward in one step
KXC = .12
LK = V(KXC, -.05, KP)            # left knee: in front at s = 0, at the back at s = 1 (it does not move)
RH = V(-.19, -.50, .0)           # right hand: far in front at s = 0, in front of the right knee at s = 1 (it does not move)
@movement("goata-half-crawl", seconds=(1.6, .3, 1.6, .4), view=140, path="kneeR",
          things=mat() + [knee_pad(-.10, d=.42)])
def half_crawl(b, s):
    k = smooth(s); lift = math.sin(math.pi * s)
    hip = V(0, mix(.05, .05 - D, k), .44 - .01 * lift)
    yaw = mix(10, -10, k)                                  # the pelvis turns toward the front knee
    rk = V(-KXC, mix(.13, -.05 - D, k), KP + .05 * lift)   # the right knee drives forward and a little up
    lh = V(.19, mix(-.35, -.53 - D, k), .0)
    hands = mid(V(lh.x, lh.y, .05), V(RH.x, RH.y, .05))
    def trunk(p): b.hips(hip, pitch=p, yaw=yaw); b.spine(-4, turn=-yaw * .6, upper=-6); b.neck(-55, turn=-yaw * .3)
    fit(trunk, lambda: (mid(b.shoulder("L"), b.shoulder("R")) - hands).length, .485, 30, 115)
    kneel(b, "L", LK, heel_out=.06, toes_in=mix(10, 26, k))
    kneel(b, "R", rk, heel_out=.06, toes_in=mix(26, 10, k))
    flat_hand(b, "L", (lh.x, lh.y), elbow=V(.2, 1, 0))
    b.hand("L", V(lh.x, lh.y, .018 + .06 * lift), palm=DOWN, along=FWD, grip="flat", elbow=V(.2, 1, 0))
    flat_hand(b, "R", (RH.x, RH.y), elbow=V(-.2, 1, 0))
    dbg(s, "kneeL", round(b.angles["kneeL"]), "kneeR", round(b.angles["kneeR"]))

if __name__ == "__main__": main()
