#!/usr/bin/env python3
"""The general form of fit.py: the feet can step, lift the heel or leave the floor. One video, one camera that does not move, the person faces one direction.
fit_steps.py <track.json> <out.json> --view -180..180 (0 = front, 90 = the person's left side, -90 = the right side) --hands bar|none [--from n] [--to n] [--centre x,y] [--stance half width m] [--swap 1]
Each foot is a ball of the foot (a point that stays in its place, or moves fast) and an angle of the heel.
--swap 1: the picture is a mirror image (left and right change places), to get the other leg in front.
Out: the same names as fit.py, and for each frame ball and heel of the two feet. Axes as in movekit.py, metres."""
import argparse, json
import numpy as np
from scipy.optimize._numdiff import approx_derivative, group_columns
from scipy.sparse.linalg import splu
from scipy.sparse import lil_matrix, diags
from scipy.ndimage import median_filter
ap = argparse.ArgumentParser(); ap.add_argument('track'); ap.add_argument('out'); ap.add_argument('--view', type=float, default=-90); ap.add_argument('--hands', default='none'); ap.add_argument('--centre', default='')
ap.add_argument('--from', type=int, default=0, dest='a'); ap.add_argument('--to', type=int, default=None, dest='b'); ap.add_argument('--stance', type=float, default=.10); ap.add_argument('--swap', type=int, default=0); ap.add_argument('--lean', type=float, default=5); ap.add_argument('--feet', default='free', help='level: both feet flat, side by side'); ap.add_argument('--front', default='', help='which leg is in front, for a side view: L:160-244,R:300-350 (pictures of the track)')
o = ap.parse_args(); d = json.load(open(o.track)); F = d['frames'][o.a:o.b]; N = len(F); W, H = d['width'], d['height']
cx, cy = map(float, o.centre.split(',')) if o.centre else (W / 2, H / 2)
NAMES = ['left_foot_joint', 'right_foot_joint', 'left_leg_joint', 'right_leg_joint', 'left_upLeg_joint', 'right_upLeg_joint', 'left_shoulder_1_joint', 'right_shoulder_1_joint', 'left_forearm_joint', 'right_forearm_joint',
         'left_hand_joint', 'right_hand_joint', 'left_ear_joint', 'right_ear_joint', 'head_joint']
FLIP = lambda n: n.replace('left', '#').replace('right', 'left').replace('#', 'right')
Z = np.array([[f['p2'].get(FLIP(n) if o.swap else n, [0, 0, 0]) for n in NAMES] for f in F], float)
if o.swap: Z[..., 0] = np.where(Z[..., 2] > 0, W - Z[..., 0], 0); o.view = -o.view; cx = W - cx
C = np.where(Z[..., 2] > .2, Z[..., 2], 0); Z = Z[..., :2]
edge = (Z[..., 0] < 8) | (Z[..., 0] > W - 8) | (Z[..., 1] < .045 * H) | (Z[..., 1] > H - 8); C[edge] = 0                      # a joint outside the picture is a guess
def untangle(l, r):
    """The tracker sometimes exchanges left and right when the legs cross: take the labels that give the smallest jumps (Viterbi)."""
    gap = np.linalg.norm(Z[:, l] - Z[:, r], axis=1)
    for k in range(1, N):                                                                                    # both labels on one leg: keep the surer one, if the legs were apart just before
        if gap[k] < .035 * H and gap[max(0, k - 8):k].max() > .12 * H: C[k, l if C[k, l] < C[k, r] else r] *= .05
    c = np.zeros(2); back = []; A = np.stack([Z[:, [l, r]], Z[:, [r, l]]]); S_ = np.stack([C[:, [l, r]], C[:, [r, l]]]); last, seen = [A[0][0].copy(), A[1][0].copy()], 0
    for k in range(1, N):
        M = np.zeros((2, 2)); new = []
        for s in (0, 1):
            for s0 in (0, 1): M[s, s0] = c[s0] + (np.minimum(np.linalg.norm(A[s][k] - last[s0], axis=1), .2 * H) * np.minimum(1, S_[s][k] * 2)).sum() + s * .004 * H
        b = M.argmin(1); back.append(b); c = M.min(1); last = [np.where((S_[s][k] > .1)[:, None], A[s][k], last[b[s]]) for s in (0, 1)]
    s = int(c.argmin()); w = [s]
    for b in back[::-1]: s = int(b[s]); w.append(s)
    w = np.array(w[::-1]) == 1; Z[w[:, None] & np.isin(np.arange(len(NAMES)), [l, r])] = Z[w][:, [r, l]].reshape(-1, 2) if l < r else 0; C[np.ix_(w, [l, r])] = C[np.ix_(w, [r, l])]; return int(w.sum())
def order(l, r, lead, a, b):
    s = -np.sign(np.sin(np.radians(o.view))); k = np.arange(max(0, a - o.a), min(N, b - o.a)); f, q = (l, r) if lead == 'L' else (r, l)      # s: the direction 'forward' in the picture
    wrong = k[(Z[k, f, 0] - Z[k, q, 0]) * s < 0]; Z[np.ix_(wrong, [l, r])] = Z[np.ix_(wrong, [r, l])]; C[np.ix_(wrong, [l, r])] = C[np.ix_(wrong, [r, l])]
    apart = k[np.abs(Z[k, f, 0] - Z[k, q, 0]) > .06 * H]; mf, mq = np.median(Z[apart, f], 0), np.median(Z[apart, q], 0)
    for i in np.setdiff1d(k, apart):                                                                         # both labels on one leg: it is the leg that is nearer to the usual place
        best = f if C[i, f] > C[i, q] else q; z, c = Z[i, best].copy(), C[i, best]; to = f if np.linalg.norm(z - mf) < np.linalg.norm(z - mq) else q; C[i, [f, q]] = 0; Z[i, to], C[i, to] = z, c
if o.front:
    for part in o.front.split(','):
        a, b = map(int, part[2:].split('-')); [order(l, r, part[0], a, b) for l, r in ((0, 1), (2, 3))]
else: print('left and right exchanged in', {n: untangle(a, b) for n, a, b in (('ankles', 0, 1), ('knees', 2, 3), ('hips', 4, 5))}, 'pictures')
for j in range(len(NAMES)):                                                                                  # one wrong picture between good ones
    m = np.stack([median_filter(Z[:, j, k], 5, mode='nearest') for k in (0, 1)], 1); C[np.linalg.norm(Z[:, j] - m, axis=1) > .035 * H, j] *= .1
TH, SH, UP, FO, AH = .410, .378, .290, .246, .073; arms = o.hands == 'bar'
K = ['yaw', 'dist', 'high', 'pan', 'tilt', 'f', 'ax', 'thigh', 'shank', 'trunk', 'hipw', 'shw', 'hipup', 'gripw', 'headup', 'headfwd', 'upper', 'fore']
L = ['hx', 'hy', 'hz', 'lean', 'roll', 'turn', 'bLy', 'bLz', 'eL', 'kL', 'bRy', 'bRz', 'eR', 'kR', 'head'] + (['by', 'bz', 'elbow'] if arms else []); nG, nL = len(K), len(L); ix = {n: i for i, n in enumerate(L)}
# the first guess of the camera from the size of the legs in the picture
w2 = lambda a, b: np.linalg.norm(Z[:, a] - Z[:, b], axis=1) * (C[:, a] * C[:, b] > 0); both = (w2(4, 0) > 0) & (w2(5, 1) > 0); leg = np.percentile((w2(4, 0) + w2(5, 1))[both] / 2, 93) / .985; f0 = 1.6 * W; dist = f0 * .77 / leg
hip = np.average(Z[:, 4:6].reshape(-1, 2), axis=0, weights=C[:, 4:6].ravel() + 1e-6); floor = np.percentile(Z[:, 0:2, 1][C[:, 0:2] > 0], 85)
high = 1.0; tilt = (AH - high) / dist + (floor - cy) / f0; pan = np.arctan((hip[0] - cx) / f0); px = dist / f0                       # metres for one pixel
G = dict(yaw=np.radians(o.view), dist=dist, high=high, pan=pan, tilt=tilt, f=f0, ax=o.stance, thigh=1., shank=1., trunk=.50, hipw=.085, shw=.165, hipup=.03, gripw=.27, headup=.17, headfwd=.10, upper=1., fore=1.)
SG = dict(yaw=.12, dist=.10 * dist, high=.4, pan=.03, tilt=.04, f=.25 * f0, ax=.03, thigh=.015, shank=.015, trunk=.03, hipw=.01, shw=.015, hipup=.015, gripw=.06, headup=.03, headfwd=.03, upper=.04, fore=.04)
turn = abs(np.sin(np.radians(o.view))) > .5; sgn = np.sign(np.sin(np.radians(o.view)))                                  # from the side the picture shows forward and back
fwd = lambda x: -(hip[0] - x) * px * sgn if turn else 0 * x
fill = lambda j: np.interp(np.arange(N), np.where(C[:, j] > .1)[0], Z[C[:, j] > .1, j, 0]) if (C[:, j] > .1).any() else np.full(N, hip[0])
filly = lambda j: np.interp(np.arange(N), np.where(C[:, j] > .1)[0], Z[C[:, j] > .1, j, 1]) if (C[:, j] > .1).any() else np.full(N, floor)
p0 = np.zeros((N, nL)); s = lambda n, v: p0.__setitem__((slice(None), ix[n]), v)
s('hy', fwd((fill(4) + fill(5)) / 2)); s('hz', np.clip(AH + (floor - (filly(4) + filly(5)) / 2) * px, .2, 1.1)); s('lean', np.radians(o.lean)); s('kL', .1); s('kR', .1)
for q, j in (('L', 0), ('R', 1)): s(f'b{q}y', fwd(fill(j)) - .105); z = np.clip((floor - filly(j)) * px, 0, .5); s(f'b{q}z', np.maximum(0, z - .12)); s('e' + q, np.clip(z * 6, 0, .9))
if arms: s('by', p0[:, 1] - .3); s('bz', .55); s('elbow', .3)
SL = dict(hx=.004, hy=.3, hz=.8, lean=.02, roll=.008, turn=.012, bLy=2, bLz=.08, eL=.5, kL=.05, bRy=2, bRz=.08, eR=.5, kR=.05, head=.35, by=1, bz=1, elbow=.6)
MEAN = dict(lean=np.radians(o.lean), kL=.15, kR=.15, hz=.7, bz=.7, elbow=.4)
SM = dict(hx=.0015, hy=.0025, hz=.0025, lean=.010, roll=.004, turn=.005, bLy=.02, bLz=.012, eL=.05, kL=.012, bRy=.02, bRz=.012, eR=.05, kR=.012, head=.02, by=.004, bz=.004, elbow=.03)
if o.feet == 'level': SL.update(eL=.002, eR=.002, bLz=.0004, bRz=.0004, kL=.05, kR=.05)
SL, ML, SM = (np.array([D.get(n, 0) for n in L]) for D in (SL, MEAN, SM))
def unit(v): return v / np.linalg.norm(v, axis=-1, keepdims=True)
def middle(A, B, a, b, hint):
    u = B - A; r = np.linalg.norm(u, axis=-1, keepdims=True); u = u / r; r = np.minimum(r, (a + b) * .9995); w = unit(hint - (hint * u).sum(-1, keepdims=True) * u)
    c = np.clip((a * a + r * r - b * b) / (2 * a * r), -1, 1); return A + a * (c * u + np.sqrt(np.maximum(1 - c * c, 1e-9)) * w)
def v(X, Y, Z): return np.stack(np.broadcast_arrays(X, Y, Z), -1).astype(float)
def joints(x):
    g = dict(zip(K, x[:nG])); p = x[nG:].reshape(N, nL); q = {n: p[:, i] for n, i in ix.items()}; hc = p[:, :3]; o1 = np.ones(N)
    a, r, t = q['lean'], q['roll'], q['turn']                                                               # the pelvis: turn, lean, roll (small)
    X = unit(v(np.cos(t) * o1, np.sin(t), -r)); up = v(r, -np.sin(a), np.cos(a)); up = unit(up - (up * X).sum(-1, keepdims=True) * X); fw = np.cross(X, up) * -1; mid = hc + g['trunk'] * up
    A, k, h = {}, {}, {}; gap = []
    for i, sx in (('L', 1), ('R', -1)):
        e = q['e' + i]; A[i] = v(sx * g['ax'], q[f'b{i}y'] + .105 * np.cos(e) - .061 * np.sin(e), q[f'b{i}z'] + .012 + .061 * np.cos(e) + .105 * np.sin(e))
        h[i] = hc + sx * g['hipw'] * X; s_ = q['k' + i]; k[i] = middle(h[i], A[i], TH * g['thigh'], SH * g['shank'], v(sx * np.sin(s_), -np.cos(s_), 0 * s_)); gap.append(np.linalg.norm(h[i] - A[i], axis=-1) - TH * g['thigh'] - SH * g['shank'])
    sh = {1: mid + g['shw'] * X, -1: mid - g['shw'] * X}
    if arms:
        e = q['elbow'][:, None]; wr = {s: v(s * g['gripw'], q['by'], q['bz'] + .085) for s in (1, -1)}; el = {s: middle(sh[s], wr[s], UP * g['upper'], FO * g['fore'], -fw + s * X * np.sin(e)) for s in (1, -1)}
        gap += [np.linalg.norm(sh[s] - wr[s], axis=-1) - UP * g['upper'] - FO * g['fore'] for s in (1, -1)]
    else: wr = el = sh
    hd = a * .5 + q['head']; hu, hf = v(0 * a, -np.sin(hd), np.cos(hd)), v(0 * a, -np.cos(hd), -np.sin(hd)); ear = mid + g['headup'] * hu; nose = ear - .015 * hu + g['headfwd'] * hf; E = np.array([.075, 0, 0])
    pts = np.stack([A['L'], A['R'], k['L'], k['R'], h['L'] + g['hipup'] * up, h['R'] + g['hipup'] * up, sh[1], sh[-1], el[1], el[-1], wr[1], wr[-1], ear + E, ear - E, nose], 1)
    return g, p, q, pts, np.stack(gap, 1)
def project(g, P):
    y = g['yaw']; at = np.array([g['dist'] * np.sin(y), -g['dist'] * np.cos(y), g['high']]); y2 = y + g['pan']; t = g['tilt']
    f = np.array([-np.sin(y2) * np.cos(t), np.cos(y2) * np.cos(t), np.sin(t)]); r = unit(np.cross(f, [0, 0, 1.])); u = np.cross(r, f); q = P - at; dep = q @ f
    return np.stack([cx + g['f'] * (q @ r) / dep, cy - g['f'] * (q @ u) / dep], -1)
near = np.array([1.5, 1.5, 1.3, 1.3, .8, .8, .9, .5, .9, .5, .9, .5, .5, .5, .5]); WJ = near if o.view >= 0 else near[[1, 0, 3, 2, 5, 4, 7, 6, 9, 8, 11, 10, 13, 12, 14]]
if not arms: C[:, 8:12] = 0
PX = .012 / px; g0, sg = (np.array([D[k] for k in K]) for D in (G, SG))
FIRM = np.array([1, 5, 1, 10, 3, 2] + [5] * (nG - 6))                                                       # the body has known proportions; the camera is free
def robust(r, k): return r / (1 + (r / k) ** 2) ** .25                                                     # grows as the root: few large steps are better than a constant slide
def res(x):
    g, p, q, P, gap = joints(x); r = robust((project(g, P) - Z) / PX, 3) * (C * WJ)[..., None]
    acc = (p[2:] - 2 * p[1:-1] + p[:-2]) / SM; b = (p - ML) / SL * .12
    B = p[:, [ix['bLy'], ix['bLz'], ix['bRy'], ix['bRz']]]; slide = robust(np.diff(B, axis=0) / .0008, 1) * .8
    ground = robust(p[:, [ix['bLz'], ix['bRz']]] / .006, 1) * .8                                              # a foot is on the floor if the picture permits it
    lo = np.concatenate([ground, np.minimum(0, p[:, [ix['bLz'], ix['bRz'], ix['eL'], ix['eR']]]) / .004, np.maximum(0, p[:, [ix['eL'], ix['eR']]] - 1.25) / .02, np.maximum(0, gap) / .004], 1)
    level = (q['bLy'] - q['bRy'])[:, None] / .02 / N ** .5 * (o.feet == 'level')
    return np.concatenate([r.reshape(N, -1), b, lo, level], 1).ravel(), np.concatenate([acc.ravel(), slide.ravel()]), np.append((x[:nG] - g0) / sg * FIRM, np.log(x[5] / x[1] / (f0 / dist)) / .001)
fun = lambda x: np.concatenate(res(x)); x0 = np.r_[g0, p0.ravel()]; R = res(x0); per = len(R[0]) // N; m = sum(map(len, R)); S = lil_matrix((m, len(x0)), dtype=int); S[:N * per, :nG] = 1; S[m - nG - 1:m - 1, :nG] = np.eye(nG, dtype=int); S[m - 1, [1, 5]] = 1
for k in range(N): S[k * per:(k + 1) * per, nG + k * nL:nG + (k + 1) * nL] = 1
at = N * per
for k in range(N - 2):
    for i in range(nL): S[at + k * nL + i, [nG + (k + t) * nL + i for t in range(3)]] = 1
at += (N - 2) * nL
for k in range(N - 1):
    for i, n in enumerate(('bLy', 'bLz', 'bRy', 'bRz')): S[at + k * 4 + i, [nG + (k + t) * nL + ix[n] for t in range(2)]] = 1
XS = np.r_[sg, np.tile(np.array([dict(hx=.02, hy=.05, hz=.05).get(n, .06 if n[0] == 'b' else .2) for n in L]), N)]
def solve(x, steps=60):
    """Levenberg-Marquardt with a direct sparse solution: each picture touches only its neighbours, so this is fast."""
    S1 = S.tocsr(); group = group_columns(S1); lam = 1e-2; f = fun(x); cost = f @ f / 2
    for n in range(steps):
        J = approx_derivative(fun, x, method='2-point', f0=f, sparsity=(S1, group)).tocsc() @ diags(XS); A = (J.T @ J).tocsc(); b = J.T @ f; D0 = diags(A.diagonal() + 1e-6); old = cost
        for _ in range(8):
            y = x - XS * splu((A + lam * D0).tocsc()).solve(b); f1 = fun(y); c = f1 @ f1 / 2
            if c < cost: x, f, cost, lam = y, f1, c, lam * .2; break
            lam *= 5
        if old - cost < 1e-4 * old: break
    return x, cost, n + 1
xb, cost, steps = solve(x0); g, p, q, P, gap = joints(xb); Q = project(g, P); e = np.linalg.norm(Q - Z, axis=-1) * g['dist'] / g['f'] * 100; ok = C > .1
print(f'leg {leg:.0f} pixels'); print(f'cost {cost:.0f} after {steps} steps;', {k: round(float(np.degrees(v)) if k in ('yaw', 'pan', 'tilt') else float(v), 3) for k, v in g.items()})
for i, n in enumerate(NAMES):
    if ok[:, i].any() and (arms or not 8 <= i < 12): print(f'  {n:24s} seen {ok[:, i].mean() * 100:3.0f}%  distance median {np.median(e[ok[:, i], i]):4.1f} cm, worst {e[ok[:, i], i].max():4.1f} cm')
def bend(a, b, c): u, w = unit(b - a), unit(c - b); return np.degrees(np.arccos(np.clip((u * w).sum(-1), -1, 1)))
kL, kR = bend(P[:, 4] - 0, P[:, 2], P[:, 0]), bend(P[:, 5], P[:, 3], P[:, 1]); D = np.degrees
json.dump(dict(fps=d['fps'], width=W, height=H, centre=[cx, cy], camera={k: float(g[k]) for k in ('yaw', 'dist', 'high', 'pan', 'tilt', 'f')}, person={k: float(g[k]) for k in K[6:]}, names=NAMES, swap=o.swap, first=o.a,
     frames=[dict(hip=[float(t) for t in p[k, :3]], lean=float(D(q['lean'][k])), roll=float(D(q['roll'][k])), turn=float(D(q['turn'][k])), head=float(D(q['head'][k])), kneeL=float(kL[k]), kneeR=float(kR[k]),
                  **{n + i: ([0, float(q[f'b{i}y'][k]), float(q[f'b{i}z'][k])] if n == 'ball' else float(D(q[('e' if n == 'heel' else 'k') + i][k]))) for i in 'LR' for n in ('ball', 'heel', 'splay')},
                  **(dict(bar=[0, float(q['by'][k]), float(q['bz'][k])], elbow=float(D(q['elbow'][k]))) if arms else {}), joints=[[round(float(t), 4) for t in j] for j in P[k]], sure=[round(float(t), 2) for t in C[k]]) for k in range(N)]), open(o.out, 'w'))
for k in range(0, N, max(1, N // 16)): print(k, 'hip %.2f %.2f lean %.0f | L y %.2f z %.2f heel %.0f knee %.0f | R y %.2f z %.2f heel %.0f knee %.0f' % (q['hy'][k], q['hz'][k], D(q['lean'][k]), q['bLy'][k], q['bLz'][k], D(q['eL'][k]), kL[k], q['bRy'][k], q['bRz'][k], D(q['eR'][k]), kR[k]), *(('bar %.2f %.2f' % (q['by'][k], q['bz'][k]),) if arms else ()))
