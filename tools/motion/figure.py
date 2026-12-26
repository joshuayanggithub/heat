"""Builds the base figure: a see-through body with a simple skeleton inside and muscle regions that can be coloured.
Saves out/figure.blend.
Run:  blender -b --python figure.py      Body and assets: MakeHuman / MPFB2, licence CC0."""
import bpy, os, sys
from mathutils import Vector
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out"); os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
macro = TargetService.get_default_macro_info_dict()
macro.update(gender=1.0, age=0.5, muscle=0.95, weight=0.40, proportions=0.75, height=0.55)
body = HumanService.create_human(scale=0.1, macro_detail_dict=macro)
rig = HumanService.add_builtin_rig(body, "default_no_toes")
TargetService.bake_targets(body)            # shape keys -> real vertex positions
arm_mod = next(m for m in body.modifiers if m.type == 'ARMATURE')
arm_mod.use_deform_preserve_volume = True   # joints keep their volume when they bend
cs = body.modifiers.new("Smooth joints", 'CORRECTIVE_SMOOTH'); cs.factor = 0.6; cs.iterations = 6; cs.rest_source = 'ORCO'
order = [m.name for m in body.modifiers]
with bpy.context.temp_override(object=body):
    bpy.ops.object.modifier_move_to_index(modifier=cs.name, index=order.index(arm_mod.name) + 1)

# ---- per-vertex data that the materials read: rest position (for the shorts) and muscle regions ----
me = body.data

def sstep(a, b, x):
    if a == b: return 1.0 if x >= a else 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def band(x, lo, hi, soft): return sstep(lo - soft, lo + soft, x) * (1 - sstep(hi - soft, hi + soft, x))

gi = {g.name: g.index for g in body.vertex_groups}
bones = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in rig.data.bones}
LIMB = {"thigh": (("upperleg01", "upperleg02"), "lowerleg01"), "calf": (("lowerleg01", "lowerleg02"), "foot"),
        "upperarm": (("upperarm01", "upperarm02"), "lowerarm01"), "lowerarm": (("lowerarm01", "lowerarm02"), "wrist")}
def limb(v, base):
    """(weight, t along the segment 0..1, outward direction of the surface, side sign) for the nearer side."""
    best = (0.0, 0.0, Vector((0, 0, 0)), 1)
    segs, nxt = LIMB[base]
    for side, sx in ((".L", 1), (".R", -1)):
        ids = {gi[s + side] for s in segs if s + side in gi}
        w = sum(g.weight for g in v.groups if g.group in ids)
        if w > best[0]:
            h = bones[segs[0] + side][0]; e = bones[nxt + side][0]
            ax = (e - h); L = ax.length; ax.normalize()
            t = (v.co - h).dot(ax) / L
            d = v.normal - v.normal.dot(ax) * ax
            best = (w, t, d.normalized() if d.length > 1e-6 else d, sx)
    return best
def wsum(v, names): return sum(g.weight for g in v.groups if g.group in names)
TRUNK = {gi[n] for n in ("root", "pelvis.L", "pelvis.R", "spine01", "spine02", "spine03", "spine04", "spine05", "clavicle.L",
                           "clavicle.R", "shoulder01.L", "shoulder01.R", "breast.L", "breast.R", "neck01") if n in gi}
hipz = bones["upperleg01.L"][0].z; hipy = bones["upperleg01.L"][0].y; shz = bones["upperarm01.L"][0].z; shx = bones["upperarm01.L"][0].x
MUSCLES = ["chest", "lats", "upperBack", "lowerBack", "frontDelts", "sideDelts", "rearDelts", "biceps", "triceps", "forearms",
           "abs", "obliques", "glutes", "quads", "hamstrings", "adductors", "abductors", "calves", "shins"]
val = {m: [0.0] * len(me.vertices) for m in MUSCLES}
for v in me.vertices:
    p, n = v.co, v.normal; ax_ = abs(p.x); i = v.index
    front, backw = sstep(0.1, 0.6, -n.y), sstep(0.1, 0.6, n.y)
    tr = wsum(v, TRUNK)
    w, t, d, sx = limb(v, "thigh")
    if w > 0.05:
        inner = sstep(0.35, 0.8, -d.x * sx); outer = sstep(0.5, 0.9, d.x * sx); f = sstep(-0.25, 0.35, -d.y); bk = sstep(0.15, 0.6, d.y)
        side_q = outer * (1 - sstep(-0.15, 0.25, d.y))            # the outside of the thigh, but not its back
        val["quads"][i] = w * max(f, side_q * band(t, 0.2, 0.93, 0.05)) * (1 - inner) * band(t, 0.10, 0.93, 0.05)
        val["hamstrings"][i] = w * bk * (1 - side_q) * (1 - inner * 0.6) * band(t, 0.14, 0.95, 0.06)
        val["adductors"][i] = w * inner * band(t, 0.02, 0.62, 0.08)
        val["glutes"][i] = w * sstep(-0.3, 0.3, d.y) * (1 - inner) * (1 - sstep(0.10, 0.20, t))
        val["abductors"][i] = max(val["abductors"][i], w * outer * band(t, -0.2, 0.12, 0.05))
    w, t, d, sx = limb(v, "calf")
    if w > 0.05:
        val["calves"][i] = w * sstep(0.0, 0.5, d.y) * band(t, 0.04, 0.62, 0.06)
        val["shins"][i] = w * sstep(0.3, 0.8, -d.y * 0.8 + d.x * sx * 0.6) * band(t, 0.08, 0.75, 0.06)
    w, t, d, sx = limb(v, "upperarm")
    if w > 0.05:
        cap = 1 - sstep(0.26, 0.42, t)
        val["frontDelts"][i] = w * cap * sstep(0.2, 0.7, -d.y); val["rearDelts"][i] = w * cap * sstep(0.2, 0.7, d.y)
        val["sideDelts"][i] = w * cap * sstep(0.3, 0.8, d.z + d.x * sx * 0.5)
        val["biceps"][i] = w * sstep(0.1, 0.6, -d.y) * band(t, 0.38, 0.93, 0.05)
        val["triceps"][i] = w * sstep(0.1, 0.6, d.y) * band(t, 0.30, 0.95, 0.05)
    w, t, d, sx = limb(v, "lowerarm")
    if w > 0.05: val["forearms"][i] = w * band(t, 0.02, 0.80, 0.06)
    if tr > 0.3 and ax_ < 0.26:
        val["glutes"][i] = max(val["glutes"][i], tr * sstep(-0.45, 0.2, n.y) * band(p.z, hipz - 0.115, hipz + 0.075, 0.03) * sstep(0.01, 0.04, ax_))
        val["abductors"][i] = max(val["abductors"][i], tr * sstep(0.55, 0.9, abs(n.x)) * band(p.z, hipz - 0.03, hipz + 0.09, 0.025))
        val["lowerBack"][i] = tr * backw * band(p.z, hipz + 0.085, hipz + 0.27, 0.03) * band(ax_, 0.012, 0.075, 0.012)
        val["abs"][i] = tr * front * band(p.z, hipz + 0.03, hipz + 0.33, 0.03) * (1 - sstep(0.06, 0.09, ax_))
        val["obliques"][i] = tr * sstep(-0.2, 0.4, -n.y) * band(p.z, hipz + 0.06, hipz + 0.27, 0.03) * sstep(0.075, 0.105, ax_)
        val["chest"][i] = tr * front * band(p.z, shz - 0.17, shz - 0.01, 0.025) * band(ax_, 0.008, shx - 0.005, 0.02)
        # lats: from the armpit down the side and back of the trunk to the waist; narrow at the top, where the
        # middle of the back belongs to the upper back
        lat_in = 0.04 + 0.09 * sstep(shz - 0.24, shz - 0.04, p.z)
        val["lats"][i] = tr * sstep(-0.55, 0.15, n.y) * band(p.z, hipz + 0.15, shz - 0.03, 0.03) * sstep(lat_in, lat_in + 0.04, ax_)
        val["upperBack"][i] = tr * backw * sstep(shz - 0.16, shz - 0.10, p.z) * (1 - sstep(0.17, 0.21, ax_))
for m in MUSCLES:
    a = me.attributes.new("m_" + m, 'FLOAT', 'POINT')
    a.data.foreach_set("value", [max(0.0, min(1.0, x)) for x in val[m]])
me.attributes.new("muscle_p", 'FLOAT', 'POINT')      # main muscles of the exercise (filled by rigkit.highlight)
me.attributes.new("muscle_s", 'FLOAT', 'POINT')      # helper muscles

# ---- material: see-through body; the working muscles are solid colour ----
BODY = (0.55, 0.63, 0.72); MAIN = (0.95, 0.10, 0.06); HELP = (1.0, 0.55, 0.12)
ghost = bpy.data.materials.new("Ghost"); ghost.use_nodes = True
nt = ghost.node_tree; N, Lk = nt.nodes, nt.links
bsdf = N["Principled BSDF"]
def math(op, a, b=None):
    n = N.new("ShaderNodeMath"); n.operation = op; n.use_clamp = True
    for k, x in enumerate((a, b)):
        if x is None: continue
        if isinstance(x, (int, float)): n.inputs[k].default_value = x
        else: Lk.new(x, n.inputs[k])
    return n.outputs[0]
def mix_rgb(fac, a, b):
    n = N.new("ShaderNodeMix"); n.data_type = 'RGBA'; Lk.new(fac, n.inputs[0])
    for k, x in ((6, a), (7, b)):
        if isinstance(x, tuple): n.inputs[k].default_value = (*x, 1)
        else: Lk.new(x, n.inputs[k])
    return n.outputs[2]
ap = N.new("ShaderNodeAttribute"); ap.attribute_name = "muscle_p"
as_ = N.new("ShaderNodeAttribute"); as_.attribute_name = "muscle_s"
p = math('MULTIPLY', math('SUBTRACT', ap.outputs["Fac"], 0.25), 4.0)        # sharper edge of the region
s = math('MULTIPLY', math('SUBTRACT', as_.outputs["Fac"], 0.25), 4.0)
color = mix_rgb(p, mix_rgb(s, BODY, HELP), MAIN)
lw = N.new("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.30
shell = math('ADD', math('MULTIPLY', lw.outputs["Facing"], 0.62), 0.10)      # outline strong, middle see-through
alpha = math('MAXIMUM', shell, math('MAXIMUM', math('MULTIPLY', p, 0.95), math('MULTIPLY', s, 0.80)))
Lk.new(color, bsdf.inputs["Base Color"]); Lk.new(alpha, bsdf.inputs["Alpha"])
bsdf.inputs["Roughness"].default_value = 0.55
Lk.new(color, bsdf.inputs["Emission Color"])
Lk.new(math('ADD', math('MULTIPLY', math('MAXIMUM', p, s), 0.45), 0.25), bsdf.inputs["Emission Strength"])
for name, value in (("surface_render_method", 'BLENDED'), ("blend_method", 'BLEND'), ("use_backface_culling", True),
                    ("use_transparency_overlap", False), ("show_transparent_back", False)):
    try: setattr(ghost, name, value)
    except Exception as e: print("material setting not in this Blender:", name)
me.materials.clear(); me.materials.append(ghost)
for poly in me.polygons: poly.material_index = 0

# ---- simple skeleton inside the body: one rod for each main bone, one ball for each joint ----
import bmesh
from mathutils import Matrix
RODS = [("spine05", .013), ("spine04", .013), ("spine03", .013), ("spine02", .013), ("spine01", .013),
        ("neck01", .011), ("neck02", .011), ("neck03", .011)]
for s_ in (".L", ".R"):
    RODS += [(n + s_, r) for n, r in (("pelvis", .012), ("clavicle", .010), ("shoulder01", .010), ("upperarm01", .012),
             ("upperarm02", .012), ("lowerarm01", .010), ("lowerarm02", .010), ("wrist", .009), ("upperleg01", .016),
             ("upperleg02", .016), ("lowerleg01", .013), ("lowerleg02", .013), ("foot", .011))]
JOINTS = ["upperleg01", "lowerleg01", "foot", "upperarm01", "lowerarm01", "wrist"]
bm = bmesh.new(); dl = bm.verts.layers.deform.verify()
sk = bpy.data.objects.new("Skeleton", bpy.data.meshes.new("Skeleton")); bpy.context.scene.collection.objects.link(sk)
def group(name): return (sk.vertex_groups.get(name) or sk.vertex_groups.new(name=name)).index
def add(geom, bone):
    g = group(bone)
    for v in geom["verts"]: v[dl][g] = 1.0
for name, r in RODS:
    h, tl = bones[name]; d = tl - h
    m = Matrix.Translation((h + tl) / 2) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    add(bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=r, radius2=r, depth=d.length, matrix=m), name)
for base in JOINTS:
    for s_ in (".L", ".R"):
        add(bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=0.026, matrix=Matrix.Translation(bones[base + s_][0])), base + s_)
hh, ht = bones["head"]                                   # skull: one egg shape
add(bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.085,
                              matrix=Matrix.Translation((hh + ht) / 2 + Vector((0, -0.01, 0.0))) @ Matrix.Diagonal((0.85, 1.05, 1.15, 1))), "head")
for f in bm.faces: f.smooth = True
bm.to_mesh(sk.data); bm.free()
bone_mat = bpy.data.materials.new("Bone"); bone_mat.use_nodes = True
bb = bone_mat.node_tree.nodes["Principled BSDF"]
bb.inputs["Base Color"].default_value = (0.93, 0.91, 0.86, 1); bb.inputs["Roughness"].default_value = 0.5
bb.inputs["Emission Color"].default_value = (0.93, 0.91, 0.86, 1); bb.inputs["Emission Strength"].default_value = 0.25
sk.data.materials.append(bone_mat)
sk.parent = rig; sk.modifiers.new("Armature", 'ARMATURE').object = rig

for b in rig.data.bones:
    if not any(k in b.name for k in ("eye", "jaw", "tongue", "oris", "levator", "risorius", "oculi", "special", "temporalis")) and not b.name.endswith(".R"):
        print("BONE", b.name, "<", b.parent.name if b.parent else None, [round(x, 3) for x in b.head_local], "->", [round(x, 3) for x in b.tail_local])
print("OBJECTS", [(o.name, o.type, o.parent.name if o.parent else None) for o in bpy.data.objects])
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "figure.blend"))
