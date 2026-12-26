"""The realistic body of the Body tab.  Run:  blender -b --python body_figure.py     (needs the MPFB extension; body: MakeHuman, CC0)
Writes iOS/Heat/Figure/body.bin. The same points for all shapes:
  shapes    for each sex: muscle low/high x fat low/middle/high (MakeHuman's own shapes), all in one pose and one height
  relief    how far the real muscles (figure.bin, Z-Anatomy) stand out from the smooth surface: the definition of a lean body
  stations  where the tape goes; how much each point follows each tape number, and the middle of its body part
Writes bodyskin.bin too: how the points of this body follow the bones of the exercise figure (figure.bin), so that the user's
body can do the movements. SKIN_ONLY=1 writes only that file.
The app mixes the shapes from body fat and lean mass, adds the relief by body fat, and scales the parts to the measured numbers."""
import bpy, json, os, struct, sys, math
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
HERE = os.path.dirname(os.path.abspath(__file__)); FIG = os.path.normpath(os.path.join(HERE, "../../iOS/Heat/Figure"))
MUSCLE, WEIGHT = (0.35, 1.0), (0.18, 0.50, 0.98)
AGE, H = 0.5, 0.55
def human(sex, muscle, weight, proportions):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    m = TargetService.get_default_macro_info_dict(); m.update(gender=1.0 if sex == "male" else 0.0, age=AGE, muscle=muscle, weight=weight, proportions=proportions, height=H)
    b = HumanService.create_human(scale=0.1, macro_detail_dict=m); rig = HumanService.add_builtin_rig(b, "default_no_toes"); TargetService.bake_targets(b)
    me = b.data; gi = {g.name: g.index for g in b.vertex_groups}; body = gi["body"]
    keep = np.array([any(g.group == body for g in v.groups) for v in me.vertices]); idx = -np.ones(len(keep), int); idx[keep] = np.arange(keep.sum())
    co = np.empty(len(keep) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)[keep]
    faces = [tuple(idx[i] for i in p.vertices) for p in me.polygons if all(keep[i] for i in p.vertices)]
    bones = {x.name: (np.array(x.head_local), np.array(x.tail_local)) for x in rig.data.bones}
    names = {g.index: g.name for g in b.vertex_groups}
    w = [{names[g.group]: g.weight for g in v.groups if names[g.group] in bones} for v, k in zip(me.vertices, keep) if k]
    return co, faces, bones, w
def subdivided(co, faces):
    me = bpy.data.meshes.new("x"); me.from_pydata(co.tolist(), [], faces); o = bpy.data.objects.new("x", me); bpy.context.scene.collection.objects.link(o)
    s = o.modifiers.new("s", 'SUBSURF'); s.levels = 1; ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); em = ev.to_mesh(); em.calc_loop_triangles()
    P = np.empty(len(em.vertices) * 3); em.vertices.foreach_get("co", P); N = np.empty(len(em.vertices) * 3); em.vertices.foreach_get("normal", N)
    T = np.empty(len(em.loop_triangles) * 3, int); em.loop_triangles.foreach_get("vertices", T); E = np.empty(len(em.edges) * 2, int); em.edges.foreach_get("vertices", E)
    r = P.reshape(-1, 3).copy(), N.reshape(-1, 3).copy(), T.reshape(-1, 3).copy(), E.reshape(-1, 2).copy(); ev.to_mesh_clear(); return r
def spread(x, E, n, rounds):
    deg = np.bincount(E.ravel(), minlength=n).astype(float); x = x.astype(float).copy()
    for _ in range(rounds):
        s = np.bincount(E[:, 0], x[E[:, 1]], n) + np.bincount(E[:, 1], x[E[:, 0]], n); x = .5 * x + .5 * s / np.maximum(deg, 1)
    return x

shapes, bones, base = {}, {}, {}
for sex in ("male", "female"):
    for i, m in enumerate(MUSCLE):
        for j, w in enumerate(WEIGHT):
            co, faces, bn, wt = human(sex, m, w, 0.75 if sex == "male" else 0.65)
            P, N, T, E = subdivided(co, faces); z0 = P[:, 2].min(); k = 1.75 / (P[:, 2].max() - z0)          # all at 1.75 m; the app scales to the user's height
            P = (P - [0, 0, z0]) * k; shapes[sex, i, j] = P; bones[sex, i, j] = {n: ((a - [0, 0, z0]) * k, (b - [0, 0, z0]) * k) for n, (a, b) in bn.items()}
            if (sex, i, j) == ("male", 1, 0): base = dict(N=N, T=T, E=E, w=wt, co=co, n0=len(co))
            print("SHAPE", sex, m, w, len(P), flush=True)
n = len(shapes["male", 0, 0]); T, E = base["T"], base["E"]
mean = {s: sum(shapes[s, i, j] for i in (0, 1) for j in (0, 1)) / 4 for s in ("male", "female")}

# ---------- relief: put the real muscles into the pose of this body, then measure how far they stand out ----------
f = open(os.path.join(FIG, "figure.bin"), "rb").read(); hn = struct.unpack("<I", f[8:12])[0]; hd = json.loads(f[12:12 + hn]); B0 = 12 + hn
def arr(at, c, t): return np.frombuffer(f, t, c, B0 + at)
ref = bones["male", 1, 0]; rest = {b: np.array(m).reshape(4, 4) for b, m in zip(hd["bones"], hd["bind"])}
anat = json.load(open(os.path.join(HERE, "out", "rig_bones.json")))                              # head and tail of each bone of the anatomy rig
HALF = {"half_hip": ("pelvis", "upperleg01"), "half_knee": ("upperleg02", "lowerleg01"), "half_ankle": ("lowerleg02", "foot"),
        "half_shoulder": ("shoulder01", "upperarm01"), "half_elbow": ("upperarm02", "lowerarm01"), "half_wristhalf": ("lowerarm02", "wrist")}
def mat(b, ref=ref):
    if b.startswith("half_"):
        a, c = HALF[b[:-2]]; return (mat(a + b[-2:], ref) + mat(c + b[-2:], ref)) / 2
    if b not in ref or b not in anat: return mat("spine02", ref)
    (h0, t0), (h1, t1) = [np.array(x) for x in anat[b]], ref[b]; d0, d1 = t0 - h0, t1 - h1; l0, l1 = np.linalg.norm(d0), np.linalg.norm(d1)
    R = np.array(Vector(d0).normalized().rotation_difference(Vector(d1).normalized()).to_matrix()); u = d0 / l0
    if b.startswith(("spine", "root", "pelvis", "clavicle", "shoulder", "neck", "head", "breast")): R = np.eye(3)       # the trunk only moves and stretches
    S = np.eye(3) * 1.04 + np.outer(u, u) * (np.clip(l1 / l0, .8, 1.3) - 1.04)
    M = np.eye(4); M[:3, :3] = R @ S; M[:3, 3] = h1 - M[:3, :3] @ h0; return M
mats = np.array([mat(b) for b in hd["bones"]]); V, F, FG, groups, base_i = [], [], [], [], 0; VI, VW = [], []
for m in hd["meshes"]:
    c = m["vertices"]; lo, hi = np.array(m["low"]), np.array(m["high"]); P = arr(m["positions"], c * 3, "<u2").reshape(-1, 3) / 65535 * (hi - lo) + lo
    I = arr(m["bones"], c * 4, "u1").reshape(-1, 4); W = arr(m["weights"], c * 4, "u1").reshape(-1, 4) / 255; W = W / W.sum(1, keepdims=True); Q = np.zeros((c, 3)); h = np.c_[P, np.ones(c)]
    for k in range(4): Q += W[:, k, None] * np.einsum("nij,nj->ni", mats[I[:, k]], h)[:, :3]
    V.append(Q); VI.append(I); VW.append(W)
    for p in m["parts"]:
        F.append(arr(p["at"], p["triangles"] * 3, "<u4").reshape(-1, 3) + base_i); groups.append(p["group"]); FG.append(np.full(p["triangles"], len(groups) - 1))
    base_i += c
V, F, FG = np.concatenate(V), np.concatenate(F), np.concatenate(FG); tree = BVHTree.FromPolygons(V.tolist(), F.tolist())

# ---------- skin weights: each point of the body follows the bones of the muscles that are nearest to it ----------
from mathutils.kdtree import KDTree
VI, VW = np.concatenate(VI), np.concatenate(VW); kd = KDTree(len(V))
for i, q in enumerate(V): kd.insert(q, i)
kd.balance(); D = np.zeros((n, len(hd["bones"])))
for i, q in enumerate(shapes["male", 1, 0]):
    for _, j, dist in kd.find_n(q, 8): np.add.at(D[i], VI[j], VW[j] / (dist + .004))
D /= D.sum(1, keepdims=True)
for k in range(D.shape[1]):
    if D[:, k].any(): D[:, k] = spread(D[:, k], E, n, 10)
sb = np.argsort(-D, 1)[:, :4]; sw = np.take_along_axis(D, sb, 1); print("SKIN kept", np.percentile(sw.sum(1), [0, 1, 50])); sw /= sw.sum(1, keepdims=True)
sblob = bytearray(); shead = dict(vertices=n, bones=hd["bones"], index=0, weight=0, inverse={})
sblob += sb.astype("u1").tobytes(); shead["weight"] = len(sblob); sblob += np.round(sw * 255).astype("u1").tobytes()
for (s_, i, j), bn in bones.items():
    shead["inverse"][f"{s_}-{i}-{j}"] = len(sblob); sblob += np.array([np.linalg.inv(mat(b, bn)) for b in hd["bones"]]).astype("<f4").tobytes()      # rows; from this body to the figure
h = json.dumps(shead).encode()
while (len(h) + 12) % 4: h += b" "
open(os.path.join(FIG, "bodyskin.bin"), "wb").write(b"HEATSKN1" + struct.pack("<I", len(h)) + h + bytes(sblob)); print("SAVED skin", round(len(sblob) / 1e6, 2), "MB", flush=True)
if os.environ.get("SKIN_ONLY"): sys.exit(0)
P = shapes["male", 1, 0]; N = base["N"]; d = np.full(n, np.nan); gid = np.full(n, -1)
for i in range(n):
    q, _, fi, dist = tree.ray_cast(Vector(P[i] + N[i] * .035), Vector(-N[i]), .085)
    if q is not None: d[i] = .035 - dist; gid[i] = FG[fi]                                                  # + = the muscle is outside the skin of the model here
hit = ~np.isnan(d); print("RELIEF hits", hit.mean(), "distance", np.nanpercentile(d, [5, 50, 95]))
w = spread(hit.astype(float), E, n, 14); d0 = spread(np.where(hit, d, 0), E, n, 14) / np.maximum(w, 1e-3); d = np.where(hit, d, d0)
d = spread(d, E, n, 1); big = spread(d, E, n, 90); rel = np.clip(d - big, -.012, .012)
bz = lambda a: ref[a][0]; x = np.abs(P[:, 0])
def st(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
wrist, ankle, neck = bz("wrist.L"), bz("foot.L"), bz("neck01")
along = (P * [np.sign(1), 1, 1]); arm = np.array([abs(wrist[0]) - .02, 0, 0])
mask = (1 - st(neck[2] + .03, neck[2] + .10, P[:, 2])) * st(ankle[2] + .03, ankle[2] + .10, P[:, 2]) * (1 - st(wrist[0] - .06, wrist[0] - .01, x))
sz, hz = bz("upperarm01.L")[2], bz("upperleg01.L")[2]; px, pz = P[:, 0], P[:, 2]; front = N[:, 1] < -.15
on_arm = np.zeros(n)
for sg in (1, -1):
    for a_, b_ in ((bz("upperarm01.L"), bz("lowerarm01.L")), (bz("lowerarm01.L"), bz("wrist.L"))):
        a_, b_ = a_ * [sg, 1, 1], b_ * [sg, 1, 1]; dd = b_ - a_; tt = np.clip(((P - a_) @ dd) / (dd @ dd), 0, 1); on_arm = np.maximum(on_arm, (np.linalg.norm(P - (a_ + tt[:, None] * dd), axis=1) < .07) & (np.abs(px) > a_[0] * sg - .01))
trunk_ = spread((1 - on_arm) * (pz > hz + .03), E, n, 8)
rel = rel * (1 - trunk_) + .45 * spread(rel, E, n, 5) * trunk_
# lines at the borders between two muscle groups
named = np.array([g not in ("bone", "other") for g in groups] + [False])[gid]
cut = named[E[:, 0]] & named[E[:, 1]] & (gid[E[:, 0]] != gid[E[:, 1]]); b_ = np.zeros(n); np.maximum.at(b_, E[cut].ravel(), 1.0)
rel -= .0042 * np.minimum(1, 1.7 * spread(spread(b_, E, n, 4), E, n, 1)) * (1 - .25 * trunk_)
# abs and the lower edge of the chest (the model has them, but under a sheet of tendon): drawn by rule
G_ = lambda x, m, w: np.exp(-((x - m) / w) ** 2)
def ss(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
ax_ = np.abs(px); navel = hz + .125; top_ = sz - .200; half = np.interp(pz, [hz + .02, navel, top_], [.045, .068, .074])
box = ss(hz + .03, hz + .06, pz) * (1 - ss(top_ - .01, top_ + .015, pz)) * (1 - ss(half - .004, half + .014, ax_)) * front
packs = .0035 - .0065 * G_(ax_, 0, .007) - .0060 * G_(ax_, half, .009)
for z_, w_ in ((navel + .003, .8), (navel + .058, 1), (navel + .110, 1)): packs -= .0055 * w_ * G_(pz, z_ + .10 * ax_, .007) * (ax_ > .004)
near = spread(box, E, n, 2); rel = rel * (1 - near) + packs * near
low_ = np.interp(ax_, [0, .03, .085, .125, .150], [sz - .185, sz - .200, sz - .200, sz - .165, sz - .105])
pec = front * (ax_ < .150) * (pz < sz - .03) * (pz > sz - .24) * (1 - on_arm)
chest_ = .0050 * ss(0, .035, pz - low_) * (1 - ss(.09, .14, pz - low_)) - .0065 * G_(pz, low_ - .004, .010) - .0055 * G_(ax_, 0, .008) * (pz > low_)
near = spread(pec.astype(float), E, n, 4); rel = rel + chest_ * near
rel = np.clip(rel, -.012, .012) * mask; print("RELIEF", np.percentile(rel, [1, 10, 50, 90, 99]))
# a neutral face: the figure is not a portrait
face = st(neck[2] + .07, neck[2] + .10, P[:, 2]) * (P[:, 1] < bz("head")[1])
for q in shapes.values():
    for c_ in range(3): q[:, c_] += (spread(q[:, c_], E, n, 9) - q[:, c_]) * face

# ---------- stations of the tape ----------
def seg(b): return ref[b]
def lerp(a, b, t): return a + (b - a) * t
S = {}                                                              # name: (point, direction of the part, reach along it)
hipj, knee, sh, el = bz("upperleg01.L"), bz("lowerleg01.L"), bz("upperarm01.L"), bz("lowerarm01.L"); H175 = P[:, 2].max()
trunk = lambda z, r: (np.array([0, 0, z]), np.array([0, 0, 1.]), r)
S["neck"] = trunk(neck[2] + .035, .05); S["shoulders"] = trunk(sh[2] - .035, .055); S["chest"] = trunk(sh[2] - .135, .075)
S["waist"] = trunk(hipj[2] + .135, .085); S["hips"] = trunk(hipj[2] - .03, .085)
for s, sg in (("left", 1), ("right", -1)):
    f_ = np.array([sg, 1, 1.])
    for nm, a, b, t, r in (("Arm", sh, el, .55, .10), ("Forearm", el, wrist, .28, .09), ("Thigh", hipj, knee, .45, .15), ("Calf", knee, ankle, .30, .12)):
        a_, b_ = a * f_, b * f_; S[s + nm] = (lerp(a_, b_, t), (b_ - a_) / np.linalg.norm(b_ - a_), r)
names = list(S); limb_of = {"Arm": ("upperarm", "half_shoulder"), "Forearm": ("lowerarm",), "Thigh": ("upperleg",), "Calf": ("lowerleg",)}
# which points belong to an arm: outside of the armpit line in this pose
armline = [(sh * [sg, 1, 1], wrist * [sg, 1, 1]) for sg in (1, -1)]
def near_axis(P, a, b): d = b - a; t = np.clip(((P - a) @ d) / (d @ d), 0, 1); return np.linalg.norm(P - (a + t[:, None] * d), axis=1), t
W = np.zeros((n, len(names))); inarm = {}
for sg, side in ((1, "left"), (-1, "right")):
    s1, w1 = armline[0 if sg == 1 else 1]; e1 = el * [sg, 1, 1]; r1, t1 = near_axis(P, s1, e1); r2, t2 = near_axis(P, e1, w1)
    ar = np.minimum(r1, r2) < .085; ar &= (P[:, 0] * sg > sh[0] - .005); ar &= ~((P[:, 0] * sg < sh[0] + .05) & (P[:, 2] < sh[2] - .11)); inarm[side] = spread(ar.astype(float), E, n, 3)
arms = np.clip(inarm["left"] + inarm["right"], 0, 1)
for k, nm in enumerate(names):
    c, u, r = S[nm]; t = (P - c) @ u; g = np.exp(-(t / r) ** 2 * 1.2)
    if nm.startswith(("left", "right")):
        side = "left" if nm.startswith("left") else "right"; sg = 1 if side == "left" else -1
        W[:, k] = g * (inarm[side] if nm.endswith(("Arm", "Forearm")) else (1 - arms) * (P[:, 0] * sg > 0) * (P[:, 2] < hipj[2] - .02))
    elif nm == "shoulders": W[:, k] = g * np.where(arms > 0, np.exp(-np.maximum(0, sh[2] - .10 - P[:, 2]) / .04), 1)
    else: W[:, k] = g * (1 - arms)
for k in range(len(names)): W[:, k] = spread(W[:, k], E, n, 4)
s = W.sum(1); W /= np.maximum(s, 1)[:, None]
P0 = shapes["male", 1, 0]
def girth(P, nm):
    """The tape: the hull around the body part. The loop runs through the same skin points in all shapes."""
    c, u, r = S[nm]; k = names.index(nm); t = (P0 - c) @ u; a = Vector(u).orthogonal().normalized(); b = Vector(u).cross(a); a, b = np.array(a), np.array(b)
    ok = np.ones(n, bool) if nm == "shoulders" else (W[:, k] > .25) & ((arms < .3) if nm in ("neck", "chest", "waist", "hips") else True); pts = []
    e = E[(t[E[:, 0]] * t[E[:, 1]] < 0) & ok[E[:, 0]] & ok[E[:, 1]]]
    for i, j in e: q = P[i] + (P[j] - P[i]) * t[i] / (t[i] - t[j]); pts.append(((q - c) @ a, (q - c) @ b))
    from mathutils.geometry import convex_hull_2d
    h = [pts[i] for i in convex_hull_2d(pts)]; return sum(math.dist(p, q) for p, q in zip(h, h[1:] + h[:1])) * 100
G = {f"{s}-{i}-{j}": [round(girth(shapes[s, i, j], nm), 2) for nm in names] for (s, i, j) in shapes}
for k, g in G.items(): print("GIRTH", k, dict(zip(names[:9], g[:9])))
# middle of the part for each point (the scale goes out from there)
C = np.zeros((n, 3)); tw = np.maximum(W.sum(1), 1e-6)
for k, nm in enumerate(names):
    c, u, r = S[nm]
    if nm in ("neck", "shoulders", "chest", "waist", "hips"): mid = np.c_[np.zeros(n), np.interp(P[:, 2], [hipj[2], sh[2]], [hipj[1], sh[1]]) if nm != "neck" else np.full(n, neck[1]), P[:, 2]]
    else: mid = c + np.outer((P - c) @ u, u)
    C += W[:, k, None] * mid
C = np.where(W.sum(1, keepdims=True) > 1e-4, C / tw[:, None], P)
# clothes: shorts for both, a top for the female figure. The value goes slowly through 0.5 at the edge: then the edge is a clean line.
z = P[:, 2]; low = lerp(hipj, knee, .42)[2]; ax = np.abs(P[:, 0])
edge = lambda *d: np.clip(.5 + np.minimum.reduce(d) / .05, 0, 1)
shorts = edge(z - low, hipj[2] + .080 - z, .27 - ax)
strap = np.minimum(sh[2] - .045 - z, .5) if False else (sh[2] - .075 - z)
top = edge(z - (sh[2] - .245), strap, np.where(arms > .5, -.05, .05))
top = spread(top, E, n, 3)
blob = bytearray()
def put(a):
    while len(blob) % 4: blob.append(0)
    at = len(blob); blob.extend(np.ascontiguousarray(a).tobytes()); return at
top4 = np.argsort(-W, 1)[:, :3]; w3 = np.take_along_axis(W, top4, 1)
allp = np.concatenate(list(shapes.values())); lo, hi = allp.min(0), allp.max(0)
head = dict(vertices=n, triangles=len(T), height=1.75, stations=names, muscle=MUSCLE, weight=WEIGHT, low=lo.tolist(), high=hi.tolist(), girths=G,
            index=put(T.astype("<u4")), shapes={f"{s}-{i}-{j}": put(np.round((q - lo) / (hi - lo) * 65535).astype("<u2")) for (s, i, j), q in shapes.items()},
            relief=put(np.round(rel / .012 * 127).astype("i1")), reliefScale=.012, station=put(top4.astype("u1")), stationWeight=put(np.round(w3 * 255).astype("u1")),
            middle=put(C.astype("<f4")), clothes=put(np.stack([shorts, top], 1).astype("f4").__mul__(255).round().astype("u1")))
h = json.dumps(head).encode()
while (len(h) + 12) % 4: h += b" "
open(os.path.join(FIG, "body.bin"), "wb").write(b"HEATBOD1" + struct.pack("<I", len(h)) + h + bytes(blob)); print("SAVED", round((len(h) + len(blob)) / 1e6, 1), "MB")
