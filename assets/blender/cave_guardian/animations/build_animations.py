"""Rigid CaveGuardian skin and six portable actions. Run on the static blend."""

import bpy, math, os, json
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree

OUT = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.dirname(OUT)
SPECS = {"Idle": 121, "Walk": 73, "Attack1": 61, "Attack2": 61, "Attack3": 91, "Death": 106}
if bpy.data.objects.get("CaveGuardianRig"):
    raise RuntimeError("Reopen the static source to rebuild.")
source_scene = bpy.context.scene
source = [o for o in bpy.data.collections["CG_CREATURE"].all_objects if o.type == "MESH"]
original_world = {o.name: o.matrix_world.copy() for o in source}
adjustments_path = os.path.join(OUT, "session_adjustments.json")
if os.path.exists(adjustments_path):
    with open(adjustments_path, encoding="utf-8") as f:
        adjustments = json.load(f)
    for ob in source:
        if ob.name in adjustments["matrices"]:
            ob.matrix_world = Matrix(adjustments["matrices"][ob.name])
    bpy.context.view_layer.update()
scene = bpy.data.scenes.new("Cave Guardian | Animated")
bpy.context.window.scene = scene
scene.unit_settings.system = "METRIC"
scene.render.fps = 30
scene.world = source_scene.world
stage = bpy.data.collections.new("ANIM_Presentation")
scene.collection.children.link(stage)
for ob in source_scene.objects:
    if ob.type in {"CAMERA", "LIGHT"} or ob.name == "Studio floor":
        c = ob.copy()
        stage.objects.link(c)
        if ob == source_scene.camera:
            scene.camera = c
scene.camera.data = scene.camera.data.copy()
scene.camera.data.ortho_scale = 12.5
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x = 640
scene.render.resolution_y = 640
scene.view_settings.view_transform = source_scene.view_settings.view_transform
scene.view_settings.look = source_scene.view_settings.look
scene.view_settings.exposure = source_scene.view_settings.exposure
bpy.ops.import_scene.fbx(filepath=os.path.join(BASE, "CaveGuardian.fbx"))
scene.render.fps = 30
mesh = next(o for o in bpy.context.selected_objects if o.type == "MESH")
mesh.name = "CaveGuardianMesh"
bpy.context.view_layer.objects.active = mesh
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
asset = bpy.data.collections.new("ANIM_Rig_and_SkinnedMesh")
scene.collection.children.link(asset)
for c in list(mesh.users_collection):
    c.objects.unlink(mesh)
asset.objects.link(mesh)


def classify(ob):
    # The static source named sides by front-view screen position. Animation
    # bones use anatomical sides: facing -Y, the guardian's right is -X.
    n = ob.name
    side = "R" if ".L" in n else "L"
    if any(c.name == "CG_Head" for c in ob.users_collection) or "Forehead" in n:
        return "Head"
    if "Shoulder" in n:
        return "Shoulder_" + side
    if "Upper arm" in n:
        return "UpperArm_" + side
    if "Elbow" in n or "Monolithic fist" in n:
        return "Forearm_" + side
    if "Foot." in n:
        return "Foot_" + side
    if "Shin." in n:
        return "Shin_" + side
    if "Belt flank" in n:
        return "Thigh_" + side
    return "Body"


def detail(ob):
    return any(s in ob.name for s in ["Moss", "patina", "fissure"])


# Accessory pieces inherit one supporting stone, never different bones per vertex.
sv = []
sf = []
labels = []
for ob in source:
    if detail(ob):
        continue
    offset = len(sv)
    sv.extend(ob.matrix_world @ v.co for v in ob.data.vertices)
    for p in ob.data.polygons:
        sf.append(tuple(offset + i for i in p.vertices))
        labels.append(classify(ob))
surface = BVHTree.FromPolygons(sv, sf)
tagged = []
piece_bones = {}
for ob in source:
    center = sum((ob.matrix_world @ v.co for v in ob.data.vertices), Vector()) / len(
        ob.data.vertices
    )
    label = labels[surface.find_nearest(center)[2]] if detail(ob) else classify(ob)
    piece_bones[ob.name] = label
    tagged.extend(
        (original_world[ob.name] @ v.co, label, ob.matrix_world @ v.co) for v in ob.data.vertices
    )
kd = KDTree(len(tagged))
for i, (co, label, updated) in enumerate(tagged):
    kd.insert(co, i)
kd.balance()
weights = {}
max_match = 0
for v in mesh.data.vertices:
    co, i, d = kd.find(v.co)
    max_match = max(max_match, d)
    weights.setdefault(tagged[i][1], []).append(v.index)
    v.co = tagged[i][2]
assert max_match < 0.001, max_match
# Normalize the irregular soles to a true ground plane.
ground_offset = -min(v.co.z for v in mesh.data.vertices)
for v in mesh.data.vertices:
    v.co.z += ground_offset


def pt(x, y, z):
    return Vector((x, y, z + ground_offset))


arm = bpy.data.armatures.new("CaveGuardianSkeleton")
rig = bpy.data.objects.new("CaveGuardianRig", arm)
asset.objects.link(rig)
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


bone("Root", (0, 0, 0), (0, 0, 0.35))
bodycenter = pt(0, 0, 1.65)
headcenter = pt(0, 0, 4.45)
bone("Body", bodycenter, pt(0, 0, 3.6), "Root")
bone("Head", headcenter, pt(0, 0, 5.25), "Body")
limbs = {}
legs = {}
for side, s in [("R", -1), ("L", 1)]:
    sh = pt(s * 1.68, 0, 4.04)
    h = pt(s * 2.62, 0.04, 3.98)
    e = pt(s * 2.97, 0.03, 2.95)
    bone("Shoulder_" + side, sh, h, "Body")
    bone("UpperArm_" + side, h, e, "Shoulder_" + side)
    bone("Forearm_" + side, e, pt(s * 3.2, -0.14, 1.12), "UpperArm_" + side)
    limbs[side] = {"shoulder": sh, "upper": h, "elbow": e}
    h = pt(s * 1.1, 0, 1.76)
    k = pt(s * 1.1, -0.22, 1.02)
    a = pt(s * 1.12, 0, 0.36)
    bone("Thigh_" + side, h, k, "Root")
    bone("Shin_" + side, k, a, "Thigh_" + side)
    bone("Foot_" + side, a, a + Vector((0, -0.65, 0)), "Shin_" + side)
    legs[side] = {"hip": h, "knee": k, "ankle": a}
bpy.ops.object.mode_set(mode="OBJECT")
for name, ids in weights.items():
    mesh.vertex_groups.new(name=name).add(ids, 1, "REPLACE")
mesh.parent = rig
mod = mesh.modifiers.new("Rigid single bone skin", "ARMATURE")
mod.object = rig
for p in rig.pose.bones:
    p.rotation_mode = "QUATERNION"
rest = {b.name: b.matrix_local.copy() for b in arm.bones}
inv = {n: m.inverted() for n, m in rest.items()}
parents = {b.name: b.parent.name if b.parent else None for b in arm.bones}
coords = {
    n: np.array([list(mesh.data.vertices[i].co) + [1] for i in ids]) for n, ids in weights.items()
}

# One material and a 1K mobile atlas, preserving the 2K static source separately.
for m in mesh.data.materials:
    for node in m.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            im = node.image.copy()
            im.scale(1024, 1024)
            im.name = im.name.split(".")[0] + "_Mobile"
            im.filepath_raw = os.path.join(OUT, im.name + ".png")
            im.file_format = "PNG"
            im.save()
            im.pack()
            node.image = im
color = next(
    n.image
    for n in mesh.data.materials[0].node_tree.nodes
    if n.type == "TEX_IMAGE" and n.image and "Color" in n.image.name
)
pixels = np.empty(len(color.pixels), dtype=np.float32)
color.pixels.foreach_get(pixels)
pixels = pixels.reshape(color.size[1], color.size[0], 4)
vc = mesh.data.color_attributes.new(name="PreviewColor", type="FLOAT_COLOR", domain="CORNER")
for i, uv in enumerate(mesh.data.uv_layers.active.data):
    x = min(1023, max(0, int(uv.uv.x * 1024)))
    y = min(1023, max(0, int(uv.uv.y * 1024)))
    vc.data[i].color = pixels[y, x]
del pixels


def tr(v):
    return Matrix.Translation(Vector(v))


def rot(x=0, y=0, z=0):
    return Euler(tuple(math.radians(v) for v in (x, y, z)), "XYZ").to_matrix().to_4x4()


def around(p, r):
    return tr(p) @ r @ tr(-p)


def ease(t):
    t = max(0, min(1, t))
    return t * t * t * (t * (t * 6 - 15) + 10)


def curve(f, points):
    if f <= points[0][0]:
        return points[0][1]
    for (a, x), (b, y) in zip(points, points[1:]):
        if f <= b:
            return x + (y - x) * ease((f - a) / (b - a))
    return points[-1][1]


def segment(n, h, t):
    q = (arm.bones[n].tail_local - arm.bones[n].head_local).rotation_difference(t - h)
    return tr(h) @ q.to_matrix().to_4x4() @ rest[n].to_3x3().to_4x4()


def leg_pose(side, delta, target):
    info = legs[side]
    h = delta @ info["hip"]
    v = target - h
    d = v.length
    l1 = (info["knee"] - info["hip"]).length
    l2 = (info["ankle"] - info["knee"]).length
    safe = min(l1 + l2 - 0.00001, max(abs(l1 - l2) + 0.00001, d))
    direction = v.normalized()
    pole = Vector((0, -1, 0))
    pole -= direction * pole.dot(direction)
    pole.normalize()
    along = (l1 * l1 - l2 * l2 + safe * safe) / (2 * safe)
    k = h + direction * along + pole * math.sqrt(max(0, l1 * l1 - along * along))
    a = h + direction * safe
    return {
        "Thigh_" + side: segment("Thigh_" + side, h, k),
        "Shin_" + side: segment("Shin_" + side, k, a),
        "Foot_" + side: tr(a - info["ankle"]) @ rest["Foot_" + side],
    }, abs(d - safe)


# Shared transition poses are literal shared values, including stationary endpoints.
# body pitch, body twist, body drop, right upper, right elbow, left upper, left elbow
NEUTRAL = (0, 0, 0, 0, 0, 0, 0)
LINK12 = (3, -5, -0.06, -25, -8, 12, -4)
LINK23 = (-4, 0, -0.08, -35, -12, -35, -12)
ATTACKS = {
    "Attack1": [
        (1, NEUTRAL),
        (10, NEUTRAL),
        (27, (-6, 13, -0.07, 30, -28, -12, -10)),
        (34, (10, -13, -0.16, -88, -4, 8, -5)),
        (38, (8, -11, -0.13, -78, -12, 10, -5)),
        (58, LINK12),
        (61, LINK12),
    ],
    "Attack2": [
        (1, LINK12),
        (4, LINK12),
        (26, (-6, -13, -0.09, -12, -10, 32, -28)),
        (33, (10, 13, -0.17, 10, -5, -88, -4)),
        (38, (8, 10, -0.13, 5, -5, -78, -12)),
        (58, LINK23),
        (61, LINK23),
    ],
    "Attack3": [
        (1, LINK23),
        (4, LINK23),
        (32, (-10, 0, -0.06, -152, -15, -152, -15)),
        (38, (-10, 0, -0.06, -152, -15, -152, -15)),
        (47, (17, 0, -0.52, -8, 4, -8, 4)),
        (51, (12, 0, -0.39, -28, -5, -28, -5)),
        (57, (15, 0, -0.48, -13, 2, -13, 2)),
        (64, (13, 0, -0.44, -12, 0, -12, 0)),
        (84, NEUTRAL),
        (91, NEUTRAL),
    ],
}


def pose_for(name, f, end):
    phase = math.tau * (f - 1) / (end - 1)
    offset = Vector((0, 0, 0))
    pitch = twist = roll = 0
    angles = {"L": (0, 0), "R": (0, 0)}
    headrot = rot()
    feet = {s: d["ankle"].copy() for s, d in legs.items()}
    if name == "Idle":
        offset.z = 0.015 * math.sin(phase)
        pitch = 0.45 * math.sin(phase)
        roll = 0.22 * math.sin(phase)
        angles = {s: (0.8 * math.sin(phase), -0.4 * math.sin(phase)) for s in angles}
        headrot = rot(-0.3 * math.sin(phase), 0, 0.8 * math.sin(phase))
    elif name == "Walk":
        # 60% planted phase and slow, short steps; in-place motion, no root drift.
        offset.z = -0.06 + 0.035 * math.cos(phase * 2)
        offset.x = 0.07 * math.sin(phase)
        pitch = 2 + 0.5 * math.cos(phase * 2)
        roll = 1.2 * math.sin(phase)
        angles = {"R": (9 * math.sin(phase), -3), "L": (-9 * math.sin(phase), -3)}
        for s, d in legs.items():
            p = ((f - 1) / (end - 1) + (0 if s == "L" else 0.5)) % 1
            if p < 0.6:
                travel = -0.30 + 0.60 * p / 0.6
                lift = 0
            else:
                t = (p - 0.6) / 0.4
                travel = 0.30 - 0.60 * ease(t)
                lift = 0.18 * math.sin(math.pi * t) ** 2
            feet[s].y += travel
            feet[s].z += lift
    elif name in ATTACKS:
        values = [curve(f, [(t, p[i]) for t, p in ATTACKS[name]]) for i in range(7)]
        pitch, twist, offset.z, r, re, l, le = values
        twist = -twist
        angles = {"R": (r, re), "L": (l, le)}
        headrot = rot(-pitch * 0.4, 0, -twist * 0.5)
    elif name == "Death":
        fall = curve(f, [(1, 0), (12, 0), (24, 0.15), (52, 1), (58, 0.94), (67, 1), (106, 1)])
        pitch = 79 * fall
        offset.z = -0.30 * fall
        offset.y = 0.10 * fall
        twist = curve(f, [(1, 0), (10, -5), (19, 4), (30, 0), (106, 0)])
        angles = {s: (-135 * fall, 0) for s in angles}
        headrot = rot(9 * fall, 0, -4 * fall)
        for s in feet:
            feet[s].x += (-1 if legs[s]["hip"].x < 0 else 1) * 0.16 * fall
    delta = tr(offset) @ around(bodycenter, rot(pitch, roll, twist))
    desired = {
        "Root": rest["Root"].copy(),
        "Body": delta @ rest["Body"],
        "Head": delta @ around(headcenter, headrot) @ rest["Head"],
    }
    for s, d in limbs.items():
        a, e = angles[s]
        upper = delta @ around(d["upper"], rot(a))
        desired["Shoulder_" + s] = delta @ rest["Shoulder_" + s]
        desired["UpperArm_" + s] = upper @ rest["UpperArm_" + s]
        desired["Forearm_" + s] = upper @ around(d["elbow"], rot(e)) @ rest["Forearm_" + s]
    clamp = 0
    # Hips follow translation and gentle sway; feet keep world-space support.
    legdelta = tr(offset) @ around(bodycenter, rot(0, roll, 0))
    for s in feet:
        poses, error = leg_pose(s, legdelta, feet[s])
        desired.update(poses)
        clamp = max(clamp, error)
    return desired, clamp


def minimum(desired, names=None):
    return min(
        float(np.min(coords[n] @ np.array(desired[n] @ inv[n])[2, :]))
        for n in (names or coords)
        if n in coords
    )


rig.animation_data_create()
report = {
    "bones": len(arm.bones),
    "max_source_match_error": max_match,
    "piece_bones": piece_bones,
    "clips": {},
}
report["preserved_session_transforms"] = (
    len(adjustments["matrices"]) if os.path.exists(adjustments_path) else 0
)
allposes = {}
impact_frames = {"Attack1": 34, "Attack2": 33, "Attack3": 47}
for name, end in SPECS.items():
    loop = name in ("Idle", "Walk")
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    action.use_frame_range = True
    action.frame_start = 1
    action.frame_end = end
    action.use_cyclic = loop
    rig.animation_data.action = action
    samples = {n: [] for n in rest}
    poses = []
    corrections = []
    clamps = []
    for f in range(1, end + 1):
        desired, clamp = pose_for(name, f, end)
        clamps.append(clamp)
        correction = max(0, -minimum(desired))
        corrections.append(correction)
        if correction:
            for n in desired:
                if n != "Root":
                    desired[n] = tr((0, 0, correction)) @ desired[n]
        poses.append(desired)
        for n in rest:
            parent = parents[n]
            basis = (
                (desired[parent] @ inv[parent] @ rest[n]).inverted() @ desired[n]
                if parent
                else inv[n] @ desired[n]
            )
            loc, q, scale = basis.decompose()
            if samples[n] and q.dot(Quaternion(samples[n][-1][1])) < 0:
                q.negate()
            samples[n].append((tuple(loc), tuple(q)))
    for n, data in samples.items():
        for path, width, idx in [("location", 3, 0), ("rotation_quaternion", 4, 1)]:
            for i in range(width):
                fc = action.fcurve_ensure_for_datablock(
                    rig, f'pose.bones["{n}"].{path}', index=i, group_name=n
                )
                fc.keyframe_points.add(end)
                fc.keyframe_points.foreach_set(
                    "co", [v for j, s in enumerate(data) for v in (j + 1, s[idx][i])]
                )
                for key in fc.keyframe_points:
                    key.interpolation = "LINEAR"
                fc.update()
    if name in impact_frames:
        action.pose_markers.new("Impact").frame = impact_frames[name]
    if name == "Attack3":
        action.pose_markers.new("Recoil").frame = 51
    if name == "Death":
        action.pose_markers.new("Hold").frame = 67
    action["Looped"] = loop
    action["DurationSeconds"] = (end - 1) / 30
    looperror = (
        max(
            max(abs(poses[0][n][i][j] - poses[-1][n][i][j]) for i in range(4) for j in range(4))
            for n in rest
        )
        if loop
        else None
    )
    assert looperror is None or looperror < 1e-5, (name, looperror)
    allposes[name] = poses
    report["clips"][name] = {
        "frames": [1, end],
        "seconds": (end - 1) / 30,
        "loop": loop,
        "loop_matrix_error": looperror,
        "max_ground_correction": max(corrections),
        "max_ik_clamp": max(clamps),
    }
    track = rig.animation_data.nla_tracks.new()
    track.name = name + " (muted)"
    track.strips.new(name, 1, action)
    track.mute = True


def pose_error(a, b):
    return max(abs(a[n][i][j] - b[n][i][j]) for n in rest for i in range(4) for j in range(4))


report["transition_errors"] = {}
for a, b in [
    ("Idle", "Attack1"),
    ("Attack1", "Attack2"),
    ("Attack2", "Attack3"),
    ("Attack3", "Idle"),
]:
    err = pose_error(allposes[a][-1], allposes[b][0])
    report["transition_errors"][a + " -> " + b] = err
    assert err < 1e-5, (a, b, err)
report["death_hold_error"] = pose_error(allposes["Death"][66], allposes["Death"][-1])
assert report["death_hold_error"] < 1e-5
report["slam_hand_floor"] = {
    str(f): minimum(allposes["Attack3"][f - 1], ["Forearm_L", "Forearm_R"])
    for f in [38, 47, 51, 57]
}
report["slam_contact_per_hand"] = {
    s: minimum(allposes["Attack3"][46], ["Forearm_" + s]) for s in ("L", "R")
}
assert all(-1e-5 <= z < 0.12 for z in report["slam_contact_per_hand"].values()), report[
    "slam_contact_per_hand"
]
assert report["slam_hand_floor"]["51"] > report["slam_hand_floor"]["47"] + 0.15
report["max_influences"] = max(len(v.groups) for v in mesh.data.vertices)
assert report["max_influences"] == 1 and all(v.groups for v in mesh.data.vertices)
rig["RigType"] = "Custom rigid NPC, 15 bones, one influence per vertex, no runtime constraints"
rig["Actions"] = "Idle | Walk | Attack1 | Attack2 | Attack3 | Death"
rig["FPS"] = 30
rig["WalkSpeedAuthoring"] = 0.6 / (2.4 * 0.6)
rig["FrontAxis"] = "-Y"
rig.show_in_front = False
rig.animation_data.action = bpy.data.actions["Idle"]
rig.animation_data.action_slot = bpy.data.actions["Idle"].slots[0]
scene.frame_start = 1
scene.frame_end = 121
scene.frame_set(1)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.shading.type = "SOLID"
            area.spaces.active.shading.color_type = "VERTEX"
            area.spaces.active.overlay.show_extras = False
            area.spaces.active.region_3d.view_distance = 14
            area.spaces.active.region_3d.view_location = (0, 0, 2.5)
        elif area.type == "DOPESHEET_EDITOR":
            area.spaces.active.mode = "ACTION"
scene["AnimationGuide"] = (
    "Select CaveGuardianRig and choose an Action. Attack1 -> Attack2 -> Attack3 is a connected combo. 30 fps."
)
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
with open(os.path.join(OUT, "rig_validation.json"), "w", encoding="utf-8") as f:
    json.dump(report, f, indent=2)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "CaveGuardian_Animated.blend"))
print(
    "CAVE_GUARDIAN_RIG_VALIDATED",
    json.dumps({k: v for k, v in report.items() if k != "piece_bones"}),
)
