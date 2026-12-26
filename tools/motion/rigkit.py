"""Small helpers to pose the MakeHuman default skeleton exactly: forward kinematics with our own matrices,
two-bone reach (legs, arms) solved with geometry, and keyframes. No Blender constraints are used,
so the result is plain keyframes that can be exported.
Axes of the figure: +X is its left, -Y is forward, +Z is up. Units: metres."""
import bpy, math
from mathutils import Matrix, Vector, Quaternion


def frame(direction, hinge):
    y = Vector(direction).normalized(); h = Vector(hinge); h = (h - h.dot(y) * y).normalized()
    return Matrix((h, y, h.cross(y))).transposed()

def map_rot(dir0, hinge0, dir1, hinge1):
    """Rotation that takes (dir0, hinge0) to (dir1, hinge1)."""
    return frame(dir1, hinge1) @ frame(dir0, hinge0).transposed()

def arc(a, b):
    """Shortest rotation from direction a to direction b (no twist)."""
    return Vector(a).normalized().rotation_difference(Vector(b).normalized()).to_matrix()

def part(rot3, t):
    """The fraction t of a rotation."""
    q = rot3.to_quaternion()
    if q.w < 0: q.negate()
    return Quaternion().slerp(q, t).to_matrix()

def twist_about(rot3, axis):
    """The part of a rotation that is a turn about `axis`."""
    q = rot3.to_quaternion(); ax = Vector(axis).normalized()
    p = Vector((q.x, q.y, q.z)).dot(ax) * ax
    tq = Quaternion((q.w, p.x, p.y, p.z))
    if tq.magnitude < 1e-9: return Matrix.Identity(3)
    tq.normalize(); return tq.to_matrix()


LIMBS = {"arm": ("upperarm01", "upperarm02", "lowerarm01", "lowerarm02", "wrist"),
         "leg": ("upperleg01", "upperleg02", "lowerleg01", "lowerleg02", "foot")}
# half-angle joints of the anatomy figure: they turn by half of the angle between these two bones
HALF = {"hip": ("pelvis", "upperleg01"), "knee": ("upperleg02", "lowerleg01"), "ankle": ("lowerleg02", "foot"),
        "shoulder": ("shoulder01", "upperarm01"), "elbow": ("upperarm02", "lowerarm01"), "wristhalf": ("lowerarm02", "wrist")}
FINGERS = ("finger2", "finger3", "finger4", "finger5")      # index .. little finger; finger1 is the thumb


class Rig:
    """Exact posing of the MakeHuman 'default' skeleton. Sides are "L" (the figure's left, +X) and "R"."""
    def __init__(self, arm):
        self.arm = arm
        self.rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
        self.parent = {b.name: (b.parent.name if b.parent else None) for b in arm.data.bones}
        self.order = [b.name for b in arm.data.bones]            # parents come first
        self.children = {n: [] for n in self.order}
        for n, p in self.parent.items():
            if p: self.children[p].append(n)
        for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
        self.moving = ("root",)
        self.anatomy = "half_hip.L" in self.rest       # the figure with real muscles (anatomy.py); its arms hang down at rest
        self.reset()

    def reset(self):
        self.basis = {n: Matrix.Identity(4) for n in self.order}
        self._world = {}

    def world(self, name):
        """Armature-space matrix of a bone for the pose set so far."""
        m = self._world.get(name)
        if m is None:
            m = self.natural(name) @ self.basis[name]; self._world[name] = m
        return m

    def natural(self, name):
        """Where the bone is if it only follows its parent."""
        p = self.parent[name]
        return self.rest[name] if p is None else self.world(p) @ self.rest[p].inverted() @ self.rest[name]

    def _dirty(self, name):
        stack = [name]
        while stack:
            n = stack.pop(); self._world.pop(n, None); stack.extend(self.children[n])

    def set_world(self, name, m):
        self.basis[name] = self.natural(name).inverted() @ m; self._dirty(name)

    def delta(self, name):
        """World rotation of the bone relative to its rest pose."""
        return self.world(name).to_3x3() @ self.rest[name].to_3x3().inverted()

    def set_delta(self, name, d3):
        nat = self.natural(name)
        m = (d3 @ self.rest[name].to_3x3()).to_4x4(); m.translation = nat.translation
        self.basis[name] = nat.inverted() @ m; self._dirty(name)

    def head(self, name): return self.world(name).translation.copy()
    def rest_head(self, name): return self.rest[name].translation.copy()

    def rotate_world(self, name, rot3):
        """Turn a bone and its children by a rotation given in armature axes, about the bone's head."""
        self.set_delta(name, rot3 @ self.delta(name))

    def rotate_rest_axis(self, name, axis_rest, angle):
        """Turn a bone about an axis given in armature axes for the REST pose (a finger hinge, for example)."""
        local = self.rest[name].to_3x3().transposed() @ Vector(axis_rest)
        self.basis[name] = self.basis[name] @ Quaternion(local.normalized(), angle).to_matrix().to_4x4()
        self._dirty(name)

    def _solve(self, kind, side, target, hint):
        U1, U2, L1, L2, E = [n + "." + side for n in LIMBS[kind]]
        H = self.head(U1)
        l1 = (self.rest_head(L1) - self.rest_head(U1)).length; l2 = (self.rest_head(E) - self.rest_head(L1)).length
        u = Vector(target) - H; d = min(u.length, (l1 + l2) * 0.9995); u.normalize()
        w = Vector(hint); w = (w - w.dot(u) * u).normalized()
        ca = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
        return H, H + l1 * (ca * u + math.sqrt(1 - ca * ca) * w), H + d * u, u.cross(w)

    def middle(self, kind, side, target, hint):
        """Where the knee or elbow would go for `limb` with this hint (changes nothing)."""
        return self._solve(kind, side, target, hint)[1]

    def limb(self, kind, side, target, hint, end_delta=None, rest_hint=None, upper_twist=0.4, lower_twist=0.75):
        """Put the ankle or wrist at `target`; the knee or elbow goes toward `hint` (a direction).
        The twist is spread over the two bones of the upper and of the lower segment, as skin does.
        end_delta: wanted world rotation of the foot or hand relative to rest. Returns the knee or elbow position."""
        U1, U2, L1, L2, E = [n + "." + side for n in LIMBS[kind]]
        H0, K0, A0 = self.rest_head(U1), self.rest_head(L1), self.rest_head(E)
        if rest_hint is None and self.anatomy: rest_hint = (0, 1, 0) if kind == "arm" else (0, -1, 0)
        u0 = (A0 - H0).normalized(); w0 = Vector(rest_hint) if rest_hint is not None else (K0 - H0)
        n0 = u0.cross((w0 - w0.dot(u0) * u0).normalized())
        goal = Vector(target); tgt = goal.copy()
        for _ in range(4):
            H, K, A, n = self._solve(kind, side, tgt, hint)
            Ru = map_rot(K0 - H0, n0, K - H, n); Rl = map_rot(A0 - K0, n0, A - K, n)
            P = self.delta(self.parent[U1])
            base = arc(P @ (K0 - H0), K - H) @ P                    # no twist relative to the shoulder or pelvis
            self.set_delta(U1, part(Ru @ base.inverted(), upper_twist) @ base)
            self.set_delta(U2, Ru); self.set_delta(L1, Rl)
            if end_delta is not None:
                tw = twist_about(end_delta @ Rl.inverted(), A - K)
                self.set_delta(L2, part(tw, lower_twist) @ Rl); self.set_delta(E, end_delta)
            else:
                self.set_delta(L2, Rl); self.set_delta(E, Rl)
            err = goal - self.head(E)
            if err.length < 2e-5: break
            tgt += err
        return self.head(L1)

    def hand_frame(self, side):
        """Rest-pose axes of a hand: (wrist to knuckles, out of the palm, hinge of the fingers)."""
        s = "." + side; sx = 1 if side == "L" else -1
        a0 = (self.rest_head("finger3-1" + s) - self.rest_head("wrist" + s)).normalized()
        across = (self.rest_head("finger5-1" + s) - self.rest_head("finger2-1" + s)).normalized()
        n0 = a0.cross(across).normalized()
        if n0.dot(Vector((0, -1, 0) if self.anatomy else (-sx, 0.3, -1.0))) < 0: n0 = -n0
        n0 = (n0 - n0.dot(a0) * a0).normalized()
        hinge = a0.cross(n0)
        if (Quaternion(hinge, 0.2) @ a0).dot(n0) < 0: hinge = -hinge       # positive angle = fingers close
        return a0, n0, hinge

    def hand_delta(self, side, along, palm):
        """World rotation of the hand so that it points along `along` and the palm faces `palm`."""
        a0, n0, _ = self.hand_frame(side)
        A0 = Matrix((a0, n0, a0.cross(n0))).transposed()
        a1 = Vector(along).normalized(); n1 = Vector(palm); n1 = (n1 - n1.dot(a1) * a1).normalized()
        return Matrix((a1, n1, a1.cross(n1))).transposed() @ A0.transposed()

    def curl(self, side, degrees=(60, 75, 45), thumb=(15, 25, 25)):
        """Close the fingers (a grip). Angles for the three joints of each finger."""
        _, _, hinge = self.hand_frame(side)
        for f in FINGERS:
            for seg, deg in zip("123", degrees): self.rotate_rest_axis(f"{f}-{seg}.{side}", hinge, math.radians(deg))
        for seg, deg in zip("123", thumb): self.rotate_rest_axis(f"finger1-{seg}.{side}", hinge, math.radians(deg))

    def half_joints(self):
        """Turn the half-angle joints. Call it after the pose is complete."""
        if not self.anatomy: return
        for n, (p, c) in HALF.items():
            for s in (".L", ".R"):
                a = self.delta(p + s)
                self.set_delta(f"half_{n}{s}", a @ part(a.transposed() @ self.delta(c + s), 0.5))

    def key(self, frame):
        """Write the pose into keyframes at `frame`."""
        self.half_joints()
        for n in self.order:
            pb = self.arm.pose.bones[n]
            loc, rot, _ = self.basis[n].decompose()
            pb.location = loc; pb.rotation_quaternion = rot
            pb.keyframe_insert("rotation_quaternion", frame=frame)
            if n in self.moving: pb.keyframe_insert("location", frame=frame)


def rot_x(a): return Matrix.Rotation(a, 3, 'X')
def rot_y(a): return Matrix.Rotation(a, 3, 'Y')
def rot_z(a): return Matrix.Rotation(a, 3, 'Z')

def smooth(t):
    """Ease in and out (0..1)."""
    t = max(0.0, min(1.0, t)); return t * t * t * (t * (t * 6 - 15) + 10)

def key_object(obj, frame, matrix):
    obj.rotation_mode = 'QUATERNION'
    loc, rot, _ = matrix.decompose()
    obj.location = loc; obj.rotation_quaternion = rot
    obj.keyframe_insert("location", frame=frame); obj.keyframe_insert("rotation_quaternion", frame=frame)

def material(name, color, rough=0.5, metallic=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    return m

def cylinder_x(name, radius, x0, x1, mat, parent=None, verts=48):
    """A cylinder along X from x0 to x1, centred on the X axis of `parent`."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=abs(x1 - x0),
                                        location=((x0 + x1) / 2, 0, 0), rotation=(0, math.pi / 2, 0))
    o = bpy.context.object; o.name = name; o.data.materials.append(mat)
    for p in o.data.polygons: p.use_smooth = True
    if parent: o.parent = parent
    return o

def barbell(plates_each_side=1):
    """An Olympic bar (2.2 m, 20 kg) with 45 lb plates. Returns the parent empty at the bar's centre; the bar lies along X."""
    root = bpy.data.objects.new("Barbell", None); bpy.context.scene.collection.objects.link(root)
    steel = material("Steel", (0.55, 0.57, 0.60), 0.45); black = material("Plate", (0.16, 0.17, 0.19), 0.6)
    hub = material("Hub", (0.55, 0.57, 0.60), 0.45)
    cylinder_x("Shaft", 0.014, -0.655, 0.655, steel, root)
    for s in (-1, 1):
        cylinder_x("Collar", 0.04, s * 0.655, s * 0.685, steel, root)
        cylinder_x("Sleeve", 0.025, s * 0.685, s * 1.10, steel, root)
        for i in range(plates_each_side):
            x = s * (0.687 + i * 0.047)
            for o in (cylinder_x("Plate", 0.225, x, x + s * 0.045, black, root, 72),
                      cylinder_x("PlateHub", 0.09, x + s * 0.0445, x + s * 0.0465, hub, root, 48)):
                if s > 0: o["hide_for"] = "CamSide"          # this plate would hide the body in the side view
    # thin ring that shows where the hidden plate is
    bpy.ops.mesh.primitive_torus_add(major_radius=0.225, minor_radius=0.004, major_segments=96, minor_segments=8,
                                     location=(0.71, 0, 0), rotation=(0, math.pi / 2, 0))
    ring = bpy.context.object; ring.name = "PlateRing"; ring.parent = root; ring["only_for"] = "CamSide"
    ring.data.materials.append(material("Ring", (0.45, 0.47, 0.5), 0.5)); ring.hide_render = True
    return root

MUSCLES = ["chest", "lats", "upperBack", "lowerBack", "frontDelts", "sideDelts", "rearDelts", "biceps", "triceps", "forearms",
           "abs", "obliques", "glutes", "quads", "hamstrings", "adductors", "abductors", "calves", "shins"]

def highlight(body, primary, secondary=()):
    """Colour the muscles of the exercise: `primary` = main muscles, `secondary` = helper muscles."""
    me = body.data; n = len(me.vertices)
    if "group" in me.attributes: return dress(body, primary, secondary)
    for names, attr in ((primary, "muscle_p"), (secondary, "muscle_s")):
        hi = [0.0] * n
        for m in names:
            assert m in MUSCLES, m
            buf = [0.0] * n; me.attributes["m_" + m].data.foreach_get("value", buf)
            hi = [max(a, b) for a, b in zip(hi, buf)]
        me.attributes[attr].data.foreach_set("value", hi)


GROUPS = MUSCLES + ["hipFlexors", "traps", "rotatorCuff", "subscapularis"]           # the order of the "group" numbers in anatomy.py

def dress(body, primary, secondary=(), rest_alpha=1.0):
    """Colours of the anatomy figure: main muscles red, helpers amber, the others grey, tendons pale; bones ivory."""
    me = body.data; n = len(me.vertices); g = [0] * n; me.attributes["group"].data.foreach_get("value", g)
    for names, attr in ((primary, "muscle_p"), (secondary, "muscle_s")):
        ids = {GROUPS.index(m) for m in names}
        me.attributes[attr].data.foreach_set("value", [1.0 if x in ids else 0.0 for x in g])
    m = bpy.data.materials.new("Muscle"); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes, nt.links; b = N["Principled BSDF"]
    def attr(a): q = N.new("ShaderNodeAttribute"); q.attribute_name = a; return q.outputs["Fac"]
    def mix(f, a, c):
        q = N.new("ShaderNodeMix"); q.data_type = 'RGBA'; L.new(f, q.inputs[0])
        for k, x in ((6, a), (7, c)):
            if isinstance(x, tuple): q.inputs[k].default_value = (*x, 1)
            else: L.new(x, q.inputs[k])
        return q.outputs[2]
    mp, ms = attr("muscle_p"), attr("muscle_s")
    col = mix(attr("tendon"), mix(mp, mix(ms, (.20, .23, .28), (1.0, .42, .04)), (.80, .035, .02)), (.62, .60, .56))
    L.new(col, b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .48
    if rest_alpha < 1:
        q = N.new("ShaderNodeMath"); q.operation = 'MAXIMUM'; L.new(mp, q.inputs[0]); L.new(ms, q.inputs[1])
        r = N.new("ShaderNodeMath"); r.operation = 'MAXIMUM'; L.new(q.outputs[0], r.inputs[0]); r.inputs[1].default_value = rest_alpha
        L.new(r.outputs[0], b.inputs["Alpha"]); m.surface_render_method = 'BLENDED'; m.use_transparency_overlap = False
    me.materials.clear(); me.materials.append(m)
    sk = bpy.data.objects["Skeleton"].data; sk.materials.clear(); sk.materials.append(material("Bone", (.80, .74, .62), .55))

def glow(name, color, strength=2.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = strength
    return m

def trace(name, points, color=(0.15, 0.85, 1.0), radius=0.006, only_for=None):
    """A line through `points` (the path of the bar or of a joint during the repetition)."""
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = radius; cu.bevel_resolution = 3
    sp = cu.splines.new('POLY'); sp.points.add(len(points) - 1)
    for p, co in zip(sp.points, points): p.co = (*co, 1)
    o = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(o)
    cu.materials.append(glow(name, color))
    if only_for: o["only_for"] = only_for
    return o


def look_at(obj, target):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()

def studio(target=(0, -0.05, 0.88), cameras=None):
    """Plain dark room, soft lights and the cameras CamFront, CamSide, CamBack, CamTrueFront."""
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0)); fl = bpy.context.object; fl.name = "Floor"
    fl.data.materials.append(material("FloorMat", (0.012, 0.013, 0.016), 1.0))
    for name, loc, power, size in [("Key", (3.2, -4.0, 3.6), 620, 1.6), ("Fill", (-4.0, -3.0, 2.2), 130, 4.0),
                                   ("Back", (-2.2, 3.6, 3.2), 520, 1.8), ("SideFill", (4.5, 1.5, 2.0), 170, 2.5)]:
        l = bpy.data.objects.new(name, bpy.data.lights.new(name, 'AREA')); sc.collection.objects.link(l)
        l.location = loc; l.data.energy = power; l.data.size = size; look_at(l, (0, 0, 1.0))
    w = bpy.data.worlds.new("World"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.03, 0.034, 0.042, 1)
    cams = {}
    for name, loc, lens in (cameras or [("CamFront", (2.35, -4.0, 1.2), 82), ("CamSide", (5.2, -0.15, 0.95), 92),
                                        ("CamBack", (-2.0, 4.0, 1.25), 82), ("CamTrueFront", (0, -5.2, 0.95), 75)]):
        c = bpy.data.objects.new(name, bpy.data.cameras.new(name)); sc.collection.objects.link(c)
        c.location = loc; c.data.lens = lens; look_at(c, target); cams[name] = c
    sc.camera = next(iter(cams.values()))
    sc["heat_cams"] = " ".join(list(cams)[:3])              # the views that build.sh renders
    sc.render.resolution_x, sc.render.resolution_y, sc.render.fps = 720, 960, 30
    return cams


def box(name, size, center, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center); o = bpy.context.object
    o.name = name; o.scale = size; o.data.materials.append(mat); return o

def place_root(rig, rot3, hip_world):
    """Turn the whole body by rot3 and put the middle of the two hip joints at hip_world."""
    hip0 = (rig.rest_head("upperleg01.L") + rig.rest_head("upperleg01.R")) / 2
    m = (rot3 @ rig.rest["root"].to_3x3()).to_4x4()
    m.translation = Vector(hip_world) + rot3 @ (rig.rest_head("root") - hip0)
    rig.set_world("root", m)

def repetition(down, hold, up, top):
    """Depth for each frame: 0 = start position, 1 = end of the first half. Smooth start and stop."""
    s = [smooth(k / (down - 1)) for k in range(down)] + [1.0] * hold
    return s + [1 - smooth(k / (up - 1)) for k in range(up)] + [0.0] * top

def show(info):
    return {k: (round(v, 3) if isinstance(v, float) else tuple(round(x, 3) for x in v) if isinstance(v, (tuple, list, Vector)) else v)
            for k, v in info.items()}

def dumbbell(name="Dumbbell"):
    """A dumbbell with its handle along X; the origin is the middle of the handle."""
    root = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(root)
    steel = material(name + "Steel", (0.55, 0.57, 0.60), 0.45); head = material(name + "Head", (0.16, 0.17, 0.19), 0.6)
    cylinder_x(name + "Handle", 0.014, -0.075, 0.075, steel, root, 24)
    for s in (-1, 1): cylinder_x(name + "Head", 0.062, s * 0.075, s * 0.145, head, root, 8)
    return root

def segment(name, radius, mat):
    """A rod of length 1 along Z, to stretch between two points with key_segment (a cable, for example)."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=radius, depth=1.0); o = bpy.context.object
    o.name = name; o.data.materials.append(mat); o.rotation_mode = 'QUATERNION'; return o

def key_segment(obj, frame, a, b):
    a, b = Vector(a), Vector(b); d = b - a
    obj.location = (a + b) / 2; obj.rotation_quaternion = d.to_track_quat('Z', 'Y'); obj.scale = (1, 1, d.length)
    for p in ("location", "rotation_quaternion", "scale"): obj.keyframe_insert(p, frame=frame)
