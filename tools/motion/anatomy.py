"""Builds the anatomy figure: real separate muscles with tendons on a real skeleton, on a rig with the joint names of
the MakeHuman "default_no_toes" skeleton, so that rigkit.py and the exercise scripts can pose it. Saves out/anatomy.blend.
Run:  blender -b --factory-startup --disable-autoexec <Z-Anatomy Startup.blend> --python anatomy.py
Model: Z-Anatomy (CC BY-SA 4.0), based on BodyParts3D, (c) The Database Center for Life Science (CC BY 4.0).
Axes: +X is the figure's left, -Y is forward, +Z is up. Units: metres."""
import bpy, os, re, math
import numpy as np
from mathutils import Vector, Matrix
from mathutils.kdtree import KDTree

HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "out"); os.makedirs(OUT, exist_ok=True)
D = bpy.data.objects

# ---------- which muscles, and the muscle group of the app that each belongs to ----------
GROUPS = ["chest", "lats", "upperBack", "lowerBack", "frontDelts", "sideDelts", "rearDelts", "biceps", "triceps", "forearms",
          "abs", "obliques", "glutes", "quads", "hamstrings", "adductors", "abductors", "calves", "shins", "hipFlexors", "traps", "rotatorCuff", "subscapularis"]
SKIP = re.compile(r"intercostal|transversus|internal abdominal|multifidus|rotatores|semispinalis|spinalis (capitis|colli)|splenius|interspinal|"
                  r"intertransvers|levatores|rectus posterior|obliquus (sup|inf).* capitis|sphincter|coccyg|pubo|tendinous arch|"
                  r"retinaculum|aponeurosis|iliotibial|ligament|fascia of|bursa|longissimus (capitis|colli)|iliocostalis colli|gemellus|"
                  r"obturator|pyramidalis|subclavius|serratus posterior|interosse|lumbricals", re.I)
RULES = [("chest", r"pectoralis (major|minor)"), ("lats", r"latissimus|teres major"),
         ("traps", r"trapezius"), ("upperBack", r"rhomboid|levator scapulae"), ("lowerBack", r"iliocostalis|longissimus|spinalis thoracis|quadratus lumborum"),
         ("frontDelts", r"clavicular part of deltoid"), ("sideDelts", r"acromial part of deltoid"),
         ("rearDelts", r"spinal part of deltoid"), ("rotatorCuff", r"supraspinatus|infraspinatus|teres minor"), ("subscapularis", r"subscapularis"), ("biceps", r"biceps brachii|brachialis|coracobrachialis"),
         ("triceps", r"triceps brachii|anconeus"), ("abs", r"rectus abdominis"), ("obliques", r"external abdominal oblique|serratus anterior"),
         ("glutes", r"gluteus maximus"), ("abductors", r"gluteus (medius|minimus)|tensor fasciae|piriformis"),
         ("quads", r"rectus femoris|vastus"), ("hamstrings", r"biceps femoris|semitendinosus|semimembranosus"),
         ("adductors", r"adductor (magnus|longus|brevis|minimus)|gracilis|pectineus"), ("hipFlexors", r"psoas|iliacus|sartorius"),
         ("calves", r"gastrocnemius|soleus|calcaneal tendon|plantaris|popliteus|tibialis posterior|flexor (digitorum|hallucis) longus|fibularis (longus|brevis)"),
         ("shins", r"tibialis anterior|extensor (digitorum|hallucis) longus|fibularis tertius"),
         ("forearms", r"brachioradialis|carpi|digitorum (superf|prof)|extensor digit|pollicis longus|extensor (indicis|pollicis brevis)|palmaris longus|pronator|supinator")]
def group_of(name):
    for g, rx in RULES:
        if re.search(rx, name, re.I): return GROUPS.index(g)
    return -1

def colls(o): return {c.name for c in o.users_collection}
def side_of(name): return "L" if name.endswith(".l") else "R" if name.endswith(".r") else ""
muscles = [o for o in D if o.type == 'MESH' and "Muscles" in colls(o) and len(o.data.polygons) > 0 and not SKIP.search(o.name)
           and side_of(o.name) and not ("Muscles of head" in colls(o))
           and not ("Muscles of neck" in colls(o) and not re.search("trapezius|sternocleido|scalen|levator", o.name, re.I))]
BONE_SKIP = re.compile(r"cartilage of (nose|auric)|ethmoid|concha|lacrimal|incus|malleus|stapes|sinus|nasal|vomer|palatine|tooth|molar|canine|incisor|"
                       r"arytenoid|corniculate|cricoid|thyroid|hyoid|alar|sesamoid", re.I)
bones_src = [o for o in D if o.type == 'MESH' and "1: Skeletal system" in colls(o) and len(o.data.polygons) > 30
             and not re.search(r"\.[ijtg]$", o.name) and not BONE_SKIP.search(o.name)]
# the .r/.l side of the hand and foot parts is in the name too
print("PARTS", len(muscles), "muscles", len(bones_src), "bones")

# Everything else goes away first: Blender recalculates the whole scene for each part.
wanted = {o.name: o.matrix_world.copy() for o in muscles + bones_src}
bpy.data.batch_remove([o for o in D if o.name not in wanted])
for o in D:
    o.parent = None; o.constraints.clear(); o.modifiers.clear(); o.animation_data_clear(); o.matrix_world = wanted[o.name]
for c in list(bpy.data.collections): bpy.data.collections.remove(c)
clean = bpy.data.scenes.new("Figure")
bpy.context.window.scene = clean if bpy.context.window else clean
for sc_ in list(bpy.data.scenes):
    if sc_ != clean: bpy.data.scenes.remove(sc_)
print("CLEAN", len(D), flush=True)

def world_verts(o):
    n = len(o.data.vertices); a = np.empty(n * 3); o.data.vertices.foreach_get("co", a); a = a.reshape(-1, 3)
    m = np.array(o.matrix_world); return a @ m[:3, :3].T + m[:3, 3]
P = {o.name: world_verts(o) for o in bones_src}

def sphere(pts):
    A = np.c_[2 * pts, np.ones(len(pts))]; s = np.linalg.lstsq(A, (pts ** 2).sum(1), rcond=None)[0]
    return s[:3], math.sqrt(max(0, s[3] + (s[:3] ** 2).sum()))
J = {}
fe = P["Femur.l"]; zt = fe[:, 2].max(); top = fe[fe[:, 2] > zt - 0.075]; cand = top[top[:, 0] < top[:, 0].min() + 0.026]
J["hip"], r1 = sphere(cand)
low = fe[fe[:, 2] < fe[:, 2].min() + 0.035]; J["knee"] = np.array([(low[:, 0].min() + low[:, 0].max()) / 2, np.median(low[:, 1]), fe[:, 2].min() + 0.022])
ta = P["Talus.l"]; J["ankle"] = np.array([(ta[:, 0].min() + ta[:, 0].max()) / 2, 0.036, ta[:, 2].max() - 0.012])
hu = P["Humerus.l"]; zt = hu[:, 2].max(); cand = hu[(hu[:, 2] > zt - 0.04) & (hu[:, 0] < hu[:, 0].min() + 0.02)]
J["shoulder"], r2 = sphere(cand)
low = hu[hu[:, 2] < hu[:, 2].min() + 0.018]; J["elbow"] = low.mean(0)
lu = P["Lunate bone.l"]; ra = P["Radius.l"]; J["wrist"] = np.array([lu[:, 0].mean() + 0.002, lu[:, 1].mean(), ra[:, 2].min() + 0.004])
assert 0.018 < r1 < 0.03 and 0.017 < r2 < 0.03, (r1, r2)      # a femoral head and a humeral head of an adult
print("JOINTS", {k: [round(float(x), 3) for x in v] for k, v in J.items()}, "head radius", round(r1, 4), round(r2, 4))

# ---------- the rig: MakeHuman joint names at the joints of this body ----------
with bpy.data.libraries.load(os.path.join(OUT, "figure.blend")) as (src, dst): dst.objects = ["Human.rig"]
rig = bpy.data.objects["Human.rig"]; bpy.context.scene.collection.objects.link(rig); rig.matrix_world = Matrix.Identity(4)
pos = {"root": ((0, .055, .905), (0, .035, .93)), "spine05": ((0, .035, .975), (0, .018, 1.02)), "spine04": ((0, .018, 1.02), (0, .02, 1.085)),
       "spine03": ((0, .02, 1.085), (0, .036, 1.165)), "spine02": ((0, .036, 1.165), (0, .052, 1.32)), "spine01": ((0, .052, 1.32), (0, .025, 1.45)),
       "neck01": ((0, .025, 1.45), (0, .016, 1.485)), "neck02": ((0, .016, 1.485), (0, .012, 1.53)), "neck03": ((0, .012, 1.53), (0, .012, 1.555)),
       "head": ((0, .012, 1.555), (0, .012, 1.70))}
def lerp(a, b, t): return np.asarray(a) * (1 - t) + np.asarray(b) * t
cl = P["Clavicle.l"]; sc = cl[cl[:, 0] < cl[:, 0].min() + 0.012].mean(0); ac = cl[cl[:, 0] > cl[:, 0].max() - 0.012].mean(0)
L = {"pelvis": (pos["root"][1], J["hip"]), "upperleg01": (J["hip"], lerp(J["hip"], J["knee"], .25)), "upperleg02": (lerp(J["hip"], J["knee"], .25), J["knee"]),
     "lowerleg01": (J["knee"], lerp(J["knee"], J["ankle"], .5)), "lowerleg02": (lerp(J["knee"], J["ankle"], .5), J["ankle"]),
     "foot": (J["ankle"], (.09, -.08, .015)), "clavicle": (sc, ac), "shoulder01": (ac, J["shoulder"]),
     "upperarm01": (J["shoulder"], lerp(J["shoulder"], J["elbow"], .35)), "upperarm02": (lerp(J["shoulder"], J["elbow"], .35), J["elbow"]),
     "lowerarm01": (J["elbow"], lerp(J["elbow"], J["wrist"], .5)), "lowerarm02": (lerp(J["elbow"], J["wrist"], .5), J["wrist"]),
     "breast": ((0, .03, 1.3), (.09, -.08, 1.3))}
W3 = P["Third metacarpal bone.l"]; L["wrist"] = (J["wrist"], W3[W3[:, 2] > W3[:, 2].max() - .008].mean(0))
ORD = ["First", "Second", "Third", "Fourth", "Fifth"]
hand_owner = {}
def ends(name):
    v = P[name]; d = v.max(0)[2] - v.min(0)[2]
    c = v.mean(0); u = np.linalg.svd(v - c, full_matrices=False)[2][0]; u = u if u[2] < 0 else -u      # along the bone, distal
    t = (v - c) @ u; return c + u * t.min(), c + u * t.max()
for i, o in enumerate(ORD, 1):
    f = f"{o.lower()} finger of hand"
    names = [f"{o} metacarpal bone.l"] + [f"{k} phalanx of {f}.l" for k in (("Proximal", "Distal") if i == 1 else ("Proximal", "Middle", "Distal"))]
    names = [next((q for q in P if q.lower() == n.lower()), None) for n in names]
    assert all(names), names
    rb = [f"finger1-{k}" for k in (1, 2, 3)] if i == 1 else [f"metacarpal{i-1}"] + [f"finger{i}-{k}" for k in (1, 2, 3)]
    for b, n in zip(rb, names): L[b] = ends(n); hand_owner[n[:-2]] = b
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT'); eb = rig.data.edit_bones
keep = set(pos) | {f"{n}.{s}" for n in L for s in "LR"}
for b in list(eb):
    if b.name not in keep: eb.remove(b)
for b in eb: b.use_connect = False
for n, (h, t) in pos.items(): eb[n].head, eb[n].tail = h, t
for n, (h, t) in L.items():
    for s, sx in (("L", 1), ("R", -1)):
        m = np.array([sx, 1, 1]); b = eb[f"{n}.{s}"]; b.head, b.tail = np.asarray(h) * m, np.asarray(t) * m; b.roll = 0
# half-angle joints: they turn by half of the joint, so that a deep bend keeps its thickness (rigkit poses them)
HALF = {"hip": ("pelvis", "upperleg01"), "knee": ("upperleg02", "lowerleg01"), "ankle": ("lowerleg02", "foot"),
        "shoulder": ("shoulder01", "upperarm01"), "elbow": ("upperarm02", "lowerarm01"), "wristhalf": ("lowerarm02", "wrist")}
for n, (p, c) in HALF.items():
    for s in "LR":
        b = eb.new(f"half_{n}.{s}"); b.head = eb[f"{c}.{s}"].head; b.tail = b.head + Vector((0, 0, .03)); b.parent = eb[f"{p}.{s}"]
bpy.ops.object.mode_set(mode='OBJECT')
print("RIG bones", len(rig.data.bones))

# ---------- weights ----------
def st(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
class W:
    """Weights for a set of points: bone name -> array."""
    def __init__(s, n): s.n, s.w = n, {}
    def add(s, b, a): s.w[b] = s.w.get(b, np.zeros(s.n)) + a
def joint(w, f, mass, parent, half, child):
    """f 0..1 across a joint: parent -> half-angle joint -> child. `child` is a function that shares the rest of the mass."""
    a = np.clip(1 - 2 * f, 0, 1); c = np.clip(2 * f - 1, 0, 1); parent(w, mass * a); w.add(half, mass * (1 - a - c)); child(w, mass * c)
SP = ["root", "spine05", "spine04", "spine03", "spine02", "spine01", "neck01", "neck02", "neck03", "head"]
SZ = [pos[n][0][2] for n in SP[1:]]
def spine(p):
    def go(w, mass):
        left = mass.copy() if hasattr(mass, "copy") else np.full(len(p), mass)
        up = [np.ones(len(p))] + [st(z - .022, z + .022, p[:, 2]) for z in SZ] + [np.zeros(len(p))]
        for i, n in enumerate(SP): w.add(n, left * np.clip(up[i] - up[i + 1], 0, 1))
    return go
def tree(names):
    pts = np.concatenate([P[n] for n in names]); k = KDTree(len(pts))
    for i, q in enumerate(pts): k.insert(q, i)
    k.balance(); return k
def dist(k, p): f = k.find; return np.array([f(q)[2] for q in p])
def along(p, a, b):
    d = np.asarray(b) - a; ln = np.linalg.norm(d); return (p - a) @ (d / ln), ln
trunk_names = [n for n in P if re.search(r"rib\.|sternum|cartilage of .* rib|vertebra|process|sacrum|hip bone", n, re.I)]
KD = {}
def kd(key, names):
    if key not in KD: KD[key] = tree(names)
    return KD[key]

def forearm(w, p, mass, s, sx, hand=True):
    E, R = J["elbow"] * [sx, 1, 1], J["wrist"] * [sx, 1, 1]
    t, ln = along(p, E, R)
    def low(w, m):
        k = st(.15, .85, t / ln)
        def fa(w, m): w.add("lowerarm01." + s, m * (1 - k)); w.add("lowerarm02." + s, m * k)
        joint(w, st(-.022, .022, t - ln), m, fa, "half_wristhalf." + s, lambda w, m: w.add("wrist." + s, m))
    return low, t
def arm(w, p, mass, s, sx):
    S, E = J["shoulder"] * [sx, 1, 1], J["elbow"] * [sx, 1, 1]
    t, ln = along(p, S, E); k = st(.05, .6, t / ln)
    low, te = forearm(w, p, mass, s, sx)
    def ua(w, m): w.add("upperarm01." + s, m * (1 - k)); w.add("upperarm02." + s, m * k)
    joint(w, st(-.045, .045, te), mass, ua, "half_elbow." + s, low)
def leg(w, p, mass, s, sx):
    H, K, A = (J[n] * [sx, 1, 1] for n in ("hip", "knee", "ankle"))
    t, ln = along(p, H, K); k = st(.05, .6, t / ln); tk, lk = along(p, K, A); ks = st(.1, .9, tk / lk)
    def th(w, m): w.add("upperleg01." + s, m * (1 - k)); w.add("upperleg02." + s, m * k)
    def sh(w, m): w.add("lowerleg01." + s, m * (1 - ks)); w.add("lowerleg02." + s, m * ks)
    def shank(w, m): joint(w, st(-.03, .03, tk - lk), m, sh, "half_ankle." + s, lambda w, m: w.add("foot." + s, m))
    joint(w, st(-.05, .05, tk), mass, th, "half_knee." + s, shank)
def share(da, db, lo=.2, hi=.8): return st(lo, hi, da / (da + db + 1e-6))      # 0 at bone a, 1 at bone b

def weights(name, p):
    """Weights of a muscle by what it is attached to."""
    n = len(p); w = W(n); one = np.ones(n); s = side_of(name); sx = 1 if s == "L" else -1; lo = s.lower(); q = name.lower()
    girdle = lambda: kd("girdle" + s, [f"Scapula.{lo}", f"Clavicle.{lo}"]); hum = lambda: kd("hum" + s, [f"Humerus.{lo}"])
    pel = lambda: kd("pel" + s, [f"Hip bone.{lo}", "Sacrum"]); fem = lambda: kd("fem" + s, [f"Femur.{lo}"]); thorax = lambda: kd("trunk", trunk_names)
    sh = lambda w, m: w.add("shoulder01." + s, m); body = spine(p)
    if re.search(r"deltoid|supraspin|infraspin|subscap|teres|triceps|biceps brachii|coracobr", q):
        joint(w, share(dist(girdle(), p), dist(hum(), p)), one, sh, "half_shoulder." + s, lambda w, m: arm(w, p, m, s, sx))
    elif re.search(r"pectoralis major|latissimus", q):
        joint(w, share(dist(thorax(), p), dist(hum(), p), .25, .85), one, body, "half_shoulder." + s, lambda w, m: arm(w, p, m, s, sx))
    elif re.search(r"trapezius|rhomboid|levator scap|pectoralis minor|serratus anterior|sternocleido", q):
        f = share(dist(thorax(), p), dist(girdle(), p)); body(w, one * (1 - f)); w.add("shoulder01." + s, f)
    elif group_of(name) == GROUPS.index("forearms") or re.search(r"brachialis|anconeus|of hand|pollicis", q):
        arm(w, p, one, s, sx)
    elif re.search(r"glut|piriformis|quadratus femoris|tensor|rectus femoris|sartorius|adductor (m|l|b)|gracilis|pectineus|femoris|semitend|semimem|iliacus", q) and "short head" not in q:
        joint(w, share(dist(pel(), p), dist(fem(), p)), one, lambda w, m: w.add("root", m), "half_hip." + s, lambda w, m: leg(w, p, m, s, sx))
    elif "psoas" in q:
        f = share(dist(thorax(), p), dist(fem(), p), .55, .95); joint(w, f, one, body, "half_hip." + s, lambda w, m: leg(w, p, m, s, sx))
    elif re.search(r"vastus|short head|gastroc|soleus|calcaneal|plantar|popliteus|tibialis|fibularis|longus|of foot|brevis|hallucis", q):
        leg(w, p, one, s, sx)
    else: body(w, one)
    return w

def smooth_weights(M, edges, rounds):
    """Average with the neighbours, so that weights change without steps."""
    n = M.shape[0]; a, b = edges[:, 0], edges[:, 1]; deg = np.bincount(np.r_[a, b], minlength=n).astype(float); deg[deg == 0] = 1
    for _ in range(rounds):
        S = np.zeros_like(M)
        for c in range(M.shape[1]): S[:, c] = np.bincount(a, M[b, c], n) + np.bincount(b, M[a, c], n)
        M = .5 * M + .5 * S / deg[:, None]
    return M

def bone_owner(name):
    s = side_of(name); q = name[:-2] if s else name; l = q.lower()
    if q in hand_owner: return {f"{hand_owner[q]}.{s}": 1}
    if re.search(r"femur", l): return "leg"
    if re.search(r"patella", l): return {f"half_knee.{s}": 1}
    if re.search(r"tibia|fibula", l): return "shank"
    if re.search(r"of foot|metatarsal|talus|calcaneus|cuboid|navicular|cuneiform", l): return {f"foot.{s}": 1}
    if "humerus" in l: return "humerus"
    if "ulna" in l: return {f"lowerarm01.{s}": 1}
    if "radius" in l: return "radius"
    if re.search(r"carpal|scaphoid|lunate|triquetr|pisiform|trapez|capitate|hamate", l): return {f"wrist.{s}": 1}
    if "scapula" in l: return {f"shoulder01.{s}": 1}
    if "clavicle" in l: return {f"clavicle.{s}": 1}
    if re.search(r"hip bone|sacrum|coccyx", l): return {"root": 1}
    if re.search(r"mandible|maxilla|temporal|parietal|occipital|frontal|sphenoid|zygomatic", l): return {"head": 1}
    return "spine"

def bone_weights(name, p):
    n = len(p); w = W(n); one = np.ones(n); o = bone_owner(name); s = side_of(name); sx = 1 if s == "L" else -1
    if isinstance(o, dict):
        for b, a in o.items(): w.add(b, one * a)
    elif o == "leg": w.add("upperleg01." + s, one)
    elif o == "shank": w.add("lowerleg01." + s, one)
    elif o == "humerus": w.add("upperarm02." + s, one)
    elif o == "radius":
        t, ln = along(p, J["elbow"] * [sx, 1, 1], J["wrist"] * [sx, 1, 1]); k = np.clip(t / ln, 0, 1); w.add("lowerarm01." + s, 1 - k); w.add("lowerarm02." + s, k)
    else:                                                   # vertebra, rib, sternum: one rigid piece
        at = p[p[:, 1].argmax()] if "rib" in name.lower() and "cartilage" not in name.lower() else p.mean(0)
        if re.search("sternum|cartilage|xiphoid", name, re.I): at = np.array([0, 0, 1.25])
        spine(np.repeat(at[None], n, 0))(w, one)
    return w

# ---------- join all parts into two meshes ----------
def simplified(o, limit):
    """World-space copy of the mesh with at most `limit` faces: (verts, faces, material name per face)."""
    me = o.data.copy(); tmp = D.new("tmp", me); bpy.context.scene.collection.objects.link(tmp); tmp.matrix_world = o.matrix_world
    if len(me.polygons) > limit:
        m = tmp.modifiers.new("d", 'DECIMATE'); m.ratio = limit / sum(len(p.vertices) - 2 for p in me.polygons)
    dg = bpy.context.evaluated_depsgraph_get(); ev = tmp.evaluated_get(dg); em = ev.to_mesh()
    v = np.empty(len(em.vertices) * 3); em.vertices.foreach_get("co", v); v = v.reshape(-1, 3)
    mw = np.array(o.matrix_world); v = v @ mw[:3, :3].T + mw[:3, 3]
    flip = np.linalg.det(mw[:3, :3]) < 0
    f = [tuple(reversed(p.vertices)) if flip else tuple(p.vertices) for p in em.polygons]; mi = [p.material_index for p in em.polygons]
    ed = np.empty(len(em.edges) * 2, int); em.edges.foreach_get("vertices", ed); names = [m.name if m else "" for m in o.data.materials]
    ev.to_mesh_clear(); D.remove(tmp); bpy.data.meshes.remove(me)
    return v, f, [("Tendon" in names[i]) if i < len(names) else False for i in mi], ed.reshape(-1, 2)

bones_all = [b.name for b in rig.data.bones]; index = {b: i for i, b in enumerate(bones_all)}
def build(label, objs, limit, fn, rounds, group_fn):
    V, F, T, G, ID, M = [], [], [], [], [], []; base = 0
    for k, o in enumerate(objs):
        v, f, tend, ed = simplified(o, limit(o))
        w = fn(o.name, v); m = np.zeros((len(v), len(bones_all)))
        for b, a in w.w.items(): m[:, index[b]] += a
        if rounds: m = smooth_weights(m, ed, rounds)
        keep4 = np.argsort(-m, 1)[:, 4:]; np.put_along_axis(m, keep4, 0, 1); m /= m.sum(1, keepdims=True)      # 4 bones each, as on the phone
        tv = np.zeros(len(v)); cnt = np.zeros(len(v))
        for q, t in zip(f, tend):
            for i in q: tv[i] += t; cnt[i] += 1
        V.append(v); F += [tuple(i + base for i in q) for q in f]; T.append(tv / np.maximum(cnt, 1)); G.append(np.full(len(v), group_fn(o.name)))
        ID.append(np.full(len(v), k)); M.append(m); base += len(v)
    me = bpy.data.meshes.new(label); me.from_pydata(np.concatenate(V).tolist(), [], F); me.update()
    for p in me.polygons: p.use_smooth = True
    ob = D.new(label, me); bpy.context.scene.collection.objects.link(ob)
    for nm, arr, ty in (("tendon", np.concatenate(T), 'FLOAT'), ("group", np.concatenate(G).astype(int), 'INT'), ("part", np.concatenate(ID).astype(int), 'INT')):
        me.attributes.new(nm, ty, 'POINT').data.foreach_set("value", arr.tolist())
    M = np.concatenate(M)
    for i, b in enumerate(bones_all):
        nz = np.nonzero(M[:, i] > 1e-4)[0]
        if len(nz):
            g = ob.vertex_groups.new(name=b)
            for j in nz: g.add([int(j)], float(M[j, i]), 'REPLACE')
    ob.parent = rig; ob.modifiers.new("Armature", 'ARMATURE').object = rig
    print("MESH", label, "verts", len(me.vertices), "faces", len(me.polygons)); return ob
big = re.compile(r"latissimus|external abdominal|rectus abdominis|serratus anterior|gluteus maximus|vastus|rectus femoris|trapezius|pectoralis major", re.I)
body = build("Human", muscles, lambda o: 4000 if big.search(o.name) else 1500, weights, 12, group_of)
bones = build("Skeleton", bones_src, lambda o: 500 if re.search("rib|phalanx|carpal|tarsal|cartilage|vertebra|bone of", o.name, re.I) else 1800, bone_weights, 0, lambda n: -2)
print("NOGROUP", sorted({o.name[:-2] for o in muscles if group_of(o.name) < 0}))
for nm in ("muscle_p", "muscle_s"): body.data.attributes.new(nm, 'FLOAT', 'POINT')

# ---------- keep only the figure ----------
for o in list(D):
    if o not in (rig, body, bones): D.remove(o)
print("WEIGHTS DONE", flush=True)
for t in list(bpy.data.texts): bpy.data.texts.remove(t)
bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
body.vertex_groups.new(name="body").add(list(range(len(body.data.vertices))), 1.0, 'REPLACE')      # the scripts look for the body surface with it
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "anatomy.blend"), compress=True)
print("SAVED")
