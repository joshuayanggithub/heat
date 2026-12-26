"""Renders stills of a .blend for inspection:  blender -b file.blend --python look.py -- out.png [frame] [view]"""
import bpy, sys, math, os
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; frame = int(args[1]) if len(args) > 1 else 1; view = args[2] if len(args) > 2 else "front34"
sc = bpy.context.scene
sc.frame_set(frame)
def look(cam, target):
    d = Vector(target) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
if not sc.camera:
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.lens = 70
    pos = {"front34": (2.6, -4.2, 1.3), "side": (5.0, 0, 1.0), "front": (0, -5.0, 1.1), "back34": (2.6, 4.2, 1.3), "face": (0.5, -1.3, 1.65)}[view]
    cam.location = pos; look(cam, (0, 0, 1.62 if view == "face" else 0.92))
    for name, loc, power, size in [("Key", (3, -4, 4), 900, 3), ("Fill", (-4, -3, 2.5), 350, 4), ("Rim", (-1, 4, 3.5), 700, 2)]:
        l = bpy.data.objects.new(name, bpy.data.lights.new(name, 'AREA')); sc.collection.objects.link(l)
        l.location = loc; l.data.energy = power; l.data.size = size; look(l, (0, 0, 1.0))
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.17, 0.19, 1)
    bpy.ops.mesh.primitive_plane_add(size=30); fl = bpy.context.object
    m = bpy.data.materials.new("Floor"); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.11, 0.115, 0.125, 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.6; fl.data.materials.append(m)
sc.render.engine = os.environ.get("HEAT_ENGINE", "BLENDER_EEVEE")
sc.render.resolution_x, sc.render.resolution_y = 720, 900
sc.render.filepath = out; sc.render.image_settings.file_format = 'PNG'
bpy.ops.render.render(write_still=True)
print("RENDERED", out)
