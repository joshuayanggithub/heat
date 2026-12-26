"""Lower body, hinge, core and power movements."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

# ---------- shared helpers ----------
def shoulder_mid(b): return (b.shoulder("L") + b.shoulder("R")) / 2
def mat4(rot3, at):
    m = rot3.to_4x4(); m.translation = V(at); return m
VERT = rot_y(rad(-90))                                         # a thing with its X along Z

def trunk(b, at, pitch, flex=0, upper=None, neck=None, roll=0, yaw=0, turn=0, side=0):
    b.hips(at, pitch=pitch, roll=roll, yaw=yaw); b.spine(flex, turn=turn, side=side, upper=upper)
    b.neck(-.5 * pitch if neck is None else neck)

def hinge(b, bar, pitch, ahead=.03, reach=.60, flex=0, upper=None, neck=None, back=6):
    """Hinge base: the trunk has `pitch`; the hips go where the shoulders are `ahead` of the bar (forward) and the arms of length
    `reach` hang to it. Returns the hip point."""
    trunk(b, V(0, 0, 1), pitch, flex, upper, neck); b.shoulders(back=back); rel = shoulder_mid(b) - V(0, 0, 1)
    sh = V(0, bar.y - ahead, bar.z + math.sqrt(max(reach ** 2 - ahead ** 2, .01)))
    at = sh - rel; trunk(b, at, pitch, flex, upper, neck); return at

def squat(b, s, hip_y, hip_z, lean, feet=.185, toe=22, fy=.03, flex=0, neck=None):
    """Squat base: fixed feet; hip goes from standing to (hip_y, hip_z) with the trunk `lean` (degrees) at the bottom."""
    L = mix(3, lean, s); trunk(b, (0, mix(-.004, hip_y, s), mix(.855, hip_z, s)), L, flex, neck=(-.5 * L if neck is None else neck))
    for i in SIDES: b.foot(i, (SX[i] * feet, fy), toe_out=toe)
    return L

def bar_hands(b, bar, half, palm, along, elbow=None, grip="closed"):
    for i in SIDES: b.hand(i, bar + V(SX[i] * half, 0, 0), palm=palm, along=along, elbow=None if elbow is None else elbow(i), grip=grip)

# ---------- squats ----------
@movement("front-squat", seconds=(2.0, .3, 1.5, .7), things=barbell(), balance=True)
def front_squat(b, s):
    squat(b, s, .12, .42, 18, feet=.19, toe=20); b.shoulders(up=4)
    c = b.chest().to_3x3(); bar = b.chest((0, -.085, 1.415))
    bar_hands(b, bar, .24, palm=c @ V(0, .15, 1), along=c @ V(0, .9, -.15), elbow=lambda i: c @ V(SX[i] * .25, -1, -.35), grip="open")
    return {"bar": bar}

@movement("goblet-squat", seconds=(2.0, .3, 1.5, .7), things=dumbbell("db"), balance=True)
def goblet_squat(b, s):
    squat(b, s, .11, .38, 20, feet=.21, toe=24); c = b.chest().to_3x3()
    db = b.chest((0, -.165, 1.17)); top = db + c @ V(0, 0, .062)
    for i in SIDES:
        b.hand(i, top + c @ V(SX[i] * .04, .0, -.015), palm=c @ V(-SX[i] * .45, 0, .9), along=c @ V(-SX[i] * .3, -.5, .8),
               elbow=c @ V(SX[i] * .2, -.2, -1), grip="flat")
    return {"db": mat4(c @ VERT, db)}

SMITH = [Thing("rails", FRAME, .5).rod((-.62, .06, 0), (-.62, .06, 2.1), .025).rod((.62, .06, 0), (.62, .06, 2.1), .025)]
@movement("smith-machine-squat", seconds=(2.0, .3, 1.5, .7), things=barbell() + SMITH, balance=True, view=35)
def smith_squat(b, s):
    p = (0, .127, 1.415)
    # the bar goes straight up and down at y = .06: move the hips so that the bar point is there
    L = mix(3, 24, s); dy = 0
    for _ in range(2):
        trunk(b, (0, mix(-.004, .14, s) + dy, mix(.855, .43, s)), L); bar = b.chest(p); dy += .06 - bar.y
    trunk(b, (0, mix(-.004, .14, s) + dy, mix(.855, .43, s)), L); b.shoulders(back=12)
    bar = b.chest(p); c = b.chest().to_3x3()
    for i in SIDES:
        b.foot(i, (SX[i] * .19, -.03), toe_out=15)
        b.hand(i, bar + V(SX[i] * .33, 0, 0), palm=c @ V(0, -.95, -.3), along=c @ V(0, -.3, .95), elbow=c @ V(SX[i] * .3, .55, -1))
    return {"bar": bar}

# ---------- hinges ----------
def legs_hip(ay, shin, knee, b):
    """Hip middle (y, z) from the ankle y, the forward tilt of the shin and the knee bend (degrees)."""
    K = V(0, ay - b.SHANK * math.sin(rad(shin)), b.ANKLE_H + b.SHANK * math.cos(rad(shin))); a = rad(knee - shin)
    return K + V(0, b.THIGH * math.sin(a), b.THIGH * math.cos(a))

def hang_bar(b, fwd, reach=.60):
    sh = shoulder_mid(b); return V(0, sh.y - fwd, sh.z - math.sqrt(reach ** 2 - fwd ** 2))

@movement("deadlift", seconds=(1.6, .4, 1.9, .8), things=barbell(), balance=True, view=60)
def deadlift(b, s):
    # s = 0: bar on the floor; s = 1: stand tall. The bar goes straight up over the middle of the foot; the hips open late.
    bar = V(0, -.005, mix(.225, .795, s))
    hinge(b, bar, mix(68, 0, smooth(s) ** 1.5), ahead=mix(.06, -.06, s), reach=.595, neck=mix(-30, 0, s), back=8)
    for i in SIDES: b.foot(i, (SX[i] * .13, .07), toe_out=8)
    bar_hands(b, bar, .235, palm=BACK, along=DOWN, elbow=lambda i: V(SX[i] * .2, 1, 0))
    return {"bar": bar}

@movement("romanian-deadlift", seconds=(2.0, .4, 1.5, .6), things=barbell(), balance=True, view=70)
def romanian_deadlift(b, s, knee=30, shin=1, deep=64, rnd=0, reach=.60):
    P = mix(2, deep, s); H = legs_hip(.045, mix(4, shin, s), mix(10, knee, s), b)
    trunk(b, H, P, flex=rnd * s, upper=rnd * s, neck=mix(0, -32, s)); b.shoulders(back=8); bar = hang_bar(b, mix(.075, -.02, s), reach)
    for i in SIDES: b.foot(i, (SX[i] * .13, .045), toe_out=6)
    bar_hands(b, bar, .21, palm=BACK, along=DOWN, elbow=lambda i: V(SX[i] * .2, 1, 0))
    return {"bar": bar}

# ---------- machines ----------
def shin_front(b, i):
    """Unit vector out of the front of the shin (in the side plane)."""
    d = (b.knee(i) - b.ankle(i)).normalized(); return V(0, -d.z, d.y).normalized()

def seat_parts(top=.47, back=12, depth=.42, back_y=.13, pad_len=.62, handles=True, alpha=1.0):
    """Machine seat: a cushion with its top at `top`, a back pad that leans back `back` degrees, side handles at the hips, one post."""
    s = Thing("seat", PAD, alpha).box((.40, depth, .07), (0, -depth / 2 + back_y - .02, top - .035), solid=True)
    a = rad(back); c = V(0, back_y + .035 + math.sin(a) * pad_len / 2, top + .05 + math.cos(a) * pad_len / 2)
    s.box((.38, .07, pad_len), c, (-back, 0, 0), solid=True)
    f = Thing("seatframe", FRAME).box((.07, .07, top - .07), (0, -.05, (top - .07) / 2)).box((.5, .5, .04), (0, -.05, .02))
    if handles:
        for k in (-1, 1): f.rod((k * .21, -.03, top + .08), (k * .30, -.03, top + .08), .016).box((.03, .03, .14), (k * .215, -.03, top + .01))
    return [s, f]

def seated(b, top=.47, back=12, hip_y=0):
    """Sit on seat_parts with the back on the pad; hands on the side handles."""
    trunk(b, (0, hip_y, top + .115), -back, neck=.6 * back); b.shoulders(back=4)
    for i in SIDES: b.hand(i, V(SX[i] * .265, -.03, top + .08), palm=DOWN, along=FWD, elbow=V(SX[i] * .4, 1, 0))

def lever(name="lever"): return line(name, r=.016, color=FRAME)
def roller(name, half=.20, r=.05): return [Thing(name, PAD).rod((-half, 0, 0), (half, 0, 0), r, sides=24)]

# the feet hang free; the seat carries the body, so nothing needs to touch the floor ("float" does not fit)
@movement("leg-extension", seconds=(1.4, .4, 1.9, .6), view=60, skip=("float",), things=seat_parts(top=.50, back=10) + roller("pad") + lever()
          + [Thing("pivot", STEEL).rod((-.30, 0, 0), (-.22, 0, 0), .035)])
def leg_extension(b, s):
    seated(b, top=.50, back=10, hip_y=.0)
    for i in SIDES: b.leg(i, flex=80, abduct=3, knee=mix(95, 6, s), ankle=mix(-5, 5, s))
    piv = V(-.26, b.knee("L").y, b.knee("L").z); A = (b.ankle("L") + b.ankle("R")) / 2
    pad = A + (b.knee("L") - b.ankle("L")).normalized() * .08 + shin_front(b, "L") * .072
    return {"pad": V(0, pad.y, pad.z), "lever": (piv, V(-.22, pad.y, pad.z)), "pivot": V(0, piv.y, piv.z)}

# the legs move free in the air; the seat carries the body ("float" does not fit)
@movement("seated-leg-curl", seconds=(1.4, .4, 1.9, .6), view=60, skip=("float",), things=seat_parts(top=.50, back=14) + roller("pad") + lever()
          + [Thing("pivot", STEEL).rod((-.30, 0, 0), (-.22, 0, 0), .035), Thing("thighpad", PAD).box((.40, .14, .07), (0, 0, 0), solid=True)])
def seated_leg_curl(b, s):
    seated(b, top=.50, back=14)
    for i in SIDES: b.leg(i, flex=84, abduct=3, knee=0)
    kp = b.knee("L"); hp = b.hip("L"); th = kp + (hp - kp) * .22 + V(0, 0, .09)            # the thigh pad, fixed, on the thighs above the knees
    for i in SIDES: b.leg(i, flex=84, abduct=3, knee=mix(5, 100, s), ankle=mix(8, 0, s))
    A = (b.ankle("L") + b.ankle("R")) / 2; piv = V(-.26, kp.y, kp.z)
    pad = A + (b.knee("L") - b.ankle("L")).normalized() * .07 - shin_front(b, "L") * .085
    return {"pad": V(0, pad.y, pad.z), "lever": (piv, V(-.22, pad.y, pad.z)), "pivot": V(0, piv.y, piv.z), "thighpad": V(0, th.y, th.z)}

def leg_pads(name, inside):
    return [Thing(name + s, PAD).box((.05, .20, .16), (0, 0, 0), solid=True) for s in SIDES]
def knee_pad_pose(b, i, inside, name):
    d = b.knee(i) - b.hip(i); d.z = 0; th = math.atan2(d.x, -d.y); R = rot_z(th)
    c = b.knee(i) - d.normalized() * .07 + R @ V((-1 if inside else 1) * SX[i] * .085, 0, 0); return mat4(R, c)

def hip_machine(b, s, a0, a1, inside, name):
    seated(b, top=.47, back=8)
    r = {}
    for i in SIDES:
        a = mix(a0, a1, s); b.leg(i, flex=82, abduct=a, rotate=-a * .3, knee=88, ankle=0); r[name + i] = knee_pad_pose(b, i, inside, name)
        r["peg" + i] = mat4(rot_z(rad(SX[i] * a)), b.ankle(i) + V(0, -.02, -.085))
    return r
PEGS = [Thing("peg" + s, STEEL).rod((-.07, 0, 0), (.07, 0, 0), .018) for s in SIDES]

# the feet stand on foot bars that turn with the legs; nothing touches the floor ("float" does not fit)
@movement("hip-abduction-machine", seconds=(1.3, .5, 1.9, .6), view=15, skip=("float",), things=seat_parts(top=.47, back=8) + leg_pads("pad", False) + PEGS)
def hip_abduction(b, s): return hip_machine(b, s, 4, 34, False, "pad")

@movement("hip-adduction-machine", seconds=(1.3, .5, 1.9, .6), view=15, skip=("float",), things=seat_parts(top=.47, back=8) + leg_pads("pad", True) + PEGS)
def hip_adduction(b, s): return hip_machine(b, s, 36, 6, True, "pad")

def calf_foot(b, side, x, y, heel, z):
    """Ankle point for a foot on the ball with `heel` degrees (same as b.foot)."""
    ball = V(0, -.105, -b.ANKLE_H + .012); A = V(x, y, b.ANKLE_H + z); return A + ball - rot_x(rad(heel)) @ ball

STEP = [Thing("step", FRAME).box((.60, .16, .10), (0, -.06 - .08 + .005, .05), solid=True)]
# the feet stand on a foot plate 10 cm high ("float" does not fit)
@movement("seated-calf-raise", seconds=(1.2, .8, 1.6, 1.0), view=60, skip=("float",), things=seat_parts(top=.45, back=0, handles=False, pad_len=.0001)[0:0]
          + [Thing("seat", PAD).box((.36, .36, .07), (0, .06, .45 - .035), solid=True), Thing("seatframe", FRAME).box((.07, .07, .38), (0, .06, .19)).box((.5, .6, .04), (0, -.1, .02))]
          + [Thing("plate", FRAME).box((.50, .14, .10), (0, -.385 - .105 - .02, .05), solid=True), Thing("kneepad", PAD).box((.44, .13, .07), (0, 0, 0), solid=True)] + lever())
def seated_calf_raise(b, s):
    h = mix(-15, 22, s); trunk(b, (0, .04, .45 + .115), 4, neck=-2)
    for i in SIDES: b.foot(i, (SX[i] * .12, -.385), heel=h, z=.10)
    k = (b.knee("L") + b.knee("R")) / 2; pad = k + V(0, .07, .097)
    c = b.chest().to_3x3()
    for i in SIDES: b.hand(i, pad + V(SX[i] * .21, -.01, .035), palm=DOWN, along=FWD + V(0, 0, 0), elbow=V(SX[i] * .5, 1, 0), grip="flat")
    return {"kneepad": pad, "lever": (pad + V(.22, 0, 0), V(.34, .15, .12))}

# on a step 10 cm high: the step carries the feet ("float" does not fit), and the balance check only sees feet below 10 cm
@movement("standing-calf-raise", seconds=(1.2, 1.0, 1.6, 1.0), view=60, skip=("float",), things=STEP
          + [Thing("shoulderpad", PAD).box((.13, .15, .06), (.135, .06, 1.485), solid=True).box((.13, .15, .06), (-.135, .06, 1.485), solid=True)
               .rod((.20, .06, 1.47), (.36, .06, 1.47), .016).rod((-.20, .06, 1.47), (-.36, .06, 1.47), .016),
             Thing("column", FRAME).box((.10, .10, 2.2), (0, .55, 1.1))] + lever())
def standing_calf_raise(b, s, drop=0):
    h = mix(-20, 26, s); A = calf_foot(b, "L", 0, .0, h, .10); d = drop * (1 - .6 * s)
    trunk(b, (0, A.y - .034 + .45 * d, A.z + .855 - b.ANKLE_H + .004 - d), 1 + 30 * d, neck=0); b.shoulders(up=2)
    for i in SIDES: b.foot(i, (SX[i] * .12, .0), heel=h, z=.10, toe_out=4)
    m = b.chest(); c = m.to_3x3()
    for i in SIDES: b.hand(i, m @ V(SX[i] * .32, .06, 1.47), palm=c @ V(0, -.95, -.3), along=c @ V(0, -.3, .95), elbow=c @ V(SX[i] * .3, .3, -1))
    return {"shoulderpad": m, "lever": (m @ V(0, .1, 1.50), V(0, .5, 1.50))}

# ---------- sleds ----------
def plate_frame(u):
    """Rotation for a foot on a plate whose normal is -u (toward the body); the toes point up the plate."""
    n = -u.normalized(); w = n.cross(V(1, 0, 0)).normalized()
    if w.z < 0: w = -w
    return rigkit.map_rot(UP, FWD, n, w)
import rigkit

LP_U = V(0, -math.cos(rad(45)), math.sin(rad(45)))             # the sled goes forward and up at 45 degrees
LP_HIP = V(0, .0, .50)
# the seat carries the body; the feet are on the sled ("float" does not fit)
@movement("leg-press", seconds=(1.8, .3, 1.4, .6), view=60, skip=("float",),
          things=[Thing("sled", FRAME).box((.70, .04, .60), (0, 0, 0)).box((.10, .10, .60), (-.36, .05, 0)).box((.10, .10, .60), (.36, .05, 0)),
                  Thing("seat", PAD).box((.42, .40, .07), (0, -.06, .36), (-15, 0, 0), solid=True).box((.42, .07, .75), (0, .34, .56), (-55, 0, 0), solid=True),
                  Thing("rails", FRAME, .35).rod((-.42, -.25, .72), (-.42, -1.4, 1.87), .03).rod((.42, -.25, .72), (.42, -1.4, 1.87), .03),
                  Thing("base", FRAME).box((.9, 2.0, .05), (0, -.55, .025)).box((.08, .08, .40), (0, .1, .20))])
def leg_press(b, s):
    # the trunk lies back on a pad of 55 degrees; the feet stay on the sled plate; the platform goes down the rail toward the body
    trunk(b, LP_HIP, -55, neck=25); b.shoulders(back=4); R = plate_frame(LP_U)
    d = mix(.755, .50, s); r = {}
    for i in SIDES:
        A = LP_HIP + V(SX[i] * .15, 0, 0) + LP_U * d + R @ V(0, -.10, 0)
        b.foot(i, A, tilt=R @ rot_z(rad(SX[i] * 8)), knee=None)
    c = (b.ankle("L") + b.ankle("R")) / 2; P = c + LP_U * (b.ANKLE_H + .022) + (R @ FWD) * .05
    for i in SIDES: b.hand(i, LP_HIP + V(SX[i] * .27, .02, -.02), palm=across(i), along=FWD, elbow=V(SX[i], .3, 0))
    m = mat4(rigkit.map_rot(V(0, 1, 0), V(1, 0, 0), LP_U, V(1, 0, 0)), P); return {"sled": m}

HS_A = 28                                                        # the sled goes down and back, 28 degrees from vertical
HS_R = V(0, math.sin(rad(HS_A)), -math.cos(rad(HS_A)))
HS_ANK = V(.17, -.30, .04 + .073)
def _hs_hip(dist0=.786, dist1=.54):
    y = .16; h0 = V(0, HS_ANK.y + y, HS_ANK.z + math.sqrt(dist0 ** 2 - y ** 2 - .085 ** 2)); lo, hi = 0, 1
    for _ in range(40):
        m = (lo + hi) / 2; lo, hi = (m, hi) if (h0 + HS_R * m - HS_ANK + V(.085, 0, 0)).length > dist1 else (lo, m)
    return h0, lo
HS_H0, HS_L = _hs_hip()
HS_PAD = Thing("pad", PAD).box((.40, .06, .72), (0, .175, 1.10), solid=True).box((.12, .20, .07), (.135, .06, 1.49), solid=True).box((.12, .20, .07), (-.135, .06, 1.49), solid=True)
HS_PAD.rod((.20, .06, 1.47), (.34, .06, 1.47), .016).rod((-.20, .06, 1.47), (-.34, .06, 1.47), .016)
_rail0 = HS_H0 + V(0, .30, .55) - HS_R * .3
# the feet stand on the machine's foot plate (4 cm high), so "float" does not fit
@movement("hack-squat", seconds=(2.0, .3, 1.5, .7), view=70, skip=("float",),
          things=[HS_PAD, Thing("rails", FRAME, .35).rod(_rail0 + V(-.25, 0, 0), _rail0 + V(-.25, 0, 0) + HS_R * 1.6, .03).rod(_rail0 + V(.25, 0, 0), _rail0 + V(.25, 0, 0) + HS_R * 1.6, .03),
                  Thing("plate", FRAME).box((.70, .60, .04), (0, -.30, .02), solid=True)])
def hack_squat(b, s):
    trunk(b, HS_H0 + HS_R * mix(0, HS_L, s), -HS_A, neck=12); b.shoulders(up=3)
    for i in SIDES: b.foot(i, (SX[i] * HS_ANK.x, HS_ANK.y), z=.04, toe_out=14)
    m = b.chest(); c = m.to_3x3()
    for i in SIDES: b.hand(i, m @ V(SX[i] * .30, .06, 1.47), palm=c @ V(0, -.95, -.3), along=c @ V(0, -.3, .95), elbow=c @ V(SX[i] * .3, .1, -1))
    return {"pad": m}

LLC_TOP = .62
@movement("lying-leg-curl", seconds=(1.4, .4, 1.9, .6), view=75, skip=("float",),
          things=[Thing("bench", PAD).box((.36, 1.33, .07), (0, -.255, LLC_TOP - .035), solid=True).rod((-.30, -.80, LLC_TOP - .06), (.30, -.80, LLC_TOP - .06), .016),
                  Thing("benchframe", FRAME).box((.06, .06, LLC_TOP - .07), (0, -.70, (LLC_TOP - .07) / 2)).box((.06, .06, LLC_TOP - .07), (0, .25, (LLC_TOP - .07) / 2)).box((.5, 1.2, .04), (0, -.25, .02)),
                  Thing("pivot", STEEL).rod((-.30, 0, 0), (-.22, 0, 0), .035)] + roller("pad") + lever())
def lying_leg_curl(b, s):
    # face down; the bench carries the body, the feet hang free ("float" does not fit)
    trunk(b, (0, 0, LLC_TOP + .125), 90, neck=-25); b.shoulders(back=2)
    for i in SIDES: b.leg(i, flex=0, abduct=2, knee=mix(4, 105, s), ankle=mix(-20, 0, s))
    for i in SIDES: b.hand(i, V(SX[i] * .27, -.80, LLC_TOP - .06), palm=DOWN, along=FWD, elbow=V(SX[i], .3, .5))
    A = (b.ankle("L") + b.ankle("R")) / 2; kp = b.knee("L"); piv = V(-.26, kp.y, kp.z)
    pad = A + (b.knee("L") - b.ankle("L")).normalized() * .07 - shin_front(b, "L") * .085
    return {"pad": V(0, pad.y, pad.z), "lever": (piv, V(-.22, pad.y, pad.z)), "pivot": V(0, piv.y, piv.z)}

# ---------- floor ----------
def place(b, get, target, pitch, roll=0, yaw=0, flex=0, upper=None, neck=0, turn=0, side=0):
    """Pose the trunk with the given angles, then move it so that the point get(b) is at target. Returns the hip point."""
    trunk(b, V(0, 0, 1), pitch, flex, upper, neck, roll, yaw, turn, side); at = V(0, 0, 1) + V(target) - get(b)
    trunk(b, at, pitch, flex, upper, neck, roll, yaw, turn, side); return at
UPPER_BACK = lambda b: b.chest(V(0, .13, 1.27))                 # a point on the skin between the shoulder blades
breath = lambda t: .5 - .5 * math.cos(2 * math.pi * t)          # 0 -> 1 -> 0 in one cycle

def floor_hands_side(b, y=.30, x=.27):
    for i in SIDES: b.hand(i, V(SX[i] * x, y, .018), palm=DOWN, along=V(SX[i] * .15, -1, 0), elbow=V(SX[i], .3, .2), grip="flat")

@movement("glute-bridge", seconds=(1.4, .8, 1.8, .6), view=70, things=mat())
def glute_bridge(b, s):
    T = V(0, .50, .0)                                              # the upper back stays on the floor here
    place(b, UPPER_BACK, T, mix(-90, -124, s), upper=mix(0, 22, s), neck=mix(0, 14, s))
    for i in SIDES: b.foot(i, (SX[i] * .12, -.32), toe_out=4, knee=V(SX[i] * .12, -.3, 1))
    floor_hands_side(b, y=.30)
    return {}

HT_BENCH = [Thing("bench", PAD).box((1.10, .40, .07), (0, .38, .42 - .035), solid=True), Thing("benchframe", FRAME).box((.05, .05, .35), (-.45, .38, .175)).box((.05, .05, .35), (.45, .38, .175))]
@movement("hip-thrust", seconds=(1.4, .8, 1.8, .6), view=70, things=HT_BENCH + barbell())
def hip_thrust(b, s, arch=0):
    T = V(0, .20, .43)                                             # the upper back rests on the edge of the bench
    place(b, UPPER_BACK, T, mix(-38, -88, s) + .5 * arch * s, flex=-arch * s, neck=mix(10, 30, s))
    for i in SIDES: b.foot(i, (SX[i] * .15, -.55), toe_out=8, knee=V(SX[i] * .15, -1, .7))
    bar = b.pelvis(V(0, -.14, .835)); c = b.pelvis().to_3x3()
    bar_hands(b, bar, .24 - .002 * arch, palm=c @ V(0, 0, -1), along=c @ V(0, -1, 0), elbow=lambda i: V(SX[i], .5, .5))
    return {"bar": bar}

def plank_body(b, t, lift=.012, dp=0, legs=0, nk=0):
    """Forearm plank; t breathes the hips by `lift`."""
    S = V(0, -.62, .31 + lift * breath(t) * .4); hip_up = lift * breath(t)
    place(b, shoulder_mid, S, 82 - hip_up * 60 + dp, neck=-10 + nk, flex=-.4 * max(0, -dp))
    for i in SIDES: b.leg(i, flex=legs, abduct=2, knee=3, ankle=4)

@movement("plank", cycle=4.0, view=75, things=mat())
def plank(b, t, **k):
    plank_body(b, t, **k)
    for i in SIDES:
        sh = b.shoulder(i); b.hand(i, V(sh.x * .7, sh.y - .30, .03), palm=V(-SX[i] * .5, 0, -.85), along=V(-SX[i] * .25, -1, 0), elbow=V(0, 0, -1), grip="closed")

def solve(f, lo, hi, n=22):
    """A root of f between lo and hi (f changes sign there)."""
    flo = f(lo)
    for _ in range(n):
        m = (lo + hi) / 2; fm = f(m)
        if (fm < 0) == (flo < 0): lo, flo = m, fm
        else: hi = m
    return (lo + hi) / 2

def side_body(b, t, target, ankle_z=.055, lift=.012, sd=0):
    """Side plank on the left side (head to +X): the left shoulder at target, the roll found so that the left ankle is ankle_z high;
    the left forearm carries the body; the hips breathe up by `lift`."""
    def f(r): place(b, lambda b: b.shoulder("L"), target, 0, roll=r, side=4 + sd); return b.ankle("L").z - ankle_z
    r = solve(f, 50, 130); place(b, lambda b: b.shoulder("L"), target, 0, roll=r, side=4 + sd + 25 * lift * breath(t))
    sh = b.shoulder("L"); b.hand("L", V(sh.x + .02, sh.y - .30, .03), palm=V(0, 0, -1), along=FWD, elbow=DOWN, grip="closed")

def side_mat(): return [Thing("mat", (.10, .16, .22)).box((1.9, .70, .012), (-.55, -.1, .002))]
@movement("side-plank", cycle=4.0, view=10, things=side_mat())
def side_plank(b, t, sd=0):
    side_body(b, t, V(.10, 0, .335), sd=sd)
    for i in SIDES: b.leg(i, flex=0, abduct=0, knee=3, ankle=0)
    b.arm("R", flex=0, abduct=-2, elbow=10, pronate=90)

CPB = [Thing("bench", PAD).box((.40, 1.10, .07), (-1.25, .10, .455 - .035), solid=True), Thing("benchframe", FRAME).box((.05, .05, .38), (-1.25, -.35, .19)).box((.05, .05, .38), (-1.25, .55, .19)).box((.05, 1.0, .05), (-1.25, .10, .03))]
@movement("copenhagen-plank", cycle=4.0, view=10, things=side_mat() + CPB)
def copenhagen_plank(b, t, sag=0, back=0):
    # on the left side; the inside of the top (right) foot is on the bench, the bottom leg hangs under the bench.
    # find the roll that puts the left shoulder 33.5 cm high when the right ankle is on the bench
    def ankle(b): b.leg("R", flex=back, abduct=sag, knee=3, ankle=0); return b.ankle("R")
    lo, hi = 60., 125.; A = V(-1.18, -.02, .455 + .05 - .006 * breath(t)); sh_z = .335 + .010 * breath(t)
    for _ in range(18):
        r = (lo + hi) / 2; place(b, ankle, A, back * .5, roll=r, side=4 - sag * .9)
        lo, hi = (lo, r) if b.shoulder("L").z < sh_z else (r, hi)
    place(b, ankle, A, back * .5, roll=(lo + hi) / 2, side=4 - sag * .9)
    sh = b.shoulder("L"); b.hand("L", V(sh.x + .02, sh.y - .30, .03), palm=V(0, 0, -1), along=FWD, elbow=DOWN, grip="closed")
    ankle(b); b.leg("L", flex=6 + back, abduct=19 - sag * 1.1, knee=8, ankle=0)
    b.arm("R", flex=0, abduct=-2, elbow=10, pronate=90)

@movement("bird-dog", seconds=(1.6, 1.5, 1.6, .6), view=75, things=mat())
def bird_dog(b, s):
    trunk(b, (0, .20, .475), 83, neck=-8); kn = {}
    for i in SIDES: b.leg(i, flex=82, abduct=1, knee=90, ankle=-45)
    sh = {i: b.shoulder(i) for i in SIDES}; c = b.chest().to_3x3()
    for i in SIDES:
        floor = V(sh[i].x, sh[i].y, .018) + V(0, -.07, 0)
        if i == "L":
            ext = sh[i] + c @ V(0, 0, 1) * .62 + V(0, 0, .02); at = mix(floor, ext, s) + V(0, 0, .10 * math.sin(math.pi * s))
            b.hand(i, at, palm=DOWN, along=mix(FWD, c @ UP, s), elbow=V(SX[i] * .6, .5, mix(.2, -.3, s)), grip="flat")
        else: b.hand(i, floor, palm=DOWN, along=FWD, elbow=V(SX[i] * .6, .5, .2), grip="flat")
    b.leg("R", flex=mix(82, -2, s), abduct=1, knee=mix(90, 5, s), ankle=mix(-45, -10, s))
    return {}

BE_H = V(0, 0, 1.00); BE_LEG = V(0, math.sin(rad(45)), -math.cos(rad(45))); BE_N = V(0, -math.cos(rad(45)), -math.sin(rad(45)))
BE_ANK = BE_H + BE_LEG * .785
_bp = BE_H + BE_LEG * .19 + BE_N * .15; _br = BE_ANK - BE_N * .075 + BE_LEG * .0
# the machine carries the body: the thighs lie on the pad, the heels are under the foot roller ("float" does not fit)
@movement("back-extension", seconds=(1.6, .6, 1.8, .6), view=75, skip=("float",),
          things=[Thing("pad", PAD).box((.40, .07, .32), _bp, (45, 0, 0), solid=True).rod(_br + V(-.18, 0, 0), _br + V(.18, 0, 0), .045),
                  Thing("frame", FRAME).rod(_bp + BE_LEG * .12 - BE_N * .04, _br + V(0, .04, -.04), .03).rod(_br + V(0, .04, -.04), V(0, _br.y + .04, 0), .03)
                  .rod(_bp + BE_LEG * .12, V(0, _bp.y + .12, 0), .03).box((.6, 1.0, .04), (0, .30, .02))
                  .box((.40, .26, .03), BE_ANK + BE_LEG * (.073 + .015) + BE_N * .05, (-135, 0, 0))])
def back_extension(b, s):
    P = mix(108, 44, s); trunk(b, BE_H, P, neck=mix(-30, 0, s))
    for i in SIDES: b.leg(i, flex=P - 45, abduct=2, knee=3, ankle=0)
    c = b.chest().to_3x3()
    for i in SIDES: b.hand(i, b.chest(V(-SX[i] * .11, -.135, 1.31)), palm=c @ BACK, along=c @ V(-SX[i], 0, .3), elbow=c @ V(SX[i], -.3, -1), grip="flat")
    return {}

def kneel(b, knee_y, lean, P, flex=0, upper=None, neck=0):
    """Kneeling with the knees fixed on the floor at y = knee_y; the thighs lean `lean` degrees forward, the trunk has pitch P."""
    def pose(at):
        trunk(b, at, P, flex, upper, neck)
        for i in SIDES: b.leg(i, flex=P - lean, abduct=2, knee=90 - lean, ankle=-40)
    pose(V(0, 0, 1)); K = (b.knee("L") + b.knee("R")) / 2; at = V(0, 0, 1) + V(0, knee_y, .065) - K; pose(at); return at

@movement("nordic-hamstring-curl", seconds=(2.6, .3, 1.6, .8), view=80, things=mat() + [Thing("anchor", PAD).rod((-.25, .45, .145), (.25, .45, .145), .04), Thing("anchorframe", FRAME).box((.6, .14, .03), (0, .52, .015)).box((.04, .04, .14), (-.28, .45, .07)).box((.04, .04, .14), (.28, .45, .07))])
def nordic(b, s, bend=0):
    a = mix(4, 62, s) - .5 * bend * s; kneel(b, .05, a, a + bend * s, neck=mix(0, -15, s))
    for i in SIDES: b.arm(i, flex=mix(5, 75, s), abduct=8, elbow=mix(20, 35, s), pronate=mix(90, 20, s))
    return {}

def ab_wheel_thing():
    return [Thing("wheel", BLACK).rod((-.035, 0, 0), (.035, 0, 0), .09, sides=32), Thing("wheel:axle", STEEL).rod((-.16, 0, 0), (.16, 0, 0), .014)]
@movement("ab-wheel", seconds=(2.0, .3, 1.8, .6), view=75, things=mat() + ab_wheel_thing())
def ab_wheel(b, s):
    a = mix(14, 52, s); P = mix(60, 80, s); kneel(b, .35, a, P, upper=mix(14, 6, s), flex=mix(4, 0, s), neck=mix(-15, -5, s))
    sh = shoulder_mid(b); h = sh.z - .09; w = V(0, sh.y - math.sqrt(max(.598 ** 2 - h ** 2, 0)), .09)
    for i in SIDES: b.hand(i, w + V(SX[i] * .10, 0, 0), palm=mix(BACK, V(0, .5, -1), s), along=DOWN + V(0, -.2 * s, 0), elbow=V(SX[i] * .3, 1, 0))
    return {"wheel": w}

# ---------- standing: wall, cable, hanging ----------
WALL = lambda y: [Thing("wall", (.30, .32, .36), .5).box((1.4, .06, 2.2), (0, y + .03, 1.1), solid=True)]
@movement("tibialis-raise", seconds=(1.0, 1.0, 1.4, .6), view=70, things=WALL(.335))
def tibialis_raise(b, s):
    # the back and the hips rest on the wall; the feet turn about the heels (the toes come up)
    trunk(b, (0, .205, .829), -1, neck=0)
    a = mix(0, 26, s); R = rot_x(rad(-a))
    for i in SIDES:
        A = V(SX[i] * .11, -.02, b.ANKLE_H + .012 * s)            # the foot turns about the ankle; the heel pad stays on the floor
        b.foot(i, A, tilt=R @ rot_z(rad(SX[i] * 6)))
    for i in SIDES: b.arm(i, flex=-4, abduct=6, elbow=8)
    return {}

def handle(name="handle"): return [Thing(name, BLACK).rod((-.06, 0, 0), (.06, 0, 0), .016)]
PP_PULLEY = V(1.25, -.30, 1.22)
@movement("pallof-press", seconds=(1.2, 1.5, 1.2, .6), view=15, balance=True,
          things=handle() + line("cable") + pulley_post(x=PP_PULLEY.x, y=PP_PULLEY.y, pulley_z=PP_PULLEY.z, side=True))
def pallof_press(b, s):
    # the cable pulls toward the figure's left; the trunk does not turn
    trunk(b, (0, .005, .848), 2, neck=-1); b.shoulders(back=mix(6, 0, s))
    for i in SIDES: b.foot(i, (SX[i] * .17, .02), toe_out=8)
    c = b.chest().to_3x3(); h = b.chest(V(0, mix(-.17, -.535, s), 1.26))
    for i in SIDES:
        b.hand(i, h + V(0, 0, SX[i] * .045), palm=c @ across(i), along=c @ FWD, elbow=c @ V(SX[i] * .5, .2, -1))
    return {"handle": mat4(VERT, h), "cable": (h + V(.02, 0, 0), PP_PULLEY)}

CPT_PULLEY = V(0, 1.10, .14)
@movement("cable-pull-through", seconds=(1.8, .3, 1.3, .6), view=80, balance=True, things=line("rope", r=.012, color=(.85, .80, .65)) + pulley_post(x=0, y=CPT_PULLEY.y, pulley_z=CPT_PULLEY.z))
def cable_pull_through(b, s, knee=28, shin=3, deep=62):
    P = mix(4, deep, s); H = legs_hip(.0, mix(3, shin, s), mix(10, knee, s), b)
    trunk(b, H, P, neck=mix(0, -28, s)); b.shoulders(back=6)
    for i in SIDES: b.foot(i, (SX[i] * .19, .0), toe_out=12)
    sh = shoulder_mid(b); fwd = mix(.10, -.20, s); h = V(0, sh.y - fwd, sh.z - math.sqrt(.585 ** 2 - fwd ** 2))
    for i in SIDES: b.hand(i, h + V(SX[i] * .035, 0, 0), palm=across(i), along=(h - sh).normalized(), elbow=V(SX[i], .3, 0))
    return {"rope": (h + V(0, 0, -.06), CPT_PULLEY)}

PU_BAR = V(0, 0, 2.46)
# hanging from a bar: nothing touches the floor ("float" does not fit)
@movement("hanging-leg-raise", seconds=(1.5, .5, 2.0, .6), view=70, skip=("float",),
          things=[Thing("bar", STEEL).rod((-.6, 0, 2.46), (.6, 0, 2.46), .016), Thing("rack", FRAME, .4).box((.08, .08, 2.54), (-.62, 0, 1.27)).box((.08, .08, 2.54), (.62, 0, 1.27))])
def hanging_leg_raise(b, s):
    P = mix(0, -14, s); b.shoulders(up=-4)
    place(b, shoulder_mid, PU_BAR - V(0, -.01, .655), P, flex=mix(0, 12, s), neck=mix(0, 8, s))
    for i in SIDES: b.hand(i, PU_BAR + V(SX[i] * .25, 0, 0), palm=FWD, along=UP, elbow=V(SX[i], .2, 0))
    for i in SIDES: b.leg(i, flex=mix(2, 98, s), abduct=2, knee=mix(4, 8, s), ankle=mix(-15, -10, s))
    return {}

CC_PULLEY = V(0, -.62, 2.05)
@movement("cable-crunch", seconds=(1.4, .5, 1.8, .6), view=75, things=mat() + line("rope", r=.012, color=(.85, .80, .65)) + pulley_post(x=0, y=CC_PULLEY.y, pulley_z=CC_PULLEY.z))
def cable_crunch(b, s, sit=0):
    # the hips stay high above the knees; the trunk curls down
    kneel(b, .12, 6 - sit * s, mix(14, 30, s) + .5 * sit * s, flex=mix(0, 26, s), upper=mix(4, 36, s), neck=mix(4, 12, s))
    c = b.chest().to_3x3(); r = {}
    for i in SIDES: b.hand(i, b.chest(V(SX[i] * .12, -.19, 1.52)), palm=c @ across(i), along=c @ V(0, -.6, .8), elbow=c @ V(SX[i] * .3, -1, -.6))
    m = (b.grip("L") + b.grip("R")) / 2
    return {"rope": (m + V(0, 0, .02), CC_PULLEY)}

# ---------- lunges, steps, carries, power ----------
def foot_tw(b, tw, *a, **k):
    """b.foot with mistake sizes for this foot only (for example the front knee in, but not the back knee)."""
    keep = b.tw; b.tw = tw; b.foot(*a, **k); b.tw = keep
def clamp01(x): return max(0., min(1., x))
def seg(s, a, b): return smooth(clamp01((s - a) / (b - a)))       # 0 before a, 1 after b, smooth between
def hang_db(b, abduct=8):
    """Arms hang at the sides with a dumbbell in each hand (handles along Y)."""
    r = {}
    for i in SIDES: b.arm(i, flex=2, abduct=abduct, elbow=6, pronate=90, grip="closed"); r["db" + i] = b.hand_matrix(i)
    return r
DBS = dumbbell("dbL") + dumbbell("dbR")

BSS_ANK = V(-.10, .47, .478)                                     # the top of the back foot lies on the front edge of the bench
@movement("bulgarian-split-squat", seconds=(1.8, .3, 1.4, .6), view=70, things=DBS + bench(top=.43, y0=.42, y1=1.05))
def bulgarian_split_squat(b, s, fy=-.37, shin=12, heel=0, kin=0):
    # the left leg is the front leg; the right foot is on the bench behind
    H = legs_hip(fy, mix(-17, shin, s), mix(8, 100, s), b)
    trunk(b, (0, H.y, H.z), mix(4, 14, s), neck=mix(-2, -7, s)); b.shoulders(back=6)
    foot_tw(b, {"knees_in": kin}, "L", (.10, fy), toe_out=6, heel=heel * s)
    b.foot("R", BSS_ANK, tilt=rot_x(rad(150)), knee=V(0, -1, -.2))
    return hang_db(b, abduct=14)

@movement("walking-lunge", seconds=(1.8, .3, 1.5, .6), view=70, things=DBS)
def walking_lunge(b, s, kin=0):
    # one step: the left foot goes forward 0.72 m and the body goes down; the right heel comes up. The other side is the same.
    F = legs_hip(-.72, 8, 96, b); p = seg(s, 0, .5)
    trunk(b, (0, -.36 * seg(s, 0, .6) + (F.y + .36) * seg(s, .55, 1), mix(.857, F.z, s ** 1.3)), 3, neck=-1); b.shoulders(back=6)
    foot_tw(b, {"knees_in": kin}, "L", (.10, mix(0, -.72, p), b.ANKLE_H + .07 * math.sin(math.pi * p)), toe_out=6)
    b.foot("R", (-.10, 0), toe_out=6, heel=58 * seg(s, .2, .9))
    return hang_db(b)

STEP_BOX = [Thing("box", (.30, .22, .16)).box((.60, .45, .40), (0, -.57, .20), solid=True)]
# at the top both feet are on the box, so nothing touches the floor ("float" does not fit)
@movement("step-up", seconds=(1.6, .4, 1.8, .6), view=70, things=DBS + STEP_BOX, skip=("float",))
def step_up(b, s, kin=0):
    # the left foot stays on the box; the right foot comes up beside it (and goes down again)
    h = seg(s, 0, .8); P = mix(16, 3, h)
    trunk(b, (0, mix(.03, -.50, h), mix(.82, 1.235, h)), P, neck=-.5 * P); b.shoulders(back=6)
    foot_tw(b, {"knees_in": (kin, kin * (1 - smooth(clamp01(s / .8))))}, "L", (.10, -.52, .40 + b.ANKLE_H), toe_out=5)
    q = clamp01((s - .08) / .82); y = mix(.05, -.52, smooth(q)); z = b.ANKLE_H + .40 * min(1, q / .6) + .10 * math.sin(math.pi * q)
    b.foot("R", (-.10, y, z), toe_out=5, heel=30 * math.sin(math.pi * q))
    return hang_db(b)

@movement("farmers-carry", cycle=1.2, view=60, things=DBS)
def farmers_carry(b, t):
    # walking in place (like on a treadmill), two short steps in one cycle; the trunk stays upright
    trunk(b, (0, 0, .835 + .012 * math.cos(4 * math.pi * t)), 1, neck=0, yaw=3 * math.sin(2 * math.pi * t)); b.shoulders(back=8, up=-2)
    for i, ph in (("L", t), ("R", (t + .5) % 1)):
        if ph < .6: y, z = mix(-.14, .14, ph / .6), b.ANKLE_H
        else: u = (ph - .6) / .4; y, z = mix(.14, -.14, smooth(u)), b.ANKLE_H + .06 * math.sin(math.pi * u)
        b.foot(i, (SX[i] * .11, y, z), toe_out=5)
    return hang_db(b, abduct=12)

def keyed(t, keys):
    """Values at time t from a list of (time, dict); smooth between two keys."""
    for (t0, a), (t1, c) in zip(keys, keys[1:]):
        if t <= t1: u = smooth(clamp01((t - t0) / (t1 - t0))); return {k: mix(a[k], c[k], u) for k in a}, (t0, t1)
    return dict(keys[-1][1]), (keys[-1][0], 1)
BJ_TOP = .40
BJ_BOX = [Thing("box", (.30, .22, .16)).box((.70, .50, BJ_TOP), (0, -.69, BJ_TOP / 2), solid=True)]
F0, FB = -.18, -.66                                              # foot y on the floor (the toes 0.20 m from the box) and on the box
def _bj(hy, hz, P, arm, lh=0): return dict(hy=hy, hz=hz, P=P, arm=arm, lh=lh)
BJ = [(0, _bj(F0, .855, 3, 0)), (.10, _bj(F0, .855, 3, 0)), (.25, _bj(F0 + .12, .60, 40, -35)), (.36, _bj(F0 - .06, .92, 10, 45, 40)),
      (.48, _bj(FB + .06, BJ_TOP + .78, 26, 75)), (.58, _bj(FB + .08, BJ_TOP + .66, 30, 35)), (.70, _bj(FB, BJ_TOP + .855, 3, 0)),
      (.82, _bj(-.32, .84, 14, 6)), (.88, _bj(-.30, .83, 12, 6)), (1.0, _bj(F0, .855, 3, 0))]
def _step_down(u, y0, y1, z0):
    """A foot steps back from the box top to the floor: first back over the edge, then down."""
    a, c = smooth(clamp01(u / .55)), smooth(clamp01((u - .45) / .55))
    return mix(y0, y1, a), z0 * (1 - c) + .06 * math.sin(math.pi * clamp01(u / .6))
# the body leaves the floor in the jump ("float" does not fit)
@movement("box-jump", cycle=3.4, view=70, things=BJ_BOX, skip=("float",))
def box_jump(b, t):
    k, _ = keyed(t, BJ); trunk(b, (0, k["hy"], k["hz"]), k["P"])
    for i in SIDES: b.arm(i, flex=k["arm"], abduct=6, elbow=mix(10, 25, clamp01(k["arm"] / 90)), pronate=90)
    fl = clamp01((t - .36) / .12); lift = .28 * math.sin(math.pi * fl) if .36 < t < .48 else 0     # over the front edge of the box
    if t <= .36: L = R = (F0, 0)
    elif t <= .48: L = R = (mix(F0, FB, smooth(clamp01((fl - .3) / .7))), BJ_TOP * smooth(clamp01(fl / .6)) + lift)
    elif t <= .70: L = R = (FB, BJ_TOP)
    elif t <= .82: L = (FB, BJ_TOP); R = _step_down((t - .70) / .12, FB, F0, BJ_TOP)
    elif t <= .88: L = (FB, BJ_TOP); R = (F0, 0)
    else: L = _step_down((t - .88) / .12, FB, F0, BJ_TOP); R = (F0, 0)
    pf = lambda a, c: 35 * math.sin(math.pi * clamp01((t - a) / (c - a))) if a < t < c else 0      # the toes point down in the air
    b.foot("L", (.11, L[0], b.ANKLE_H + L[1]), toe_out=8, heel=k["lh"] + pf(.88, 1.0) + pf(.36, .48))
    b.foot("R", (-.11, R[0], b.ANKLE_H + R[1]), toe_out=8, heel=k["lh"] + pf(.70, .82) + pf(.36, .48))
    return {}

@movement("kettlebell-swing", cycle=1.4, view=75, things=kettlebell())
def kettlebell_swing(b, t, knee=24, shin=5, deep=58, rnd=0, back=0):
    # t = 0: the bell is back between the legs; t = 0.5: standing tall, the bell at chest height
    s = .5 - .5 * math.cos(2 * math.pi * t); H = legs_hip(.0, mix(shin, 5, s), mix(knee, 12, s), b)
    P = mix(deep, 2 - back, s); trunk(b, (0, H.y, H.z), P, flex=rnd * (1 - s) - .6 * back * s, upper=rnd * (1 - s), neck=mix(-20, 0, s)); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (SX[i] * .21, .02), toe_out=14)
    ph = rad(mix(-50, 82, s)); d = V(0, -math.sin(ph), -math.cos(ph)); g = shoulder_mid(b) + .59 * d
    for i in SIDES: b.hand(i, g + V(SX[i] * .045, 0, 0), palm=V(0, math.cos(ph), -math.sin(ph)), along=d, elbow=V(SX[i], .3, 0))
    m = (b.grip("L") + b.grip("R")) / 2; Z = -d; X = V(1, 0, 0); Y = Z.cross(X)
    return {"kb": mat4(Matrix((X, Y, Z)).transposed(), m)}

MB_WALL = [Thing("wall", (.30, .32, .36), .5).box((.06, 1.4, 2.2), (1.28, -.1, 1.1))]
@movement("medicine-ball-throw", cycle=2.8, view=-38, path="ball", things=MB_WALL + [Thing("ball", (.55, .25, .15)).ball((0, 0, 0), .11)])
def medicine_ball_throw(b, t, arms=False, flat=False):
    # the wall is on the left; s = 0: turned away with the ball at the right hip; s = 1: the ball leaves the hands toward the wall
    # t: load, throw (faster and faster), the ball flies to the wall and comes back, catch, turn back
    s = 0 if t < .25 else ((t - .25) / .22) ** 2 if t < .47 else 1 if t < .71 else 1 - smooth(clamp01((t - .71) / .27))
    b.s = s
    k = .15 if arms else 1                                        # arms = only the arms throw: the hips and the trunk do not turn
    trunk(b, (mix(-.03, .04, s), 0, .80), 4, yaw=k * mix(-30, 30, s), turn=k * mix(-30, 22, s), neck=-2)
    b.foot("L", (.25, 0), toe_out=mix(10, 25, s)); b.foot("R", (-.25, 0), toe_out=mix(10, 40, s), heel=0 if flat else mix(0, 40, seg(s, .3, 1)))
    ball = mix(V(-.21, -.22, 1.0), V(.43, -.28, 1.14), s) if not arms else mix(V(-.14, -.28, 1.0), V(.26, -.34, 1.12), s); c = ball
    for i, dz in (("L", .085), ("R", -.085)):
        b.hand(i, c + V(-.04, 0, dz), palm=V(.4, 0, -dz / .085).normalized(), along=V(0, -1, 0), elbow=V(SX[i] * .4, .3, -1), grip="open")
    if .47 < t < .71:
        u = 1 - abs(t - .59) / .12                                  # 0 in the hands, 1 at the wall
        ball = mix(c, V(1.14, c.y - .02, c.z + .06), u) + V(0, 0, .10 * u * (1 - u) * 4)
    return {"ball": ball}

# ---------- mistakes ----------
mistake("front-squat", 1, "The trunk leans forward", lean=22, view=85)
mistake("front-squat", 2, "The knees fall in", knees_in=35, view=0)
mistake("front-squat", 3, "The heels come up", heel=22, view=85)
mistake("goblet-squat", 1, "The knees fall in", knees_in=35, view=0)
mistake("goblet-squat", 2, "The heels come up", heel=22, view=85)
mistake("goblet-squat", 3, "The lower back becomes round", round=40, view=85)
mistake("leg-press", 0, "The hips and the lower back come off the pad", round=32, view=90)
mistake("leg-press", 2, "The knees fall in", knees_in=30, view=40)
mistake("hack-squat", 0, "The hips come off the pad", hips_back=-.10, round=16, view=90)
mistake("hack-squat", 1, "The knees fall in", knees_in=30, view=0)
mistake("hack-squat", 2, "The heels come up", heel=20, view=90)
mistake("smith-machine-squat", 1, "The knees fall in", knees_in=35, view=0)
mistake("smith-machine-squat", 2, "The lower back becomes round", round=40, view=90)
mistake("bulgarian-split-squat", 0, "The front foot is too close", fn=lambda b, s: bulgarian_split_squat(b, s, fy=-.25, shin=30, heel=22), view=90)
mistake("bulgarian-split-squat", 1, "The front knee falls in", fn=lambda b, s: bulgarian_split_squat(b, s, kin=32), view=0)
mistake("walking-lunge", 1, "The front knee falls in", fn=lambda b, s: walking_lunge(b, s, kin=32), view=0)
mistake("walking-lunge", 2, "The trunk leans far forward", lean=28, view=85)
mistake("step-up", 1, "The top knee falls in", fn=lambda b, s: step_up(b, s, kin=30), view=0)
mistake("step-up", 2, "The box is too high", round=(30, 8), view=85)
mistake("leg-extension", 2, "The legs kick the weight up", seconds=(.35, .05, 1.5, .6))
mistake("leg-extension", 3, "The weight drops fast", seconds=(1.5, .3, .35, .8))
mistake("lying-leg-curl", 1, "The legs kick the weight up", seconds=(.35, .05, 1.9, .6))
mistake("lying-leg-curl", 2, "The weight drops fast", seconds=(1.4, .4, .35, .8))
mistake("seated-leg-curl", 2, "The weight drops fast", seconds=(1.4, .4, .35, .8))
mistake("deadlift", 0, "The lower back becomes round", round=(34, 0), lean=(-14, 0), view=90)
mistake("deadlift", 3, "The lower back arches back", round=(0, -18), lean=(0, 6), view=90)
mistake("romanian-deadlift", 0, "The knees bend a lot", fn=lambda b, s: romanian_deadlift(b, s, knee=80, shin=22, deep=48), view=90)
mistake("romanian-deadlift", 1, "The lower back becomes round", fn=lambda b, s: romanian_deadlift(b, s, rnd=18, reach=.585), view=90)
mistake("romanian-deadlift", 3, "The lower back arches back", round=(-24, 0), lean=(-10, 0), view=90)
mistake("hip-thrust", 0, "The lower back arches", fn=lambda b, s: hip_thrust(b, s, arch=20), view=90)
mistake("hip-thrust", 2, "The knees fall in", knees_in=28, view=0)
mistake("hip-thrust", 3, "The head goes back", neck=-35, view=90)
mistake("glute-bridge", 0, "The lower back arches", round=-15, lean=30, view=90)
mistake("glute-bridge", 1, "The knees fall in or out", knees_in=28, view=0)
mistake("seated-leg-curl", 3, "The movement is short", range=.45)
mistake("nordic-hamstring-curl", 0, "The hips bend", fn=lambda b, s: nordic(b, s, bend=20), view=90)
mistake("cable-pull-through", 0, "The knees bend a lot", fn=lambda b, s: cable_pull_through(b, s, knee=85, shin=25, deep=45), view=85)
mistake("cable-pull-through", 2, "The lower back becomes round", round=38, view=85)
mistake("cable-pull-through", 3, "The lower back arches", round=(-24, 0), lean=(-10, 0), view=85)
mistake("hip-abduction-machine", 0, "The trunk moves", round=22, view=90)
mistake("hip-abduction-machine", 2, "The movement is short", range=.4)
mistake("hip-adduction-machine", 2, "The trunk moves", round=22, view=90)
mistake("standing-calf-raise", 1, "The knees bend", fn=lambda b, s: standing_calf_raise(b, s, drop=.07), view=90)
mistake("standing-calf-raise", 2, "The movement is short", range=.45)
mistake("seated-calf-raise", 1, "The movement is short", range=.45)
mistake("tibialis-raise", 1, "The hips move off the wall", hips_back=-.08, view=90)
mistake("tibialis-raise", 2, "The movement is short", range=.4)
mistake("back-extension", 0, "The body goes up past a straight line", round=(0, -32), view=90)
mistake("plank", 0, "The hips drop", fn=lambda b, t: plank(b, t, dp=-13, legs=-27), view=90)
mistake("plank", 1, "The hips go up high", fn=lambda b, t: plank(b, t, dp=26, legs=36, nk=-22), view=90)
mistake("plank", 3, "The head drops", fn=lambda b, t: plank(b, t, nk=40), view=90)
mistake("side-plank", 0, "The hips drop", fn=lambda b, t: side_plank(b, t, sd=-28), view=10)
mistake("copenhagen-plank", 0, "The hips drop", fn=lambda b, t: copenhagen_plank(b, t, sag=24), view=10)
mistake("copenhagen-plank", 1, "The hips go back", fn=lambda b, t: copenhagen_plank(b, t, back=48), view=60)
mistake("bird-dog", 0, "The lower back arches", round=-14, lean=10, view=90)
mistake("bird-dog", 1, "The hips turn open", roll=-14, view=180)
mistake("bird-dog", 3, "The head lifts", neck=-45, view=90)
mistake("pallof-press", 0, "The trunk turns toward the machine", turn=25, view=0)
mistake("pallof-press", 3, "The shoulders go up", shrug=10, view=0)
mistake("hanging-leg-raise", 0, "The body swings", lean=-22, view=90)
mistake("cable-crunch", 0, "The hips go back to the heels", fn=lambda b, s: cable_crunch(b, s, sit=50), view=80)
mistake("cable-crunch", 2, "The back stays flat", round=-30, view=80)
mistake("ab-wheel", 0, "The lower back arches", round=-30, view=90)
mistake("farmers-carry", 0, "The trunk leans to one side", side=(12, 12), view=180)
mistake("farmers-carry", 1, "The shoulders round forward", shoulders_forward=(18, 18), round=(14, 14), view=85)
def _bj_knees(b, t):
    k = 32 * math.sin(math.pi * clamp01((t - .46) / .22)) if .46 < t < .68 else 0     # only on the landing
    b.tw = {"knees_in": (k, k)}; return box_jump(b, t)
mistake("box-jump", 1, "The knees fall in on the landing", fn=_bj_knees, view=0)
mistake("kettlebell-swing", 0, "The movement becomes a squat", fn=lambda b, t: kettlebell_swing(b, t, knee=88, shin=26, deep=34), view=85)
mistake("kettlebell-swing", 2, "The lower back becomes round", fn=lambda b, t: kettlebell_swing(b, t, rnd=40), view=85)
mistake("kettlebell-swing", 3, "The body leans back at the top", fn=lambda b, t: kettlebell_swing(b, t, back=18), view=85)
mistake("medicine-ball-throw", 0, "Only the arms throw", fn=lambda b, t: medicine_ball_throw(b, t, arms=True))
mistake("medicine-ball-throw", 1, "The back foot stays flat", fn=lambda b, t: medicine_ball_throw(b, t, flat=True), view=215)
mistake("medicine-ball-throw", 2, "The lower back becomes round", round=30, view=270)

if __name__ == "__main__": main()
