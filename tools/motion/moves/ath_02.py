"""Athletes 02: power clean and hang clean (several phases with cycle= and key poses)."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

HALF = .25                      # half the distance between the hands (fixed)
REACH = .59                     # shoulder to the middle of the grip with long arms
FEET = .14

def _shmid(b):
    for i in SIDES: b._clavicle(i, 0)
    return (b.shoulder("L") + b.shoulder("R")) / 2

def _trunk(b, hip, k):
    b.hips(hip, pitch=k["pitch"]); b.spine(k["flex"], upper=k["flex"] * .8 if k["flex"] else None); b.neck(k["neck"])
    b.shoulders(up=k["shrug"], back=k["back"])

# A key pose. hip=None: the hips come from the bar (y, z) and the long arms (as in deadlift). fwd = how far the bar is in front of the
# shoulders with long arms. arm: 0 = long arms, 1 = high pull (elbows high and out), 2 = front rack (elbows forward).
def K(t, pitch, hip=None, bar=None, fwd=0., arm=0., flex=0., neck=None, shrug=0., back=8., heel=0.):
    return dict(t=t, pitch=pitch, hip=hip, bar=bar, fwd=fwd, arm=arm, flex=flex, neck=-.45 * pitch if neck is None else neck,
                shrug=shrug, back=back, heel=heel)

_HIP = {}
def _hip_of(b, k):
    if k["hip"] is not None: return V(k["hip"])
    if k.get("keephip"): k = dict(k, flex=0.)                     # mistake: the same hips, only the back rounds
    key = (k["pitch"], k["flex"], k["neck"], k["shrug"], k["back"], k["bar"], k["fwd"])
    if key not in _HIP:
        b.start(); _trunk(b, V(0, 0, 1), k); rel = _shmid(b) - V(0, 0, 1); f = k["fwd"]
        sh = V(0, k["bar"][0] + f, k["bar"][1] + math.sqrt(REACH ** 2 - f ** 2)); _HIP[key] = sh - rel
    if k.get("keephip"): return _HIP[key] + V(0, 0, k.get("dz", 0))
    return _HIP[key]

FIELDS = ("pitch", "fwd", "arm", "flex", "neck", "shrug", "back", "heel", "hy", "hz")
def _interp(b, keys, t):
    """Smooth mixing between key poses: a monotone cubic for each value (no overshoot, no stop at the middle keys)."""
    rows = []
    for k in keys:
        h = _hip_of(b, k); r = dict(k); r["hy"], r["hz"] = h.y, h.z; rows.append(r)
    T = [k["t"] for k in rows]; j = max(0, min(len(T) - 2, max(i for i in range(len(T)) if T[i] <= t) if t >= T[0] else 0))
    u = (t - T[j]) / (T[j + 1] - T[j]); out = {}
    for f in FIELDS:
        y = [r[f] for r in rows]
        def slope(i):
            if i == 0 or i == len(T) - 1: return 0.
            a = (y[i] - y[i - 1]) / (T[i] - T[i - 1]); c = (y[i + 1] - y[i]) / (T[i + 1] - T[i])
            return 0. if a * c <= 0 else 2 * a * c / (a + c)
        dt = T[j + 1] - T[j]; m0, m1 = slope(j) * dt, slope(j + 1) * dt
        h00, h10, h01, h11 = 2 * u ** 3 - 3 * u ** 2 + 1, u ** 3 - 2 * u ** 2 + u, -2 * u ** 3 + 3 * u ** 2, u ** 3 - u ** 2
        out[f] = h00 * y[j] + h10 * m0 + h01 * y[j + 1] + h11 * m1
    return out

def _nrm(v): return V(v).normalized()
def _blend3(a, b_, c, u):
    return mix(a, b_, min(u, 1)) if u <= 1 else mix(b_, c, u - 1)

def clean_pose(b, keys, t, bar_out=0., elbows_down=0.):
    p = _interp(b, keys, t); b.start()
    k = dict(pitch=p["pitch"], flex=p["flex"], neck=p["neck"], shrug=p["shrug"], back=p["back"])
    _trunk(b, V(0, p["hy"], p["hz"]), k)
    for i in SIDES: b.foot(i, (SX[i] * FEET, .07), toe_out=10, heel=max(0, p["heel"]))
    sh = _shmid(b); c = b.chest().to_3x3(); u = max(0, min(2, p["arm"]))
    f = p["fwd"] + bar_out
    hang = V(0, sh.y - f, sh.z - math.sqrt(max(REACH ** 2 - f ** 2, .01)))
    high = b.chest((0, -.20 - bar_out, 1.20))                     # high pull: the bar in front of the lower chest
    rack = b.chest((0, -.085, 1.415))                             # front rack, as in front-squat
    bar = _blend3(hang, high, rack, u)
    for i in SIDES:
        sx = SX[i]
        palm = _blend3(BACK, BACK + V(0, 0, .3), c @ V(0, .15, 1), u)
        along = _blend3(DOWN, DOWN, c @ V(0, .9, -.15), u)
        rk = c @ V(sx * .25, -1, -.35) if not elbows_down else c @ V(sx * .35, -.25, -1)
        elbow = _blend3(V(sx * .2, 1, 0), V(sx * 1, .25, .5), rk, u)
        b.hand(i, bar + V(sx * HALF, 0, 0), palm=_nrm(palm), along=_nrm(along), elbow=_nrm(elbow), grip="closed" if u < 1.6 else "open")
    return {"bar": bar}

# ---------- key poses ----------
FLOOR = K(0, 66, bar=(-.005, .225), fwd=-.06, neck=-30)
KNEE = K(0, 60, bar=(-.01, .50), fwd=-.08, neck=-26)
THIGH = K(0, 30, bar=(.0, .68), fwd=-.03, neck=-12)
EXT = K(0, -8, hip=(0, .03, .875), fwd=.19, arm=.12, shrug=14, heel=16, neck=4)
PULL = K(0, -3, hip=(0, .05, .83), arm=1.0, shrug=12, neck=0)
CATCH = K(0, 14, hip=(0, .10, .66), arm=2.0, shrug=4, back=4)
RACK = K(0, 3, hip=(0, -.004, .855), arm=2.0, shrug=4, back=4)
HANG = K(0, 3, hip=(0, .0, .855), fwd=.07, neck=0)

def at(k, t): r = dict(k); r["t"] = t; return r

POWER = [at(FLOOR, 0), at(KNEE, .14), at(THIGH, .22), at(EXT, .28), at(PULL, .33), at(CATCH, .42), at(CATCH, .50), at(RACK, .62),
         at(RACK, .68), at(PULL, .74), at(HANG, .80), at(KNEE, .92), at(FLOOR, 1.0)]
HANGK = [at(HANG, 0), at(THIGH, .16), at(THIGH, .20), at(EXT, .27), at(PULL, .32), at(CATCH, .41), at(CATCH, .50), at(RACK, .62),
         at(RACK, .70), at(PULL, .78), at(HANG, .90), at(HANG, 1.0)]

@movement("power-clean", cycle=6.0, things=barbell(), view=70, path="bar")
def power_clean(b, t):
    # floor -> knee (first pull) -> mid-thigh -> hips forward on the toes with a shrug (second pull) -> elbows high ->
    # catch in a quarter squat with the elbows forward -> stand -> bar down to the thighs -> floor.
    return clean_pose(b, POWER, t)

@movement("hang-clean", cycle=5.5, things=barbell(), view=70, path="bar")
def hang_clean(b, t):
    # stand with the bar at the thighs -> slide it to mid-thigh -> second pull -> catch -> stand -> bar back to the thighs.
    return clean_pose(b, HANGK, t)

# ---------- mistakes ----------
def _round(keys, deg):
    out = []
    for k in keys:
        k = dict(k)
        if k["hip"] is None: k["flex"] = deg; k["keephip"] = True; k["dz"] = .05 if k["bar"][1] < .3 else 0
        out.append(k)
    return out
P_ROUND, H_ROUND = _round(POWER, 30), _round(HANGK, 30)
mistake("power-clean", 0, "The back becomes round", fn=lambda b, t: clean_pose(b, P_ROUND, t), view=85)
mistake("power-clean", 1, "The bar swings away", fn=lambda b, t: clean_pose(b, POWER, t, bar_out=.17 * math.sin(math.pi * min(1, max(0, (t - .2) / .3)))), view=85)
mistake("power-clean", 2, "The elbows point down", fn=lambda b, t: clean_pose(b, POWER, t, elbows_down=1), view=60)
mistake("hang-clean", 0, "The back becomes round", fn=lambda b, t: clean_pose(b, H_ROUND, t), view=85)
mistake("hang-clean", 1, "The bar swings away", fn=lambda b, t: clean_pose(b, HANGK, t, bar_out=.17 * math.sin(math.pi * min(1, max(0, (t - .18) / .32)))), view=85)
mistake("hang-clean", 2, "The elbows point down", fn=lambda b, t: clean_pose(b, HANGK, t, elbows_down=1), view=60)

if __name__ == "__main__": main()
