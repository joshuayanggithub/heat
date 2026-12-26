#!/usr/bin/env python3
"""Finds the movement of a person who stands on two feet, from the 2D joints of one video with a camera that does not move.
fit.py <track.json> <out.json> [--view 0..180: first guess of the camera turn, 0 = front, 90 = the person's left side] [--centre x,y: optical centre in pixels]
Known: the ankles do not move, the bones keep their length, the hands stay on the bar. Found: the camera (one for all frames), the size of the
person, and for each frame the hips, the angle of the trunk, the direction of the knees, the elbows and the head.
Axes as in movekit.py: +X the person's left, -Y forward, +Z up, metres. Needs numpy and scipy."""
import argparse, json, sys
import numpy as np
from scipy.optimize import least_squares
from scipy.sparse import lil_matrix
ap = argparse.ArgumentParser(); ap.add_argument('track'); ap.add_argument('out'); ap.add_argument('--view', type=float, default=60); ap.add_argument('--centre', default='')
o = ap.parse_args(); d = json.load(open(o.track)); F = d['frames']; N = len(F); W, H = d['width'], d['height']
cx, cy = map(float, o.centre.split(',')) if o.centre else (W / 2, H / 2)
NAMES = ['left_foot_joint', 'right_foot_joint', 'left_leg_joint', 'right_leg_joint', 'left_upLeg_joint', 'right_upLeg_joint', 'left_shoulder_1_joint', 'right_shoulder_1_joint',
         'left_forearm_joint', 'right_forearm_joint', 'left_hand_joint', 'right_hand_joint', 'left_ear_joint', 'right_ear_joint', 'head_joint']      # head_joint = the nose
Z = np.array([[f['p2'].get(n, [0, 0, 0]) for n in NAMES] for f in F], float); C = np.where(Z[..., 2] > .25, Z[..., 2], 0); Z = Z[..., :2]
TH, SH, UP, FO = .410, .378, .290, .246                              # the figure's bones; the person may differ (scale factors below)
G = dict(yaw=np.radians(o.view), dist=4.0, high=1.1, pan=0., tilt=np.radians(-3), f=1.4 * H, ax=.16, ay=.0, thigh=1., shank=1., trunk=.50, hipw=.085, shw=.165, hipup=.03,
         gripw=.30, gripup=.02, gripback=.02, headup=.17, headfwd=.10, upper=1., fore=1.)
SG = dict(yaw=.5, dist=1.5, high=.4, pan=.3, tilt=.3, f=.35 * H, ax=.06, ay=.03, thigh=.02, shank=.02, trunk=.04, hipw=.012, shw=.015, hipup=.02, gripw=.08, gripup=.05, gripback=.04, headup=.03, headfwd=.03, upper=.06, fore=.06)
K = list(G); L = ['hx', 'hy', 'hz', 'lean', 'kneeL', 'kneeR', 'elbow', 'head']; nG, nL = len(K), len(L)
zh = Z[:, 4:6, 1].mean(1); za = np.median(Z[:, 0:2, 1]); s = (za - zh) / max(za - zh)                       # first guess of the hip height from the picture
p0 = np.zeros((N, nL)); p0[:, 2] = .073 + .77 * s; p0[:, 1] = .28 * (1 - s); p0[:, 3] = .08 + .7 * (1 - s); p0[:, 4:6] = .35; p0[:, 6] = .5
SL = np.array([.02, .5, .5, .8, .35, .35, .8, .4]); ML = np.array([0, .1, .6, .3, .35, .35, .5, 0])               # weak expectations
SMOOTH = np.array([.0015, .002, .002, .012, .015, .015, .03, .02])                                            # allowed change of speed from frame to frame
def unit(v): return v / np.linalg.norm(v, axis=-1, keepdims=True)
def middle(A, B, a, b, hint):
    """The knee or elbow between A and B."""
    u = B - A; r = np.linalg.norm(u, axis=-1, keepdims=True); u = u / r; r = np.minimum(r, (a + b) * .9995); w = unit(hint - (hint * u).sum(-1, keepdims=True) * u)
    c = np.clip((a * a + r * r - b * b) / (2 * a * r), -1, 1); return A + a * (c * u + np.sqrt(np.maximum(1 - c * c, 1e-9)) * w)
def joints(x):
    g = dict(zip(K, x[:nG])); p = x[nG:].reshape(N, nL); hc = p[:, :3]; out = {}
    def v(X, Y, Z): return np.stack(np.broadcast_arrays(X, Y, Z), -1).astype(float)
    si, co = np.sin(p[:, 3]), np.cos(p[:, 3]); up, fw = v(0 * si, -si, co), v(0 * si, -co, -si); X = np.array([1., 0, 0]); mid = hc + g['trunk'] * up
    J = []
    A = {s: np.broadcast_to(np.array([s * g['ax'], s * g['ay'], .073]), (N, 3)) for s in (1, -1)}; hip = {s: hc + s * g['hipw'] * X for s in (1, -1)}
    kn = {s: middle(hip[s], A[s], TH * g['thigh'], SH * g['shank'], v(s * np.sin(p[:, 4 if s > 0 else 5]), -np.cos(p[:, 4 if s > 0 else 5]), 0)) for s in (1, -1)}
    sh = {s: mid + s * g['shw'] * X for s in (1, -1)}
    wr = {s: mid + s * g['gripw'] * X + g['gripup'] * up - g['gripback'] * fw for s in (1, -1)}
    e = p[:, 6:7]; el = {s: middle(sh[s], wr[s], UP * g['upper'], FO * g['fore'], -up * np.cos(e) - fw * np.sin(e) + .25 * s * X) for s in (1, -1)}
    a = p[:, 3] + p[:, 7]; hu, hf = v(0 * a, -np.sin(a), np.cos(a)), v(0 * a, -np.cos(a), -np.sin(a)); ear = mid + g['headup'] * hu; nose = ear - .015 * hu + g['headfwd'] * hf
    pts = np.stack([A[1], A[-1], kn[1], kn[-1], hip[1] + g['hipup'] * up, hip[-1] + g['hipup'] * up, sh[1], sh[-1], el[1], el[-1], wr[1], wr[-1], ear + .075 * X, ear - .075 * X, nose], 1)
    return g, p, pts
def project(g, P):
    y = g['yaw']; at = np.array([g['dist'] * np.sin(y), -g['dist'] * np.cos(y), g['high']]); y2 = y + g['pan']; t = g['tilt']
    f = np.array([-np.sin(y2) * np.cos(t), np.cos(y2) * np.cos(t), np.sin(t)]); r = unit(np.cross(f, [0, 0, 1.])); u = np.cross(r, f); q = P - at; dep = q @ f
    return np.stack([cx + g['f'] * (q @ r) / dep, cy - g['f'] * (q @ u) / dep], -1)
near = np.array([1.5, 1.5, 1.3, 1.3, .8, .8, .9, .6, .9, .4, .8, .3, .5, .5, .5])                              # the arm that the camera does not see counts less
WJ = near if o.view >= 0 else near[[1, 0, 3, 2, 5, 4, 7, 6, 9, 8, 11, 10, 13, 12, 14]]; PX = 6 * H / 960
def res(x):
    g, p, P = joints(x); r = (project(g, P) - Z) / PX * (C * WJ)[..., None]; r = r / np.sqrt(1 + (r / 3) ** 2) ** .5
    prior = (x[:nG] - np.array([G[k] for k in K])) / np.array([SG[k] for k in K])
    a = (p[2:] - 2 * p[1:-1] + p[:-2]) / SMOOTH; b = (p - ML) / SL * .15; c = (p[:, 4] - p[:, 5]) / .05 * .3
    return np.concatenate([r.ravel(), prior, a.ravel(), b.ravel(), c])
x0 = np.r_[[G[k] for k in K], p0.ravel()]; m = len(res(x0)); S = lil_matrix((m, len(x0)), dtype=int); S[:, :nG] = 1
nj = len(NAMES) * 2
for k in range(N):
    q = slice(nG + k * nL, nG + (k + 1) * nL); S[k * nj:(k + 1) * nj, q] = 1; S[m - N + k, q] = 1; S[m - N - N * nL + k * nL:m - N - N * nL + (k + 1) * nL, q] = 1
    if k < N - 2: S[N * nj + nG + k * nL:N * nj + nG + (k + 1) * nL, nG + k * nL:nG + (k + 3) * nL] = 1
best = None
for turn in (o.view, o.view - 25):
    x1 = x0.copy(); x1[0] = np.radians(turn); r = least_squares(res, x1, jac_sparsity=S, x_scale=np.r_[[SG[k] for k in K], np.tile([.05, .1, .1, .2, .2, .2, .3, .2], N)], max_nfev=60, method='trf')
    print(f'  first guess {turn:.0f}: cost {r.cost:.1f}, camera turn {np.degrees(r.x[0]):.0f}'); best = r if best is None or r.cost < best.cost else best
g, p, P = joints(best.x); Q = project(g, P); e = np.linalg.norm(Q - Z, axis=-1); ok = C > 0
tall = np.median(Z[:, 0:2, 1]) - Z[..., 1][ok].min(); cm = 170 / tall * .93
print('CAMERA', {k: round(float(np.degrees(v)) if k in ('yaw', 'pan', 'tilt') else float(v), 3) for k, v in g.items()})
for i, n in enumerate(NAMES):
    if ok[:, i].any(): print(f'  {n:24s} seen {ok[:, i].mean() * 100:3.0f}%  distance median {np.median(e[ok[:, i], i]) * cm:4.1f} cm, worst {e[ok[:, i], i].max() * cm:4.1f} cm')
def angle(a, b, c): u, v = unit(a - b), unit(c - b); return 180 - np.degrees(np.arccos(np.clip((u * v).sum(-1), -1, 1)))
json.dump(dict(fps=d['fps'], width=W, height=H, centre=[cx, cy], camera={k: float(g[k]) for k in ('yaw', 'dist', 'high', 'pan', 'tilt', 'f')}, person={k: float(g[k]) for k in K[6:]},
     frames=[dict(hip=[float(v) for v in p[k, :3]], lean=float(np.degrees(p[k, 3])), splayL=float(np.degrees(p[k, 4])), splayR=float(np.degrees(p[k, 5])), elbow=float(np.degrees(p[k, 6])), head=float(np.degrees(p[k, 7])),
                  kneeL=float(angle(P[k, 4], P[k, 2], P[k, 0])), kneeR=float(angle(P[k, 5], P[k, 3], P[k, 1])), joints=[[round(float(v), 4) for v in q] for q in P[k]], seen=[[round(float(v), 1) for v in q] for q in Z[k]], sure=[round(float(v), 2) for v in C[k]]) for k in range(N)], names=NAMES), open(o.out, 'w'))
low = int(p[:, 2].argmin()); print(f'FIT {N} frames; deepest at {low / d["fps"]:.2f} s: knee {angle(P[low, 4], P[low, 2], P[low, 0]):.0f}, trunk {np.degrees(p[low, 3]):.0f}, knees out {np.degrees(p[low, 4]):.0f}/{np.degrees(p[low, 5]):.0f} degrees')
