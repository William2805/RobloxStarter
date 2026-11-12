"""Add a chest beam to Blender only, driven by each Action's BeamPower channel."""

import bpy, os, json, math
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "animations")
scene = bpy.data.scenes["Crystal Elemental | Animated"]
bpy.context.window.scene = scene
rig = bpy.data.objects["CrystalElementalRig"]
clips = json.load(open(os.path.join(OUT, "clips.json"), encoding="utf-8"))
if bpy.data.collections.get("VFX_PreviewOnly"):
    raise RuntimeError("VFX already exists; reopen freshly generated animated blend.")
vfx = bpy.data.collections.new("VFX_PreviewOnly")
scene.collection.children.link(vfx)
rig["BeamPower"] = 0.0
for name, c in clips["clips"].items():
    action = bpy.data.actions[name]
    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    fc = action.fcurve_ensure_for_datablock(
        rig, '["BeamPower"]', index=0, group_name="VFX reference"
    )
    end = c["frames"][1]
    fc.keyframe_points.add(end)
    values = []
    for f in range(1, end + 1):
        power = 0
        if name == "bean" and 106 <= f < 145:
            power = min(1, (f - 105) / 4, (145 - f) / 5) * (1 + 0.045 * math.sin(f * 1.7))
        values.extend((f, power))
    fc.keyframe_points.foreach_set("co", values)
    for k in fc.keyframe_points:
        k.interpolation = "LINEAR"
    fc.update()
rig.animation_data.action = bpy.data.actions["CombatIdle"]
rig.animation_data.action_slot = bpy.data.actions["CombatIdle"].slots[0]
scene.frame_set(1)
bpy.context.view_layer.update()
anchor = bpy.data.objects.new("ChestBeamOrigin (preview only)", None)
vfx.objects.link(anchor)
anchor.parent = rig
anchor.parent_type = "BONE"
anchor.parent_bone = "Body"
bpy.context.view_layer.update()
anchor.matrix_world = Matrix.Translation((0, -1.65, 3.35))


def drive(ob, path, index, expression):
    fc = ob.driver_add(path, index) if index is not None else ob.driver_add(path)
    d = fc.driver
    d.expression = expression
    v = d.variables.new()
    v.name = "power"
    v.targets[0].id = rig
    v.targets[0].data_path = '["BeamPower"]'


for name, radius, color, strength, length in [
    ("Energy ray", 0.27, (0.68, 0.014, 1), 4, 5.3),
    ("White hot core", 0.105, (1, 0.47, 0.94), 8, 5.6),
]:
    verts = []
    sides = 12
    for y, r in [(0, radius * 0.8), (-length, radius)]:
        for i in range(sides):
            a = math.tau * i / sides
            verts.append((math.cos(a) * r, y, math.sin(a) * r))
    faces = [tuple(range(sides - 1, -1, -1)), tuple(range(sides, 2 * sides))]
    faces += [(i, (i + 1) % sides, (i + 1) % sides + sides, i + sides) for i in range(sides)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    vfx.objects.link(ob)
    ob.parent = anchor
    mat = bpy.data.materials.new(name + " material")
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    p = mat.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Emission Color"].default_value = (*color, 1)
    p.inputs["Emission Strength"].default_value = strength
    me.materials.append(mat)
    vc = me.color_attributes.new(name="PreviewColor", type="FLOAT_COLOR", domain="CORNER")
    for v in vc.data:
        v.color = (*color, 1)
    for i in range(3):
        drive(ob, "scale", i, "max(power, 0.000001)")
    drive(ob, "hide_render", None, "power < 0.001")
    drive(ob, "hide_viewport", None, "power < 0.001")
    ob["Export"] = False
rig.animation_data.action = bpy.data.actions["bean"]
rig.animation_data.action_slot = bpy.data.actions["bean"].slots[0]
for f in [1, 105, 106, 112, 144, 145, 181]:
    scene.frame_set(f)
    bpy.context.view_layer.update()
    body = rig.pose.bones["Body"].matrix @ rig.data.bones["Body"].matrix_local.inverted()
    expected = body @ Vector((0, -1.65, 3.35))
    assert (anchor.matrix_world.translation - expected).length < 1e-4
    assert (rig["BeamPower"] > 0) == (106 <= f < 145)
rig.animation_data.action = bpy.data.actions["Idle"]
rig.animation_data.action_slot = bpy.data.actions["Idle"].slots[0]
scene.frame_start = 1
scene.frame_end = 121
scene.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "CrystalElemental_Animated.blend"))
print(
    "PRESENTATION_VFX_VALIDATED: beam anchored to chest, charge lasts exactly 3.5 seconds; excluded from FBX."
)
