"""Writes the anatomy figure for the app's live 3D view:  blender -b --factory-startup out/anatomy.blend --python export_figure.py
Output iOS/Heat/Figure/figure.bin:  "HEATFIG1", uint32 header length, JSON header, then the arrays (little endian).
Positions are int16 over the bounding box, normals int8, u = tendon 0..255, v = ambient light 0..255 (baked here: it makes the
grooves between the muscles dark, also in the simple light of a phone). Blender axes: z up, y back."""
import bpy, json, os, struct, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from rigkit import GROUPS
OUT = os.path.normpath(os.path.join(HERE, "../../iOS/Heat/Figure")); os.makedirs(OUT, exist_ok=True)
rig = bpy.data.objects["Human.rig"]; sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.device = 'CPU'
if not sc.world: sc.world = bpy.data.worlds.new("W")
sc.world.light_settings.distance = 0.06
objs = [bpy.data.objects["Human"], bpy.data.objects["Skeleton"]]
for o in objs:
    c = o.data.color_attributes.new("ao", 'BYTE_COLOR', 'POINT'); o.data.color_attributes.active_color = c
    if not o.data.materials: o.data.materials.append(bpy.data.materials.new("M"))
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.bake(type='AO', target='VERTEX_COLORS'); print("AO", o.name, flush=True)
used = [b.name for b in rig.data.bones if any(b.name in o.vertex_groups for o in objs)]
bi = {n: i for i, n in enumerate(used)}
head = {"bones": used, "bind": [[x for r in rig.data.bones[n].matrix_local for x in r] for n in used], "meshes": []}
blob = bytearray()
def put(a):
    while len(blob) % 4: blob.append(0)
    at = len(blob); blob.extend(a.tobytes()); return at
for o in objs:
    me = o.data; n = len(me.vertices); me.calc_loop_triangles()
    P = np.empty(n * 3, 'f4'); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
    N = np.empty(n * 3, 'f4'); me.vertices.foreach_get("normal", N); N = N.reshape(-1, 3)
    ten = np.empty(n, 'f4'); me.attributes["tendon"].data.foreach_get("value", ten)
    ao = np.empty(n * 4, 'f4'); me.color_attributes["ao"].data.foreach_get("color_srgb", ao); ao = ao.reshape(-1, 4)[:, 0]
    grp = np.empty(n, 'i4'); me.attributes["group"].data.foreach_get("value", grp)
    I = np.zeros((n, 4), 'u1'); W = np.zeros((n, 4), 'f4'); names = [g.name for g in o.vertex_groups]
    for v in me.vertices:
        gs = sorted(((g.weight, bi[names[g.group]]) for g in v.groups if names[g.group] in bi), reverse=True)[:4]
        for k, (w, b) in enumerate(gs): I[v.index, k] = b; W[v.index, k] = w
    W /= np.maximum(W.sum(1, keepdims=True), 1e-6)
    T = np.empty(len(me.loop_triangles) * 3, 'i4'); me.loop_triangles.foreach_get("vertices", T); T = T.reshape(-1, 3)
    lo, hi = P.min(0), P.max(0); tg = grp[T[:, 0]]
    parts = []
    for g in sorted(set(tg.tolist())):
        t = T[tg == g]
        parts.append({"group": GROUPS[g] if 0 <= g < len(GROUPS) else ("bone" if g == -2 else "other"), "at": put(t.astype('<u4')), "triangles": len(t)})
    q = np.round((P - lo) / (hi - lo) * 65535).astype('<u2')
    head["meshes"].append({"name": o.name, "vertices": n, "low": lo.tolist(), "high": hi.tolist(), "positions": put(q),
        "normals": put(np.round(N * 127).astype('i1')), "uv": put(np.stack([np.clip(ten, 0, 1) * 255, np.clip(ao, 0, 1) * 255], 1).astype('u1')),
        "bones": put(I), "weights": put(np.round(W * 255).astype('u1')), "parts": parts})
    print("EXPORT", o.name, n, len(T), "ao mean", ao.mean())
h = json.dumps(head).encode()
while (len(h) + 12) % 4: h += b" "
with open(os.path.join(OUT, "figure.bin"), "wb") as f: f.write(b"HEATFIG1" + struct.pack("<I", len(h)) + h + bytes(blob))
print("SAVED", len(used), "bones", round((len(h) + len(blob)) / 1e6, 1), "MB")
