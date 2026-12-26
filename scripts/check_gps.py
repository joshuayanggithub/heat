"""Checks a folder of GPX files against its index.csv. Prints counts only, no positions.  python3 check_gps.py <folder>"""
import csv, os, sys
import xml.etree.ElementTree as ET
from datetime import datetime
N = "{http://www.topografix.com/GPX/1/1}"
d = sys.argv[1]
rows = list(csv.DictReader(open(d + "/index.csv", encoding="utf-8")))
bad, total = [], 0
when = lambda s: datetime.fromisoformat(s.replace("Z", "+00:00"))
for r in rows:
    if r["error"]: bad.append(f"{r['title']} {r['start_time']}: {r['error']}")
    if not r["file"]: continue
    root = ET.parse(os.path.join(d, r["file"])).getroot(); n = 0
    a, b = when(r["start_time"]).timestamp(), when(r["end_time"]).timestamp()
    for seg in root.iter(N + "trkseg"):
        last = 0
        for p in seg.iter(N + "trkpt"):
            n += 1; t = when(p.find(N + "time").text).timestamp()
            if t < last or not (abs(float(p.get("lat"))) <= 90 and abs(float(p.get("lon"))) <= 180): bad.append(r["file"] + ": a wrong point"); break
            if not a - 600 <= t <= b + 600: bad.append(r["file"] + ": a point outside the workout's time"); break
            last = t
    if n != int(r["points"]): bad.append(f"{r['file']}: {n} points, the index says {r['points']}")
    total += n
if not rows: bad.append("no workouts: Heat has no access to Apple Health, or there are none")
files = {f for f in os.listdir(d) if f.endswith(".gpx")}
if files != {r["file"] for r in rows if r["file"]}: bad.append("the files and the index are not the same")
print(f"{len(rows)} workouts, {len(files)} with a GPS path, {total} points")
print("\n".join(bad) if bad else "GPS FILES OK")
sys.exit(1 if bad else 0)
