"""Upper-body movements: chest, back, shoulders and arms."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

# ---------- shared helpers ----------
TOP, SEAT = .43, .45                                   # bench top, machine seat top
PULL, PRESS, LOWER = (1.3, .4, 1.8, .6), (1.3, .3, 1.8, .6), (1.8, .3, 1.3, .6)
def M4(R, t=(0, 0, 0)): m = R.to_4x4(); m.translation = V(t); return m
def unit(v): return V(v).normalized()

def stand(b, y=0, z=.855, pitch=0, roll=0, x=0, w=.12, fy=(0, 0), toe=8):
    """Standing base: hips, then both feet flat (fy: y of the left and the right foot)."""
    b.hips((x, y, z), pitch=pitch, roll=roll)
    for i, f in zip(SIDES, fy): b.foot(i, (x + SX[i] * w, f), toe_out=toe)

def lie(b, y=0, top=TOP):
    """On the back on a flat bench (head to +Y), feet flat on the floor."""
    b.hips((0, y, top + .118), pitch=-90)
    for i in SIDES: b.foot(i, (SX[i] * .30, y - .47 + b.t("feet_in")), toe_out=12, knee=(SX[i] * .25, -.4, 1))

def sit(b, y=0, top=SEAT, lean=0, fy=-.42, w=.17, toe=6):
    """Seated base: hip joint 0.115 above the seat, feet flat. lean + = trunk forward."""
    at = V(0, y, top + .115); b.hips(at, pitch=lean)
    b.padm = M4(rot_x(rad(lean)), at) @ Matrix.Translation(-b.hip0)   # pads go with this, not with b.pelvis(): a mistake's lean must not move them
    for i in SIDES: b.foot(i, (SX[i] * w, y + fy), toe_out=toe)

def bar_grip(b, bar, half, palm, along, elbow):
    """Both hands on one bar (along X) at +-half from its middle. elbow(side) gives the elbow direction."""
    for i in SIDES: b.hand(i, bar + V(SX[i] * half, 0, 0), palm=palm, along=along, elbow=elbow(i))

def both_arms(b, **k):
    for i in SIDES: b.arm(i, **k)
def mid_grip(b): return (b.grip("L") + b.grip("R")) / 2
def shoulder_at(b, i, extra=0): b._clavicle(i, extra); return b.shoulder(i)
def rehand(b):
    """Solve the arms again with b.hand from where b.arm put them, so that the ready size elbows_out of a mistake works."""
    if "elbows_out" not in b.tw: return
    for i in SIDES:
        a0, n0, _ = b.rig.hand_frame(i); d = b.rig.delta("wrist." + i); g = b.grip(i)
        hint = b.elbow(i) - (b.shoulder(i) + b.rig.head("wrist." + i)) / 2
        b.hand(i, g, palm=d @ n0, along=d @ a0, elbow=hint)

def seat(top=SEAT, y=.02, depth=.38):
    return [Thing("seat", PAD).box((.38, depth, .06), (0, y, top - .03), solid=True),
            Thing("seatpost", FRAME).box((.06, .06, top - .06), (0, y, (top - .06) / 2)).box((.44, .06, .04), (0, y, .02))]
def backpad(y=.168, z=1.20, h=.62, w=.36):
    """Back pad in the coordinates of the standing rest pose; the pose gives it b.padm."""
    return [Thing("back", PAD).box((w, .06, h), (0, y, z), solid=True)]
def chestpad(y=-.17, z=1.20, h=.40, w=.30, alpha=1.0):
    """Chest pad in rest-pose coordinates (front of the chest is y -0.125); the pose gives it b.padm."""
    return [Thing("cpad", PAD, alpha).box((w, .06, h), (0, y, z), solid=True)]
def column(x, y, h, name="column"):
    return [Thing(name, FRAME).box((.08, .08, h), (x, y, h / 2)).box((.50, .30, .04), (x, y, .02))]
def pulley(name, at, axis=(1, 0, 0)):
    a = V(at); d = V(axis) * .012; return [Thing(name, STEEL).rod(a - d, a + d, .045)]

def arc_hand(b, i, S, r, phi, dz=0, elbow=V(0, .4, -1)):
    """Hand on a horizontal circle about the shoulder S: phi 0 = out to the side, 90 = in front. Neutral vertical handle."""
    o = out(i); p = rad(phi); radial = math.cos(p) * o + math.sin(p) * FWD; tang = -math.sin(p) * o + math.cos(p) * FWD
    at = S + r * radial + V(0, 0, dz); b.hand(i, at, palm=tang, along=radial, elbow=elbow); return at
def swing_arm(name, sx, r, H, dz):
    """Machine arm that turns about a vertical axis H above the shoulder; its handle is r out and H - dz down."""
    return [Thing(name, FRAME).rod((0, 0, .06), (0, 0, 0), .025).rod((0, 0, 0), (sx * r, 0, 0), .018).rod((sx * r, 0, 0), (sx * r, 0, -H + dz + .07), .018),
            Thing(name + ":grip", BLACK).rod((sx * r, 0, -H + dz + .075), (sx * r, 0, -H + dz - .075), .017)]

# ================= CHEST =================
@movement("barbell-bench-press", seconds=LOWER, things=bench() + barbell(), view=50)
def barbell_bench_press(b, s):
    lie(b); b.spine(0); b.shoulders(back=10, up=-3)
    S = (shoulder_at(b, "L") + shoulder_at(b, "R")) / 2
    top, low = V(0, S.y - .03, S.z + .56), V(0, S.y - .13, S.z + .175)
    bar = mix(top, low, s) + V(0, -.02 * math.sin(math.pi * s), 0)
    bar_grip(b, bar, .40, FWD, unit(V(0, math.tan(rad(b.t("wrist_back"))), 1)), lambda i: V(SX[i] * .75, -.45, -.5))
    return {"bar": bar}

mistake("barbell-bench-press", 1, "The elbows point straight out", elbows_out=2.5, view=15)
mistake("barbell-bench-press", 2, "The hips come off the bench", hips_up=.08, round=-12, feet_in=.12, view=90)   # feet_in: a size of this file (metres)
mistake("barbell-bench-press", 3, "The wrists bend back", wrist_back=(25, 45), view=130)     # wrist_back: a size of this file (degrees)

def press_elbow(b, i, top, bot, s, P=UP):
    """Elbow place for a dumbbell press: the upper arm turns from `top` to `bot` (unit directions)."""
    d = unit(mix(top, bot, s)); return b.shoulder(i) + b.UPPER * d, d

@movement("incline-dumbbell-press", seconds=PRESS, view=50,
          things=bench(top=.45, y0=-.32, y1=1.05, back_angle=40, hinge_y=.10) + dumbbell("dbL") + dumbbell("dbR"))
def incline_dumbbell_press(b, s):
    b.hips((0, .10 - .047, .45 + .115), pitch=-50); b.shoulders(back=10)
    for i in SIDES: b.foot(i, (SX[i] * .27, -.42), toe_out=12, knee=(SX[i] * .3, -.4, 1))
    c = b.chest().to_3x3(); r = {}
    for i in SIDES:
        shoulder_at(b, i, 0)
        bot = unit(mix(.72 * out(i) + .52 * (c @ DOWN) - .45 * (c @ FWD), .95 * out(i) - .30 * (c @ FWD), b.t("flare")))
        top = unit(UP + (.10 - b.t("together")) * out(i))
        E, d = press_elbow(b, i, top, bot, 1 - s)              # s = 0 at the chest, s = 1 at the top
        b.hand(i, E + UP * (b.FORE + .085) + .027 * FWD, palm=FWD, along=UP, elbow=d + V(SX[i] * .002, 0, 0)); r["db" + i] = b.hand_matrix(i)
    return r

mistake("incline-dumbbell-press", 1, "The elbows point straight out", flare=(1, 1), view=10)         # flare, together: sizes of this file
mistake("incline-dumbbell-press", 2, "The dumbbells hit together", together=.30, view=10)

CP_S = V(0, .096, 1.082)                               # shoulder middle, seated, lean back 8
@movement("chest-press-machine", seconds=PRESS, view=40,
          things=seat() + backpad() + [Thing("rails", FRAME).rod((.31, -.08, .935), (.31, -.80, .935), .02).rod((-.31, -.08, .935), (-.31, -.80, .935), .02)
                                       .box((.70, .06, .06), (0, -.82, .935)).box((.08, .08, .935), (0, -.82, .47)).box((.5, .3, .04), (0, -.82, .02))]
          + [Thing("hL", BLACK).rod((.26, 0, .935), (.26, 0, 1.07), .017).rod((.26, 0, .935), (.31, 0, .935), .02),
             Thing("hR", BLACK).rod((-.26, 0, .935), (-.26, 0, 1.07), .017).rod((-.26, 0, .935), (-.31, 0, .935), .02)])
def chest_press_machine(b, s):
    sit(b, lean=-8); b.spine(0); b.shoulders(back=mix(10, 2, s))
    y = mix(-.12, -.49, s)
    for i in SIDES: b.hand(i, V(SX[i] * .26, y, 1.00), palm=across(i), along=FWD, elbow=V(SX[i] * .6, .2, -1))
    return {"back": b.padm, "hL": V(0, y, 0), "hR": V(0, y, 0)}

mistake("chest-press-machine", 1, "The shoulders roll forward", shoulders_forward=24, round=16, view=90)

PD_S, PD_R, PD_H, PD_DZ = V(.165, .03, 1.10), .56, .32, -.04
@movement("pec-deck", seconds=PULL, view=30,
          things=seat() + backpad() + column(0, .42, 1.55) + [Thing("beam", FRAME).box((.48, .06, .06), (0, .21, 1.45)).box((.06, .44, .06), (0, .20, 1.45))]
          + swing_arm("armL", 1, PD_R, PD_H, PD_DZ) + swing_arm("armR", -1, PD_R, PD_H, PD_DZ))
def pec_deck(b, s):
    sit(b); b.spine(0); b.shoulders(back=mix(10, -4, s)); r = {}; phi = mix(-8, 99, s)
    for i in SIDES:
        S = V(SX[i] * PD_S.x, PD_S.y, PD_S.z); arc_hand(b, i, S, PD_R, phi, PD_DZ)
        r["arm" + i] = M4(rot_z(rad(-SX[i] * phi)), S + V(0, 0, PD_H))
    r["back"] = b.padm; return r

mistake("pec-deck", 1, "The shoulders move forward off the pad", shoulders_forward=22, round=16, view=90)

@movement("cable-fly", seconds=PULL, view=20,
          things=[x for k in (1, -1) for x in column(k * 1.08, .12, 2.1, "tw")] + pulley("pul", (.98, .12, 1.48)) + pulley("pul", (-.98, .12, 1.48))
          + short_bar("hL", .055) + short_bar("hR", .055) + line("cL") + line("cR"))
def cable_fly(b, s):
    stand(b, y=.02, z=.832, pitch=12, fy=(-.20, .24), w=.13); b.spine(0); b.neck(-8); b.shoulders(back=mix(8, -4, s))
    r = {}; phi = mix(0, 99, s)
    for i in SIDES:
        S = shoulder_at(b, i, 8); arc_hand(b, i, S, .57 - b.t("bend"), phi, -.07, elbow=V(0, .5, -1))
        r["h" + i] = b.hand_matrix(i); r["c" + i] = (b.grip(i), V(SX[i] * .98, .12, 1.48))
    return r

mistake("cable-fly", 0, "The elbows bend and straighten", bend=.24, view=60)                     # bend: a size of this file (metres)
mistake("cable-fly", 1, "The trunk swings", lean=24, view=90)
mistake("cable-fly", 3, "The shoulders go up", shrug=22, view=0)

def plank(b, pitch, toe_y):
    """Straight body on the toes: the hips go where the toes touch the floor at y = toe_y."""
    h = V(0, 0, 1)
    for _ in range(2):
        b.hips(h, pitch=pitch)
        for i in SIDES: b.leg(i, flex=b.t("pike"), abduct=2, knee=3, ankle=0)
        t = b.ankle("L") + b.rig.delta("foot.L") @ V(0, -.15, -.065); h = h + V(0, toe_y - t.y, .012 - t.z)
    return h

PU = (71, 84, .90)
@movement("push-up", seconds=LOWER, things=mat(), view=70)
def push_up(b, s):
    tw, b.tw = b.tw, {}; plank(b, PU[0], PU[2]); b.shoulders(back=-6); H = {}       # the hands' places come from the correct start
    for i in SIDES: S = shoulder_at(b, i); H[i] = V(SX[i] * .25, S.y - .03, .018)
    b.tw = tw; b.start(); plank(b, mix(PU[0], PU[1], s), PU[2]); b.neck(-6); b.shoulders(back=mix(-6, 8, s))
    for i in SIDES: b.hand(i, H[i], palm=DOWN, along=FWD, grip="flat", elbow=V(SX[i] * .5, 1, .3))

mistake("push-up", 0, "The hips drop", pike=(-16, -9), lean=(-7, -3), view=90)                   # pike: a size of this file (leg flex, degrees)
mistake("push-up", 1, "The hips go up high", pike=(50, 50), lean=(30, 22), view=90)
mistake("push-up", 2, "The elbows point straight out", elbows_out=2.5, view=15)

# ================= BACK =================
DIP_X, DIP_Z = .26, 1.22
@movement("dip", seconds=LOWER, view=60, skip=("float",),          # the body hangs on the bars: nothing touches the floor
          things=[Thing("dipbars", FRAME).rod((DIP_X, -.45, DIP_Z), (DIP_X, .45, DIP_Z), .022).rod((-DIP_X, -.45, DIP_Z), (-DIP_X, .45, DIP_Z), .022)
                  .box((.05, .05, DIP_Z), (DIP_X, -.38, DIP_Z / 2)).box((.05, .05, DIP_Z), (-DIP_X, -.38, DIP_Z / 2))
                  .box((.05, .05, DIP_Z), (DIP_X, .38, DIP_Z / 2)).box((.05, .05, DIP_Z), (-DIP_X, .38, DIP_Z / 2))
                  .box((.05, .86, .04), (DIP_X, 0, .02)).box((.05, .86, .04), (-DIP_X, 0, .02))])
def dip(b, s):
    lean = mix(4, 24, s); b.hips((0, mix(.0, .10, s), mix(1.285, 1.03, s)), pitch=lean); b.neck(-.4 * lean); b.shoulders(up=-6, back=mix(0, 6, s))
    b.leg("L", flex=mix(-4, 10, s), knee=mix(70, 85, s), ankle=-25); b.leg("R", flex=mix(-8, 4, s), knee=mix(78, 92, s), ankle=-25)
    for i in SIDES: b.hand(i, V(SX[i] * DIP_X, -.02, DIP_Z), palm=across(i), along=DOWN, elbow=V(SX[i] * .3, 1, 0))

mistake("dip", 0, "The body goes down too low", range=1.3, shoulders_forward=18, view=90)
mistake("dip", 1, "The shoulders go up", shrug=24, view=0)
mistake("dip", 3, "The elbows point far out", elbows_out=2.5, view=0)

BAR_Z = 2.42
def pull_frame(): return [Thing("pbar", STEEL).rod((-.78, 0, BAR_Z), (.78, 0, BAR_Z), .016),
                          Thing("pframe", FRAME).box((.07, .07, BAR_Z + .06), (.80, 0, (BAR_Z + .06) / 2)).box((.07, .07, BAR_Z + .06), (-.80, 0, (BAR_Z + .06) / 2))
                          .box((.07, .8, .04), (.80, 0, .02)).box((.07, .8, .04), (-.80, 0, .02))]
def hang(b, s, half, palm, lean):
    b.hips((0, mix(.02, .01, s), mix(1.30 + b.t("short"), 1.79, s)), pitch=mix(0, -lean, s)); b.neck(mix(0, -12, s)); b.shoulders(up=mix(12, -6, min(1, s * 3)), back=mix(0, 10, s))
    k = b.t("kick"); [b.leg(i, flex=mix(6, 14, s) + k, knee=mix(12, 25, s) + .9 * k, ankle=-25) for i in SIDES]
    for i in SIDES: b.hand(i, V(SX[i] * half, 0, BAR_Z), palm=palm, along=UP, elbow=V(SX[i] * .8, mix(0, .5, s), -1))

@movement("pull-up", seconds=PULL, view=20, things=pull_frame(), skip=("float",))   # hanging from the bar
def pull_up(b, s): hang(b, s, .42, FWD, 10)
@movement("chin-up", seconds=PULL, view=20, things=pull_frame(), skip=("float",))   # hanging from the bar
def chin_up(b, s): hang(b, s, .21, BACK, 8)

mistake("pull-up", 0, "The legs kick", kick=70, lean=-8, view=70)                                 # kick, short: sizes of this file
mistake("pull-up", 1, "The movement stops before the arms are straight", short=(.20, .20), view=0)
mistake("pull-up", 3, "The shoulders go up to the ears", shrug=24, view=0)
mistake("chin-up", 0, "The body swings", kick=65, lean=-12, view=70)
mistake("chin-up", 1, "The movement is too short at the bottom", short=(.20, .20), view=0)
mistake("chin-up", 2, "The chin reaches up", neck=-38, view=70)

SR_FOOT = (.13, -.72, .30); SR_T = rot_x(rad(-70))
SR_N = SR_T @ UP
@movement("seated-cable-row", seconds=PULL, view=70, skip=("float",),   # on the bench with the feet on the plate: nothing touches the floor
          things=bench(top=.42, y0=-.25, y1=.65) + [Thing("plate", FRAME).box((.42, .30, .03), V(0, SR_FOOT[1], SR_FOOT[2]) - SR_N * .088 + SR_T @ FWD * .05, (-70, 0, 0))
                                                     .box((.06, .06, .25), (0, -.80, .125))]
          + column(0, -1.25, 1.05) + pulley("pul", (0, -1.17, .90)) + line("cable")
          + [Thing("handle", BLACK).rod((.045, 0, -.065), (.045, 0, .065), .016).rod((-.045, 0, -.065), (-.045, 0, .065), .016)
             .rod((.045, 0, .065), (0, -.10, 0), .012).rod((-.045, 0, .065), (0, -.10, 0), .012).rod((.045, 0, -.065), (0, -.10, 0), .012).rod((-.045, 0, -.065), (0, -.10, 0), .012)])
def seated_cable_row(b, s):
    b.hips((0, 0, .42 + .115), pitch=mix(8, -3, s)); b.spine(0); b.neck(mix(-6, 2, s)); b.shoulders(back=mix(-8, 16, s))
    for i in SIDES: b.foot(i, V(SX[i] * SR_FOOT[0], SR_FOOT[1], SR_FOOT[2]), tilt=SR_T)
    C = mix(V(0, -.62, .93), V(0, -.22, .86), s); k = mix(.12, .75, s)
    for i in SIDES: b.hand(i, C + V(SX[i] * .045, 0, 0), palm=across(i), along=unit(FWD + k * across(i)), elbow=V(SX[i] * .4, 1, -.6))
    return {"handle": C, "cable": (C + V(0, -.10, 0), V(0, -1.17, .90))}

mistake("seated-cable-row", 0, "The trunk swings far back", lean=(14, -24), view=90)
mistake("seated-cable-row", 1, "The lower back becomes round", round=(40, 0), lean=(10, 0), view=90)
mistake("seated-cable-row", 2, "The shoulders go up", shrug=24, view=160)

@movement("barbell-row", seconds=PULL, view=70, things=barbell(plate=.225), balance=True)
def barbell_row(b, s):
    stand(b, y=.16, z=.82, pitch=50, fy=(.0, .0), w=.13); b.spine(0); b.neck(-18); b.shoulders(back=mix(-4, 14, s))
    S = (shoulder_at(b, "L") + shoulder_at(b, "R")) / 2
    bar = mix(V(0, S.y, S.z - .595), b.chest(V(0, -.15, 1.09 + b.t("high"))), s)
    bar_grip(b, bar, .27, BACK, DOWN, lambda i: V(SX[i] * .55, 1, .2))
    return {"bar": bar}

mistake("barbell-row", 0, "The trunk comes up", lean=-30, view=90)
mistake("barbell-row", 1, "The lower back becomes round", round=(36, 36), view=90)
mistake("barbell-row", 2, "The bar goes to the chest", high=.17, view=90)                          # high: a size of this file (metres)

@movement("one-arm-dumbbell-row", seconds=PULL, view=240, things=bench(y0=-.62, y1=.55) + dumbbell("db"))
def one_arm_dumbbell_row(b, s):
    b.hips((-.10, .10, .835), pitch=76); b.spine(0); b.neck(-10); b.shoulders()
    b.leg("L", flex=110, knee=125, ankle=-45); b.foot("R", (-.33, .06), toe_out=10)
    b.hand("L", V(.05, -.42, TOP + .018), palm=DOWN, along=FWD, grip="flat", elbow=V(.3, .6, 0))
    S = shoulder_at(b, "R"); b._clavicle("R", 0)
    c = b.t("chest"); at = mix(V(S.x - .01, S.y + .01, S.z - .595 + b.t("short")), V(-.31, -.02 - c, .83 + .25 * c), s)
    b.hand("R", at, palm=across("R"), along=DOWN, elbow=V(-.15, 1, mix(-.2, .6, s)))
    return {"db": b.hand_matrix("R")}

mistake("one-arm-dumbbell-row", 0, "The trunk turns open", turn=-24, view=180)
mistake("one-arm-dumbbell-row", 1, "The dumbbell goes to the chest", chest=.26, view=270)          # chest, short: sizes of this file
mistake("one-arm-dumbbell-row", 2, "The movement is short at the bottom", short=(.18, .18), view=270)

CS_P, CS_R = (.25, -.455, 1.87), .90
def cs_hand(s, i, short=0):
    s = short + (1 - short) * s; a = mix(-math.asin(.235 / CS_R), math.asin(.235 / CS_R), s); return V(SX[i] * CS_P[0], CS_P[1] + CS_R * math.sin(a), CS_P[2] - CS_R * math.cos(a))
@movement("chest-supported-row-machine", seconds=PULL, view=60,
          things=seat() + chestpad() + column(0, -.85, 1.95) + [Thing("beam", FRAME).box((.60, .06, .06), (0, -.455, 1.89)).box((.06, .40, .06), (0, -.65, 1.89))]
          + line("levL", .016, FRAME) + line("levR", .016, FRAME) + short_bar("gL", .07) + short_bar("gR", .07))
def chest_supported_row(b, s):
    sit(b, top=SEAT + .012, lean=16, fy=-.45); b.spine(0); b.neck(-12); b.shoulders(back=mix(-8, 14, s)); r = {"cpad": b.padm}
    for i in SIDES:
        H = cs_hand(s, i, b.t("short")); b.hand(i, H, palm=across(i), along=unit(FWD + mix(.05, .35, s) * across(i)), elbow=V(SX[i] * .4, 1, -.5))
        r["lev" + i] = (H + V(0, 0, .075), V(SX[i] * CS_P[0], CS_P[1], CS_P[2])); r["g" + i] = M4(rot_y(rad(90)), H)
    return r

mistake("chest-supported-row-machine", 0, "The chest comes off the pad", lean=-16, view=90)
mistake("chest-supported-row-machine", 1, "The shoulders go up", shrug=24, view=150)
mistake("chest-supported-row-machine", 2, "The movement is short at the front", short=(.45, .45), view=90)

TB_P, TB_L = V(0, 1.05, .05), 1.425
def tbar_thing():
    t = Thing("tbar", STEEL).rod((0, 0, 0), (0, -(TB_L + .26), 0), .024).rod((0, -TB_L, 0), (.045, -TB_L, -.075), .012).rod((0, -TB_L, 0), (-.045, -TB_L, -.075), .012)
    t.rod((.045, -TB_L + .06, -.075), (.045, -TB_L - .06, -.075), .016).rod((-.045, -TB_L + .06, -.075), (-.045, -TB_L - .06, -.075), .016)
    p = Thing("tbar:plates", BLACK, .5).rod((0, -TB_L - .10, 0), (0, -TB_L - .15, 0), .17, sides=36)
    return [t, p, Thing("tpivot", FRAME).box((.16, .16, .08), (TB_P.x, TB_P.y, .04))]
@movement("t-bar-row", seconds=PULL, view=70, things=tbar_thing(), balance=True)
def t_bar_row(b, s):
    stand(b, y=.15, z=.82, pitch=50, w=.21, toe=12); b.spine(0); b.neck(-18); b.shoulders(back=mix(-4, 14, s))
    sh = b.t("short"); a = mix(25.1, 33.1, sh + (1 - sh) * s); M = M4(rot_x(rad(-a)), TB_P)
    for i in SIDES: b.hand(i, M @ V(SX[i] * .045, -TB_L, -.075), palm=across(i), along=DOWN, elbow=V(SX[i] * .3, 1, .3))
    return {"tbar": M}

mistake("t-bar-row", 0, "The trunk comes up", lean=-28, view=90)
mistake("t-bar-row", 1, "The lower back becomes round", round=(36, 36), view=90)
mistake("t-bar-row", 2, "The movement is short", short=(.5, .5), view=90)

@movement("straight-arm-pulldown", seconds=PULL, view=70,
          things=column(0, -.95, 2.15) + pulley("pul", (0, -.86, 2.05)) + short_bar("bar", .30) + line("cable"))
def straight_arm_pulldown(b, s):
    stand(b, y=.07, z=.845, pitch=22, w=.12); b.spine(0); b.neck(-12); b.shoulders(up=mix(4, -4, s), back=mix(-2, 6, s))
    both_arms(b, flex=mix(92, -4, s), abduct=4, elbow=12 + b.t("bend"), pronate=180, grip="closed", wrist=mix(10, 0, s))
    bar = mid_grip(b); return {"bar": bar, "cable": (bar, V(0, -.86, 2.05))}

mistake("straight-arm-pulldown", 0, "The elbows bend", bend=75, view=90)
mistake("straight-arm-pulldown", 1, "The trunk bends forward", lean=26, view=90)
mistake("straight-arm-pulldown", 2, "The shoulders go up at the top", shrug=(22, 0), view=160)

# ================= SHOULDERS =================
@movement("overhead-press", seconds=PRESS, view=40, things=barbell(), balance=True)
def overhead_press(b, s):
    stand(b, w=.13); b.spine(0, upper=-2); b.shoulders(up=mix(0, 8, s))
    b.neck(-16 * math.sin(math.pi * min(1, s * 1.25)) + 4 * s)
    S = (shoulder_at(b, "L") + shoulder_at(b, "R")) / 2
    bar = V(0, S.y - .15 - .02 * math.sin(math.pi * s) + .12 * s * s - b.t("fwd"), S.z + .03 + .55 * s)
    bar_grip(b, bar, .27, FWD, unit(V(0, mix(.30, .05, s) + math.tan(rad(b.t("wrist_back"))), 1)), lambda i: V(SX[i] * mix(.35, 1, s), mix(-.7, .1, s), -1))
    return {"bar": bar}

mistake("overhead-press", 0, "The lower back arches far back", round=-9, hips_back=-.05, view=90)   # the base gives upper=, so round bends both spine parts fully
mistake("overhead-press", 1, "The bar moves forward", fwd=.20, view=90)                             # fwd, wrist_back: sizes of this file
mistake("overhead-press", 3, "The wrists bend back", wrist_back=(45, 45), view=60)

DSP = dict(top=.45, y0=-.30, y1=.97, back_angle=82, hinge_y=.15)
@movement("dumbbell-shoulder-press", seconds=PRESS, view=30, things=bench(**DSP) + dumbbell("dbL") + dumbbell("dbR"))
def dumbbell_shoulder_press(b, s):
    sit(b, y=DSP["hinge_y"] - .11, top=DSP["top"] + .012, lean=-8, fy=-.40, w=.21); b.spine(0); b.shoulders(back=6); r = {}
    for i in SIDES:
        S = shoulder_at(b, i, 0); at = mix(S + out(i) * .20 + UP * (.12 + b.t("short")) + FWD * .03, S + out(i) * (.08 - b.t("together")) + UP * .575 + FWD * .02, s)
        b.hand(i, at, palm=FWD, along=UP, elbow=V(SX[i], -.25, -.3)); r["db" + i] = b.hand_matrix(i)
    return r

mistake("dumbbell-shoulder-press", 0, "The lower back arches off the pad", lean=(14, 14), round=(-18, -18), view=90)
mistake("dumbbell-shoulder-press", 2, "The dumbbells hit together", together=.11, view=0)          # together, short: sizes of this file
mistake("dumbbell-shoulder-press", 3, "The movement is short at the bottom", short=(.17, .17), view=0)

@movement("shoulder-press-machine", seconds=PRESS, view=30,
          things=seat() + backpad(h=.70, z=1.24) + [Thing("rails", FRAME).rod((.42, .04, .40), (.42, .04, 1.95), .022).rod((-.42, .04, .40), (-.42, .04, 1.95), .022)
                                                    .box((.06, .06, .40), (.42, .04, .2)).box((.06, .06, .40), (-.42, .04, .2)).box((.90, .06, .06), (0, .04, 1.96))]
          + [Thing("hL", BLACK).rod((.23, 0, 0), (.36, 0, 0), .017).rod((.36, 0, 0), (.42, 0, 0), .025),
             Thing("hR", BLACK).rod((-.23, 0, 0), (-.36, 0, 0), .017).rod((-.36, 0, 0), (-.42, 0, 0), .025)])
def shoulder_press_machine(b, s):
    sit(b, lean=-8); b.spine(0); b.shoulders(up=mix(0, 6, s), back=4); z = mix(1.20, 1.63, s)
    for i in SIDES: b.hand(i, V(SX[i] * .30, .04, z), palm=FWD, along=UP, elbow=V(SX[i], -.2, -.4))
    return {"back": b.padm, "hL": V(0, .04, z), "hR": V(0, .04, z)}

mistake("shoulder-press-machine", 1, "The lower back arches off the pad", lean=(14, 14), round=(-18, -18), view=70)

@movement("dumbbell-lateral-raise", seconds=PULL, view=10, things=dumbbell("dbL") + dumbbell("dbR"), balance=True)
def dumbbell_lateral_raise(b, s):
    stand(b, y=.01, pitch=6, w=.12); b.spine(0); b.neck(-4); b.shoulders(up=mix(0, 3, s))
    both_arms(b, flex=8, abduct=mix(7, 84, s), rotate=-8 + b.t("rot"), elbow=14 + b.t("bend"), pronate=90, grip="closed")
    return {"dbL": b.hand_matrix("L"), "dbR": b.hand_matrix("R")}

mistake("dumbbell-lateral-raise", 0, "The trunk swings", lean=-15, view=90)
mistake("dumbbell-lateral-raise", 1, "The shoulders go up", shrug=24, view=0)
mistake("dumbbell-lateral-raise", 2, "The hands go higher than the elbows", rot=70, bend=45, view=0)   # rot, bend: sizes of this file (degrees)

@movement("cable-lateral-raise", seconds=PULL, view=10,
          things=column(.68, -.28, 1.9) + pulley("pul", (.56, -.28, .12)) + [Thing("grab", STEEL).rod((.53, -.20, .95), (.53, -.20, 1.30), .016).rod((.53, -.20, 1.0), (.66, -.25, 1.0), .014).rod((.53, -.20, 1.25), (.66, -.25, 1.25), .014)]
          + short_bar("h", .055) + line("cable"))
def cable_lateral_raise(b, s):
    stand(b, x=-.02, roll=-2, w=.12); b.spine(0, side=-2); b.neck(0); b.shoulders()
    b.hand("L", V(.53, -.20, 1.12), palm=FWD, along=unit(V(1, -.2, 0)), elbow=V(.2, .3, -1))
    b.arm("R", flex=mix(24, 12, s), abduct=mix(-16, 84, s), rotate=-10, elbow=14 + b.t("bend"), pronate=90, grip="closed")
    return {"h": b.hand_matrix("R"), "cable": (b.grip("R"), V(.56, -.28, .12))}

mistake("cable-lateral-raise", 0, "The trunk leans away", roll=-4, side=-8, view=0)
mistake("cable-lateral-raise", 1, "The shoulder goes up", shrug=24, view=0)
mistake("cable-lateral-raise", 2, "The elbow bends", bend=70, view=0)

def arm_pad(name, sx):
    return [Thing(name, PAD).box((.04, .11, .17), (sx * .085, 0, -.20)), Thing(name + ":rod", FRAME).rod((sx * .065, 0, -.20), (sx * .02, -.13, -.05), .015).rod((0, -.10, 0), (0, -.17, 0), .03)]
@movement("lateral-raise-machine", seconds=PULL, view=35,
          things=seat() + chestpad(y=-.17, z=1.12, h=.34, w=.26, alpha=.45) + arm_pad("apL", 1) + arm_pad("apR", -1) + short_bar("gL", .05) + short_bar("gR", .05)
          + column(0, -.55, .90) + [Thing("cframe", FRAME).box((.06, .36, .06), (0, -.40, .90)).box((.06, .06, .20), (0, -.24, .90))])
def lateral_raise_machine(b, s):
    sit(b, lean=8, fy=-.40); b.neck(-6); b.shoulders(up=mix(0, 3, s)); r = {"cpad": b.padm}; a = mix(12, 84, s)
    for i in SIDES:
        b.arm(i, abduct=a, elbow=88, pronate=90, grip="closed"); S = b.shoulder(i)
        r["ap" + i] = M4(b.chest().to_3x3() @ rot_y(rad(-SX[i] * a)), S); r["g" + i] = b.hand_matrix(i)
    return r

mistake("lateral-raise-machine", 1, "The shoulders go up", shrug=24, view=10)

@movement("reverse-pec-deck", seconds=PULL, view=150,
          things=seat() + chestpad() + column(0, -.62, 1.55) + [Thing("beam", FRAME).box((.48, .06, .06), (0, -.30, 1.45)).box((.06, .40, .06), (0, -.45, 1.45))]
          + swing_arm("armL", 1, .57, .32, -.03) + swing_arm("armR", -1, .57, .32, -.03))
def reverse_pec_deck(b, s):
    sit(b, lean=4); b.spine(0); b.neck(-4); b.shoulders(back=mix(-6, 14, s)); r = {"cpad": b.padm}; phi = mix(92, -4, s)
    for i in SIDES:
        S = V(SX[i] * .165, -.005, 1.10); arc_hand(b, i, S, .57, phi, -.03, elbow=V(0, .2, -1))
        r["arm" + i] = M4(rot_z(rad(-SX[i] * phi)), S + V(0, 0, .32))
    return r

mistake("reverse-pec-deck", 0, "The shoulder blades squeeze hard", shoulders_forward=-16, view=180)
mistake("reverse-pec-deck", 1, "The chest comes off the pad", lean=-14, view=90)

FP_PUL = V(0, -1.05, 1.62)
@movement("face-pull", seconds=PULL, view=40, things=column(0, -1.15, 2.1) + pulley("pul", FP_PUL) + line("ropeL", .009, (.85, .80, .65)) + line("ropeR", .009, (.85, .80, .65)) + line("cable"))
def face_pull(b, s):
    stand(b, y=.03, z=.84, pitch=-2, fy=(-.17, .21)); b.spine(0); b.neck(0); b.shoulders(back=mix(-4, 16, s))
    for i in SIDES:
        S = shoulder_at(b, i, 0); at = mix(V(SX[i] * .07, S.y - .56, S.z + .10), V(SX[i] * .20, -.06, 1.56 - b.t("low")), s)
        b.hand(i, at, palm=unit(mix(DOWN, FWD, s)), along=unit(mix(FWD, UP, s)), elbow=V(SX[i], mix(0, .5, s), mix(-.6, -.1, s) - b.t("drop")))
    m = mid_grip(b); K = m + (FP_PUL - m).normalized() * mix(.17, .27, s)
    return {"ropeL": (b.grip("L"), K), "ropeR": (b.grip("R"), K), "cable": (K, FP_PUL)}

mistake("face-pull", 0, "The trunk leans back", lean=-18, view=90)
mistake("face-pull", 1, "The elbows drop below the shoulders", drop=2.2, view=40)                  # drop, low: sizes of this file
mistake("face-pull", 3, "The rope goes to the chest", low=.30, view=90)

# ================= ARMS =================
@movement("barbell-curl", seconds=PULL, view=30, things=barbell(plate=.20), balance=True)
def barbell_curl(b, s):
    stand(b, w=.12); b.spine(0); b.neck(-3); b.shoulders()
    both_arms(b, flex=mix(11, 16, s) + b.t("fwd"), abduct=6, elbow=mix(6, 128, s) + b.t("short"), pronate=0, grip="closed")
    return {"bar": mid_grip(b)}

mistake("barbell-curl", 0, "The trunk swings back", lean=-16, view=90)
mistake("barbell-curl", 1, "The elbows move forward", fwd=40, view=90)                            # fwd, short: sizes of this file (degrees)
mistake("barbell-curl", 2, "The movement is short at the bottom", short=(55, 0), view=90)

def db_curl(b, s, pron):
    stand(b, w=.12); b.spine(0); b.neck(-3); b.shoulders()
    both_arms(b, flex=mix(3, 12, s) + b.t("fwd"), abduct=8, elbow=mix(6, 128, s) + b.t("short"), pronate=pron - b.t("turn"), grip="closed")
    return {"dbL": b.hand_matrix("L"), "dbR": b.hand_matrix("R")}
@movement("dumbbell-curl", seconds=PULL, view=30, things=dumbbell("dbL") + dumbbell("dbR"), balance=True)
def dumbbell_curl(b, s): return db_curl(b, s, mix(90, 0, smooth(min(1, s * 1.6))))
@movement("hammer-curl", seconds=PULL, view=30, things=dumbbell("dbL") + dumbbell("dbR"), balance=True)
def hammer_curl(b, s): return db_curl(b, s, 90)

mistake("dumbbell-curl", 0, "The trunk swings", lean=-16, view=90)
mistake("dumbbell-curl", 1, "The elbows move forward and up", fwd=45, view=90)
mistake("dumbbell-curl", 2, "The movement is short at the bottom", short=(55, 0), view=90)
mistake("hammer-curl", 0, "The trunk swings", lean=-16, view=90)
mistake("hammer-curl", 1, "The elbows move forward", fwd=40, view=90)
mistake("hammer-curl", 2, "The wrists turn", turn=80, view=30)                                     # turn: a size of this file (degrees)

@movement("preacher-curl-machine", seconds=PULL, view=70,
          things=seat() + [Thing("ppad", PAD).box((.46, .18, .07), (0, 0, 0))] + line("ppost", .03, FRAME) + short_bar("bar", .33) + line("levL", .016, FRAME) + line("levR", .016, FRAME))
def preacher_curl_machine(b, s):
    tw, b.tw = b.tw, {}; sit(b, top=SEAT + .01, lean=8, fy=-.46); b.shoulders()          # the pad and the pivots come from the correct pose
    both_arms(b, flex=52, abduct=6, elbow=22, pronate=0, grip="closed")
    S, E = (b.shoulder("L") + b.shoulder("R")) / 2, (b.elbow("L") + b.elbow("R")) / 2; EL = {i: b.elbow(i) for i in SIDES}
    u = (E - S).normalized(); w = V(1, 0, 0).cross(u); C = S + u * .255 + w * .078
    b.tw = tw; b.start(); sit(b, top=SEAT + .01, lean=8, fy=-.46); b.spine(0); b.neck(-10); b.shoulders()
    both_arms(b, flex=52 + b.t("lift"), abduct=6, elbow=mix(22, 122, s), pronate=0, grip="closed")
    bar = mid_grip(b); r = {"ppad": M4(Matrix((V(1, 0, 0), u, w)).transposed(), C), "ppost": (C + w * .03, V(0, C.y + .05, 0)), "bar": bar}
    for i in SIDES:
        e = EL[i]; px = SX[i] * .33; r["lev" + i] = (V(px, e.y, e.z), V(px, bar.y, bar.z))
    return r

mistake("preacher-curl-machine", 1, "The elbows come off the pad", lift=32, view=90)                # lift: a size of this file (degrees)
mistake("preacher-curl-machine", 3, "The shoulders move forward", shoulders_forward=20, lean=10, lift=-10, view=90)

@movement("cable-pushdown", seconds=PULL, view=60, things=column(0, -.50, 2.2) + pulley("pul", (0, -.40, 2.10)) + short_bar("bar", .24) + line("cable"))
def cable_pushdown(b, s):
    stand(b, y=.03, z=.85, pitch=10, w=.12); b.spine(0); b.neck(-6); b.shoulders(back=4)
    both_arms(b, flex=mix(-2, 2, s) + b.t("fwd"), abduct=4, elbow=mix(82, 6, s) + b.t("high"), pronate=180, grip="closed")
    bar = mid_grip(b); return {"bar": bar, "cable": (bar, V(0, -.40, 2.10))}

mistake("cable-pushdown", 0, "The elbows move forward and back", fwd=(42, 0), view=90)            # fwd, high: sizes of this file (degrees)
mistake("cable-pushdown", 1, "The trunk leans over", lean=26, view=90)
mistake("cable-pushdown", 3, "The hands come up too high", high=(48, 0), view=90)

OT_PUL = V(0, .95, .14)
@movement("overhead-triceps-extension", seconds=PULL, view=70,
          things=[Thing("tower", FRAME).box((.08, .08, 2.1), (0, 1.07, 1.05)).box((.5, .3, .04), (0, 1.07, .02))] + pulley("pul", OT_PUL)
          + line("ropeL", .009, (.85, .80, .65)) + line("ropeR", .009, (.85, .80, .65)) + line("cable"))
def overhead_triceps_extension(b, s):
    stand(b, y=.05, z=.825, pitch=20, fy=(-.17, .26), w=.12); b.spine(0); b.neck(-14); b.shoulders(up=6)
    both_arms(b, flex=138, abduct=10, elbow=mix(125, 12, s) + b.t("short"), pronate=90, grip="closed"); rehand(b)
    m = mid_grip(b); K = m + (OT_PUL - m).normalized() * .16
    return {"ropeL": (b.grip("L"), K), "ropeR": (b.grip("R"), K), "cable": (K, OT_PUL)}

mistake("overhead-triceps-extension", 0, "The elbows go out wide", elbows_out=(2.5, 2.5), view=0)
mistake("overhead-triceps-extension", 1, "The lower back arches", round=-26, view=90)
mistake("overhead-triceps-extension", 2, "The movement is short", short=(-60, 0), view=90)         # short: a size of this file (degrees)

@movement("skull-crusher", seconds=LOWER, view=60, things=bench() + short_bar("bar", .55))
def skull_crusher(b, s):
    lie(b); b.shoulders(back=8)
    both_arms(b, flex=mix(100, 106, s) + b.t("move"), abduct=0, elbow=mix(5, 96, s), pronate=180, grip="closed"); rehand(b)
    return {"bar": mid_grip(b)}

mistake("skull-crusher", 0, "The elbows go out wide", elbows_out=(2.5, 2.5), view=15)
mistake("skull-crusher", 1, "The upper arms move a lot", move=40, view=90)                         # move: a size of this file (degrees)

if __name__ == "__main__": main()
