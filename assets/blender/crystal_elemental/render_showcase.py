"""Material-lit review of the kneeling pose, chest discharge, and extinguished death."""

import bpy, os
from mathutils import Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "animations")
scene = bpy.data.scenes["Crystal Elemental | Animated"]
bpy.context.window.scene = scene
rig = bpy.data.objects["CrystalElementalRig"]
scene.camera = bpy.data.objects["Hero"]
scene.camera.data.ortho_scale = 11.7
scene.camera.location = (10, -25, 10)
scene.camera.rotation_euler = (
    (Vector((0, -0.4, 3.2)) - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
)
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x = 900
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
for name, frame, label in [
    ("Idle", 1, "Kneeling"),
    ("bean", 119, "Energy_Release"),
    ("Death", 181, "Last_Respect"),
]:
    action = bpy.data.actions[name]
    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    scene.frame_set(frame)
    scene.render.filepath = os.path.join(ROOT, "CrystalElemental_" + label + ".png")
    bpy.ops.render.render(write_still=True)
print("SHOWCASE_COMPLETE")
