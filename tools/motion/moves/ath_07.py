"""Athlete exercises 07: inverted row, strap row with the heels on a ball, push-up to row on dumbbells.
The hands stay fixed on the bar or the handles; the straight body turns around the heels."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

PULL = (1.3, .4, 1.8, .6)
def M4(R, t=(0, 0, 0)): m = R.to_4x4(); m.translation = V(t); return m
def unit(v): return V(v).normalized()
def shoulder_at(b, i, extra=0): b._clavicle(i, extra); return b.shoulder(i)

# ---------- the body on its back, straight from the heels, hands on a fixed grip above the chest ----------
def body_on_heels(b, th, heel, sag=0):
    """th: degrees of the body line above the floor (head to +Y). heel = (y, z) of the heel contact. sag: the hips go down (degrees)."""
    h = V(0, 0, .5); pitch = -(90 - th) + .5 * sag
    for _ in range(3):
        b.hips(h, pitch=pitch)
        for i in SIDES: b.leg(i, flex=sag, abduct=2, knee=4, ankle=-8)
        c = b.ankle("L") + b.rig.delta("foot.L") @ V(0, .045, -.066); h = h + V(0, heel[0] - c.y, heel[1] - c.z)
    b.neck(-4)

def solve(b, heel, G, dist, sag, lo=-25, hi=60, up=0, back=0):
    """The body angle at which the shoulder is `dist` from the grip point G (the distance gets smaller when the body goes up)."""
    def d(m): b.start(); body_on_heels(b, m, heel, sag); b.shoulders(up=up, back=back); return (G - V(0, 0, .085) - shoulder_at(b, "L", 9)).length      # to the wrist: the grip is 0.085 above it
    a, c = lo, hi                                       # first the angle of the smallest distance; the search stays below it
    for _ in range(16):
        m1, m2 = a + (c - a) / 3, c - (c - a) / 3; a, c = (a, m2) if d(m1) < d(m2) else (m1, c)
    hi = (a + c) / 2
    for _ in range(18):
        m = (lo + hi) / 2; lo, hi = (m, hi) if d(m) > dist else (lo, m)
    return (lo + hi) / 2

_cache = {}
def grip_y(b, key, heel, gz, gx, reach=.535, off=.22):
    """y of the grip: `off` toward the feet from the shoulder at the start, so that the chest (not the face) comes to it (computed one time, without mistake sizes)."""
    if key not in _cache:
        tw, b.tw = b.tw, {}; lo, hi = -25, 60
        for _ in range(18):
            m = (lo + hi) / 2; b.start(); body_on_heels(b, m, heel); S = shoulder_at(b, "L", 9)
            lo, hi = (m, hi) if S.z < gz - .085 - reach else (lo, m)
        _cache[key] = S.y - off; b.tw = tw; b.start()
    return _cache[key]

def row(b, s, heel, gz, gx, key, palm, elbow_x, off=.22):
    G0 = V(gx, grip_y(b, key, heel, gz, gx, off=off), gz); sag = b.t("sag"); back = mix(-2, 14, s); up = mix(4, -4, s)
    th = solve(b, heel, G0, mix(.535, .20 + b.t("far"), s), sag, up=up, back=back)
    b.start(); body_on_heels(b, th, heel, sag); b.shoulders(up=up, back=back)
    for i in SIDES:
        b.hand(i, V(SX[i] * gx, G0.y, gz), palm=palm(i), along=UP, elbow=V(SX[i] * elbow_x, .15, -1))
    return G0

# ---------- inverted row ----------
IR_HEEL, IR_Z, IR_X = (-1.05, 0.0), .98, .27
def rack():
    return [Thing("rack", FRAME).box((.06, .06, 1.30), (.60, .0, .65)).box((.06, .06, 1.30), (-.60, .0, .65))
            .box((.06, .50, .04), (.60, .0, .02)).box((.06, .50, .04), (-.60, .0, .02))]

@movement("inverted-row", seconds=PULL, view=70, things=barbell() + rack(), path="wristL")
def inverted_row(b, s):
    G = row(b, s, IR_HEEL, IR_Z, IR_X, "ir", lambda i: FWD, .55, off=.30)
    return {"bar": V(0, G.y, IR_Z), "rack": M4(Matrix.Identity(3), (0, G.y, 0))}

mistake("inverted-row", 0, "The hips sag toward the floor", sag=(26, 26), view=90)                      # sag: a size of this file (degrees)
mistake("inverted-row", 1, "The chest stops far below the bar", far=(0, .17), view=90)                  # far: a size of this file (metres)
mistake("inverted-row", 2, "The shoulders go up to the ears", shrug=(24, 24), view=120)

# ---------- strap row, heels on a ball ----------
BALL_Y, BALL_R, SR_Z, SR_X, ANCHOR_Z = -1.0, .33, 1.45, .20, 2.60
@movement("suspended-row-on-ball", seconds=PULL, view=70, path="wristL", skip=("float",),     # the heels are on the ball, the body is off the floor
          things=[Thing("ball", (.20, .45, .75)).ball((0, BALL_Y, BALL_R), BALL_R, n=24)] + line("strapL", .012, BLACK) + line("strapR", .012, BLACK)
          + short_bar("hL", .06) + short_bar("hR", .06) + [Thing("anchor", FRAME).box((.30, .08, .06), (0, 0, ANCHOR_Z + .03))])
def suspended_row(b, s):
    G = row(b, s, (BALL_Y + .03, 2 * BALL_R - .002), SR_Z, SR_X, "sr", lambda i: across(i), .25)
    r = {"anchor": M4(Matrix.Identity(3), (0, G.y, 0))}
    for i in SIDES:
        H = V(SX[i] * SR_X, G.y, SR_Z); r["h" + i] = M4(rot_z(rad(90)), H); r["strap" + i] = (H + V(0, 0, .04), V(SX[i] * .06, G.y, ANCHOR_Z))
    return r

mistake("suspended-row-on-ball", 0, "The hips sag toward the floor", sag=(26, 26), view=90)
mistake("suspended-row-on-ball", 1, "The elbows go out to the sides", elbows_out=2.5, view=180)
mistake("suspended-row-on-ball", 2, "The chest stops far from the hands", far=(0, .17), view=90)

# ---------- push-up to row on two dumbbells ----------
def plank(b, pitch, toe_y, pike=0, lean=0, roll=0):
    """Straight body on the toes, feet wide: the hips go where the toes touch the floor at y = toe_y."""
    h = V(0, 0, 1)
    for _ in range(3):
        b.hips(h, pitch=pitch + lean, roll=roll)
        for i in SIDES: b.leg(i, flex=pike, abduct=8, knee=3, ankle=0)
        t = min((b.ankle(i) + b.rig.delta("foot." + i) @ V(0, -.15, -.065) for i in SIDES), key=lambda p: p.z)   # the lower toe (a roll lifts one side)
        h = h + V(0, toe_y - t.y, .012 - t.z)

PR = (66, 80, .90)                                   # pitch at the top, at the bottom; toes y
DB_Z = .058                                          # handle height of a dumbbell on the floor
def push_up_row(b, t, pike=0, lean=0, turn=0):
    # t: .00-.15 down, .18-.30 up, .34-.46 left row up (top at t = .5, the picture), .54-.68 down, then rest
    if t < .15: p = smooth(t / .15)
    elif t < .18: p = 1
    elif t < .30: p = 1 - smooth((t - .18) / .12)
    else: p = 0
    if .34 <= t < .46: r = smooth((t - .34) / .12)
    elif .46 <= t < .54: r = 1
    elif .54 <= t < .68: r = 1 - smooth((t - .54) / .14)
    else: r = 0
    b.start(); plank(b, PR[0], PR[2]); H = {i: V(SX[i] * .24, shoulder_at(b, i).y - .02, DB_Z) for i in SIDES}   # fixed places, from the start pose
    b.start(); plank(b, mix(PR[0], PR[1], p), PR[2], pike, lean, roll=turn * r); b.spine(0); b.neck(-8); b.shoulders(back=mix(-6, 6, p))
    b.hand("R", H["R"], palm=across("R"), along=DOWN, elbow=V(-.5, 1, .4))
    c = b.chest().to_3x3(); R = b.chest(V(.21, -.03, 1.04)); A = H["L"] + (R - H["L"]) * r + V(0, 0, .06 * math.sin(math.pi * r))
    b.hand("L", A if r > 0 else H["L"], palm=across("L"), along=DOWN, elbow=mix(V(.5, 1, .4), c @ V(.15, 1, -.4), r))
    return {"dbL": b.hand_matrix("L"), "dbR": b.hand_matrix("R")}

@movement("push-up-to-row", cycle=4.2, view=60, things=dumbbell("dbL") + dumbbell("dbR"), path="wristL")
def push_up_to_row(b, t): return push_up_row(b, t)

# cycle movement: mistake sizes would grow with t and break the loop, so each mistake is a full pose (fn=)
mistake("push-up-to-row", 0, "The hips sag toward the floor", fn=lambda b, t: push_up_row(b, t, pike=-14, lean=-5), view=90)
mistake("push-up-to-row", 1, "The trunk turns open during the row", fn=lambda b, t: push_up_row(b, t, turn=-18), view=160)
mistake("push-up-to-row", 2, "The hips go up high", fn=lambda b, t: push_up_row(b, t, pike=40, lean=28), view=90)

if __name__ == "__main__": main()
