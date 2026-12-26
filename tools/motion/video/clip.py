#!/usr/bin/env python3
"""Trim and zoom:  clip.py <video> <flat track.json> <start s> <end s> <out.mp4> [margin, default 0.35 of the body]
One fixed box around the person for the full clip, so that the zoom adds no movement. The height becomes 960 pixels."""
import json, subprocess, sys
video, track, a, b, out = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4]), sys.argv[5]; m = float(sys.argv[6]) if len(sys.argv) > 6 else .35
d = json.load(open(track)); P = [p for f in d['frames'] if a <= f['t'] <= b for p in f['p2'].values() if p[2] > .3]
x0, x1, y0, y1 = min(p[0] for p in P), max(p[0] for p in P), min(p[1] for p in P), max(p[1] for p in P); g = m * (y1 - y0)
x0, x1, y0, y1 = max(0, x0 - g), min(d['width'], x1 + g), max(0, y0 - g * .6), min(d['height'], y1 + g * .4)
w, h, x, y = (int(v) // 2 * 2 for v in (x1 - x0, y1 - y0, x0, y0))
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-threads', '2', '-ss', str(a), '-to', str(b), '-i', video, '-vf', f'crop={w}:{h}:{x}:{y},scale=-2:960', '-an', '-c:v', 'libx264', '-crf', '14', '-pix_fmt', 'yuv420p', out], check=True)
print(f'CLIP {b - a:.2f} s, box {w} x {h} at {x},{y} of {d["width"]} x {d["height"]}')
