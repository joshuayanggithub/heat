"""Movements that follow a real person in a video (video/track.swift, video/clip.py, video/fit.py make the data).
The figure takes the ANGLES of the person: shins, thighs, trunk, elbows and head. Its bones have their own length, so the places of the joints differ a little.
The feet stay on the floor and the hands stay on the bar, because the pose goes through Body.foot and Body.hand."""
from movekit import *

def angle_between(a, b, c): return deg((V(b) - V(a)).angle(V(c) - V(b)))

class Follow:
    """Two feet on the floor. first, last: the pictures of the repetition; join: so many pictures at the end go back to the first pose."""
    def __init__(self, path, first=0, last=None, join=12):
        d = json.load(open(path)); f = d["frames"][first:last]; self.fps = d["fps"]; self.data = d; self.first = first; n = len(f); names = d["names"]; J = {k: i for i, k in enumerate(names)}
        P = np.array([x["joints"] for x in f]); hipup = d["person"]["hipup"]; b = Body(); R = b.R
        lean = np.array([x["lean"] for x in f]); up = np.stack([0 * lean, -np.sin(np.radians(lean)), np.cos(np.radians(lean))], 1)
        g = lambda k: P[:, J[k]]; unit = lambda v: v / np.linalg.norm(v, axis=1, keepdims=True)
        way = {}                                                            # from the ankle to the hip joint, with the bones of the figure
        for s, side in (("L", "left"), ("R", "right")):
            A, KN, HI = g(side + "_foot_joint"), g(side + "_leg_joint"), g(side + "_upLeg_joint") - hipup * up
            way[s] = b.SHANK * unit(KN - A) + b.THIGH * unit(HI - KN)
        hipx = abs(R("upperleg01.L").x)
        self.ankle_x = float(np.median([(hipx - way["L"][:, 0]), (hipx + way["R"][:, 0])]))          # the stance that keeps the angles of the thighs
        hip = (way["L"] + way["R"]) / 2; self.hip = np.c_[0 * lean, hip[:, 1], hip[:, 2] + R("foot.L").z]
        self.v = np.c_[self.hip, lean, [x["splayL"] for x in f], [x["splayR"] for x in f], [x["elbow"] for x in f], [x["head"] for x in f]]
        w = np.clip((np.arange(n) - (n - 1 - join)) / join, 0, 1); w = w * w * (3 - 2 * w); self.v += w[:, None] * (self.v[0] - self.v[-1])
        self.n = n; self.seconds = (n - 1) / self.fps
    def at(self, t):
        """hip, lean, knee directions, elbow, head at t = 0..1"""
        x = t * (self.n - 1); i = min(int(x), self.n - 2); q = self.v[i] + (x - i) * (self.v[i + 1] - self.v[i])
        return V(q[:3]), q[3], (q[4] + q[5]) / 2, q[6], q[7]

class Steps:
    """The person of video/fit_steps.py. The feet get exact places: a foot stays still until it makes a real step, and at the end it is again at its first place.
    The hips and the angles come from the video, picture by picture. level: both feet stand side by side (the mean of the two)."""
    def __init__(self, path, first=0, last=None, join=10, level=False, neck=.5, loop=True):
        d = json.load(open(path)); f = d["frames"][first:last]; self.fps = d["fps"]; self.data = d; self.first = first; self.n = n = len(f); self.seconds = (n - 1) / self.fps
        b = Body(); self.k = k = (b.THIGH + b.SHANK) / (.410 * d["person"]["thigh"] + .378 * d["person"]["shank"]); self.ankle_x = max(.075, k * d["person"]["ax"]); self.leg = b.THIGH + b.SHANK
        col = lambda key: np.array([x[key] for x in f], float); v = {"hy": k * col("hip")[:, 1], "hz": .073 + k * (col("hip")[:, 2] - .073), "lean": col("lean"), "roll": col("roll"), "turn": col("turn")}
        v["neck"] = (col("lean") * .5 + col("head")) - col("lean") if neck is None else -neck * col("lean")
        for s in SIDES: v["b" + s] = k * col("ball" + s)[:, 1]; v["z" + s] = np.maximum(0, k * col("ball" + s)[:, 2]); v["h" + s] = np.clip(col("heel" + s), 0, 68); v["s" + s] = col("splay" + s)
        if "bar" in f[0]: v["bary"] = k * col("bar")[:, 1]; v["barz"] = .073 + k * (col("bar")[:, 2] - .073); v["elbow"] = col("elbow")
        self.swings = {}
        for s in SIDES:
            y = v["b" + s]; go = np.abs(np.gradient(y)) > .006; runs, i = [], 0
            while i < n:
                if go[i]:
                    j = i
                    while j + 1 < n and go[max(0, j - 1):j + 3].any(): j += 1
                    if abs(y[j] - y[i]) > .10: runs.append((max(0, i - 1), min(n - 1, j + 1)))
                    i = j + 1
                else: i += 1
            self.swings[s] = runs; edges = [0] + [e for r in runs for e in r] + [n - 1]; stay = [float(np.median(y[edges[q]:edges[q + 1] + 1])) for q in range(0, len(edges), 2)]
            if loop and len(stay) > 1: stay[-1] = stay[0]
            new = np.empty(n); still = np.ones(n, bool)
            for q, p in enumerate(stay): new[edges[2 * q]:edges[2 * q + 1] + 1] = p
            for q, (a, c) in enumerate(runs):
                w = np.clip((y[a:c + 1] - y[a]) / (y[c] - y[a]), 0, 1); w = np.maximum.accumulate(w); w = (w - w[0]) / (w[-1] - w[0]); new[a:c + 1] = stay[q] + w * (stay[q + 1] - stay[q]); still[a:c + 1] = False
                lift = .035 * np.sin(np.pi * w); v["z" + s][a:c + 1] = np.maximum(v["z" + s][a:c + 1], lift)
            v["b" + s] = new; v["still" + s] = still * 1.0
        if level:
            for a, c in (("bL", "bR"), ("hL", "hR"), ("zL", "zR"), ("sL", "sR")): v[a] = v[c] = (v[a] + v[c]) / 2
            for s in SIDES: v["h" + s] = v["h" + s] * 0; v["z" + s] = v["z" + s] * 0
        # at the end each value goes back to its first value; the hips do this during the last step
        last_step = min([r[-1][0] for r in self.swings.values() if r] + [n - 1 - join]) if loop else n
        for key, x in v.items():
            if key[:5] == "still" or key in ("bL", "bR"): continue
            c = last_step if key == "hy" else n - 1 - join; w = np.clip((np.arange(n) - c) / max(1, n - 1 - c), 0, 1); w = w * w * (3 - 2 * w); v[key] = x + w * (x[0] - x[-1])
        self.v = v
    def at(self, t):
        x = t * (self.n - 1); i = min(int(x), self.n - 2); q = {k: float(a[i] + (x - i) * (a[i + 1] - a[i])) for k, a in self.v.items()}
        q["ankle"] = {s: V(SX[s] * self.ankle_x, q["b" + s] + .105, 0) for s in SIDES}; hz = q["hz"]
        for s in SIDES:                                                       # both legs must reach their feet
            e = rad(q["h" + s]); y = q["b" + s] + .105 * math.cos(e) - .061 * math.sin(e); z = q["z" + s] + .012 + .061 * math.cos(e) + .105 * math.sin(e); far = (y - q["hy"]) ** 2 + (self.ankle_x - .084) ** 2
            hz = min(hz, z + max(.05, (self.leg - .004) ** 2 - far) ** .5)
        q["hz"] = hz; return q
    def legs(self, b, q, toe_out=6):
        b.hips((0, q["hy"], q["hz"]), pitch=q["lean"], roll=q["roll"], yaw=q["turn"]); b.spine(0); b.neck(q["neck"])
        for s in SIDES:
            a = q["ankle"][s]; heel = q["h" + s]
            for _ in range(4):                                                # the heel comes up, or goes down, when the ankle is at its limit
                b.foot(s, (a.x, a.y), z=q["z" + s], heel=heel, toe_out=toe_out, knee=V(SX[s] * math.sin(rad(q["s" + s])), -math.cos(rad(q["s" + s])), 0)); f = b.angles["ankle" + s]
                if -56 <= f <= 42: break
                heel += f - 41 if f > 42 else f + 55
    def show(self, b, t, lean):
        if os.environ.get("CHECK"): print("ANGLE", round(t * (self.n - 1)), *(round(b.angles[k], 1) for k in ("kneeL", "kneeR", "hipL")), round(lean, 1), *(round(x, 4) for j in (b.ankle, b.knee, b.hip, b.shoulder, b.elbow) for s in SIDES for x in j(s)))
