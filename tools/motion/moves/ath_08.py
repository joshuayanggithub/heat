"""Athlete movements 08: curl to press on one leg, landmine press with a turn, cable chop high to low."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

def unit(v): return V(v).normalized()
def clamp01(x): return max(0., min(1., x))
def seg(s, a, b): return smooth(clamp01((s - a) / (b - a)))
def mat4(rot3, at):
    m = rot3.to_4x4(); m.translation = V(at); return m
def frame_x(x, up=UP):
    """A 3x3 matrix with its X along x."""
    X = unit(x); Y = unit(up.cross(X)); Z = X.cross(Y); return Matrix((X, Y, Z)).transposed()
def trunk(b, at, pitch, flex=0, neck=0, roll=0, yaw=0, turn=0):
    b.hips(at, pitch=pitch, roll=roll, yaw=yaw); b.spine(flex, turn=turn); b.neck(neck)

# ---------- curl to press on one leg (left leg stands) ----------
@movement("one-leg-curl-to-press", seconds=(2.6, .3, 2.4, .6), view=30, balance=True, things=dumbbell("dbL") + dumbbell("dbR"))
def one_leg_curl_to_press(b, s, touch=False):
    # s 0 -> 0.5: curl to the shoulders (palms to each other); s 0.5 -> 1: press overhead
    trunk(b, (.07, .0, .852), 2, neck=-2); b.shoulders(back=4)
    b.foot("L", (.10, .02), toe_out=6)
    if touch: b.foot("R", (-.13, .08), toe_out=8, heel=25)
    else: b.leg("R", flex=8, abduct=2, knee=55, ankle=-15)
    u, v = seg(s, 0, .5), seg(s, .5, 1); r = {}
    for i in SIDES:
        b.arm(i, flex=mix(3, 14, u), abduct=6, elbow=mix(6, 134, u), pronate=90, grip="closed")
        if v > 0:
            m = b.hand_matrix(i); G = m.translation.copy(); n1, a1 = V(m.col[1][:3]), -V(m.col[2][:3])
            hint0 = b.elbow(i) - (b.shoulder(i) + b.rig.head("wrist." + i)) / 2
            b._clavicle(i, 0); S = b.shoulder(i); top = S + out(i) * .05 + FWD * .02 + UP * .575
            b.hand(i, mix(G, top, v), palm=unit(mix(n1, across(i), v)), along=unit(mix(a1, UP, v)),
                   elbow=unit(mix(unit(hint0), V(SX[i] * .8, -.4, -.3), v)))
        r["db" + i] = b.hand_matrix(i)
    return r

mistake("one-leg-curl-to-press", 0, "The lower back arches at the top", round=(0, -20), lean=(0, -6), view=90)
mistake("one-leg-curl-to-press", 1, "The hip drops on the side of the free leg", roll=(-11, -11), hips_up=(-.012, -.012), view=180)
mistake("one-leg-curl-to-press", 2, "The free foot touches the floor", fn=lambda b, s: one_leg_curl_to_press(b, s, touch=True), view=60)

# ---------- landmine press with a turn ----------
LM_P = V(-.05, -2.30, .05)                                     # the hinge on the floor in front
LM_S, LM_E = V(-.19, -.14, .97), V(.30, -.55, 1.48)            # the bar end: at the right hip, above the left shoulder
LM_L = (LM_S - LM_P).length
LM_THINGS = [Thing("lmbase", FRAME).box((.22, .22, .06), (LM_P.x, LM_P.y, .03)),
             Thing("lm", STEEL).rod((0, 0, 0), (LM_L - .25, 0, 0), .014).rod((LM_L - .25, 0, 0), (LM_L + .06, 0, 0), .025),
             Thing("lm:Plate", BLACK, .35).rod((LM_L - .30, 0, 0), (LM_L - .25, 0, 0), .225, sides=40)]
@movement("landmine-rotational-press", seconds=(1.6, .3, 1.6, .6), view=20, things=LM_THINGS, path="wristL")
def landmine_rotational_press(b, s, k=1.0, flat=False):
    # s = 0: turned to the right, the bar end at the right hip; s = 1: turned to the left, the bar end above the left shoulder
    trunk(b, (mix(-.04, .05, s), mix(.02, -.05, s), mix(.80, .83 - (.025 if flat else 0), s)), mix(8, 14, s), yaw=k * mix(-32, 16, s), turn=k * mix(-22, 10, s), neck=-4)
    b.shoulders(back=2)
    b.foot("L", (.30, .03), toe_out=mix(-12, 18, s), heel=mix(18, 0, s) if not flat else 0)
    b.foot("R", (-.30, .03), toe_out=mix(25, -15, s), heel=mix(0, 42, s) if not flat else 0)
    t = mix(LM_S, LM_E, smooth(s)) + V(0, -.10 * math.sin(math.pi * s), 0)
    end = LM_P + LM_L * unit(t - LM_P); d = unit(end - LM_P); R = frame_x(d); Y, Z = R.col[1], R.col[2]
    c = end - d * .02
    for i in SIDES:
        g = c - SX[i] * .045 * V(Y)                                # Y points to the right side: the left hand is on the left of the bar
        f = unit(V(Z)); palm = unit(f.cross(-d * SX[i]))
        b.hand(i, g, palm=SX[i] * V(Y), along=f, elbow=V(SX[i] * .6, .5, -1))
    return {"lm": mat4(R, LM_P), "lm:Plate": mat4(R, LM_P)}

mistake("landmine-rotational-press", 0, "Only the arms move", fn=lambda b, s: landmine_rotational_press(b, s, k=.3), view=0)
mistake("landmine-rotational-press", 1, "The back heel stays flat", fn=lambda b, s: landmine_rotational_press(b, s, flat=True), view=200)
mistake("landmine-rotational-press", 2, "The lower back arches at the top", round=(0, -22), view=90)

# ---------- cable chop, high to low ----------
CH_P = V(1.05, -.10, 2.05)
def handle(name="handle"): return [Thing(name, BLACK).rod((-.06, 0, 0), (.06, 0, 0), .016)]
@movement("cable-lateral-chop", seconds=(1.4, .3, 1.8, .6), view=10, balance=True,
          things=handle() + line("cable") + pulley_post(x=CH_P.x, y=CH_P.y, pulley_z=CH_P.z, side=True))
def cable_lateral_chop(b, s, k=1.0):
    # the machine is on the left; the handle goes from high on the left down across the body to the right hip
    trunk(b, (0, .04, .835), 10, yaw=k * mix(18, -18, s), turn=k * mix(22, -24, s), neck=-5); b.shoulders(back=2)
    for i in SIDES: b.foot(i, (SX[i] * .22, .03), toe_out=10, heel=(mix(0, 14, s) if i == "L" and k == 1 else 0))
    h = mix(V(.38 - .10 * (1 - k), -.30, 1.60 - .06 * (1 - k)), V(-.24 + .12 * (1 - k), -.30, .96), smooth(s)) + V(0, -.12 * math.sin(math.pi * s), 0)
    kd = unit(CH_P - h); a = unit(kd.cross(FWD)); sm = (b.shoulder("L") + b.shoulder("R")) / 2
    f = h - sm; f = unit(f - f.dot(a) * a)
    for i in SIDES:
        p = f.cross(a) * SX[i]
        b.hand(i, h + a * SX[i] * .045, palm=p, along=f, elbow=V(SX[i] * .6, .3, -1))
    return {"handle": mat4(frame_x(a, FWD), h), "cable": (h, CH_P)}

mistake("cable-lateral-chop", 0, "Only the arms move", fn=lambda b, s: cable_lateral_chop(b, s, k=.3), view=0)
mistake("cable-lateral-chop", 1, "The back becomes round at the bottom", round=34, view=-80)

if __name__ == "__main__": main()
