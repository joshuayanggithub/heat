"""Barbell back squat (high bar). Builds the animation on the base figure and saves out/squat.blend.
Run:  blender -b out/anatomy.blend --python squat.py
The movement is written from the constraints of the lift: feet flat and fixed, the bar over the middle of
the foot, the back straight, the hips below the knees at the bottom, the knees over the toes."""
import bpy, sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from mathutils import Matrix, Vector, Quaternion
from rigkit import *

arm = bpy.data.objects["Human.rig"]; body = bpy.data.objects["Human"]
assert arm.matrix_world == Matrix.Identity(4), "the skeleton must be at the origin"
rig = Rig(arm)
R = rig.rest_head
SIDES = (("L", 1), ("R", -1))

TOE_OUT = math.radians(22)          # feet turned out
UP = R("upperarm01.L").z                 # height of the shoulder joint
STANCE = 0.225 if not rig.anatomy else 0.185                      # ankle distance from the centre line (a little wider than the shoulders)
SHANK_LEAN_BOTTOM = math.radians(34)
GRIP = 0.36 if not rig.anatomy else 0.33                         # hand distance from the centre line
FRAMES = dict(down=60, hold=9, up=45, top=21)

hip_mid0 = (R("upperleg01.L") + R("upperleg01.R")) / 2
ankle = {s: Vector((sx * STANCE, R("foot.L").y, R("foot.L").z)) for s, sx in SIDES}
toe = {s: Vector((sx * math.sin(TOE_OUT), -math.cos(TOE_OUT), 0)) for s, sx in SIDES}
L1 = (R("lowerleg01.L") - R("upperleg01.L")).length; L2 = (R("foot.L") - R("lowerleg01.L")).length
mid_foot_y = R("foot.L").y - 0.075 * math.cos(TOE_OUT)      # middle of the foot, in front of the ankle

# The bar lies on the upper trapezius: find the back surface of the body there.
vg_body = body.vertex_groups["body"].index
back = max(v.co.y for v in body.data.vertices
           if abs(v.co.x) < 0.09 and UP + 0.012 < v.co.z < UP + 0.052 and any(g.group == vg_body and g.weight > 0.5 for g in v.groups))
BAR0 = Vector((0, back + 0.016, UP + 0.032))      # shaft radius 14 mm + 2 mm
print(f"REST hip {hip_mid0[:]} thigh {L1:.3f} shank {L2:.3f} back surface y {back:.3f} bar {BAR0[:]} midfoot y {mid_foot_y:.3f}")

def hip_path(s):
    """Hip joint centre (y back, z up) for depth s: 0 standing, 1 bottom."""
    knee_z = ankle["L"].z + L2 * math.cos(SHANK_LEAN_BOTTOM)
    z_top, z_bot = hip_mid0.z - 0.012, knee_z - 0.012          # bottom: hip crease just below the top of the knee
    y_top, y_bot = -0.03, HIP_BACK
    return y_top + (y_bot - y_top) * s, z_top + (z_bot - z_top) * s

def lean_for(y_h, z_h, bar_y):
    """Forward lean of the trunk (rad) that puts the bar at bar_y."""
    r = BAR0 - hip_mid0
    lo, hi = 0.0, math.radians(75)
    for _ in range(40):
        a = (lo + hi) / 2
        y = y_h + r.y * math.cos(a) - r.z * math.sin(a)
        lo, hi = (a, hi) if y > bar_y else (lo, a)
    return (lo + hi) / 2

def pose(s, fault=None):
    """Sets the whole body for depth s (0 standing, 1 bottom). Returns the bar matrix and check values."""
    rig.reset()
    y_h, z_h = hip_path(s)
    bar_y = (mid_foot_y + 0.035) + (-0.035) * s            # over the middle of the foot at the bottom
    a = lean_for(y_h, z_h, bar_y)
    hip = Vector((0, y_h, z_h)); rot = rot_x(a)
    m = (rot @ rig.rest["root"].to_3x3()).to_4x4()
    m.translation = hip + rot @ (R("root") - hip_mid0)
    rig.set_world("root", m)
    for n in ("neck01", "neck02", "neck03", "head"): rig.rotate_world(n, rot_x(-0.16 * a))   # eyes forward, not at the floor
    info = {"s": s, "lean": math.degrees(a), "hip": (y_h, z_h)}
    for side, sx in SIDES:
        # knee in the vertical plane of the foot ("knees follow the toes")
        nrm = toe[side].cross(Vector((0, 0, 1))).normalized()
        want = sx * 0.11 * math.sin(math.pi * s / 1.25) if fault == "knees_in" else 0.0   # metres off the foot line
        def off(d):
            return (rig.middle("leg", side, ankle[side], rot_z(d) @ toe[side]) - ankle[side]).dot(nrm) - want
        lo, hi = -1.2, 1.2
        if off(lo) * off(hi) < 0:
            for _ in range(40):
                mid = (lo + hi) / 2
                lo, hi = (mid, hi) if off(lo) * off(mid) > 0 else (lo, mid)
        K = rig.limb("leg", side, ankle[side], rot_z((lo + hi) / 2) @ toe[side],
                     end_delta=rot_z(sx * TOE_OUT), rest_hint=(0, -1, 0))
        if side == "L":
            A = rig.head("foot.L"); shank = K - A
            info.update(knee=K[:], shank_lean=math.degrees(math.acos(max(-1, min(1, shank.z / shank.length)))),
                        knee_past_toe=(K - A).dot(toe["L"]) - 0.21, knee_off_foot_line=(K - A).dot(nrm),
                        ankle_err=(A - ankle[side]).length, hip_below_knee=K.z - rig.head("upperleg01.L").z)
    # the bar and the hands move with the upper back
    torso = rig.world("spine01") @ rig.rest["spine01"].inverted(); t3 = torso.to_3x3()
    bar = torso @ Matrix.Translation(BAR0)
    along = Vector((0, -math.sin(math.radians(18)), math.cos(math.radians(18))))     # wrist to knuckles
    palm = Vector((0, -math.cos(math.radians(18)), -math.sin(math.radians(18))))     # out of the palm, toward the bar
    for side, sx in SIDES:
        rig.rotate_world("clavicle." + side, t3 @ rot_z(sx * math.radians(9)) @ t3.transposed())     # shoulder blades together
        grip = BAR0 + Vector((sx * GRIP, 0, 0))
        wrist = torso @ (grip - 0.085 * along - 0.027 * palm)
        rig.limb("arm", side, wrist, t3 @ Vector((sx * 0.30, 0.55, -1.0)), end_delta=rig.hand_delta(side, t3 @ along, t3 @ palm))
        rig.curl(side)
        if side == "L": info["wrist_err"] = (rig.head("wrist.L") - wrist).length
    info["bar"] = bar.translation[:]
    return bar, info

# hips back at the bottom: choose it so that the shank leans by the wanted angle
HIP_BACK = 0.15
for _ in range(30):
    _, i = pose(1.0)
    HIP_BACK += (i["shank_lean"] - math.degrees(SHANK_LEAN_BOTTOM)) * 0.004
bar_obj = barbell(1)
sc = bpy.context.scene
FAULT = os.environ.get("HEAT_FAULT") or None
schedule = [smooth(k / (FRAMES["down"] - 1)) for k in range(FRAMES["down"])] + [1.0] * FRAMES["hold"]
schedule += [1 - smooth(k / (FRAMES["up"] - 1)) for k in range(FRAMES["up"])] + [0.0] * FRAMES["top"]
paths = {"bar": [], "hip": [], "knee": []}
for f, s in enumerate(schedule, start=1):
    bar, info = pose(s, FAULT)
    rig.key(f); key_object(bar_obj, f, bar)
    if f <= FRAMES["down"]:                                  # the way down; the way up is the same line
        paths["bar"].append(bar.translation.copy())
        paths["hip"].append(rig.head("upperleg01.L")); paths["knee"].append(rig.head("lowerleg01.L"))
    if f in (1, 30, 60, len(schedule)):
        print("FRAME", f, {k: (round(v, 3) if isinstance(v, float) else tuple(round(x, 3) for x in v)) for k, v in info.items()})
sc.frame_start, sc.frame_end = 1, len(schedule)
sc["heat_schedule"] = [round(x, 6) for x in schedule]      # equal values = equal pictures; the renderer copies them
studio()
# lines that show the movement: the bar goes straight down over the middle of the foot; the hip goes back and down
X = 0.71                                                     # the plane of the left plate
trace("BarPath", [Vector((X, p.y, p.z)) for p in paths["bar"]], (0.15, 0.85, 1.0), 0.006, only_for="CamSide")
trace("MidFoot", [Vector((X, mid_foot_y, 0.0)), Vector((X, mid_foot_y, 0.30))], (0.5, 0.55, 0.6), 0.004, only_for="CamSide")
trace("HipPath", paths["hip"], (1.0, 0.9, 0.2), 0.006, only_for="CamSide")
trace("KneePath", paths["knee"], (1.0, 0.9, 0.2), 0.006, only_for="CamSide")
highlight(body, ["quads", "glutes"], ["hamstrings", "adductors", "lowerBack", "abs"])
NAME = "squat" + ("_" + FAULT if FAULT else "") + ".blend"
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "out", NAME))
print("CAMS", sc["heat_cams"])
print("SAVED", NAME, "frames", len(schedule), "hip back", round(HIP_BACK, 3))
