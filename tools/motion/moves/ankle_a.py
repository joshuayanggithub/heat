"""Ankle band work and the elevated ankle rock (MobilityMoreAnkleA.swift, list ankleBandA).
The figure shows its LEFT side (+X); the app mirrors it for the right side."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

REP = (1.2, .8, 1.4, .4)            # 1.2 s into the end position, a short hold, slow back against the band
TOWEL = (.92, .90, .86)
AZ_SIT = .135                       # ankle centre above the floor when the lower calf lies on a rolled towel
AY = -.80                           # y of the left ankle in long sitting

def mat_long(): return [Thing("mat", (.10, .16, .22)).box((.80, 1.9, .012), (0, -.35, .002))]
def towel(y): return [Thing("towel", TOWEL).rod((-.02, y, .045), (.24, y, .045), .045, sides=18)]

def foot_frame(f, u):
    """tilt matrix for b.foot: the foot points along f (heel to toes), u = out of the top of the foot."""
    f = V(f).normalized(); u = V(u); u = (u - u.dot(f) * f).normalized()
    return Matrix((-(f.cross(u)), -f, u)).transposed()

def long_sit(b, lean=-31, hands=True):
    """Sit on the floor, trunk a little back. Right knee bent with the foot flat; hands on the floor behind if hands."""
    b.hips((0, .0, .115), pitch=lean); b.spine(8 if hands else 4); b.neck(-lean * .6 + 8)
    b.foot("R", (-.17, -.42), toe_out=8, knee=V(-.25, -.2, 1))
    if hands:
        for i in SIDES:
            S = b.shoulder(i); b.hand(i, V(S.x + SX[i] * .04, S.y + .06, .018), palm=DOWN, along=V(SX[i] * .3, 1, 0), grip="flat", elbow=V(0, 1, 0))

def long_foot(b, dorsi=0, inv=0, add=0):
    """Left leg straight forward, the lower calf on the towel. dorsi + = toes toward the shin (0 = foot at 90 degrees to the shin);
    inv + = the sole turns in (toward the middle), - = out; add + = the toes point in."""
    H = b.hip("L"); dz = H.z - AZ_SIT; L = b.THIGH + b.SHANK - .004
    A = V(H.x, H.y - math.sqrt(L * L - dz * dz), AZ_SIT)
    sh = (A - H).normalized()                              # along the leg (forward, a little down)
    up = V(0, 0, 1); up = (up - up.dot(sh) * sh).normalized()
    f = (up * math.cos(rad(dorsi)) - sh * math.sin(rad(dorsi))).normalized()     # heel to toes
    u = (-sh * math.cos(rad(dorsi)) - up * math.sin(rad(dorsi))).normalized()    # top of the foot (to the body)
    R = Matrix.Rotation(rad(-add), 3, sh) @ Matrix.Rotation(rad(-inv), 3, f)       # left foot: in = toward -X
    b.foot("L", A, tilt=foot_frame(R @ f, R @ u), knee=up)
    return A

def foot_pt(b, p):
    """A point of the left foot, given in the foot's rest frame from the ankle (x out, -y to the toes, z up)."""
    return b.ankle("L") + b.rig.delta("foot.L") @ V(p)

# ---------------------------------------------------------------- dorsiflexion: band from the top of the foot to a post in front
POST_D = (.09, -1.07)
@movement("banded-ankle-dorsiflexion", seconds=REP, view=62,
          things=mat_long() + towel(AY + .17) + [Thing("post", FRAME).rod((POST_D[0], POST_D[1], 0), (POST_D[0], POST_D[1], .40), .03)]
          + line("band", .008, RUBBER))
def banded_dorsi(b, s):
    long_sit(b)
    long_foot(b, dorsi=mix(-32, 20, s))
    top = foot_pt(b, (0, -.105, -.035))                    # top of the forefoot, near the toes
    return {"band": (top, V(POST_D[0], POST_D[1] + .03, .10))}

# ---------------------------------------------------------------- plantarflexion: band around the ball of the foot, ends in the hands
@movement("banded-ankle-plantarflexion", seconds=REP, view=75,
          things=mat_long() + towel(AY + .17) + line("bandL", .007, RUBBER) + line("bandR", .007, RUBBER))
def banded_plantar(b, s):
    long_sit(b, lean=-4, hands=False)
    long_foot(b, dorsi=mix(5, -35, s))
    ball = foot_pt(b, (0, -.115, -.085)); r = {}
    for i in SIDES:
        q = ball + b.rig.delta("foot.L") @ V(SX[i] * .045, 0, 0)
        g = b.chest(V(SX[i] * .16, -.40, 1.05))            # hands in front of the lower chest, elbows bent
        b.hand(i, g, palm=V(-SX[i], 0, 0), along=(q - g).normalized(), grip="closed", elbow=V(SX[i] * .6, .5, -.6))
        r["band" + i] = (b.grip(i), q)
    return r

# ---------------------------------------------------------------- inversion: post on the OUTER side (+X), the sole turns in
POST_I = (.62, AY - .04)
@movement("banded-ankle-inversion", seconds=REP, view=20,
          things=mat_long() + towel(AY + .17) + [Thing("post", FRAME).rod((POST_I[0], POST_I[1], 0), (POST_I[0], POST_I[1], .55), .03)]
          + line("band", .008, RUBBER))
def banded_inv(b, s):
    long_sit(b)
    long_foot(b, dorsi=0, inv=mix(-12, 32, s), add=mix(-6, 18, s))
    edge = foot_pt(b, (.042, -.085, -.05))                 # the band comes from the outer side and loops around the forefoot
    return {"band": (edge, V(POST_I[0] - .03, POST_I[1], .20))}

# ---------------------------------------------------------------- eversion: post on the INNER side (-X, past the right foot), the sole turns out
POST_E = (-.44, AY - .04)
@movement("banded-ankle-eversion", seconds=REP, view=20,
          things=mat_long() + towel(AY + .17) + [Thing("post", FRAME).rod((POST_E[0], POST_E[1], 0), (POST_E[0], POST_E[1], .55), .03)]
          + line("band", .008, RUBBER))
def banded_ev(b, s):
    long_sit(b)
    long_foot(b, dorsi=0, inv=mix(12, -24, s), add=mix(6, -14, s))
    edge = foot_pt(b, (-.042, -.085, -.05))                # the band comes from the inner side and loops around the forefoot
    return {"band": (edge, V(POST_E[0] + .03, POST_E[1], .20))}

# ---------------------------------------------------------------- elevated ankle rock: left foot flat on a step, knee forward over the toes
STEP = .10; FY = -.30
@movement("elevated-ankle-rock", seconds=REP, view=80, balance=False,
          things=[Thing("step", PAD).box((.40, .40, STEP), (.10, FY - .03, STEP / 2), solid=True)])
def elevated_rock(b, s):
    A = V(.10, FY, b.ANKLE_H + STEP); d = mix(4, 28, s)
    K = A + b.SHANK * V(0, -math.sin(rad(d)), math.cos(rad(d)))
    BY = .12                                               # back (right) foot on the floor
    def place(hy):
        dd = V(.09, hy, 0) - V(K.x, K.y, 0)
        hip = V(0, hy, K.z + math.sqrt(max(.01, (b.THIGH - .004) ** 2 - dd.length ** 2)))
        b.hips(hip, pitch=mix(6, 14, s)); return hip
    lo, hi = -.10, .25                                     # find the hip y so that the back leg reaches the floor with a little bend
    for _ in range(24):
        m = (lo + hi) / 2; place(m); r = (b.hip("R") - V(-.12, BY, b.ANKLE_H)).length
        lo, hi = (m, hi) if r > .792 else (lo, m)
    place((lo + hi) / 2)
    b.spine(2); b.neck(-8)
    b.foot("L", A, tilt=Matrix.Identity(3), knee=K - (b.hip("L") + A) / 2)
    b.foot("R", (-.12, BY), toe_out=6, heel=mix(24, 34, s))
    g = mix(b.hip("L"), b.knee("L"), mix(.50, .55, s)) + V(.03, 0, .075)   # the left hand rests on the front thigh; the right arm hangs
    b.hand("L", g, palm=DOWN, along=V(0, -.7, -.7), grip="flat", elbow=V(1, .3, 0))
    b.arm("R", flex=8, abduct=10, elbow=15)

if __name__ == "__main__": main()
