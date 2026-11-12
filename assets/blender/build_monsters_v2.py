"""Build the lightweight RUM monster rigs, clips, and Roblox FBX exports.

Run inside Blender with RUM_ExpansionAssets.blend open. The script only replaces
the generated RUM_Monsters_V2 collection; original monster objects are linked to
RUM_Monsters_Legacy and remain untouched.
"""

import bpy
import math
import os

SOURCE = bpy.data.filepath
OUT_DIR = os.path.dirname(SOURCE)
ANIM_DIR = os.path.join(OUT_DIR, "animations")
MONSTERS = ("CaveCrawler", "StoneBrute", "CaveGuardian")


def remove_collection_tree(collection):
    for child in list(collection.children):
        remove_collection_tree(child)
    for obj in list(collection.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(collection)


def material(name, color, metallic=0.0, roughness=0.75, emission=0.0):
    value = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    value.diffuse_color = (*color, 1)
    value.use_nodes = True
    shader = value.node_tree.nodes.get("Principled BSDF")
    if shader:
        for input_name, input_value in (
            ("Base Color", (*color, 1)),
            ("Roughness", roughness),
            ("Metallic", metallic),
            ("Emission Color", (*color, 1)),
            ("Emission", (*color, 1)),
            ("Emission Strength", emission),
        ):
            if input_name in shader.inputs:
                shader.inputs[input_name].default_value = input_value
    return value


def link_only(obj, collection):
    for current in list(obj.users_collection):
        current.objects.unlink(obj)
    collection.objects.link(obj)


def make_rig(name, bone_specs, collection):
    armature = bpy.data.armatures.new(name + "_Armature")
    rig = bpy.data.objects.new(name + "_Rig", armature)
    collection.objects.link(rig)
    rig.show_in_front = True
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = {}
    for bone_name, head, tail, parent_name in bone_specs:
        bone = armature.edit_bones.new(bone_name)
        bone.head = head
        bone.tail = tail
        if parent_name:
            bone.parent = bones[parent_name]
        bones[bone_name] = bone
    bpy.ops.object.mode_set(mode="POSE")
    for pose_bone in rig.pose.bones:
        pose_bone.rotation_mode = "XYZ"
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.select_set(False)
    return rig


def primitive(kind, name, location, scale, rotation, mat, collection, bone, rig, vertices=8):
    if kind == "cube":
        bpy.ops.mesh.primitive_cube_add(location=location, rotation=rotation)
    elif kind == "ico":
        bpy.ops.mesh.primitive_ico_sphere_add(
            subdivisions=1, radius=1, location=location, rotation=rotation
        )
    elif kind == "cylinder":
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=vertices, radius=1, depth=2, location=location, rotation=rotation
        )
    elif kind == "cone":
        bpy.ops.mesh.primitive_cone_add(
            vertices=vertices, radius1=1, radius2=0, depth=2, location=location, rotation=rotation
        )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    link_only(obj, collection)
    obj.data.materials.append(mat)
    vertex_group = obj.vertex_groups.new(name=bone)
    vertex_group.add(range(len(obj.data.vertices)), 1.0, "REPLACE")
    modifier = obj.modifiers.new("Armature", "ARMATURE")
    modifier.object = rig
    return obj


def root_proxy(prefix, collection, rig, size, mats, material_key="dark"):
    obj = primitive(
        "cube",
        "RUM_" + prefix + "_RootProxy",
        (0, 0, size[2] * 0.5),
        (size[0] * 0.5, size[1] * 0.5, size[2] * 0.5),
        (0, 0, 0),
        mats[material_key],
        collection,
        "Root",
        rig,
    )
    obj["RobloxTransparency"] = 1.0
    obj["RobloxCanCollide"] = True
    for group in list(obj.vertex_groups):
        obj.vertex_groups.remove(group)
    for modifier in list(obj.modifiers):
        if modifier.type == "ARMATURE":
            obj.modifiers.remove(modifier)
    obj.display_type = "WIRE"
    obj.hide_render = True
    return obj


def join_parts(parts, name, collection):
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    result = bpy.context.object
    result.name = name
    link_only(result, collection)
    return result


def reset_pose(rig):
    for bone in rig.pose.bones:
        bone.location = (0, 0, 0)
        bone.rotation_euler = (0, 0, 0)
        bone.scale = (1, 1, 1)


def action_fcurves(action):
    for layer in action.layers:
        for strip in layer.strips:
            for slot in action.slots:
                try:
                    channel_bag = strip.channelbag(slot)
                except RuntimeError:
                    continue
                if channel_bag:
                    yield from channel_bag.fcurves


def make_action(rig, name, frames, loop=False, hit_frame=None):
    action = bpy.data.actions.new(name)
    rig.animation_data_create()
    rig.animation_data.action = action
    reset_pose(rig)
    for frame, transforms in frames:
        for bone_name, values in transforms.items():
            bone = rig.pose.bones.get(bone_name)
            if not bone:
                continue
            if "r" in values:
                bone.rotation_euler = values["r"]
                bone.keyframe_insert("rotation_euler", frame=frame)
            if "l" in values:
                bone.location = values["l"]
                bone.keyframe_insert("location", frame=frame)
            if "s" in values:
                bone.scale = values["s"]
                bone.keyframe_insert("scale", frame=frame)
    for curve in action_fcurves(action):
        for key in curve.keyframe_points:
            key.interpolation = "BEZIER" if name.endswith(("Idle", "Death")) else "LINEAR"
        if loop:
            curve.modifiers.new("CYCLES")
    action.use_cyclic = loop
    action["RUM_Loop"] = loop
    if hit_frame is not None:
        marker = action.pose_markers.new("Hit")
        marker.frame = hit_frame
        action["RUM_Event_Hit_Frame"] = hit_frame
    rig.animation_data.action = None
    reset_pose(rig)
    return action


def crawler(collection, mats):
    specs = [
        ("Root", (0, 0, 0), (0, 0, 0.7), None),
        ("Body", (0, 0, 0.65), (0, 0, 1.35), "Root"),
        ("Head", (0, -0.65, 0.8), (0, -1.45, 0.8), "Body"),
        ("Leg_FL", (0.7, -0.55, 0.7), (2, -1.15, 0.3), "Body"),
        ("Foot_FL", (2, -1.15, 0.3), (2.35, -1.3, 0.12), "Leg_FL"),
        ("Leg_FR", (-0.7, -0.55, 0.7), (-2, -1.15, 0.3), "Body"),
        ("Foot_FR", (-2, -1.15, 0.3), (-2.35, -1.3, 0.12), "Leg_FR"),
        ("Leg_BL", (0.7, 0.55, 0.7), (2, 1.15, 0.3), "Body"),
        ("Foot_BL", (2, 1.15, 0.3), (2.35, 1.3, 0.12), "Leg_BL"),
        ("Leg_BR", (-0.7, 0.55, 0.7), (-2, 1.15, 0.3), "Body"),
        ("Foot_BR", (-2, 1.15, 0.3), (-2.35, 1.3, 0.12), "Leg_BR"),
        ("Crystal", (0, 0.15, 1.1), (0, 0.15, 2), "Body"),
    ]
    rig = make_rig("RUM_CaveCrawler", specs, collection)
    body = [
        primitive(
            "ico",
            "Body",
            (0, 0, 0.9),
            (1.35, 1.15, 0.72),
            (0, 0, 0),
            mats["stone"],
            collection,
            "Body",
            rig,
        ),
        primitive(
            "ico",
            "Head",
            (0, -1, 0.78),
            (1.05, 0.72, 0.58),
            (0, 0, 0),
            mats["stone_light"],
            collection,
            "Head",
            rig,
        ),
    ]
    for side, front, bone in (
        (1, True, "Leg_FL"),
        (-1, True, "Leg_FR"),
        (1, False, "Leg_BL"),
        (-1, False, "Leg_BR"),
    ):
        body.append(
            primitive(
                "cylinder",
                "Leg",
                (side * 1.35, -0.85 if front else 0.72, 0.48),
                (0.22, 0.22, 0.9),
                (0, math.radians(65) * side, math.radians(18 if front else -18) * side),
                mats["stone"],
                collection,
                bone,
                rig,
                6,
            )
        )
        foot_bone = "Foot_" + bone.removeprefix("Leg_")
        body.append(
            primitive(
                "ico",
                "Foot",
                (side * 2.05, -1.15 if front else 1.05, 0.22),
                (0.48, 0.38, 0.22),
                (0, 0, 0),
                mats["stone_light"],
                collection,
                foot_bone,
                rig,
            )
        )
    face = []
    for x in (-0.38, 0.38):
        face.append(
            primitive(
                "ico",
                "Eye",
                (x, -1.64, 0.94),
                (0.23, 0.12, 0.23),
                (0, 0, 0),
                mats["green"],
                collection,
                "Head",
                rig,
            )
        )
        face.append(
            primitive(
                "cone",
                "Fang",
                (x * 0.45, -1.63, 0.48),
                (0.1, 0.1, 0.28),
                (math.radians(90), 0, 0),
                mats["tooth"],
                collection,
                "Head",
                rig,
                5,
            )
        )
    crystals = [
        primitive(
            "cone",
            "Crystal",
            (x, y, 1.65),
            (0.22 * scale, 0.22 * scale, 0.72 * scale),
            (0, 0, -0.14 * x),
            mats["green"],
            collection,
            "Crystal",
            rig,
            6,
        )
        for x, y, scale in ((-0.48, 0.05, 0.55), (0.05, 0.18, 0.72), (0.52, 0.32, 0.48))
    ]
    meshes = [
        join_parts(body, "RUM_CaveCrawler_Body", collection),
        join_parts(face, "RUM_CaveCrawler_Face", collection),
        join_parts(crystals, "RUM_CaveCrawler_Crystals", collection),
        root_proxy("CaveCrawler", collection, rig, (2.4, 2.5, 1.5), mats, "tooth"),
    ]
    walk = []
    for frame, sign in ((1, 1), (7, -1), (13, 1), (19, -1), (25, 1)):
        walk.append(
            (
                frame,
                {
                    "Body": {"l": (0, 0, 0.06 if sign < 0 else 0), "r": (0, 0, 0.04 * sign)},
                    "Leg_FL": {"r": (0, 0, 0.35 * sign)},
                    "Leg_BR": {"r": (0, 0, 0.35 * sign)},
                    "Leg_FR": {"r": (0, 0, -0.35 * sign)},
                    "Leg_BL": {"r": (0, 0, -0.35 * sign)},
                    "Head": {"r": (0.03 * sign, 0, 0)},
                },
            )
        )
    actions = {
        "Idle": make_action(
            rig,
            "RUM_CaveCrawler_Idle",
            [
                (
                    1,
                    {
                        "Body": {"l": (0, 0, 0)},
                        "Head": {"r": (0, 0, 0)},
                        "Crystal": {"r": (0, 0, 0)},
                    },
                ),
                (
                    30,
                    {
                        "Body": {"l": (0, 0, 0.08)},
                        "Head": {"r": (-0.05, 0, 0.04)},
                        "Crystal": {"r": (0.06, 0, 0)},
                    },
                ),
                (
                    60,
                    {
                        "Body": {"l": (0, 0, 0)},
                        "Head": {"r": (0, 0, 0)},
                        "Crystal": {"r": (0, 0, 0)},
                    },
                ),
            ],
            True,
        ),
        "Walk": make_action(rig, "RUM_CaveCrawler_Walk", walk, True),
        "Attack": make_action(
            rig,
            "RUM_CaveCrawler_Attack",
            [
                (1, {"Body": {"l": (0, 0, 0)}, "Head": {"r": (0, 0, 0)}}),
                (
                    7,
                    {
                        "Body": {"l": (0, 0.28, 0.14), "r": (-0.12, 0, 0)},
                        "Head": {"r": (0.28, 0, 0)},
                    },
                ),
                (
                    10,
                    {
                        "Body": {"l": (0, -0.42, 0.05), "r": (0.18, 0, 0)},
                        "Head": {"r": (-0.35, 0, 0)},
                    },
                ),
                (22, {"Body": {"l": (0, 0, 0), "r": (0, 0, 0)}, "Head": {"r": (0, 0, 0)}}),
            ],
            False,
            10,
        ),
        "Death": make_action(
            rig,
            "RUM_CaveCrawler_Death",
            [
                (1, {"Body": {"r": (0, 0, 0), "l": (0, 0, 0)}}),
                (18, {"Body": {"r": (0, math.radians(55), math.radians(18)), "l": (0, 0, -0.35)}}),
                (34, {"Body": {"r": (0, math.radians(82), math.radians(25)), "l": (0, 0, -0.5)}}),
            ],
        ),
    }
    return rig, meshes, actions


def golem(name, scale, glow, guardian, collection, mats):
    z = scale
    specs = [
        ("Root", (0, 0, 0), (0, 0, 0.8 * z), None),
        ("Torso", (0, 0, 0.8 * z), (0, 0, 2.8 * z), "Root"),
        ("Head", (0, -0.05, 2.7 * z), (0, -0.05, 3.8 * z), "Torso"),
        ("Arm_L", (1.05 * z, 0, 2.45 * z), (1.95 * z, 0, 1.75 * z), "Torso"),
        ("Forearm_L", (1.95 * z, 0, 1.75 * z), (2.2 * z, -0.08, 0.75 * z), "Arm_L"),
        ("Arm_R", (-1.05 * z, 0, 2.45 * z), (-1.95 * z, 0, 1.75 * z), "Torso"),
        ("Forearm_R", (-1.95 * z, 0, 1.75 * z), (-2.2 * z, -0.08, 0.75 * z), "Arm_R"),
        ("Leg_L", (0.58 * z, 0, 0.9 * z), (0.58 * z, 0, 0.12 * z), "Root"),
        ("Leg_R", (-0.58 * z, 0, 0.9 * z), (-0.58 * z, 0, 0.12 * z), "Root"),
        ("Crystal_L", (0.85 * z, 0.05, 2.7 * z), (1.15 * z, 0.05, 3.7 * z), "Torso"),
        ("Crystal_R", (-0.85 * z, 0.05, 2.7 * z), (-1.15 * z, 0.05, 3.7 * z), "Torso"),
        ("Core", (0, -0.62 * z, 1.9 * z), (0, -0.8 * z, 2.45 * z), "Torso"),
    ]
    if guardian:
        specs += [
            ("Crown_L", (0.5 * z, 0, 3.55 * z), (0.75 * z, 0, 4.75 * z), "Head"),
            ("Crown_R", (-0.5 * z, 0, 3.55 * z), (-0.75 * z, 0, 4.75 * z), "Head"),
        ]
    rig = make_rig("RUM_" + name, specs, collection)
    main = mats["iron"] if guardian else mats["stone"]
    light = mats["stone"] if guardian else mats["stone_light"]
    body = [
        primitive(
            "cube",
            "Torso",
            (0, 0, 1.95 * z),
            (1.22 * z, 0.68 * z, 1.15 * z),
            (0, 0, 0),
            main,
            collection,
            "Torso",
            rig,
        ),
        primitive(
            "ico",
            "Head",
            (0, -0.02, 3.25 * z),
            (0.72 * z, 0.62 * z, 0.68 * z),
            (0, 0, 0),
            light,
            collection,
            "Head",
            rig,
        ),
    ]
    face, crystals = [], []
    for side in (-1, 1):
        arm, forearm, leg = (
            ("Arm_L", "Forearm_L", "Leg_L") if side == 1 else ("Arm_R", "Forearm_R", "Leg_R")
        )
        body += [
            primitive(
                "cube",
                "UpperArm",
                (side * 1.45 * z, 0, 2.2 * z),
                (0.48 * z, 0.58 * z, 0.72 * z),
                (0, 0, side * 0.08),
                light,
                collection,
                arm,
                rig,
            ),
            primitive(
                "cube",
                "Forearm",
                (side * 2.02 * z, -0.05, 1.25 * z),
                (0.58 * z, 0.65 * z, 0.88 * z),
                (0, 0, side * 0.05),
                main,
                collection,
                forearm,
                rig,
            ),
            primitive(
                "cube",
                "Foot",
                (side * 0.62 * z, -0.12, 0.48 * z),
                (0.52 * z, 0.68 * z, 0.48 * z),
                (0, 0, 0),
                light,
                collection,
                leg,
                rig,
            ),
        ]
        face.append(
            primitive(
                "ico",
                "Eye",
                (side * 0.28 * z, -0.61 * z, 3.38 * z),
                (0.14 * z, 0.08 * z, 0.16 * z),
                (0, 0, 0),
                mats[glow],
                collection,
                "Head",
                rig,
            )
        )
        crystals.append(
            primitive(
                "cone",
                "ShoulderCrystal",
                (side * z, 0, 3.25 * z),
                (0.25 * z, 0.25 * z, (0.75 if guardian else 0.55) * z),
                (0, side * 0.18, side * 0.12),
                mats[glow],
                collection,
                "Crystal_L" if side == 1 else "Crystal_R",
                rig,
                6,
            )
        )
    face.append(
        primitive(
            "cube",
            "Mouth",
            (0, -0.65 * z, 3.03 * z),
            (0.26 * z, 0.07 * z, 0.065 * z),
            (0, 0, 0),
            mats["dark"],
            collection,
            "Head",
            rig,
        )
    )
    crystals.append(
        primitive(
            "ico",
            "Core",
            (0, -0.73 * z, 2 * z),
            (0.32 * z, 0.12 * z, 0.42 * z),
            (0, 0, 0),
            mats[glow],
            collection,
            "Core",
            rig,
        )
    )
    if guardian:
        for side in (-1, 1):
            body.append(
                primitive(
                    "cone",
                    "Crown",
                    (side * 0.52 * z, 0, 4.05 * z),
                    (0.22 * z, 0.22 * z, 0.82 * z),
                    (0, side * 0.18, 0),
                    light,
                    collection,
                    "Crown_L" if side == 1 else "Crown_R",
                    rig,
                    6,
                )
            )
        crystals.append(
            primitive(
                "cone",
                "BackCrystal",
                (0, 0.5 * z, 3.15 * z),
                (0.32 * z, 0.32 * z, 0.95 * z),
                (0, 0, 0),
                mats[glow],
                collection,
                "Torso",
                rig,
                6,
            )
        )
    meshes = [
        join_parts(body, "RUM_" + name + "_Body", collection),
        join_parts(face, "RUM_" + name + "_Face", collection),
        join_parts(crystals, "RUM_" + name + "_Crystals", collection),
        root_proxy(name, collection, rig, (2.3 * z, 1.8 * z, 2 * z), mats),
    ]
    prefix = "RUM_" + name + "_"
    walk = []
    for frame, sign in ((1, 1), (7, -1), (13, 1), (19, -1), (25, 1)):
        walk.append(
            (
                frame,
                {
                    "Torso": {"l": (0, 0, 0.05 * z if sign < 0 else 0), "r": (0, 0, 0.045 * sign)},
                    "Arm_L": {"r": (0.22 * sign, 0, 0)},
                    "Arm_R": {"r": (-0.22 * sign, 0, 0)},
                    "Leg_L": {"r": (-0.28 * sign, 0, 0)},
                    "Leg_R": {"r": (0.28 * sign, 0, 0)},
                },
            )
        )
    if guardian:
        attack, hit = [
            (
                1,
                {
                    "Torso": {"r": (0, 0, 0)},
                    "Arm_L": {"r": (0, 0, 0)},
                    "Forearm_L": {"r": (0, 0, 0)},
                },
            ),
            (
                10,
                {
                    "Torso": {"r": (0, 0, -0.18)},
                    "Arm_L": {"r": (-0.85, 0, -0.35)},
                    "Forearm_L": {"r": (-0.65, 0, 0)},
                },
            ),
            (
                15,
                {
                    "Torso": {"r": (0, 0, 0.12)},
                    "Arm_L": {"r": (0.65, 0, 0.28)},
                    "Forearm_L": {"r": (0.95, 0, 0)},
                },
            ),
            (
                30,
                {
                    "Torso": {"r": (0, 0, 0)},
                    "Arm_L": {"r": (0, 0, 0)},
                    "Forearm_L": {"r": (0, 0, 0)},
                },
            ),
        ], 15
    else:
        attack, hit = [
            (
                1,
                {
                    "Torso": {"r": (0, 0, 0)},
                    "Arm_R": {"r": (0, 0, 0)},
                    "Forearm_R": {"r": (0, 0, 0)},
                },
            ),
            (
                8,
                {
                    "Torso": {"r": (-0.12, 0, 0.15)},
                    "Arm_R": {"r": (-0.9, 0, 0.2)},
                    "Forearm_R": {"r": (-0.8, 0, 0)},
                },
            ),
            (
                13,
                {
                    "Torso": {"r": (0.18, 0, -0.12)},
                    "Arm_R": {"r": (0.8, 0, -0.2)},
                    "Forearm_R": {"r": (1, 0, 0)},
                },
            ),
            (
                26,
                {
                    "Torso": {"r": (0, 0, 0)},
                    "Arm_R": {"r": (0, 0, 0)},
                    "Forearm_R": {"r": (0, 0, 0)},
                },
            ),
        ], 13
    actions = {
        "Idle": make_action(
            rig,
            prefix + "Idle",
            [
                (
                    1,
                    {"Torso": {"l": (0, 0, 0)}, "Head": {"r": (0, 0, 0)}, "Core": {"s": (1, 1, 1)}},
                ),
                (
                    30,
                    {
                        "Torso": {"l": (0, 0, 0.07 * z)},
                        "Head": {"r": (-0.035, 0, 0.03)},
                        "Core": {"s": (1.08, 1.08, 1.08)},
                    },
                ),
                (
                    60,
                    {"Torso": {"l": (0, 0, 0)}, "Head": {"r": (0, 0, 0)}, "Core": {"s": (1, 1, 1)}},
                ),
            ],
            True,
        ),
        "Walk": make_action(rig, prefix + "Walk", walk, True),
        "Attack": make_action(rig, prefix + "Attack", attack, False, hit),
        "Death": make_action(
            rig,
            prefix + "Death",
            [
                (1, {"Torso": {"r": (0, 0, 0), "l": (0, 0, 0)}}),
                (
                    20,
                    {"Torso": {"r": (math.radians(62), 0, math.radians(8)), "l": (0, 0, -0.2 * z)}},
                ),
                (
                    40,
                    {
                        "Torso": {
                            "r": (math.radians(86), 0, math.radians(10)),
                            "l": (0, -0.25 * z, -0.55 * z),
                        }
                    },
                ),
            ],
        ),
    }
    return rig, meshes, actions


def select_export_group(rig, meshes):
    bpy.ops.object.select_all(action="DESELECT")
    rig.hide_set(False)
    rig.select_set(True)
    for mesh in meshes:
        mesh.hide_set(False)
        mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig


def build():
    if not SOURCE:
        raise RuntimeError("Save RUM_ExpansionAssets.blend before building monsters")
    os.makedirs(ANIM_DIR, exist_ok=True)
    old = bpy.data.collections.get("RUM_Monsters_V2")
    if old:
        remove_collection_tree(old)
    for action in list(bpy.data.actions):
        if any(action.name.startswith("RUM_" + monster + "_") for monster in MONSTERS):
            bpy.data.actions.remove(action)

    root_collection = bpy.data.collections.new("RUM_Monsters_V2")
    bpy.context.scene.collection.children.link(root_collection)
    legacy = bpy.data.collections.get("RUM_Monsters_Legacy")
    if not legacy:
        legacy = bpy.data.collections.new("RUM_Monsters_Legacy")
        bpy.context.scene.collection.children.link(legacy)
    for object_name in ("RUM_CaveCrawler", "RUM_StoneBrute", "RUM_CaveGuardian"):
        original = bpy.data.objects.get(object_name)
        if original and original.name not in legacy.objects:
            legacy.objects.link(original)
            original["RUM_Legacy"] = True

    mats = {
        "stone": material("RUMV2_Stone", (0.24, 0.27, 0.32), roughness=0.88),
        "stone_light": material("RUMV2_StoneLight", (0.42, 0.45, 0.52), roughness=0.82),
        "iron": material("RUMV2_Iron", (0.12, 0.16, 0.20), metallic=0.55, roughness=0.38),
        "dark": material("RUMV2_FaceDark", (0.025, 0.035, 0.055)),
        "green": material("RUMV2_GlowGreen", (0.10, 0.95, 0.42), roughness=0.25, emission=3),
        "blue": material("RUMV2_GlowBlue", (0.08, 0.55, 1), roughness=0.22, emission=3.2),
        "purple": material("RUMV2_GlowPurple", (0.68, 0.16, 1), roughness=0.22, emission=3.5),
        "tooth": material("RUMV2_Tooth", (0.9, 0.92, 0.84)),
        "root": material("RUMV2_RootProxy", (0.08, 0.08, 0.08), roughness=1),
    }
    created = {}
    for name in MONSTERS:
        collection = bpy.data.collections.new("RUM_" + name + "_V2")
        root_collection.children.link(collection)
        if name == "CaveCrawler":
            created[name] = crawler(collection, mats)
        elif name == "StoneBrute":
            created[name] = golem(name, 0.92, "blue", False, collection, mats)
        else:
            created[name] = golem(name, 1.08, "purple", True, collection, mats)

    exports = {}
    for name, (rig, meshes, actions) in created.items():
        select_export_group(rig, meshes)
        root = next(mesh for mesh in meshes if mesh.get("RobloxTransparency") == 1.0)
        source_root_name = root.name
        root.name = "HumanoidRootPart"
        rig.animation_data.action = None
        reset_pose(rig)
        model_path = os.path.join(OUT_DIR, "RUM_" + name + ".fbx")
        bpy.ops.export_scene.fbx(
            filepath=model_path,
            use_selection=True,
            object_types={"ARMATURE", "MESH"},
            axis_forward="-Z",
            axis_up="Y",
            apply_unit_scale=True,
            add_leaf_bones=False,
            bake_anim=False,
            path_mode="AUTO",
        )
        exports[name] = {"model": model_path, "animations": {}}
        for clip, action in actions.items():
            rig.animation_data.action = action
            animation_path = os.path.join(ANIM_DIR, "RUM_" + name + "_" + clip + ".fbx")
            bpy.ops.export_scene.fbx(
                filepath=animation_path,
                use_selection=True,
                object_types={"ARMATURE", "MESH"},
                axis_forward="-Z",
                axis_up="Y",
                apply_unit_scale=True,
                add_leaf_bones=False,
                bake_anim=True,
                bake_anim_use_all_actions=False,
                bake_anim_use_nla_strips=False,
                bake_anim_simplify_factor=0,
                path_mode="AUTO",
            )
            exports[name]["animations"][clip] = animation_path
        rig.animation_data.action = actions["Idle"]
        root.name = source_root_name

    for name, x_offset in (("CaveCrawler", -6.5), ("StoneBrute", 0), ("CaveGuardian", 7)):
        rig, meshes, _ = created[name]
        rig.location.x = x_offset
        for mesh in meshes:
            mesh.location.x = x_offset

    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 60
    bpy.context.scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=SOURCE, check_existing=False)
    summary = {}
    for name, (rig, meshes, actions) in created.items():
        summary[name] = {
            "vertices": sum(len(mesh.data.vertices) for mesh in meshes),
            "triangles": sum(
                sum(max(1, len(poly.vertices) - 2) for poly in mesh.data.polygons)
                for mesh in meshes
            ),
            "bones": len(rig.data.bones),
            "meshes": [mesh.name for mesh in meshes],
            "actions": [action.name for action in actions.values()],
        }
    return {"saved": SOURCE, "exports": exports, "summary": summary}


RESULT = build()
