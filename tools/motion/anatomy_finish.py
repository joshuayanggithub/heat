"""Second step of the anatomy figure (after anatomy.py); changes out/anatomy.blend in place:
  blender -b --factory-startup out/anatomy.blend --python anatomy_finish.py
1. Small foot muscles that got the wrist bone by their name go to the foot bone.
2. The flat tendon sheets over the abdominals and the lower back are cut away, so that those muscles can be seen.
3. The long finger tendons beyond the knuckles are cut away: they cannot follow the finger joints. Foot muscles leave the forearm group."""
import bpy, bmesh, os
from mathutils.kdtree import KDTree
HERE = os.path.dirname(os.path.abspath(__file__))
import sys; sys.path.insert(0, HERE)
from rigkit import GROUPS
body = bpy.data.objects["Human"]; me = body.data; vg = {g.name: g for g in body.vertex_groups}
name = {g.index: g.name for g in body.vertex_groups}
moved = 0
for v in me.vertices:
    if v.co.z < 0.25:
        for g in list(v.groups):
            n = name[g.group]
            if n != "body" and not n.startswith(("foot", "lowerleg", "half_ankle")):
                w = g.weight; vg[n].remove([v.index]); vg["foot" + (".L" if v.co.x > 0 else ".R")].add([v.index], w, 'ADD'); moved += 1
# General check: no point may hang on a bone that is far from it in the rest pose.
rig = bpy.data.objects["Human.rig"].data.bones; far = {}
from mathutils.geometry import intersect_point_line
for ob in (body, bpy.data.objects["Skeleton"]):
    nm = {g.index: g.name for g in ob.vertex_groups}
    for v in ob.data.vertices:
        for g in v.groups:
            n = nm[g.group]
            if n == "body" or g.weight < .15: continue
            b = rig[n]; p, t = intersect_point_line(v.co, b.head_local, b.tail_local); t = max(0, min(1, t))
            d = (v.co - b.head_local.lerp(b.tail_local, t)).length
            if d > .22: far.setdefault((ob.name, n), []).append(round(d, 2))
print("FAR", {k: (len(x), max(x)) for k, x in far.items()})
grp = [x.value for x in me.attributes["group"].data]; ten = [x.value for x in me.attributes["tendon"].data]
def tree(m):
    ids = [i for i, g in enumerate(grp) if g == GROUPS.index(m)]
    t = KDTree(len(ids))
    for i in ids: t.insert(me.vertices[i].co, i)
    t.balance(); return t
fore, wrong = GROUPS.index("forearms"), 0
for i, v in enumerate(me.vertices):
    if grp[i] == fore and v.co.z < .55:
        grp[i] = GROUPS.index("shins") if v.co.z > .10 else -1; me.attributes["group"].data[i].value = grp[i]; wrong += 1
print("FINISH foot points out of the forearm group", wrong)
abs_, low = tree("abs"), tree("lowerBack")
cut = set()
def near_bone(p, n):
    b = rig[n]; q, t = intersect_point_line(p, b.head_local, b.tail_local); t = max(0, min(1, t)); return (p - b.head_local.lerp(b.tail_local, t)).length, t, n
hand = {s: [f"finger{f}-{k}.{s}" for f in range(1, 6) for k in (1, 2, 3)] + [f"metacarpal{k}.{s}" for k in range(1, 5)] for s in "LR"}
for v in me.vertices:
    if abs(v.co.x) > .2 and .6 < v.co.z < .84:
        d, t, n = min(near_bone(v.co, b) for b in hand["L" if v.co.x > 0 else "R"])
        if n.startswith("finger") and not n.startswith("finger1") and (t > .12 or "-1" not in n): cut.add(v.index)
print("FINISH finger tendons cut", len(cut))
for v in me.vertices:
    g = grp[v.index]
    if g == GROUPS.index("obliques") and abs(v.co.x) < 0.10 and abs_.find(v.co)[2] < 0.014: cut.add(v.index)
    if g in (GROUPS.index("lats"), GROUPS.index("upperBack"), GROUPS.index("traps")) and v.co.z < 1.25 and ten[v.index] > 0.35 and low.find(v.co)[2] < 0.03: cut.add(v.index)
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[bm.verts[i] for i in cut], context='VERTS')
bm.to_mesh(me); bm.free()
print("FINISH moved", moved, "cut", len(cut), "left", len(me.vertices))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "out", "anatomy.blend"))
