"""Athletes 09: medicine-ball-slam, medicine-ball-overhead-jump, jump-rope. Text: ExerciseGuideAthletes09.swift."""
import os, sys; sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")]
import lower as L
from movekit import *
import movekit; movekit.REGISTRY.clear()                         # only the movements of this file
from lower import clamp01

def keys(t, table):
    """table: [(t0, (a, b, ...)), ...]; first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])

BALL_R = .11
def ball_thing(): return [Thing("ball", (.55, .25, .15)).ball((0, 0, 0), BALL_R)]
def ball_at(b, r, th):
    """Ball centre from the middle of the shoulders: distance r, angle th from straight up toward the front (world)."""
    return L.shoulder_mid(b) + r * V(0, -math.sin(rad(th)), math.cos(rad(th)))
def ball_hands(b, ball, elbow_z=-.5):
    """Both open hands on the sides of the ball."""
    for i in SIDES:
        p = ball + V(SX[i] * (BALL_R + .012), 0, 0); d = p - b.shoulder(i); a = V(0, d.y, d.z).normalized()
        b.hand(i, p, palm=V(-SX[i], 0, 0), along=a, elbow=V(SX[i] * .8, .15, elbow_z), grip="open")

# ---------------------------------------------------------------- medicine-ball-slam
# t = 0: standing, the ball at the chest; 0.30: the ball overhead; 0.44: the ball leaves the hands low in front;
# 0.50: the ball hits the floor just in front of the feet (picture 2); 0.60: catch on the bounce; then stand up.
def _slam_keys(b, arms, land_y):
    H = L.legs_hip(.02, 16, 50, b) if not arms else V(0, -.004, .855)
    P = 42 if not arms else 6; th = 158 if not arms else 150
    return [(0, (-.004, .855, 3, 0, .32, 120)), (.04, (-.004, .855, 3, 0, .32, 120)), (.25, (-.004, .868, -2, 14, .575, 6)),
            (.44, (H.y, H.z, P, 0, .575, th)), (.60, (H.y, H.z, P, 0, .575, th)), (.88, (-.004, .855, 3, 0, .32, 120)), (1, (-.004, .855, 3, 0, .32, 120))]
@movement("medicine-ball-slam", cycle=3.0, view=70, path="ball", things=ball_thing())
def medicine_ball_slam(b, t, arms=False, land_y=-.42):
    hy, hz, P, heel, r, th = keys(t, _slam_keys(b, arms, land_y))
    b.s = clamp01((P - 3) / 39)
    L.trunk(b, (0, hy, hz), P, neck=-.45 * P); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (SX[i] * .17, .02), toe_out=10, heel=heel)
    hold = ball_at(b, r, th); ball_hands(b, hold, elbow_z=-.5 + .6 * clamp01((110 - th) / 100))
    ball = hold
    if .44 < t < .60:                                                # free flight: down to the floor, then up into the hands
        rel = V(0, hold.y, hold.z); floor = V(0, land_y, BALL_R)
        ball = mix(rel, floor, ((t - .44) / .06) ** 1.6) if t < .50 else mix(floor, rel, 1 - (1 - (t - .50) / .10) ** 2)
    return {"ball": ball}

mistake("medicine-ball-slam", 0, "The lower back becomes round", round=40, view=90)
mistake("medicine-ball-slam", 1, "Only the arms throw", fn=lambda b, t: medicine_ball_slam(b, t, arms=True), view=90)
mistake("medicine-ball-slam", 2, "The ball lands far in front", fn=lambda b, t: medicine_ball_slam(b, t, land_y=-1.05), view=90)

# ---------------------------------------------------------------- medicine-ball-overhead-jump
# t = 0: standing, the ball overhead; dip with the ball to the waist; jump and reach the ball high (apex at 0.5, picture 2);
# land softly on the balls of the feet, bend the knees, stand tall, short pause.
def _oj_keys(b, stiff, low):
    D = L.legs_hip(.03, 22, 68, b); Lnd = L.legs_hip(.03, 18, 52, b) if not stiff else L.legs_hip(.03, 3, 8, b)
    up_r, up_th = (.575, 5) if not low else (.30, 110)
    #           hy      hz              P   heel  foot-up  r     th
    return [(0, (-.004, .855,            3,  0,   0,      .575, 5)), (.10, (-.004, .855, 3, 0, 0, .575, 5)),
            (.30, (D.y,  D.z,           34,  0,   0,      .56, 158)),
            (.43, (-.02, .90,            3, 30,   0,      up_r, mix(up_th, 158, .25))), (.50, (-.02, 1.12, 2, 34, .22, up_r, up_th)),
            (.57, (-.02, .90,            3, 28,   0,      up_r, up_th)), (.68, (Lnd.y, Lnd.z, 26 if not stiff else 4, 6, 0, up_r, up_th)),
            (.75, (Lnd.y, Lnd.z, 26 if not stiff else 4, 0, 0, up_r, up_th)), (.90, (-.004, .855, 3, 0, 0, .575, 5)), (1, (-.004, .855, 3, 0, 0, .575, 5))]
# the body leaves the floor in the jump ("float" does not fit)
@movement("medicine-ball-overhead-jump", cycle=3.6, view=70, skip=("float",), path="ball", things=ball_thing())
def medicine_ball_overhead_jump(b, t, stiff=False, low=False):
    hy, hz, P, heel, up, r, th = keys(t, _oj_keys(b, stiff, low))
    b.s = clamp01((P - 3) / 30)
    L.trunk(b, (0, hy, hz), P, neck=-.45 * P); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (SX[i] * .12, .03, b.ANKLE_H + up), toe_out=8, heel=heel)
    ball = ball_at(b, r, th); ball_hands(b, ball, elbow_z=-.5 + .6 * clamp01((110 - th) / 100))
    return {"ball": ball}

mistake("medicine-ball-overhead-jump", 0, "The knees fall in", knees_in=30, view=0)
mistake("medicine-ball-overhead-jump", 1, "The landing is stiff", fn=lambda b, t: medicine_ball_overhead_jump(b, t, stiff=True), view=90)
mistake("medicine-ball-overhead-jump", 2, "The ball stays low", fn=lambda b, t: medicine_ball_overhead_jump(b, t, low=True), view=90)

# ---------------------------------------------------------------- jump-rope
# One jump in each cycle. The rope turns forward around the axis between the hands: over the head (t = 0),
# down in front, under the feet at the top of the jump (t = 0.5, picture 2), up behind the back.
N_ROPE = 18
def rope_things():
    out = [Thing("handle" + i, BLACK).rod((-.075, 0, 0), (.075, 0, 0), .016) for i in SIDES]
    for k in range(N_ROPE): out += line("rope%d" % k, r=.005, color=(.85, .30, .20))
    return out
@movement("jump-rope", cycle=.5, view=70, skip=("float",), path=False, things=rope_things())
def jump_rope(b, t, hop=.075, circle=.03, flat=False):
    # the body leaves the floor in each jump ("float" does not fit)
    air = clamp01((t - .25) / .5); h = hop * math.sin(math.pi * air) if .25 < t < .75 else 0
    g = 1 - math.sin(math.pi * clamp01((t - .75) / .5)) if t > .75 else (1 - math.sin(math.pi * clamp01((.25 - t) / .5)) if t < .25 else 1)
    dip = 1 - g                                                    # 1 at t = 0: the middle of the floor contact
    knee = .85 if hop > .1 else 1                                 # in a high jump the knees bend and the feet come up less than the hips
    hz = .868 - .03 * dip + h - (.02 if flat else 0)
    b.hips((0, .005, hz), pitch=4); b.spine(0); b.neck(-2); b.shoulders(back=4)
    for i in SIDES:
        b.foot(i, (SX[i] * .10, .02, b.ANKLE_H + h * knee), toe_out=6, heel=(0 if flat else 14) + 18 * clamp01(h / hop))
    ph = 2 * math.pi * (t - .5); d = V(0, math.sin(ph), -math.cos(ph))      # d: from the hands to the rope (0 = down)
    r = {}; ends = {}
    for i in SIDES:
        H = V(SX[i] * .30, -.08, 1.0 + .4 * (circle - .03) + (.85 if hop > .1 else .5) * (hz - .868)) + circle * d    # the hands move half as much as the body; the wrists make small circles
        b.hand(i, H, palm=V(-SX[i], -.3, 0), along=V(SX[i] * .25, -1, 0), elbow=V(SX[i] * .3, .4, -1))
        m = b.hand_matrix(i); r["handle" + i] = m
        e0, e1 = m @ V(-.075, 0, 0), m @ V(.075, 0, 0); ends[i] = e0 if e0.z < e1.z else e1
    A, B = ends["R"], ends["L"]; R = .95 - circle
    pts = []
    for k in range(N_ROPE + 1):
        a = math.pi * k / N_ROPE; base = mix(A, B, .5 - .5 * math.cos(a))
        pts.append(base + R * math.sin(a) ** .35 * d)
    for k in range(N_ROPE): r["rope%d" % k] = (pts[k], pts[k + 1])
    return r

mistake("jump-rope", 0, "The jumps are too high", fn=lambda b, t: jump_rope(b, t, hop=.22), view=90)
mistake("jump-rope", 1, "The arms make big circles", fn=lambda b, t: jump_rope(b, t, circle=.11), view=0)
mistake("jump-rope", 2, "The heels hit the floor", fn=lambda b, t: jump_rope(b, t, flat=True), view=90)

if __name__ == "__main__": main()
