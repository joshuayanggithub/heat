"""Helpers for the shoulder files (shoulder_a.py, shoulder_b.py, traps.py). It has no movements.
One-sided moves show the figure's LEFT side (+X). With the elbow bent 90 degrees at the side of the body, the arm's `rotate` + turns the
hand OUT (external rotation), - turns it IN to the belly (internal rotation). With the arm out to the side (abduct 85), rotate 0 = the
forearm points forward, 90 = it points up."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

HOLD = (1.5, 1.5, 1.5, .6); REP = (1.4, .4, 2.0, .5)
def M4(R, t=(0, 0, 0)): m = R.to_4x4(); m.translation = V(t); return m
def unit(v): return V(v).normalized()
def stand(b, z=.855, pitch=0, roll=0, yaw=0, x=0, y=0, w=.12, fy=(0, 0), toe=8):
    b.hips((x, y, z), pitch=pitch, roll=roll, yaw=yaw)
    for i, f in zip(SIDES, fy): b.foot(i, (x + SX[i] * w, f), toe_out=toe)
def hang(b, i, abduct=7, elbow=8): b.arm(i, abduct=abduct, elbow=elbow)
def post(x, y, h=1.6): return Thing("post", FRAME).rod((x, y, 0), (x, y, h), .03).box((.30, .30, .03), (x, y, .015))
def band(*names): return sum((line(n, .008, RUBBER) for n in names), [])
def towel(): return [Thing("towel", (.80, .80, .76)).rod((0, -.07, 0), (0, .07, 0), .032)]
def small_db(name="db"):
    """A light dumbbell, handle along X."""
    t = Thing(name, STEEL).rod((-.06, 0, 0), (.06, 0, 0), .012); h = Thing(name + ":head", BLACK)
    for k in (-1, 1): h.rod((k * .052, 0, 0), (k * .092, 0, 0), .040, sides=24)
    return [t, h]
def mat_x(): return [Thing("mat", (.10, .16, .22)).box((1.9, .80, .012), (.25, -.15, .002))]
def wall(y, alpha=.35, h=2.1, x0=-.8, x1=.8): return [Thing("wall", (.45, .47, .50), alpha).box((x1 - x0, .04, h), ((x0 + x1) / 2, y - .02, h / 2))]
def under_arm(b, i="L", k=.62):
    """The rolled towel between the elbow and the ribs."""
    S, E = b.shoulder(i), b.elbow(i); return M4(b.chest().to_3x3(), S + (E - S) * k - V(b.chest().to_3x3() @ V(SX[i], 0, 0)) * .060)
def bent_arm(b, i, u, f, palm, frame=None, raised=0, grip="closed"):
    """Upper arm along u and forearm along f (directions in the frame of the chest, or in `frame`): the elbow stays in its place when only f turns."""
    b._clavicle(i, .20 * max(0, raised - 45)); C = b.chest().to_3x3() if frame is None else frame; u = unit(C @ V(u)); f = C @ V(f); f = unit(f - f.dot(u) * u); p = C @ V(palm)      # the elbow stays at 90 degrees
    S = b.shoulder(i); E = S + u * b.UPPER; W = E + f * b.FORE; p = unit(p - p.dot(f) * f)
    b.hand(i, W + .085 * f + (.027 if grip == "closed" else .018) * p, palm=p, along=f, elbow=E - (S + W) / 2, grip=grip)
def low_turn(b, i, r, out_=.20, palm_up=0):
    """Elbow at the side, 90 degrees. r + = the hand turns out, - = in to the belly."""
    sx, a = SX[i], rad(r); inw = V(-sx * math.cos(a), -math.sin(a), 0); k = rad(palm_up)
    bent_arm(b, i, (sx * out_, .02, -1), (sx * math.sin(a), -math.cos(a), 0), inw * math.cos(k) + UP * math.sin(k))
def high_turn(b, i, r, out_=1.0, down=0.0, ahead=.12):
    """Upper arm out to the side. r 0 = the forearm points forward, 90 = up."""
    sx, a = SX[i], rad(r); bent_arm(b, i, (sx * out_, -ahead, -down), (0, -math.cos(a), math.sin(a)), (0, -math.sin(a), -math.cos(a)), raised=85 if down < .3 else 55)
