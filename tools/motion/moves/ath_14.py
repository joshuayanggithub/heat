"""Athletes 14: sled-drag and cable-knee-drive (ExerciseGuideAthletes14.swift). One-sided movements show the LEFT side working."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

# ---------- sled drag: belt with two straps to a low sled behind; walking in place with a forward lean ----------
SLED_Y, BELT_Z = 1.35, .99            # the straps are shorter than in a gym, so that the sled stays in the picture
def belt():
    t = Thing("belt", BLACK); a, c, cy, n = .165, .115, .005, 16
    P = [V(a * math.cos(2 * math.pi * k / n), cy + c * math.sin(2 * math.pi * k / n), BELT_Z) for k in range(n + 1)]
    for p, q in zip(P, P[1:]): t.rod(p, q, .022, sides=8)
    return [t]
def sled():
    base = Thing("sled", FRAME).box((.62, .95, .05), (0, SLED_Y + .48, .09)).box((.05, 1.0, .04), (.28, SLED_Y + .48, .02)).box((.05, 1.0, .04), (-.28, SLED_Y + .48, .02))
    base.rod((-.28, SLED_Y + .02, .09), (.28, SLED_Y + .02, .09), .025).rod((0, SLED_Y + .55, .10), (0, SLED_Y + .55, .62), .025)
    pl = Thing("sled:Plate", BLACK)
    for z in (.14, .20, .26): pl.rod((0, SLED_Y + .55, z - .025), (0, SLED_Y + .55, z + .025), .225, sides=40)
    return [base, pl]

def sled_pose(b, t, lean=22, rnd=0, head=0):
    b.hips((0, 0, .815 + .012 * math.cos(4 * math.pi * t)), pitch=lean, yaw=3 * math.sin(2 * math.pi * t))
    b.spine(rnd); b.neck(-.6 * lean - .4 * rnd + head)
    for i, ph in (("L", t), ("R", (t + .5) % 1)):
        if ph < .6:                                                    # stance: the foot pushes back; the heel comes up at the end
            u = ph / .6; y, z = mix(-.16, .26, u), b.ANKLE_H; b.foot(i, (SX[i] * .11, y, z), toe_out=4, heel=26 * smooth(max(0, (u - .6) / .4)))
        else:                                                          # swing: the knee comes forward, the foot stays low
            u = (ph - .6) / .4; y, z = mix(.26, -.16, smooth(u)), b.ANKLE_H + .10 * math.sin(math.pi * u)
            b.foot(i, (SX[i] * .11, y, z), toe_out=4, heel=mix(26, 0, smooth(min(1, u * 1.6))))
    b.shoulders(back=6)
    sw = math.sin(2 * math.pi * (t - .2))                                # the arm goes forward with the other leg
    for i, k in (("L", -1), ("R", 1)):
        a = k * sw; b.arm(i, flex=(40 if a > 0 else 30) * a - 4, abduct=8, elbow=mix(80, 60, max(0, -a)), pronate=90, grip="closed")
    m = b.pelvis(); r = {"belt": m}
    for i in SIDES: r["strap" + i] = (m @ V(SX[i] * .13, .08, BELT_Z), V(SX[i] * .24, SLED_Y + .02, .10))
    return r

@movement("sled-drag", cycle=1.3, view=60, path="footL", things=belt() + line("strapL", r=.012, color=(.85, .70, .20)) + line("strapR", r=.012, color=(.85, .70, .20)) + sled())
def sled_drag(b, t): return sled_pose(b, t)
mistake("sled-drag", 0, "The trunk stays upright", fn=lambda b, t: sled_pose(b, t, lean=2), view=90)
mistake("sled-drag", 1, "The lower back becomes round", fn=lambda b, t: sled_pose(b, t, lean=14, rnd=40), view=90)
mistake("sled-drag", 2, "The head drops down", fn=lambda b, t: sled_pose(b, t, head=60), view=90)

# ---------- cable knee drive: stand on the right leg, cuff on the left ankle, low pulley behind ----------
KD_PULLEY = V(.10, 1.05, .14)
def cuff(): return [Thing("cuff", BLACK).ring((0, 0, 0), (0, 0, 1), .052, .016)]

@movement("cable-knee-drive", seconds=(.8, .4, 1.6, .6), view=75, balance=True,
          things=cuff() + line("cable") + pulley_post(x=KD_PULLEY.x, y=KD_PULLEY.y, height=1.2, pulley_z=KD_PULLEY.z))
def cable_knee_drive(b, s):
    b.hips((-.045, 0, .850), pitch=3, roll=-2); b.spine(0); b.neck(-2)
    b.foot("R", (-.10, 0), toe_out=4)
    b.leg("L", flex=mix(-20, 90, s), abduct=1, knee=mix(28, 92, s), ankle=mix(-25, 8, s))
    b.shoulders(back=4)
    b.arm("R", flex=mix(-30, 55, s), abduct=6, elbow=mix(58, 90, s), pronate=90, grip="closed")
    b.arm("L", flex=mix(35, -38, s), abduct=6, elbow=mix(90, 58, s), pronate=90, grip="closed")
    K, A = b.knee("L"), b.ankle("L"); d = (A - K).normalized()
    m = d.to_track_quat('Z', 'Y').to_matrix().to_4x4(); m.translation = A - .035 * d
    return {"cuff": m, "cable": (A - .035 * d + V(0, .03, 0), KD_PULLEY)}

mistake("cable-knee-drive", 0, "The trunk leans back as the knee comes up", lean=-16, view=90)
mistake("cable-knee-drive", 1, "The knee stops below hip height", range=.55, view=90)
mistake("cable-knee-drive", 2, "The lower back becomes round at the top", round=34, view=90)

if __name__ == "__main__": main()
