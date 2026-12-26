"""Athletes 16 (MobilityAthletes16.swift): downward dog, hero pose, thunderbolt pose.
Helpers are copied from mobility.py and goata_a.py (an import would register their movements too).
The two kneeling poses bend the knee as far as possible: hero pose is shown on a low block, as the text says."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

DEBUG = os.environ.get("ATH_DEBUG")
def dbg(s, *a):
    if DEBUG and s in (0.0, 1.0): print("DBG", round(s, 2), *a)

HOLD = (1.5, 1.5, 1.5, .6)
KZ = .065            # knee joint centre above the floor when the figure kneels on the knee
AZ = .095            # ankle above the floor when the top of the foot is on the floor

def mat(): return [Thing("mat", (.10, .16, .22)).box((.76, 2.0, .012), (0, -.10, .002))]
def fit(set_fn, measure, want, lo, hi, n=22):
    """x in lo..hi so that measure() == want after set_fn(x); measure must fall as x grows."""
    for _ in range(n):
        m = (lo + hi) / 2; set_fn(m)
        lo, hi = (m, hi) if measure() > want else (lo, m)
    set_fn((lo + hi) / 2); return (lo + hi) / 2
def mid(p, q): return (p + q) / 2
def flat_hand(b, i, at, along=FWD, elbow=None):
    b.hand(i, V(at[0], at[1], .018), palm=DOWN, along=along, grip="flat", elbow=elbow)
def kneel(b, i, knee, heel_out=.0, toes_in=0, foot_down=32):
    """Kneel on this knee (x, y, z of the knee joint); the shin goes back and the top of the foot lies on the floor.
    heel_out: the ankle is this much farther from the middle than the knee (- = nearer); toes_in: degrees that the toes turn in."""
    k = V(knee); sx = SX[i]
    dy = math.sqrt(b.SHANK ** 2 - (AZ - k.z) ** 2 - heel_out ** 2)
    a = V(k.x + sx * heel_out, k.y + dy, AZ)
    F = rot_z(rad(sx * toes_in)) @ rot_x(rad(180 - foot_down))
    b.foot(i, a, tilt=F, knee=k - (b.hip(i) + a) / 2)
    return a
def hands_on_thighs(b, s):
    for i in SIDES:
        K, H = b.knee(i), b.hip(i); g = mix(H, K, .50) + V(0, 0, .075); k = smooth(max(0, (s - .25) / .75))
        hang = b.chest(V(SX[i] * .21, -.04, .80))           # from hanging arms to the hands on the thighs
        b.hand(i, mix(hang, g, k), palm=mix(V(-SX[i], 0, 0), DOWN, k), along=mix(DOWN, (K - H).normalized(), k), grip="flat", elbow=V(SX[i], .4, 0))

# ======================================================================================== downward dog
HY = -.70          # the hands are fixed on the floor, a little in front of the shoulders
FY = .42           # ankle y of the flat foot; the balls of the feet stay in place
BALL = V(0, -.105, -.061)   # ball of the foot from the ankle (flat foot), as in movekit's foot()
@movement("downward-dog", seconds=(1.8, 1.5, 1.6, .6), things=mat(), view=80, path="hips")
def downward_dog(b, s):
    # from hands and knees (toes tucked under) push the hips up and back into an upside-down V
    k = smooth(s)
    hand = V(0, HY, .05)
    heel = mix(80, 28, k)
    # the ankle at the peak (the heel is up and turns about the ball of the foot)
    A0 = V(0, FY, b.ANKLE_H); A1 = A0 + BALL - rot_x(rad(28)) @ BALL
    # the peak: the left arm and the trunk are in one line, the arm is straight (0.53 shoulder to wrist) and the legs are nearly straight (0.783 hip to ankle)
    WM = V(0, HY + .085, .036)          # middle of the two wrists (0.085 behind the middle of the flat hand)
    def arms(): 
        for i in SIDES: flat_hand(b, i, (SX[i] * .20, HY), elbow=V(SX[i] * .35, 1, 0))
    def peak(p, kk):
        h = V(0, 0, .8)
        for _ in range(3):
            b.hips(h, pitch=p); b.spine(-6 * kk, upper=-4 * kk); b.neck(mix(-12, 22, kk)); b.shoulders(up=6 * kk); arms()
            o = mid(b.shoulder("L"), b.shoulder("R")) - h; h = WM - .53 * o.normalized() - o; h.x = 0
        return h
    hp = [None]
    def top_at(p): hp[0] = peak(p, 1)
    P1 = fit(top_at, lambda: -(hp[0] - A1).length, -.783, 95, 160)
    top = hp[0]
    if k < 1:
        hip = mix(V(0, -.01, KZ + b.THIGH - .004), top, k)
        def trunk(p):
            b.hips(hip, pitch=p); b.spine(-6 * k, upper=-4 * k); b.neck(mix(-12, 22, k)); b.shoulders(up=6 * k); arms()
        fit(trunk, lambda: (mid(b.shoulder("L"), b.shoulder("R")) - WM).length, mix(.505, .53, k), 30, P1 + 5)
    else: hip = top; peak(P1, 1); b.hips(hip, pitch=P1); b.spine(-6, upper=-4); b.neck(22); b.shoulders(up=6); arms()
    for i in SIDES: b.foot(i, (SX[i] * .11, FY), toe_out=2, heel=heel)
    dbg(s, "kneeL", round(b.angles["kneeL"]), "kneez", round(b.knee("L").z, 3), "elbowL", round(b.angles["elbowL"]), "hip", tuple(round(c, 3) for c in hip), "line", round(deg((mid(b.shoulder("L"), b.shoulder("R")) - hip).angle(hand - mid(b.shoulder("L"), b.shoulder("R")))), 1))

# ======================================================================================== hero pose (on a low block)
HBT = .10          # block on its flat side
@movement("hero-pose", seconds=HOLD, view=150,
          things=mat() + [Thing("block", (.62, .48, .80)).box((.13, .22, HBT), (0, .33, HBT / 2 + .008), solid=True)])
def hero_pose(b, s):
    L = b.THIGH - .004
    a_end = math.degrees(math.acos((HBT + .008 + .115 - KZ) / L))        # hip joint 0.115 above the block
    a = mix(4, a_end, s)                                                # from tall kneeling down between the heels
    hip = V(0, L * math.sin(rad(a)), KZ + L * math.cos(rad(a)))
    b.hips(hip, pitch=mix(2, 10, s)); b.spine(mix(0, -3, s), upper=-2); b.neck(mix(6, 8, s))
    for i in SIDES: kneel(b, i, (SX[i] * .06, 0, KZ), heel_out=.15, toes_in=4)   # knees together, feet wider than the hips
    hands_on_thighs(b, s)
    dbg(s, "kneeL", round(b.angles["kneeL"]), "hip", tuple(round(c, 3) for c in hip), "ankleL", tuple(round(c, 3) for c in b.ankle("L")))

# ======================================================================================== thunderbolt pose (on the heels)
@movement("thunderbolt-pose", seconds=HOLD, view=70, things=mat())
def thunderbolt_pose(b, s):
    L = b.THIGH - .004
    a_end = math.degrees(math.acos((.255 - KZ) / L))                    # the seat rests on the heels
    a = mix(4, a_end, s)
    hip = V(0, L * math.sin(rad(a)), KZ + L * math.cos(rad(a)))
    b.hips(hip, pitch=mix(2, 8, s)); b.spine(mix(0, -2, s), upper=-2); b.neck(mix(6, 8, s))
    for i in SIDES: kneel(b, i, (SX[i] * .07, 0, KZ), heel_out=-.02, toes_in=0)  # knees and big toes together
    hands_on_thighs(b, s)
    dbg(s, "kneeL", round(b.angles["kneeL"]), "hip", tuple(round(c, 3) for c in hip), "ankleL", tuple(round(c, 3) for c in b.ankle("L")))

if __name__ == "__main__": main()
