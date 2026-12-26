"""Tests: a forward lunge, a barbell row and a split squat jump from videos (steps.sh). They write <id>-video.motion to HEAT_OUT, not to the app.
Videos: "Strength Training Circuit: Forward Lunge" and "Conditioning Drill 3: Alternate Staggered Squat Jump" (US Army, public domain);
"Bent-over row - exercise demonstration video" (FitnessScape, CC BY 3.0; name them where the movement is shown). All from Wikimedia Commons."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from follow import *
def fit(name): return os.path.join(os.environ["WORK"], "w_" + name, "fit.json")

if os.path.exists(fit("lunge")):
    L_ = Steps(fit("lunge"), 5, 150, join=14); print("LUNGE steps", L_.swings)
    @movement("forward-lunge-video", cycle=L_.seconds, fps=L_.fps, view=75)
    def lunge_video(b, t):
        """The legs and the trunk are from the video. The person holds weights; the exercise in the app has the hands on the hips."""
        q = L_.at(t); L_.legs(b, q); b.shoulders(back=6); P = b.pelvis().to_3x3()
        for i in SIDES: b.hand(i, b.pelvis(V(SX[i] * .175, .0, .985)), palm=P @ V(-SX[i], 0, 0), along=P @ V(0, -.55, -.85), elbow=P @ V(SX[i], .7, 0), grip="flat")
        L_.show(b, t, q["lean"])

if os.path.exists(fit("row")):
    R_ = Steps(fit("row"), 3, 67, join=10, level=True, neck=None)
    @movement("barbell-row-video", cycle=R_.seconds, fps=R_.fps, view=50, things=barbell(plate=.225), balance=True)
    def row_video(b, t):
        q = R_.at(t); R_.legs(b, q, toe_out=8); s = min(1, max(0, (q["barz"] - .50) / .26)); b.shoulders(back=mix(-4, 14, s)); C = b.chest().to_3x3(); e = rad(q["elbow"])
        for i in SIDES: b._clavicle(i, 0)
        S = (b.shoulder("L") + b.shoulder("R")) / 2; d = V(0, q["bary"], q["barz"]) - V(0, S.y, S.z); far = .586; bar = V(0, S.y, S.z) + d * min(1, far / d.length)
        for i in SIDES: b.hand(i, bar + V(SX[i] * .27, 0, 0), palm=BACK, along=DOWN, elbow=C @ V(SX[i] * math.sin(e), 1, 0))
        R_.show(b, t, q["lean"]); return {"bar": bar}

if os.path.exists(fit("jump")):
    J_ = Steps(fit("jump"), 14, 169, join=8); print("JUMP steps", J_.swings)
    @movement("split-squat-jump-video", cycle=J_.seconds, fps=J_.fps, view=55, skip=("float",), things=mat())
    def jump_video(b, t):
        """The legs and the trunk are from the video; the arms are by hand after the pictures: the hand opposite to the front leg goes to the floor."""
        q = J_.at(t); J_.legs(b, q); b.shoulders(back=2); d = max(0, min(1, (.80 - q["hz"]) / .45)); front = "L" if q["bL"] < q["bR"] else "R"
        C = b.chest().to_3x3(); fr = {s: max(0, min(1, .5 + (q["b" + ("R" if s == "L" else "L")] - q["b" + s]) / .5)) for s in SIDES}       # 1: this leg is in front
        for i in SIDES:                                                       # hang: beside the hip; deep: the hand opposite to the front leg is near the floor, the other hand is behind the hip
            b._clavicle(i, 0); S = b.shoulder(i); back = fr[i]; way = V(SX[i] * mix(.12, .10, d), mix(-.10, mix(-.22, .42, back), d), -1).normalized(); r = mix(.56, .575, d)
            at = S + way * r; at.z = max(at.z, .05); u = (at - S).normalized(); b.hand(i, at, palm=V(-SX[i], 0, 0), along=u, elbow=V(SX[i] * .3, 1, 0), grip="open")
        J_.show(b, t, q["lean"])
if __name__ == "__main__": main()
