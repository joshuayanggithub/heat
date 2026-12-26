"""Movements for the app's 3D figure, written as short pose functions. See moves/README.md for the rules and an example.
Run a file of movements:   ./move.sh moves/<file>.py [id ...]
Axes: +X = the figure's left, -Y = forward, +Z = up. Metres; angles in degrees. The floor is z = 0."""
import bpy, glob, json, math, os, struct, sys
import numpy as np
from mathutils import Matrix, Vector, Quaternion
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import rigkit
from rigkit import Rig, rot_x, rot_y, rot_z, smooth
OUT = os.path.normpath(os.path.join(HERE, "../../iOS/Heat/Figure")); FPS = 15
TO = os.environ.get("HEAT_OUT", OUT)                         # another folder for tests; the app's files stay as they are
V = lambda *a: Vector(a[0] if len(a) == 1 else a)
rad, deg = math.radians, math.degrees
FWD, BACK, UP, DOWN = V(0, -1, 0), V(0, 1, 0), V(0, 0, 1), V(0, 0, -1)
SX = {"L": 1, "R": -1}; SIDES = ("L", "R")
def mix(a, b, s): return a + (b - a) * s
def out(side): return V(SX[side], 0, 0)                       # away from the middle of the body
def across(side): return V(-SX[side], 0, 0)

# ---------- the figure's surface, for the checks ----------
_f = open(os.path.join(OUT, "figure.bin"), "rb").read(); _n = struct.unpack("<I", _f[8:12])[0]
_h = json.loads(_f[12:12 + _n]); _b = 12 + _n; BONES = _h["bones"]
_m = _h["meshes"][0]; _c = _m["vertices"]
def _arr(at, n, t): return np.frombuffer(_f, t, n, _b + at)
_lo, _hi = np.array(_m["low"]), np.array(_m["high"]); _pick = np.arange(0, _c, 23)
PTS = (_arr(_m["positions"], _c * 3, "<u2").reshape(-1, 3)[_pick] / 65535.0) * (_hi - _lo) + _lo
PB = _arr(_m["bones"], _c * 4, "u1").reshape(-1, 4)[_pick]; PW = _arr(_m["weights"], _c * 4, "u1").reshape(-1, 4)[_pick] / 255.0
BIND_INV = np.array([np.linalg.inv(np.array(m).reshape(4, 4)) for m in _h["bind"]])
_main = np.array([BONES[i] for i in PB[:, 0]])
_5 = [False] * 5
IS_FOOT = np.array([n.startswith(("foot", "half_ankle", "toe")) for n in _main] + _5); IS_HAND = np.array([n.startswith(("wrist", "finger", "metacarpal", "half_wrist")) for n in _main] + _5)
def surface(mats):
    """Where the sample points of the body are. mats: world matrices of BONES."""
    S = np.array([np.array(m) for m in mats]) @ BIND_INV; P = np.c_[PTS, np.ones(len(PTS))]
    r = np.zeros((len(P), 3))
    for k in range(4): r += PW[:, k, None] * np.einsum("nij,nj->ni", S[PB[:, k]], P)[:, :3]
    return r / np.maximum(PW.sum(1, keepdims=True), 1e-6)

# ---------- things ----------
class Thing:
    """A simple solid. `solid`: the body must not go into it (boxes and cylinders are checked by their box)."""
    def __init__(self, name, color, alpha=1.0):
        self.name, self.color, self.alpha = name, color, alpha; self.v, self.n = [], []; self.solids = []; self.at = Matrix.Identity(4); self.line = False
    def tri(self, a, b, c, na=None, nb=None, nc=None):
        f = (b - a).cross(c - a)
        if f.length < 1e-12: return
        f.normalize(); self.v += [a[:], b[:], c[:]]; self.n += [(x or f)[:] for x in (na, nb, nc)]
    def box(self, size, center, rot=(0, 0, 0), solid=False):
        R = rot_z(rad(rot[2])) @ rot_y(rad(rot[1])) @ rot_x(rad(rot[0])); C = V(center); h = V(size) / 2
        for ax in range(3):
            for sg in (-1, 1):
                a, b = (ax + 1) % 3, (ax + 2) % 3
                q = []
                for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = V(0, 0, 0); p[ax] = sg * h[ax]; p[a] = u * h[a]; p[b] = w * h[b]; q.append(C + R @ p)
                if sg < 0: q.reverse()
                self.tri(q[0], q[1], q[2]); self.tri(q[0], q[2], q[3])
        if solid: self.solids.append((np.array(C), np.array(R), np.array(h)))
        return self
    def rod(self, p, q, r, r2=None, sides=20, caps=True):
        p, q = V(p), V(q); r2 = r if r2 is None else r2; w = (q - p).normalized(); u = w.orthogonal().normalized(); v = w.cross(u)
        ring = [(math.cos(2 * math.pi * k / sides) * u + math.sin(2 * math.pi * k / sides) * v) for k in range(sides + 1)]
        for a, b in zip(ring, ring[1:]):
            self.tri(p + r * a, p + r * b, q + r2 * b, a, b, b); self.tri(p + r * a, q + r2 * b, q + r2 * a, a, b, a)
            if caps: self.tri(p, p + r * b, p + r * a); self.tri(q, q + r2 * a, q + r2 * b)
        return self
    def ball(self, c, r, n=14):
        c = V(c); P = lambda i, j: V(math.sin(math.pi * i / n) * math.cos(2 * math.pi * j / n), math.sin(math.pi * i / n) * math.sin(2 * math.pi * j / n), math.cos(math.pi * i / n))
        for i in range(n):
            for j in range(n):
                a, b, d, e = P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)
                self.tri(c + r * a, c + r * b, c + r * d, a, b, d); self.tri(c + r * a, c + r * d, c + r * e, a, d, e)
        return self
    def ring(self, c, axis, R, r, n=28, m=8):
        c, w = V(c), V(axis).normalized(); u = w.orthogonal().normalized(); v = w.cross(u)
        def P(i, j):
            a, b = 2 * math.pi * i / n, 2 * math.pi * j / m; d = math.cos(a) * u + math.sin(a) * v; k = math.cos(b) * d + math.sin(b) * w
            return c + R * d + r * k, k
        for i in range(n):
            for j in range(m):
                (a, x), (b, y), (d, z), (e, t) = P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1); self.tri(a, b, d, x, y, z); self.tri(a, d, e, x, z, t)
        return self
STEEL, BLACK, PAD, FRAME, RUBBER = (.55, .57, .60), (.10, .11, .13), (.05, .055, .07), (.20, .22, .25), (.75, .20, .12)
def barbell(half_grip=0.655, plate=0.225):
    """Bar along X with its centre at the origin. Moves with the pose key 'bar'."""
    s = Thing("bar", STEEL).rod((-.655, 0, 0), (.655, 0, 0), .014); p = Thing("bar:Plate", BLACK, .35)
    for k in (-1, 1): s.rod((k * .655, 0, 0), (k * .685, 0, 0), .04).rod((k * .685, 0, 0), (k * 1.10, 0, 0), .025); p.rod((k * .687, 0, 0), (k * .735, 0, 0), plate, sides=40)
    return [s, p]
def short_bar(name="bar", half=0.30): return [Thing(name, STEEL).rod((-half, 0, 0), (half, 0, 0), .014)]
def dumbbell(name):
    """Handle along X. Give each one its own name, for example dbL and dbR."""
    t = Thing(name, STEEL).rod((-.07, 0, 0), (.07, 0, 0), .014); h = Thing(name + ":head", BLACK)
    for k in (-1, 1): h.rod((k * .062, 0, 0), (k * .145, 0, 0), .058, sides=24)
    return [t, h]
def kettlebell(name="kb"):
    """The grip is at the origin; the ball hangs 0.13 m under it (-Z). The handle is along X."""
    return [Thing(name, BLACK).ball((0, 0, -.155), .095).rod((-.055, 0, 0), (.055, 0, 0), .015).rod((-.055, 0, 0), (-.07, 0, -.09), .015).rod((.055, 0, 0), (.07, 0, -.09), .015)]
def bench(top=0.43, y0=-0.20, y1=1.05, back_angle=None, hinge_y=0.12):
    """Flat bench along Y. With back_angle (degrees from flat) the part behind hinge_y goes up."""
    p, f = Thing("bench", PAD), Thing("benchframe", FRAME)
    if back_angle is None: p.box((.30, y1 - y0, .07), (0, (y0 + y1) / 2, top - .035), solid=True)
    else:
        p.box((.30, hinge_y - y0, .07), (0, (y0 + hinge_y) / 2, top - .035), solid=True); L = y1 - hinge_y; a = rad(back_angle)
        c = V(0, hinge_y, top) + rot_x(a) @ V(0, L / 2, -.035); p.box((.30, L, .07), c, (back_angle, 0, 0), solid=True)
        f.rod((0, hinge_y + math.cos(a) * L * .6, top - .07 + math.sin(a) * L * .6), (0, hinge_y + L * .6, .04), .02)
    for y in (y0 + .1, (y1 if back_angle is None else hinge_y + .35) - .1): f.box((.05, .05, top - .07), (0, y, (top - .07) / 2)).box((.46, .05, .04), (0, y, .02))
    return [p, f]
def mat(): return [Thing("mat", (.10, .16, .22)).box((.70, 1.9, .012), (0, 0, .002))]
def line(name, r=.004, color=(.75, .77, .80)):
    """A cable, a strap or a band. The pose gives (start, end) for it."""
    t = Thing(name, color).rod((0, 0, 0), (0, 0, 1), r, sides=10); t.line = True; return [t]
def pulley_post(x=0, y=-0.9, height=2.1, pulley_z=2.0, side=False):
    """Cable tower. Its pulley is at (x, y, pulley_z)."""
    d = .12
    f = Thing("tower", FRAME).box((.10, .10, height), (x + (math.copysign(d, x) if side else 0), y - (0 if side else d), height / 2)).box((.60, .40, .05), (x + (math.copysign(d, x) if side else 0), y - (0 if side else d), .025))
    return [f, Thing("pulley", STEEL).rod((x - .012, y, pulley_z), (x + .012, y, pulley_z), .05)]

# ---------- the body ----------
class Body:
    def __init__(self):
        self.rig = Rig(bpy.data.objects["Human.rig"]); self.start()
        R = self.rig.rest_head; self.R = R; self.hip0 = (R("upperleg01.L") + R("upperleg01.R")) / 2
        self.THIGH = (R("lowerleg01.L") - R("upperleg01.L")).length; self.SHANK = (R("foot.L") - R("lowerleg01.L")).length
        self.UPPER = (R("lowerarm01.L") - R("upperarm01.L")).length; self.FORE = (R("wrist.L") - R("lowerarm01.L")).length
        self.ANKLE_H = R("foot.L").z; self.HIP_H = self.hip0.z
        self.tw, self.s = {}, 0
    def t(self, name):
        """The size of a mistake at this moment (see `mistake`)."""
        v = self.tw.get(name, 0); return mix(v[0], v[1], self.s) if isinstance(v, tuple) else v * self.s
    def start(self): self.rig.reset(); self.err = {}; self.angles = {}; self._lift = (0, 0); self.warn = []
    # --- trunk
    def hips(self, at, pitch=0, roll=0, yaw=0):
        """Middle of the hip joints. pitch: + = trunk forward (90 = face down, -90 = on the back); roll: + = toward the left side; yaw: + = turn to the left."""
        pitch += self.t("lean"); roll += self.t("roll"); at = V(at) + V(0, self.t("hips_back"), self.t("hips_up"))
        rigkit.place_root(self.rig, rot_z(rad(yaw)) @ rot_x(rad(pitch)) @ rot_y(rad(roll)), V(at))
    def spine(self, flex=0, turn=0, side=0, upper=None):
        """Bend of the trunk above the pelvis: flex + = round forward, - = arch; turn + = to the left; side + = to the left.
        upper: a different flex for the chest part (flex is then the lower back only)."""
        flex += self.t("round"); side += self.t("side"); turn += self.t("turn")
        if upper is not None: upper += self.t("round")
        low, up = (flex * .5, flex * .5) if upper is None else (flex, upper)
        for n, f, t, d in (("spine05", low * .34, .06, .2), ("spine04", low * .33, .07, .2), ("spine03", low * .33, .10, .2), ("spine02", up * .5, .40, .2), ("spine01", up * .5, .37, .2)):
            P = self.rig.delta(self.rig.parent[n]); self.rig.set_delta(n, P @ rot_z(rad(turn * t)) @ rot_x(rad(f)) @ rot_y(rad(side * d)))
    def neck(self, flex=0, turn=0, side=0):
        flex += self.t("neck")
        for n in ("neck01", "neck02", "neck03", "head"):
            P = self.rig.delta(self.rig.parent[n]); self.rig.set_delta(n, P @ rot_z(rad(turn / 4)) @ rot_x(rad(flex / 4)) @ rot_y(rad(side / 4)))
    def chest(self, p=None):
        """The movement of the chest: a matrix, or the place of a point that is given in the standing rest pose."""
        m = self.rig.world("spine01") @ self.rig.rest["spine01"].inverted(); return m if p is None else m @ V(p)
    def pelvis(self, p=None):
        m = self.rig.world("root") @ self.rig.rest["root"].inverted(); return m if p is None else m @ V(p)
    def shoulders(self, up=0, back=0):
        """Shoulder blades for both sides: up + = shrug, back + = pulled together (- = forward). Call it before the arms."""
        self._lift = (up + self.t("shrug"), back - self.t("shoulders_forward"))
    def _clavicle(self, side, extra):
        sx = SX[side]; t = self.chest().to_3x3(); up, back = self._lift
        self.rig.set_delta("clavicle." + side, t @ rot_y(rad(-sx * (up + extra))) @ rot_z(rad(sx * back)))
    # --- arms
    def shoulder(self, side): return self.rig.head("upperarm01." + side)
    def hip(self, side): return self.rig.head("upperleg01." + side)
    def hand(self, side, at, palm, along, elbow=None, grip="closed"):
        """Hand with the middle of the grip (or of the palm) at `at`. palm = direction out of the palm; along = from the wrist to the
        knuckles; elbow = the direction to which the elbow points. grip: closed, open or flat."""
        t = self.chest().to_3x3(); a = V(along).normalized(); p = V(palm); p = (p - p.dot(a) * a).normalized()
        W = V(at) - .085 * a - (.027 if grip == "closed" else .018) * p
        self._clavicle(side, 0); d = (W - self.shoulder(side)).normalized(); elev = deg(math.acos(max(-1, min(1, -d.dot(t @ UP)))))
        self._clavicle(side, .20 * max(0, elev - 45))                               # the shoulder blade turns up when the arm goes up
        hint = V(elbow) if elbow is not None else t @ V(SX[side] * .5, .6, -.6)
        hint = V(hint).normalized() + V(SX[side] * self.t("elbows_out"), 0, 0)
        self.rig.limb("arm", side, W, hint, end_delta=self.rig.hand_delta(side, a, p)); self._grip(side, grip)
        self.err["hand" + side] = (self.rig.head("wrist." + side) - W).length; self._arm_angles(side)
    def arm(self, side, flex=0, abduct=0, rotate=0, elbow=0, pronate=90, grip="open", wrist=0):
        """Arm by joint angles from hanging: flex forward, abduct to the side, rotate + = outward, elbow bend, pronate 0 = palm forward,
        90 = palm to the body, 180 = palm back; wrist + = bend toward the palm."""
        sx = SX[side]; self._clavicle(side, .20 * max(0, max(abs(flex), abs(abduct)) - 45)); C = self.chest().to_3x3()
        D = C @ rot_x(rad(-flex)) @ rot_y(rad(-sx * abduct)) @ rot_z(rad(sx * rotate)); F = D @ rot_x(rad(-elbow)); r = self.R
        S = self.shoulder(side); W = S + D @ (r("lowerarm01." + side) - r("upperarm01." + side)) + F @ (r("wrist." + side) - r("lowerarm01." + side))
        self.rig.limb("arm", side, W, D @ BACK, end_delta=F @ rot_z(rad(-sx * pronate)) @ rot_x(rad(-wrist)))
        self._grip(side, grip); self.err["hand" + side] = 0; self._arm_angles(side)
    def _grip(self, side, grip):
        if grip == "closed": self.rig.curl(side, degrees=(70, 80, 50), thumb=(20, 30, 30))
        elif grip == "open": self.rig.curl(side, degrees=(18, 22, 12), thumb=(5, 8, 8))
    def grip(self, side):
        """Middle of the closed hand."""
        a0, n0, _ = self.rig.hand_frame(side); d = self.rig.delta("wrist." + side); return self.rig.head("wrist." + side) + d @ (.085 * a0 + .027 * n0)
    def hand_matrix(self, side):
        """For a thing in the hand: its origin is in the grip; its X is the handle, its -Z points from the knuckles to the floor when the arm hangs."""
        a0, n0, h = self.rig.hand_frame(side); d = self.rig.delta("wrist." + side); m = Matrix((d @ a0.cross(n0), d @ n0, d @ -a0)).transposed().to_4x4()
        m.translation = self.grip(side); return m
    def _arm_angles(self, side):
        S, E, W = (self.rig.head(n + "." + side) for n in ("upperarm01", "lowerarm01", "wrist")); self.angles["elbow" + side] = deg((E - S).angle(W - E))
    # --- legs
    def foot(self, side, at, toe_out=0, heel=0, z=0, tilt=None, knee=None, track=True):
        """Foot on a surface. at = (x, y) or (x, y, z) of the ankle when the foot is flat; heel = degrees that the heel is up (turns about the
        ball of the foot); z = height of the surface; tilt = a 3x3 matrix for a sloped plate (at is then the ankle itself, 3 numbers).
        knee: direction of the knee; without it the knee goes in the line of the foot."""
        heel += self.t("heel")
        sx = SX[side]; F = (tilt if tilt is not None else Matrix.Identity(3)) @ rot_z(rad(sx * toe_out)); foot0 = self.R("foot." + side)
        if tilt is not None: A = V(at)
        else:
            A = V(at[0], at[1], (at[2] if len(at) > 2 else self.ANKLE_H + z)); ball = V(0, -.105, -self.ANKLE_H + .012)
            if heel: A = A + F @ ball - F @ rot_x(rad(heel)) @ ball
        E = F @ rot_x(rad(heel)); toe = V(knee) if knee is not None else F @ FWD
        if knee is None and track:
            nrm = toe.cross(UP).normalized(); L = "leg"
            off = lambda d: (self.rig.middle(L, side, A, rot_z(d) @ toe) - A).dot(nrm); lo, hi = -1.2, 1.2
            if off(lo) * off(hi) < 0:
                for _ in range(30):
                    m = (lo + hi) / 2; lo, hi = (m, hi) if off(lo) * off(m) > 0 else (lo, m)
                toe = rot_z((lo + hi) / 2) @ toe
        toe = rot_z(rad(-sx * self.t("knees_in"))) @ toe
        self.rig.limb("leg", side, A, toe, end_delta=E); self.err["foot" + side] = (self.rig.head("foot." + side) - A).length; self._leg_angles(side)
    def leg(self, side, flex=0, abduct=0, rotate=0, knee=0, ankle=0):
        """Leg by joint angles from standing: flex = thigh forward (- = back), abduct to the side, rotate + = outward, knee bend, ankle + = toes up."""
        sx = SX[side]; P = self.pelvis().to_3x3(); r = self.R
        D = P @ rot_x(rad(-flex)) @ rot_y(rad(-sx * abduct)) @ rot_z(rad(sx * rotate)); S = D @ rot_x(rad(knee))
        A = self.hip(side) + D @ (r("lowerleg01." + side) - r("upperleg01." + side)) + S @ (r("foot." + side) - r("lowerleg01." + side))
        self.rig.limb("leg", side, A, D @ FWD, end_delta=S @ rot_x(rad(-ankle))); self.err["foot" + side] = 0; self._leg_angles(side)
    def _leg_angles(self, side):
        H, K, A = (self.rig.head(n + "." + side) for n in ("upperleg01", "lowerleg01", "foot")); self.angles["knee" + side] = deg((K - H).angle(A - K))
        d = self.rig.delta("lowerleg02." + side).transposed() @ self.rig.delta("foot." + side); toe = d @ FWD; self.angles["ankle" + side] = deg(math.atan2(toe.z, -toe.y))
        t = self.pelvis().to_3x3().transposed() @ (K - H).normalized(); self.angles["hip" + side] = deg(math.atan2(-t.y, -t.z))
    def knee(self, side): return self.rig.head("lowerleg01." + side)
    def ankle(self, side): return self.rig.head("foot." + side)
    def elbow(self, side): return self.rig.head("lowerarm01." + side)

LIMITS = {"elbow": (-1, 152), "knee": (-1, 158), "ankle": (-62, 48), "hip": (-35, 180)}
REGISTRY = {}

def mistake(base, index, text, range=1.0, fn=None, skip=(), view=None, seconds=None, **how):
    """The wrong version of a movement. `index` = the place of the mistake in the guide's list; `text` = the start of that line (it is checked).
    how: sizes at s = 1 that grow with s, or (size at s = 0, size at s = 1):
      lean, roll (degrees of the pelvis), hips_back, hips_up (metres), round (spine flex; - = arch), side, turn, neck, shrug, shoulders_forward,
      elbows_out (0.5 to 3), heel (degrees up), knees_in (degrees).   range: how much of the way is done (0.5 = half).
    fn: a full pose function, if these are not enough. All other values come from the correct movement."""
    o = dict(REGISTRY[base]); o["skip"] = set(o["skip"]) | set(skip) | {"balance"}; o.update(tw=how, range=range, text=text, base=base, index=index)
    if fn: o["fn"] = fn
    if view is not None: o["view"] = view
    if seconds: o["seconds"] = seconds
    REGISTRY[f"{base}~{index}"] = o

def movement(id, seconds=(1.8, .3, 1.5, .6), things=(), view=30, cycle=None, ground=True, balance=False, skip=(), path=None, fps=FPS):
    """Decorator for pose(b, s) -> dict of matrices for the things.  s goes 0 -> 1 in seconds[0], stays for seconds[1], goes back in
    seconds[2] and rests for seconds[3]. With cycle=T: pose(b, t), t goes 0 -> 1 one time in T seconds (the end must be the start).
    view: the first camera turn in degrees (0 front, 90 the figure's left side, 180 back).
    path: the thing or joint whose way is drawn as a line (wristL, kneeL, footL, hips, or the name of a thing); None = the thing or joint that moves most; False = no line.
    fps: pictures per second (15; 25 or 30 for fast movements and for movements from a video).
    balance=True checks that the body is over the feet. skip: names of checks that do not fit (say why in a comment)."""
    def deco(fn): REGISTRY[id] = dict(fn=fn, seconds=seconds, things=list(things), view=view, cycle=cycle, ground=ground, balance=balance, skip=set(skip), path=path, fps=fps); return fn
    return deco

def _row(m, scale=None):
    l, q, s = m.decompose(); r = [l.x, l.y, l.z, q.x, q.y, q.z, q.w]; return r if scale is None else r + [scale]
def _line(p, q):
    p, q = V(p), V(q); d = q - p; m = V(0, 0, 1).rotation_difference(d.normalized()).to_matrix().to_4x4(); m.translation = p; return m, d.length

def build(id):
    o = REGISTRY[id]; b = Body(); problems = {}; FPS = o["fps"]
    def bad(name, text, amount=0):
        if name in o["skip"]: return
        if name not in problems or amount > problems[name][1]: problems[name] = (text, amount)
    if o["cycle"]: n = max(8, round(o["cycle"] * FPS)); S = [k / n for k in range(n + 1)]; peak = .5
    else:
        d, h, u, r = (max(1, round(x * FPS)) for x in o["seconds"])
        S = [smooth(k / d) for k in range(d + 1)] + [1.0] * h + [1 - smooth(k / u) for k in range(1, u + 1)] + [0.0] * r; peak = (d + h / 2) / (len(S) - 1)
    b.tw = o.get("tw", {}); way = {}
    B, T, low, high, lastm, span = [], [], np.full(3, 9.), np.full(3, -9.), None, {}
    for f, s in enumerate(S):
        s *= o.get("range", 1.0); b.start(); b.s = s; given = o["fn"](b, s) or {}
        b.rig.half_joints(); M = [b.rig.world(n) for n in BONES]; B.append([_row(m) for m in M])
        P = surface(M); hm = b.rig.world("head") @ b.rig.rest["head"].inverted()       # the skull is not in the muscle points
        P = np.r_[P, np.array([(hm @ V(x, y, z))[:] for x, y, z in ((0, -.10, 1.60), (0, .10, 1.62), (0, 0, 1.705), (.075, 0, 1.63), (-.075, 0, 1.63))])]
        low = np.minimum(low, P.min(0)); high = np.maximum(high, P.max(0))
        for k, e in b.err.items():
            if e > .006: bad("reach", f"{k} misses its place by {e * 100:.1f} cm at s={s:.2f}", e)
        for k, a in b.angles.items():
            lo, hi = LIMITS[k[:-1]]; span.setdefault(k, [a, a]); span[k] = [min(span[k][0], a), max(span[k][1], a)]
            if not lo <= a <= hi: bad("angle " + k, f"{k} is {a:.0f} degrees at s={s:.2f} (limit {lo}..{hi})", max(lo - a, a - hi))
        if o["ground"]:
            z = P[~IS_FOOT][:, 2].min()
            if z < -.020: bad("floor", f"the body goes {-z * 100:.1f} cm into the floor at s={s:.2f}", -z)
            z = P[IS_FOOT][:, 2].min()
            if z < -.045: bad("foot floor", f"a foot goes {-z * 100:.1f} cm into the floor at s={s:.2f}", -z)
            if P[:, 2].min() > .03: bad("float", f"nothing touches the floor at s={s:.2f}: lowest point {P[:, 2].min() * 100:.1f} cm", P[:, 2].min())
        for k, j in dict(wristL="wrist.L", wristR="wrist.R", kneeL="lowerleg01.L", kneeR="lowerleg01.R", footL="foot.L", footR="foot.R").items(): way.setdefault(k, []).append(b.rig.head(j)[:])
        way.setdefault("hips", []).append(((b.hip("L") + b.hip("R")) / 2)[:])
        row = []
        for t in o["things"]:
            g = given.get(t.name.split(":")[0]); 
            if t.line:
                assert g is not None, f"the pose of {id} must return (start, end) for the line {t.name}"
                m, L = _line(*g); row.append(_row(m, L))
            else:
                m = t.at if g is None else (g if isinstance(g, Matrix) else Matrix.Translation(V(g))); row.append(_row(m, 1.0))
                if ":" not in t.name and g is not None: way.setdefault("#" + t.name, []).append(m.translation[:])
                Mi = np.array(m.inverted())
                for c, R, h in t.solids:
                    q = ((P @ Mi[:3, :3].T + Mi[:3, 3]) - c) @ R; ins = np.all(np.abs(q) < h, 1) & ~IS_HAND
                    if ins.any():
                        dep = (h - np.abs(q[ins])).min(1).max()
                        if dep > .032: bad("solid", f"the body goes {dep * 100:.1f} cm into '{t.name}' at s={s:.2f}", dep)
        T.append(row)
        if o["balance"]:
            c = P.mean(0); feet = P[IS_FOOT & (P[:, 2] < .10)]
            if len(feet):
                lo, hi = feet.min(0) - .03, feet.max(0) + .03
                off = max(lo[0] - c[0], c[0] - hi[0], lo[1] - c[1], c[1] - hi[1])
                if off > 0: bad("balance", f"the centre of the body is {off * 100:.1f} cm outside the feet at s={s:.2f}", off)
        now = np.array([m.translation[:] for m in M])
        if lastm is not None:
            v = np.linalg.norm(now - lastm, axis=1); k = int(v.argmax())
            if v[k] * FPS > 7: bad("jump", f"{BONES[k]} moves {v[k] * 100:.0f} cm in one frame at s={s:.2f}", v[k])
        lastm = now
        if f == 0: first = now
    e = np.linalg.norm(lastm - first, axis=1).max()
    if e > .004: bad("loop", f"the last pose is {e * 100:.1f} cm away from the first", e)
    # the line of the movement
    paths = []
    if o["path"] is not False and (o["path"] or not o["cycle"]):
        A = {k: np.array(v) for k, v in way.items()}; go = {k: float(np.linalg.norm(v.max(0) - v.min(0))) for k, v in A.items()}
        pick = o["path"] and (("#" + o["path"]) if "#" + o["path"] in A else o["path"])
        if not pick:
            th = [k for k in go if k[0] == "#" and go[k] > .12 and k[1:].startswith(("bar", "db", "kb", "ball", "rope", "handle"))]
            pick = max(th or [k for k in go if k[0] != "#"], key=lambda k: go[k])
        ks = [pick] + [k for k in A if k != pick and k[:-1] == pick[:-1] and pick[-1] in "LR" and go[k] > .5 * go[pick]]
        n_ = len(S) if o["cycle"] else int(np.argmax(S)) + 1
        if go[pick] > .06: paths = [[[round(float(x), 3) for x in A[k][i]] for i in sorted(set(np.linspace(0, n_ - 1, min(n_, 26)).round().astype(int)))] for k in ks]
    # file
    blob = bytearray()
    def put(a):
        while len(blob) % 4: blob.append(0)
        at = len(blob); blob.extend(a.tobytes()); return at
    def fix(a, w):
        a = np.array(a, 'f4').reshape(len(S), -1, w)
        for k in range(1, len(a)):
            neg = (a[k, :, 3:7] * a[k - 1, :, 3:7]).sum(-1) < 0; a[k, neg, 3:7] *= -1
        return a.astype('<f2')
    c, size = (low + high) / 2, high - low
    head = dict(name=id, fps=FPS, frames=len(S), peak=round(peak, 3), view=o["view"], center=[round(float(x), 3) for x in c], size=[round(float(x), 3) for x in size], paths=paths, things=[])
    head["bones"] = put(fix(B, 7)); head["thingPoses"] = put(fix(T, 8)) if o["things"] else 0
    for t in o["things"]:
        head["things"].append(dict(name=t.name, color=t.color, alpha=t.alpha, corners=len(t.v), positions=put(np.array(t.v, '<f4')), normals=put(np.array(t.n, '<f4'))))
    h = json.dumps(head).encode()
    while (len(h) + 12) % 4: h += b" "
    os.makedirs(TO, exist_ok=True)
    with open(os.path.join(TO, id + ".motion"), "wb") as fo: fo.write(b"HEATMOT1" + struct.pack("<I", len(h)) + h + bytes(blob))
    ang = " ".join(f"{k} {a:.0f}..{z:.0f}" for k, (a, z) in sorted(span.items()) if k.endswith("L"))
    print(f"MOVE {id}: {'OK' if not problems else 'PROBLEM'} frames {len(S)} {(len(h) + len(blob)) // 1000} kB | {ang}")
    for k, (t, _) in problems.items(): print(f"   ! {k}: {t}")
    return not problems

def main():
    text = "".join(open(f).read() for f in sorted(glob.glob(os.path.join(HERE, "../../Packages/HeatCore/Sources/HeatCore/ExerciseGuide*.swift"))))
    for i, o in REGISTRY.items():
        if "~" in i:
            part = text.split(f'"{o["base"]}": ExerciseGuide(')[1].split("mistakes: [")[1].split("],")[0]; lines = [x.strip().strip('",') for x in part.strip().split("\n")]
            assert lines[o["index"]].startswith(o["text"]), f"{i}: mistake {o['index']} is: {lines[o['index']]}"
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    good = [build(i) for i in (want or REGISTRY)]; print(f"DONE {sum(good)} of {len(good)} without problems")
