#!/usr/bin/env python3
"""measure.py <fit.json> <angles.log> <first>: the figure against the person, for each picture.
The bones have different lengths, so the check is the angle, not the place: knee, thigh, shin, trunk, upper arm (each as a direction in space)."""
import json, sys
import numpy as np
d = json.load(open(sys.argv[1])); first = int(sys.argv[3]); rows = {}
for l in open(sys.argv[2]):
    if l.startswith('ANGLE'): v = l.split()[1:]; rows[int(v[0])] = [float(x) for x in v[1:]]
J = {n: i for i, n in enumerate(d['names'])}; hipup = d['person']['hipup']; out = {}
def turn(u, v): u, v = np.array(u), np.array(v); return np.degrees(np.arccos(np.clip(u @ v / np.linalg.norm(u) / np.linalg.norm(v), -1, 1)))
for k in sorted(rows):
    f = d['frames'][first + k]; P = np.array(f['joints']); r = rows[k]; q = np.array(r[4:]).reshape(5, 2, 3); a = np.radians(f['lean']); up = np.array([0, -np.sin(a), np.cos(a)])
    for s, side in enumerate(('left', 'right')):
        A, K, H, S, E = (P[J[side + n]] for n in ('_foot_joint', '_leg_joint', '_upLeg_joint', '_shoulder_1_joint', '_forearm_joint')); H = H - hipup * up
        for n, u, v in (('shin', K - A, q[1, s] - q[0, s]), ('thigh', H - K, q[2, s] - q[1, s]), ('upper arm', E - S, q[4, s] - q[3, s])): out.setdefault(f'{n} {side}', []).append(turn(u, v))
        out.setdefault(f'knee bend {side}', []).append(abs(turn(K - A, H - K) - r[s]))
    m, h = q[3].mean(0), q[2].mean(0); out.setdefault('trunk', []).append(turn(up, m - h))
for n, v in out.items(): v = np.array(v); print(f'{n:18s} mean {v.mean():4.1f}  worst {v.max():4.1f} degrees at picture {int(v.argmax())}')
