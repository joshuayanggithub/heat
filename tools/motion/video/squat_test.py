"""A test: the back squat from a video (follow.sh). It writes back-squat-video.motion to HEAT_OUT, not to the app.
Private test only: the test video "Barbell back squat exercise demonstration" (Wikimedia Commons, Your Move) has an open question about its licence."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from follow import *
F = Follow(os.environ["FIT"], first=int(os.environ.get("FIRST", 0)), last=int(os.environ.get("LAST", 0)) or None)

@movement("back-squat-video", cycle=F.seconds, fps=F.fps, things=barbell(), balance=True, view=55, path="bar")
def back_squat_video(b, t):
    hip, lean, splay, elbow, head = F.at(t); b.hips(hip, pitch=lean + 2.5); b.spine(0); b.neck(head - 10); b.shoulders(back=12)
    bar = b.chest((0, .127, 1.415)); c = b.chest().to_3x3(); e = rad(elbow)
    for i in SIDES:
        b.foot(i, (SX[i] * F.ankle_x, 0), toe_out=22, knee=V(SX[i] * math.sin(rad(splay)), -math.cos(rad(splay)), 0))
        b.hand(i, bar + V(SX[i] * .30, 0, 0), palm=c @ V(0, -.95, -.3), along=c @ V(0, -.3, .95), elbow=c @ V(SX[i] * .3, math.sin(e), -math.cos(e)))
    if os.environ.get("CHECK"): print("ANGLE", round(t * (F.n - 1)), *(round(b.angles[k], 1) for k in ("kneeL", "kneeR", "hipL")), round(lean, 1), *(round(x, 4) for j in (b.ankle, b.knee, b.hip, b.shoulder, b.elbow) for s in SIDES for x in j(s)))
    return {"bar": bar}
if __name__ == "__main__": main()
