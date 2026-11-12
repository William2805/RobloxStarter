"""Fast pose/clip review; energy fading is applied to preview vertex colors only."""

import bpy, os, json, sys, math
from mathutils import Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "animations")
scene = bpy.data.scenes["Crystal Elemental | Animated"]
bpy.context.window.scene = scene
rig = bpy.data.objects["CrystalElementalRig"]
mesh = bpy.data.objects["CrystalElementalMesh"]
clips = json.load(open(os.path.join(OUT, "clips.json"), encoding="utf-8"))
for t in rig.animation_data.nla_tracks:
    t.mute = True
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "VERTEX"
scene.display.shading.show_shadows = True
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = "WORLD"
scene.display.shading.curvature_ridge_factor = 1.3
scene.display.shading.curvature_valley_factor = 0.8
scene.display.shading.background_type = "WORLD"
scene.world.color = (0.038, 0.044, 0.058)
scene.render.resolution_x = 540
scene.render.resolution_y = 540
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.camera = bpy.data.objects["Hero"]
scene.camera.data.ortho_scale = 12.7
scene.camera.location = (10, -25, 12)
scene.camera.rotation_euler = (
    (Vector((0, -0.5, 3.2)) - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
)
vc = mesh.data.color_attributes["PreviewColor"]
colors = {
    li: tuple(vc.data[li].color)
    for p in mesh.data.polygons
    if p.material_index == 1
    for li in p.loop_indices
}
samples = {
    "Idle": [1, 31, 61, 91],
    "Rise": [1, 49, 74, 121],
    "CombatIdle": [1, 31, 61, 91],
    "Walk": [1, 22, 43, 64],
    "Attack1": [1, 19, 27, 55],
    "Attack2": [1, 19, 27, 55],
    "Attack3": [1, 22, 31, 61],
    "Attack4": [1, 58, 65, 79],
    "bean": [24, 103, 112, 142],
    "Death": [45, 82, 117, 181],
}
preview = os.path.join(OUT, "preview_frames")
os.makedirs(preview, exist_ok=True)
pose_only = "--poses" in sys.argv
for name, c in clips["clips"].items():
    if "--bean" in sys.argv and name != "bean":
        continue
    action = bpy.data.actions[name]
    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    end = c["frames"][1]
    frames = sorted(
        set(samples[name] + ([1, end] if pose_only else list(range(1, end + 1, 3)) + [end]))
    )
    for frame in frames:
        scene.frame_set(frame)
        bpy.context.view_layer.update()
        energy = rig["Energy"]
        factor = 0.035 + 0.965 * min(1, energy)
        for li, color in colors.items():
            vc.data[li].color = (*(v * factor for v in color[:3]), 1)
        scene.render.filepath = os.path.join(preview, f"{name}_{frame:03d}.png")
        bpy.ops.render.render(write_still=True)
print("PREVIEWS_COMPLETE")
