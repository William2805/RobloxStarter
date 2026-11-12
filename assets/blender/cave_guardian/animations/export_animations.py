"""Export one custom-rig FBX and four single-action FBXs; round-trip all files."""

import bpy, os, json, math
from mathutils import Vector, Matrix

OUT = os.path.dirname(os.path.abspath(__file__))
scene = bpy.data.scenes["Cave Guardian | Animated"]
bpy.context.window.scene = scene
scene.render.fps = 30
rig = bpy.data.objects["CaveGuardianRig"]
mesh = bpy.data.objects["CaveGuardianMesh"]
specs = {"Idle": 121, "Walk": 73, "Attack1": 61, "Attack2": 61, "Attack3": 91, "Death": 106}
actions = {n: bpy.data.actions[n] for n in specs}
for t in rig.animation_data.nla_tracks:
    t.mute = True
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
mesh.select_set(True)
bpy.context.view_layer.objects.active = rig
kwargs = dict(
    use_selection=True,
    object_types={"ARMATURE", "MESH"},
    global_scale=1,
    apply_unit_scale=True,
    apply_scale_options="FBX_SCALE_UNITS",
    axis_forward="-Z",
    axis_up="Y",
    add_leaf_bones=False,
    use_armature_deform_only=False,
    armature_nodetype="NULL",
    use_mesh_modifiers=True,
    mesh_smooth_type="FACE",
    use_triangles=True,
    bake_anim_use_all_actions=False,
    bake_anim_use_nla_strips=False,
    bake_anim_use_all_bones=True,
    bake_anim_force_startend_keying=True,
    bake_anim_step=1,
    bake_anim_simplify_factor=0,
    path_mode="COPY",
    embed_textures=True,
)
rig.animation_data.action = None
for pb in rig.pose.bones:
    pb.matrix_basis = Matrix.Identity(4)
scene.frame_set(1)
bpy.context.view_layer.update()
bpy.ops.export_scene.fbx(
    filepath=os.path.join(OUT, "CaveGuardian_Rig.fbx"), bake_anim=False, **kwargs
)
expected = {}
for name, end in specs.items():
    rig.animation_data.action = actions[name]
    rig.animation_data.action_slot = actions[name].slots[0]
    scene.frame_start = 1
    scene.frame_end = end
    expected[name] = {}
    for frame in range(1, end + 1):
        scene.frame_set(frame)
        bpy.context.view_layer.update()
        # Sample bone heads in object/world space, independent of FBX bone roll.
        expected[name][frame] = {
            p.name: (list(rig.matrix_world @ p.head), list(rig.matrix_world @ p.tail))
            for p in rig.pose.bones
        }
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(OUT, "CaveGuardian_" + name + ".fbx"), bake_anim=True, **kwargs
    )

report = {
    "source_bones": len(rig.data.bones),
    "source_triangles": sum(len(p.vertices) - 2 for p in mesh.data.polygons),
    "max_influences": max(len(v.groups) for v in mesh.data.vertices),
    "unweighted_vertices": sum(not v.groups for v in mesh.data.vertices),
    "root_weighted": bool(mesh.vertex_groups.get("Root")),
    "files": {},
}
assert (
    report["max_influences"] == 1
    and not report["unweighted_vertices"]
    and not report["root_weighted"]
)
for name in ["Rig"] + list(specs):
    check = bpy.data.scenes.new("QA " + name)
    bpy.context.window.scene = check
    check.render.fps = 30
    previous = set(bpy.data.actions)
    bpy.ops.import_scene.fbx(
        filepath=os.path.join(OUT, "CaveGuardian_" + name + ".fbx"), anim_offset=0
    )
    ar = next(o for o in check.objects if o.type == "ARMATURE")
    me = next(o for o in check.objects if o.type == "MESH")
    # Blender infers connected bones for single-child chains. FBX/Roblox bone
    # translation tracks have no such restriction; restore the authored flags.
    bpy.context.view_layer.objects.active = ar
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in ar.data.edit_bones:
        eb.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    acts = [a for a in bpy.data.actions if a not in previous]
    assert set(b.name for b in ar.data.bones) == set(b.name for b in rig.data.bones)
    assert len(me.data.uv_layers) > 0 and all(v.groups for v in me.data.vertices)
    assert len(acts) == (0 if name == "Rig" else 1), (name, len(acts))
    errors = []
    if name != "Rig":
        ar.animation_data.action = acts[0]
        ar.animation_data.action_slot = acts[0].slots[0]
        for frame, points in expected[name].items():
            check.frame_set(frame)
            bpy.context.view_layer.update()
            for n, (head, tail) in points.items():
                errors.append((ar.matrix_world @ ar.pose.bones[n].head - Vector(head)).length)
                # Imported bone length is exporter metadata, so compare orientation
                # using normalized direction rather than display-tail length.
                original = (Vector(tail) - Vector(head)).normalized()
                imported = (
                    ar.matrix_world.to_3x3() @ (ar.pose.bones[n].tail - ar.pose.bones[n].head)
                ).normalized()
                errors.append((original - imported).length)
        assert max(errors) < 0.002, (name, max(errors))
    report["files"][name] = {
        "bones": len(ar.data.bones),
        "actions": len(acts),
        "uv": True,
        "fps": check.render.fps,
        "max_pose_or_direction_error": max(errors) if errors else 0,
        "sampled_frames": len(expected[name]) if name != "Rig" else 0,
        "frame_range": list(acts[0].frame_range) if acts else None,
    }
with open(os.path.join(OUT, "export_validation.json"), "w", encoding="utf-8") as f:
    json.dump(report, f, indent=2)
print("ANIMATIONS_VALIDATED", json.dumps(report))

# Quick Workbench previews use vertex colors and no expensive procedural shaders.
bpy.context.window.scene = scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "VERTEX"
scene.display.shading.show_shadows = True
scene.display.shading.show_cavity = False
scene.display.shading.background_type = "WORLD"
scene.world.color = (0.045, 0.05, 0.06)
scene.render.resolution_x = 560
scene.render.resolution_y = 560
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
preview_dir = os.path.join(OUT, "preview_frames")
os.makedirs(preview_dir, exist_ok=True)
for name, end in specs.items():
    rig.animation_data.action = actions[name]
    rig.animation_data.action_slot = actions[name].slots[0]
    for frame in range(1, end + 1, 3):
        scene.frame_set(frame)
        scene.render.filepath = os.path.join(preview_dir, f"{name}_{frame:03d}.png")
        bpy.ops.render.render(write_still=True)
print("PREVIEW_FRAMES_COMPLETE")
