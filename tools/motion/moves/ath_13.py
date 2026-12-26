"""Athlete movements 13: donkey-kick, fire-hydrant (from bird-dog), vertical-climber (cycle, from high-knees)."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *
import rigkit

QH = V(0, .20, .475); QP = 83                                   # hands-and-knees base of bird-dog

def shoulder_mid(b): return (b.shoulder("L") + b.shoulder("R")) / 2

def quad_base(b, twist=0, arch=0, neck=-8):
    """Hands and knees (bird-dog base). twist: turn of the pelvis about the long axis of the trunk (+ = left hip up); the chest
    turns back so that the hands stay on their places. arch: the pelvis tips forward and the lower back arches; the chest stays."""
    def put(at, sg=1):
        rigkit.place_root(b.rig, rot_y(rad(-twist)) @ rot_x(rad(QP + arch)), V(at))
        b.spine(-arch, upper=0, turn=sg * twist); b.neck(neck)
        b.leg("R", flex=82, abduct=1, knee=90, ankle=-45)
    tw, ar = twist, arch; twist = arch = 0; put(QH); ref = shoulder_mid(b); kz = b.knee("R").z; C0 = b.chest().to_quaternion()
    if not (tw or ar): return QH
    twist, arch = tw, ar; best = None
    for sg in (1, -1):
        put(QH, sg); d = C0.rotation_difference(b.chest().to_quaternion()).angle
        if best is None or d < best[0]: best = (d, sg)
    sg = best[1]; put(QH, sg); d = ref - shoulder_mid(b)
    at = QH + V(d.x, d.y * .5, (d.z + (kz - b.knee("R").z)) * .5); put(at, sg); return at

def quad_hands_fixed(b, at):
    for i in SIDES: b.hand(i, at[i], palm=DOWN, along=FWD, elbow=V(SX[i] * .6, .5, .2), grip="flat")

def hands_spot(b):
    """Floor places of the hands in the correct base (computed one time)."""
    b.start(); b.hips(QH, pitch=QP); b.spine(0); b.neck(-8)
    return {i: V(b.shoulder(i).x, b.shoulder(i).y - .07, .018) for i in SIDES}

# ---------- donkey kick: left knee stays at 90 degrees, the sole goes up to the ceiling
@movement("donkey-kick", seconds=(1.4, .6, 1.6, .5), view=80, things=mat(), path="footL")
def donkey_kick(b, s, over=0, twist=0, kick=0):
    H = hands_spot(b); b.start()
    quad_base(b, twist=twist * s, arch=32 * over * s)
    quad_hands_fixed(b, H)
    b.leg("L", flex=mix(82, -5, s), abduct=1 + 4 * twist * s, knee=mix(90, 90 - 78 * kick, s), ankle=mix(-45, mix(0, -30, kick), s))
    return {}

mistake("donkey-kick", 0, "The lower back arches as the foot goes up", fn=lambda b, s: donkey_kick(b, s, over=1), view=85)
mistake("donkey-kick", 1, "The hips turn to the side", fn=lambda b, s: donkey_kick(b, s, twist=14), view=170)
mistake("donkey-kick", 2, "The knee opens and the leg kicks back straight", fn=lambda b, s: donkey_kick(b, s, kick=1), view=85)

# ---------- fire hydrant: the bent left knee opens to the side to hip height
@movement("fire-hydrant", seconds=(1.4, .6, 1.6, .5), view=160, things=mat(), path="kneeL")
def fire_hydrant(b, s, twist=0, sag=0, swing=0):
    H = hands_spot(b); b.start()
    quad_base(b, twist=twist * s, arch=20 * sag * s)
    quad_hands_fixed(b, H)
    b.leg("L", flex=mix(82, 80, s), abduct=mix(1, 68, s), knee=90 - 70 * swing * s ** 3, ankle=-45)
    return {}

mistake("fire-hydrant", 0, "The hips turn open with the leg", fn=lambda b, s: fire_hydrant(b, s, twist=26), view=175)
mistake("fire-hydrant", 1, "The lower back sags", fn=lambda b, s: fire_hydrant(b, s, sag=1), view=90)
mistake("fire-hydrant", 2, "The knee opens and the foot swings out", fn=lambda b, s: fire_hydrant(b, s, swing=1), view=175)

# ---------- vertical climber: a tall column with two pedals and two handles; opposite arm and leg go up together
VC_Y = -.50; PED_MID, PED_A = .30, .17; HND_MID, HND_A = 1.60, .19; PED_Y = -.14; HND_X, HND_Y = .19, -.38
def vc_things():
    col = Thing("column", FRAME).box((.12, .10, 2.25), (0, VC_Y, 1.125)).box((.70, .55, .04), (0, VC_Y + .10, .02))
    out = [col]
    for i in SIDES:
        x = SX[i]
        p = Thing("ped" + i, BLACK).box((.11, .26, .03), (0, 0, -.015), solid=True).rod((0, -.13, -.02), (-x * .07, VC_Y - PED_Y + .05, -.02), .018)
        h = Thing("hnd" + i, BLACK).rod((0, 0, -.07), (0, 0, .07), .016).rod((0, 0, -.07), (-x * (HND_X - .05), VC_Y - HND_Y + .05, -.07), .016)
        out += [p, h]
    return out

def climber(b, t, amp=1.0, back=0, rnd=0):
    c = math.cos(2 * math.pi * t)                                # t = 0: left leg up, right hand up; t = 0.5: the other way
    lift = {"L": c, "R": -c}
    hz = .965 - .02 * (1 - abs(c)) + back * -.04
    trunk_y = .03 + back * .16
    b.hips((0, trunk_y, hz), pitch=8 - rnd * .2 + back * 22); b.spine(4 + rnd, upper=None); b.neck(-6 - .5 * rnd - back * 10)
    b.shoulders(up=4)
    ped, hnd = {}, {}
    for i in SIDES:
        pz = PED_MID + PED_A * amp * lift[i]; ped[i] = V(SX[i] * .11, PED_Y, pz)
        b.foot(i, (SX[i] * .11, PED_Y + .03), z=pz, toe_out=3)
    for i in SIDES:
        hz_ = HND_MID - HND_A * amp * lift[i]; hnd[i] = V(SX[i] * HND_X, HND_Y, hz_)
        b.hand(i, hnd[i], palm=across(i), along=FWD + V(0, 0, .2), elbow=V(SX[i] * .5, .3, -.8))
    return {"pedL": ped["L"], "pedR": ped["R"], "hndL": hnd["L"], "hndR": hnd["R"]}

# skip "float": the figure stands on the pedals of the machine, off the floor; the machine carries it
@movement("vertical-climber", cycle=1.4, view=60, things=vc_things(), skip=("float",), path="footL")
def vertical_climber(b, t): return climber(b, t)

mistake("vertical-climber", 0, "The back becomes round", fn=lambda b, t: climber(b, t, rnd=30), view=85)
mistake("vertical-climber", 1, "The hips go far back from the machine", fn=lambda b, t: climber(b, t, back=1), view=85)
mistake("vertical-climber", 2, "The steps are short and fast", fn=lambda b, t: climber(b, t, amp=.35), view=60)

if __name__ == "__main__": main()
