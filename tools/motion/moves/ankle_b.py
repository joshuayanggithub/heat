"""Ankle, part B (MobilityMoreAnkleB.swift): soleus heel raise, one-leg heel drop, heel walk, one-leg balance with band kicks,
squat ankle rock. One-sided moves show the figure's LEFT side (+X) as the working side; the app mirrors it."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

WALL = (.80, .80, .78)
def wall_y(y, x0=-.8, x1=.8, alpha=.35):
    """A wall in the plane y = y (its face). y < 0: in front of the figure."""
    return Thing("wall", WALL, alpha).box((x1 - x0, .06, 2.1), ((x0 + x1) / 2, y + math.copysign(.03, y), 1.05))
def post(x, y, h=1.3): return Thing("post", FRAME).rod((x, y, 0), (x, y, h), .03)
def keys(t, table):
    """table: [(t0, (a, b, ...)), ...]; smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def ankle_rise(b, heel):
    """How much the ankle goes up and forward when the heel is `heel` degrees up (turns about the ball, as b.foot)."""
    ball = V(0, -.105, -b.ANKLE_H + .012); return ball - rot_x(rad(heel)) @ ball
def wall_hands(b, wy, z, w=.22):
    for i in SIDES: b.hand(i, (SX[i] * w, wy + .035, z), palm=FWD, along=V(SX[i] * .15, 0, 1), grip="flat", elbow=V(SX[i] * .6, .3, -1))
def hands_on_hips(b):
    c = b.chest().to_3x3()
    for i in SIDES:
        b.hand(i, b.pelvis(V(SX[i] * .155, -.01, .98)), palm=c @ V(-SX[i], .2, 0), along=c @ V(-SX[i] * .3, -.6, -.7), grip="flat", elbow=c @ V(SX[i], .4, 0))
def free_leg(b, i, e, A0, M0, **kw):
    """Leg by joint angles (e = 1) blended into a foot placed at ankle A0 with orientation M0 (e = 0)."""
    b.leg(i, **kw); A1 = b.ankle(i); M1 = b.rig.delta("foot." + i)
    b.foot(i, mix(A0, A1, e), tilt=M0.to_quaternion().slerp(M1.to_quaternion(), e).to_matrix(), knee=FWD)

# ---------------------------------------------------------------- bent-knee heel raise (both feet, knees bent ~25 degrees)
@movement("bent-knee-heel-raise", seconds=(2.0, .3, 2.0, .5), things=[wall_y(-.42, -.7, .7)], view=75, balance=True)
def bent_knee_heel_raise(b, s):
    h = mix(0, 32, s); r = ankle_rise(b, h)
    # the shins lean forward and the knees stay bent the same; the whole body goes up by the rise of the ankle
    b.hips((0, .04 + r.y, .838 + r.z), pitch=8); b.spine(0); b.neck(-4)
    for i in SIDES: b.foot(i, (SX[i] * .11, 0), toe_out=5, heel=h)
    wall_hands(b, -.42, 1.18)

# ---------------------------------------------------------------- one-leg heel drop on a step: up with two feet, down on the left
STEP = [Thing("step", PAD).box((.80, .34, .18), (0, -.135, .09), solid=True), post(-.40, -.08, 1.36)]
Z = .18
# skip "float": the feet stand on the step, not on the floor
@movement("one-leg-heel-drop", cycle=6.5, things=STEP, view=70, balance=True, skip=("float",))
def one_leg_heel_drop(b, t):
    # t: 0-.22 both rise; .22-.32 the right foot lifts; .32-.78 the left heel lowers slowly; .78-.9 the right foot comes back; .9-1 still
    hL, hR, lift, shift = keys(t, [(0, (-14, -14, 0, 0)), (.22, (30, 30, 0, 0)), (.32, (30, 30, 1, 1)), (.78, (-14, 30, 1, 1)),
                                    (.9, (-14, -14, 0, 0)), (1, (-14, -14, 0, 0))])
    rL = ankle_rise(b, hL); rR = ankle_rise(b, hR)
    r = mix((rL + rR) / 2, rL, shift)
    b.hips((.045 * shift, .05 + r.y * .6, .852 + Z + r.z - .01), pitch=2, roll=-2 * shift); b.spine(0, side=-1.5 * shift)
    b.foot("L", (.10, .085), toe_out=4, heel=hL, z=Z)
    A0 = V(-.10, .085, b.ANKLE_H + Z) + ankle_rise(b, hR); M0 = rot_z(rad(-4)) @ rot_x(rad(hR))
    if lift <= 1e-4: b.foot("R", (-.10, .085), toe_out=4, heel=hR, z=Z)
    else: free_leg(b, "R", lift, A0, M0, flex=12, knee=55, ankle=-15)
    b.hand("R", (-.40 + .035, -.08, 1.30), palm=V(-1, 0, 0), along=V(0, -.3, 1), grip="closed")
    b.arm("L", abduct=8, elbow=10)

# ---------------------------------------------------------------- heel walk (in place)
TOE_UP = 20
HEEL = V(0, .052, -.070)          # the back of the heel under the ankle, in the frame of the foot
def heel_foot(b, i, x, y, z=0, up=TOE_UP):
    """Foot on the heel with the toes `up` degrees up; the heel touches the floor at (x, y, z)."""
    M = rot_z(rad(SX[i] * 4)) @ rot_x(rad(-up)); A = V(x, y, z) - M @ HEEL
    b.foot(i, A, tilt=M, knee=FWD)

@movement("heel-walk", cycle=1.4, view=70)
def heel_walk(b, t):
    # one step each half cycle: the left foot is up in the first half, the right in the second
    for_l = math.sin(2 * math.pi * t); hl, hr = max(0, for_l), max(0, -for_l)
    st = "R" if hl > 0 else "L"
    b.hips((.015 * (hr - hl), -.045, .866 + .004 * (1 - hl - hr)), pitch=4); b.spine(0, turn=4 * (hl - hr)); b.neck(-3)
    heel_foot(b, "L", .10, .0, z=.035 * hl, up=TOE_UP + 4 * hl)
    heel_foot(b, "R", -.10, .0, z=.035 * hr, up=TOE_UP + 4 * hr)
    b.arm("L", flex=-18 * for_l, elbow=25, abduct=6); b.arm("R", flex=18 * for_l, elbow=25, abduct=6)

# ---------------------------------------------------------------- one-leg balance with band kicks (stand on the left, band on the right ankle)
POST = (-.10, -.58)
@movement("banded-one-leg-balance", seconds=(.9, .2, 1.1, .3), view=70, balance=True,
          things=[Thing("post", FRAME).box((.10, .10, .60), (POST[0], POST[1] - .05, .30))] + line("band", .008, RUBBER))
def banded_one_leg_balance(b, s):
    b.hips((.06, .0, .850), pitch=mix(4, 8, s), roll=2.5); b.spine(0, side=-1.5); b.neck(-4)
    b.foot("L", (.10, 0), toe_out=6)
    b.leg("R", flex=mix(8, -16, s), knee=mix(32, 20, s), ankle=mix(-10, -18, s), abduct=2)
    hands_on_hips(b)
    return {"band": (b.ankle("R") + V(0, -.04, .01), V(POST[0], POST[1], .12))}

# ---------------------------------------------------------------- squat ankle rock (a medium squat, the higher option for a sore knee)
@movement("squat-ankle-rock", cycle=7.0, view=20, balance=True)
def squat_ankle_rock(b, t):
    w, = keys(t, [(0, (-1,)), (.1, (-1,)), (.4, (1,)), (.6, (1,)), (.9, (-1,)), (1, (-1,))])   # + = weight on the left foot (the peak picture)
    b.hips((.11 * w, .12 - .015 * abs(w), .625 - .012 * abs(w)), pitch=22, roll=-3 * w, yaw=4 * w); b.spine(4); b.neck(-12)
    for i in SIDES: b.foot(i, (SX[i] * .24, .02), toe_out=16)
    c = b.chest().to_3x3()
    for i in SIDES:
        g = b.chest(V(SX[i] * .016, -.30, 1.20))
        b.hand(i, g, palm=c @ V(-SX[i], 0, 0), along=c @ V(0, -.4, 1), grip="flat", elbow=c @ V(SX[i] * .6, -.2, -1))

if __name__ == "__main__": main()
