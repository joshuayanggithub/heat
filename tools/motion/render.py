"""Renders frames:  blender -b file.blend --python render.py -- <out_dir> <camera> <start> <end> [step] [scale%]"""
import bpy, sys, os
a = sys.argv[sys.argv.index("--") + 1:]
out, cam, start, end = a[0], a[1], int(a[2]), int(a[3]); step = int(a[4]) if len(a) > 4 else 1
sc = bpy.context.scene
sc.camera = bpy.data.objects[cam]
sc.render.engine = os.environ.get("HEAT_ENGINE", "BLENDER_EEVEE")
if len(a) > 5: sc.render.resolution_percentage = int(a[5])
sc.render.image_settings.file_format = 'PNG'
try: sc.eevee.taa_render_samples = int(os.environ.get('HEAT_SAMPLES', '32'))
except Exception as e: print('samples', e)
try: sc.view_settings.look = 'AgX - Medium High Contrast'
except Exception as e: print("look", e)
for o in bpy.data.objects:
    if o.get("hide_for") == cam: o.hide_render = True
    if o.get("only_for"): o.hide_render = o.get("only_for") != cam
tag = ""
import shutil
sched = list(sc.get("heat_schedule", [])); done = {}
os.makedirs(out, exist_ok=True)
for f in range(start, end + 1, step):
    path = os.path.join(out, f"{cam}{tag}_{f:04d}.png")
    key = sched[f - 1] if 0 < f <= len(sched) else ("frame", f)
    if key in done: shutil.copyfile(done[key], path); continue
    if os.path.exists(path): done[key] = path; continue          # made by an earlier run
    if shutil.disk_usage(out).free < 1.5e9: print("STOP: less than 1.5 GB free on the disk"); sys.exit(3)
    sc.frame_set(f); sc.render.filepath = path
    bpy.ops.render.render(write_still=True); done[key] = path
print("DONE", cam, start, end)
