"""Create a rigid mineral-creature skin and four baked, portable bone actions.
Run in the source MineralCrawler.blend. Creates a separate animated scene/file.
No drivers or IK constraints are required by the exported animations.
"""

import bpy, math, os, json
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree

OUT = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.dirname(OUT)
if bpy.data.objects.get("MineralCrawlerRig"):
    raise RuntimeError("Animated rig already exists; reopen the static source before rebuilding.")
if bpy.context.mode != "OBJECT":
    bpy.ops.object.mode_set(mode="OBJECT")
source_scene = bpy.context.scene
source = list(bpy.data.collections["MC_CREATURE"].all_objects)
source = [o for o in source if o.type == "MESH"]
zoff = bpy.data.objects["MineralCrawler_ROOT"].matrix_world.translation.z
scene = bpy.data.scenes.new("Mineral Crawler | Animated")
bpy.context.window.scene = scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1
scene.render.fps = 30
scene.world = source_scene.world
stage = bpy.data.collections.new("ANIM_Presentation")
scene.collection.children.link(stage)
for ob in source_scene.objects:
    if ob.type in {"CAMERA", "LIGHT"} or ob.name == "MC_Studio Ground":
        clone = ob.copy()
        stage.objects.link(clone)
        if ob == source_scene.camera:
            scene.camera = clone
scene.render.engine = "CYCLES"
scene.cycles.samples = 16
scene.render.resolution_x = 900
scene.render.resolution_y = 900
scene.view_settings.view_transform = source_scene.view_settings.view_transform
scene.view_settings.look = source_scene.view_settings.look
scene.view_settings.exposure = source_scene.view_settings.exposure

# Use the already baked UV/texture asset, preserving its appearance exactly.
bpy.ops.import_scene.fbx(filepath=os.path.join(BASE, "MineralCrawler.fbx"))
scene.render.fps = 30  # FBX importer adopts the static file's original frame rate.
mesh = next(o for o in bpy.context.selected_objects if o.type == "MESH")
mesh.name = "MineralCrawlerMesh"
bpy.context.view_layer.objects.active = mesh
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
asset = bpy.data.collections.new("ANIM_Rig_and_SkinnedMesh")
scene.collection.children.link(asset)
for c in list(mesh.users_collection):
    c.objects.unlink(mesh)
asset.objects.link(mesh)


def classify(name):
    if "Leg " in name:
        side = name.split("Leg ")[1][0]
        number = name.split("Leg ")[1][2:4]
        limb = {"01": "Front", "02": "Middle", "03": "Rear"}[number]
        part = (
            "Upper"
            if "upper" in name or "inner joint" in name
            else ("Foot" if "toe" in name or "foot" in name else "Lower")
        )
        return f"{limb}_{side}_{part}"
    if "Cheek " in name:
        return "Front_" + ("L" if "Cheek L" in name else "R") + "_Lower"
    if "Face -" in name or "Eye " in name:
        return "Head"
    if "Crown -" in name:
        return "Crown"
    return "Body"


# Surface flecks follow their underlying stone, so they cannot float during poses.
sv = []
sf = []
labels = []
for ob in source:
    if "Sparse mineral" in ob.name:
        continue
    offset = len(sv)
    sv.extend([ob.matrix_world @ v.co for v in ob.data.vertices])
    for p in ob.data.polygons:
        sf.append(tuple(offset + i for i in p.vertices))
        labels.append(classify(ob.name))
tree = BVHTree.FromPolygons(sv, sf)
tagged = []
for ob in source:
    if "Sparse mineral" in ob.name:
        groups = {}
        for p in ob.data.polygons:
            center = ob.matrix_world @ p.center
            hit = tree.find_nearest(center)
            bone = labels[hit[2]]
            for i in p.vertices:
                groups[i] = bone
        tagged.extend(
            [(ob.matrix_world @ v.co, groups.get(v.index, "Body")) for v in ob.data.vertices]
        )
    else:
        tagged.extend([(ob.matrix_world @ v.co, classify(ob.name)) for v in ob.data.vertices])
kd = KDTree(len(tagged))
for i, (co, name) in enumerate(tagged):
    kd.insert(co, i)
kd.balance()
weights = {}
max_match = 0
for v in mesh.data.vertices:
    co, index, dist = kd.find(v.co)
    max_match = max(max_match, dist)
    weights.setdefault(tagged[index][1], []).append(v.index)
assert max_match < 0.001, ("Source and atlas mesh no longer match", max_match)

arm = bpy.data.armatures.new("MineralCrawlerSkeleton")
rig = bpy.data.objects.new("MineralCrawlerRig", arm)
asset.objects.link(rig)
rig.show_in_front = True
arm.display_type = "OCTAHEDRAL"
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")


def bone(name, head, tail, parent=None):
    b = arm.edit_bones.new(name)
    b.head = head
    b.tail = tail
    if parent:
        b.parent = arm.edit_bones[parent]
    b.use_connect = False
    return b


def pt(x, y, z):
    return Vector((x, y, z + zoff))


bone("Root", (0, 0, 0), (0, 0, 0.4))
bodycenter = pt(0, 0, 1.65)
bone("Body", bodycenter, bodycenter + Vector((0, 0, 0.65)), "Root")
headcenter = pt(0, -1.5, 1.12)
bone("Head", headcenter, headcenter + Vector((0, -0.6, 0)), "Body")
bone("Crown", pt(0, -0.48, 2.49), pt(0, -0.48, 3.8), "Body")
legs = {}
for side, sign in [("L", -1), ("R", 1)]:
    for label, hip, knee, ankle in [
        (
            "Front",
            (sign * 1.30, -0.78, 1.45),
            (sign * 1.94, -1.56, 1.15),
            (sign * (1.5 if sign < 0 else 1.55), -2.28, 0.28),
        ),
        ("Middle", (sign * 1.6, 0.04, 1.58), (sign * 2.99, -0.1, 1.66), (sign * 2.70, -1.08, 0.35)),
        ("Rear", (sign * 1.64, 1.05, 1.49), (sign * 2.84, 1.31, 1.03), (sign * 3.29, 1.66, 0.28)),
    ]:
        h, k, a = [pt(*p) for p in (hip, knee, ankle)]
        name = label + "_" + side
        bone(name + "_Upper", h, k, "Body")
        bone(name + "_Lower", k, a, name + "_Upper")
        bone(name + "_Foot", a, a + Vector((0, -0.38, 0)), name + "_Lower")
        legs[name] = {"hip": h, "knee": k, "ankle": a, "sign": sign, "kind": label}
bpy.ops.object.mode_set(mode="OBJECT")
for name, ids in weights.items():
    mesh.vertex_groups.new(name=name).add(ids, 1, "REPLACE")
mesh.parent = rig
modifier = mesh.modifiers.new("Rigid stone bone weights", "ARMATURE")
modifier.object = rig
modifier.use_deform_preserve_volume = False
rig["RigType"] = "Custom non-humanoid; rigid single-bone skinning"
rig["FrontAxis"] = "-Y"
rig["FPS"] = 30
rig["Actions"] = "Idle | Walk | Attack | Death"
rig["Preview"] = "Actions on the armature. NLA strips muted to prevent mixing."
for p in rig.pose.bones:
    p.rotation_mode = "QUATERNION"
rest = {b.name: b.matrix_local.copy() for b in arm.bones}
inverses = {n: m.inverted() for n, m in rest.items()}
parents = {b.name: b.parent.name if b.parent else None for b in arm.bones}

# Low-cost solid viewport colors sampled from the portable atlas.
colorimage = next(
    n.image
    for n in mesh.data.materials[0].node_tree.nodes
    if n.type == "TEX_IMAGE" and n.image and "Color" in n.image.name
)
pixels = np.empty(len(colorimage.pixels), dtype=np.float32)
colorimage.pixels.foreach_get(pixels)
pixels = pixels.reshape(colorimage.size[1], colorimage.size[0], 4)
preview = mesh.data.color_attributes.new(name="PreviewColor", type="FLOAT_COLOR", domain="CORNER")
for i, uv in enumerate(mesh.data.uv_layers.active.data):
    x = min(colorimage.size[0] - 1, max(0, int(uv.uv.x * colorimage.size[0])))
    y = min(colorimage.size[1] - 1, max(0, int(uv.uv.y * colorimage.size[1])))
    preview.data[i].color = pixels[y, x]
del pixels


def tr(v):
    return Matrix.Translation(Vector(v))


def rotation(x=0, y=0, z=0):
    return Euler(tuple(math.radians(a) for a in (x, y, z)), "XYZ").to_matrix().to_4x4()


def around(p, rot):
    return tr(p) @ rot @ tr(-p)


def ease(a):
    a = max(0, min(1, a))
    return a * a * (3 - 2 * a)


def curve(frame, points):
    if frame <= points[0][0]:
        return points[0][1]
    for (a, x), (b, y) in zip(points, points[1:]):
        if frame <= b:
            return x + (y - x) * ease((frame - a) / (b - a))
    return points[-1][1]


def solve_leg(info, body_delta, target):
    h = body_delta @ info["hip"]
    orig_k = body_delta @ info["knee"]
    a = target.copy()
    v = a - h
    distance = v.length
    l1 = (info["knee"] - info["hip"]).length
    l2 = (info["ankle"] - info["knee"]).length
    d = min(l1 + l2 - 0.00001, max(abs(l1 - l2) + 0.00001, distance))
    direction = v.normalized()
    pole = orig_k - h
    pole -= direction * pole.dot(direction)
    if pole.length < 0.00001:
        pole = Vector((info["sign"], 0, 0))
    pole.normalize()
    along = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    knee = h + direction * along + pole * math.sqrt(max(0, l1 * l1 - along * along))
    a = h + direction * d
    return h, knee, a, max(0, distance - d)


def segment(name, head, tail):
    direction = arm.bones[name].tail_local - arm.bones[name].head_local
    q = direction.rotation_difference(tail - head)
    return tr(head) @ q.to_matrix().to_4x4() @ rest[name].to_3x3().to_4x4()


def pose_for(action, frame, end):
    u = (frame - 1) / (end - 1)
    phase = math.tau * u
    offset = Vector((0, 0, 0))
    rot = rotation()
    headrot = rotation()
    headlift = 0
    feet = {n: d["ankle"].copy() for n, d in legs.items()}
    if action == "Idle":
        offset.z = 0.028 * math.sin(phase)
        rot = rotation(0, 0.45 * math.sin(phase), 0.35 * math.sin(phase))
        headrot = rotation(1.3 * math.sin(phase), 0, 3.5 * math.sin(phase))
    elif action == "Walk":
        offset = Vector((0.025 * math.sin(phase), 0, 0.025 + 0.026 * math.sin(phase * 2)))
        rot = rotation(0.8 * math.sin(phase * 2), 1.0 * math.sin(phase), 0.65 * math.sin(phase))
        headrot = rotation(-0.65 * math.sin(phase * 2), 0, -0.7 * math.sin(phase))
        for n, info in legs.items():
            tripod = n in ("Front_L", "Middle_R", "Rear_L")
            p = (u + (0 if tripod else 0.5)) % 1
            if p < 0.6:
                travel = -0.245 + 0.49 * (p / 0.6)
                lift = 0
            else:
                s = (p - 0.6) / 0.4
                travel = 0.245 - 0.49 * ease(s)
                lift = 0.19 * math.sin(math.pi * s) ** 2
            feet[n].y += travel
            feet[n].z += lift
    elif action == "Attack":
        offset.y = curve(frame, [(1, 0), (11, 0.17), (15, 0.12), (20, -0.38), (24, -0.31), (40, 0)])
        offset.z = curve(frame, [(1, 0), (11, 0.025), (15, 0.19), (20, 0.06), (24, 0.09), (40, 0)])
        rot = rotation(curve(frame, [(1, 0), (12, -3), (16, -2), (20, 2), (25, 0), (40, 0)]))
        headrot = rotation(curve(frame, [(1, 0), (12, -8), (16, -5), (20, 4), (25, -2), (40, 0)]))
        for n, info in legs.items():
            if info["kind"] == "Front":
                feet[n].z += curve(
                    frame, [(1, 0), (10, 0.17), (15, 0.62), (20, 0), (25, 0), (32, 0.09), (40, 0)]
                )
                feet[n].y += curve(
                    frame, [(1, 0), (12, 0.13), (16, -0.1), (20, -0.40), (25, -0.40), (40, 0)]
                )
            else:
                feet[n].y += curve(frame, [(1, 0), (15, 0.05), (20, -0.10), (40, 0)])
    elif action == "Death":
        fall = curve(frame, [(1, 0), (10, 0), (32, 1), (40, 0.95), (49, 1), (67, 1)])
        offset.z = curve(
            frame,
            [(1, 0), (8, 0.09), (14, 0.03), (32, -0.42), (39, -0.38), (49, -0.42), (67, -0.42)],
        )
        offset.y = curve(frame, [(1, 0), (8, 0.15), (32, 0.10), (67, 0.10)])
        rot = rotation(
            1.2 * fall,
            5 * fall,
            curve(frame, [(1, 0), (7, -3), (12, 2), (17, -1), (30, 0), (67, 0)]),
        )
        headrot = rotation(-8 * fall, 0, -9 * fall)
        headlift = 0.44 * fall
        for n, info in legs.items():
            feet[n].x += info["sign"] * 0.38 * fall
            feet[n].y += (0.14 if info["kind"] == "Rear" else -0.12) * fall
    body_delta = tr(offset) @ around(bodycenter, rot)
    desired = {"Root": rest["Root"].copy(), "Body": body_delta @ rest["Body"]}
    desired["Head"] = body_delta @ tr((0, 0, headlift)) @ around(headcenter, headrot) @ rest["Head"]
    desired["Crown"] = body_delta @ rest["Crown"]
    unreachable = 0
    for n, info in legs.items():
        h, k, a, error = solve_leg(info, body_delta, feet[n])
        unreachable = max(unreachable, error)
        desired[n + "_Upper"] = segment(n + "_Upper", h, k)
        desired[n + "_Lower"] = segment(n + "_Lower", k, a)
        desired[n + "_Foot"] = tr(a - info["ankle"]) @ rest[n + "_Foot"]
    return desired, unreachable


coords = {
    name: np.array([list(mesh.data.vertices[i].co) + [1] for i in ids])
    for name, ids in weights.items()
}


def min_z(desired):
    return min(float(np.min(coords[n] @ np.array(desired[n] @ inverses[n])[2, :])) for n in coords)


specs = {"Idle": (91, True), "Walk": (37, True), "Attack": (40, False), "Death": (67, False)}
rig.animation_data_create()
report = {"bones": len(arm.bones), "max_source_match_error": max_match, "clips": {}}
for name, (end, loop) in specs.items():
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    action.use_frame_range = True
    action.frame_start = 1
    action.frame_end = end
    action.use_cyclic = loop
    rig.animation_data.action = action
    samples = {n: [] for n in rest}
    corrections = []
    reaches = []
    poses = []
    for frame in range(1, end + 1):
        desired, error = pose_for(name, frame, end)
        reaches.append(error)
        bottom = min_z(desired)
        correction = max(0, -bottom)
        corrections.append(correction)
        if correction:
            for n in desired:
                if n != "Root":
                    desired[n] = tr((0, 0, correction)) @ desired[n]
        poses.append(desired)
        for n in rest:
            parent = parents[n]
            basis = (
                (desired[parent] @ inverses[parent] @ rest[n]).inverted() @ desired[n]
                if parent
                else inverses[n] @ desired[n]
            )
            location, q, scale = basis.decompose()
            if samples[n] and q.dot(Quaternion(samples[n][-1][1])) < 0:
                q.negate()
            samples[n].append((tuple(location), tuple(q)))
    # Dense linear keys at 30 fps, no runtime constraints or procedural animation.
    for n, data in samples.items():
        for path, width, index_data in [("location", 3, 0), ("rotation_quaternion", 4, 1)]:
            for i in range(width):
                fc = action.fcurve_ensure_for_datablock(
                    rig, f'pose.bones["{n}"].{path}', index=i, group_name=n
                )
                fc.keyframe_points.add(end)
                fc.keyframe_points.foreach_set(
                    "co", [v for j, s in enumerate(data) for v in (j + 1, s[index_data][i])]
                )
                for key in fc.keyframe_points:
                    key.interpolation = "LINEAR"
                fc.update()
    if name == "Attack":
        action.pose_markers.new("Impact").frame = 20
    if name == "Death":
        action.pose_markers.new("Rest - hold").frame = 49
    action["Looped"] = loop
    action["DurationSeconds"] = (end - 1) / 30
    if name == "Attack":
        action["ImpactSeconds"] = 19 / 30
    if name == "Walk":
        action["AuthoredSpeedUnitsPerSecond"] = 0.49 / (1.2 * 0.6)
    loop_error = (
        max(
            max(abs(poses[0][n][i][j] - poses[-1][n][i][j]) for i in range(4) for j in range(4))
            for n in rest
        )
        if loop
        else None
    )
    report["clips"][name] = {
        "frames": [1, end],
        "seconds": (end - 1) / 30,
        "loop": loop,
        "loop_matrix_error": loop_error,
        "max_ground_correction": max(corrections),
        "max_ik_clamp": max(reaches),
    }
    track = rig.animation_data.nla_tracks.new()
    track.name = name + " (muted - select Action to preview)"
    strip = track.strips.new(name, 1, action)
    track.mute = True
rig.animation_data.action = bpy.data.actions["Idle"]
rig.animation_data.action_slot = bpy.data.actions["Idle"].slots[0]
scene.frame_start = 1
scene.frame_end = 91
scene.frame_set(1)
scene.timeline_markers.new("Idle: frames 1-91 | 3 seconds", frame=1)
bpy.context.view_layer.update()
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.shading.type = "SOLID"
            area.spaces.active.shading.color_type = "VERTEX"
            area.spaces.active.overlay.show_extras = False
            area.spaces.active.region_3d.view_location = (0, 0, 2)
        elif area.type == "DOPESHEET_EDITOR":
            area.spaces.active.mode = "ACTION"
            area.spaces.active.dopesheet.show_only_selected = True
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
rig.show_in_front = False
scene["AnimationGuide"] = (
    "Select MineralCrawlerRig; choose Idle, Walk, Attack, Death in Action Editor. FPS 30."
)
for img in bpy.data.images:
    if img.source == "FILE" and img.has_data and not img.packed_file:
        try:
            img.pack()
        except RuntimeError:
            pass
with open(os.path.join(OUT, "rig_validation.json"), "w", encoding="utf-8") as f:
    json.dump(report, f, indent=2)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "MineralCrawler_Animated.blend"))
result = report
