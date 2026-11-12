"""Profile views expose elbow travel, the reaching gesture and the fallen legs."""

import bpy, os
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "animations", "revision_views")
os.makedirs(OUT, exist_ok=True)
s = bpy.data.scenes["Crystal Elemental | Animated"]
bpy.context.window.scene = s
r = bpy.data.objects["CrystalElementalRig"]
s.render.engine = "BLENDER_WORKBENCH"
s.display.shading.color_type = "VERTEX"
s.display.shading.light = "STUDIO"
s.display.shading.show_shadows = True
s.display.shading.background_type = "WORLD"
s.world.color = (0.04, 0.045, 0.06)
s.render.resolution_x = 640
s.render.resolution_y = 640
s.render.resolution_percentage = 100
s.camera = bpy.data.objects["Hero"]
s.camera.location = (17, -7, 8)
s.camera.data.ortho_scale = 11.8
s.camera.rotation_euler = (
    (Vector((0, 0, 3)) - s.camera.location).to_track_quat("-Z", "Y").to_euler()
)
m = bpy.data.objects["CrystalElementalMesh"]
vc = m.data.color_attributes["PreviewColor"]
colors = {
    li: tuple(vc.data[li].color)
    for p in m.data.polygons
    if p.material_index == 1
    for li in p.loop_indices
}
for name, frames in [
    ("Attack1", [1, 19, 27]),
    ("Attack4", [58, 65, 79]),
    ("Death", [45, 65, 82, 117, 181]),
]:
    a = bpy.data.actions[name]
    r.animation_data.action = a
    r.animation_data.action_slot = a.slots[0]
    for f in frames:
        s.frame_set(f)
        bpy.context.view_layer.update()
        for li, c in colors.items():
            vc.data[li].color = (*(x * (0.035 + 0.965 * min(1, r["Energy"])) for x in c[:3]), 1)
        s.render.filepath = os.path.join(OUT, f"{name}_{f:03d}.png")
        bpy.ops.render.render(write_still=True)
print("PROFILE_REVIEW_COMPLETE")
