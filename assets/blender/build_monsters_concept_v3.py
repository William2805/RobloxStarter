"""Build concept-faithful comparison monsters in RUM_ExpansionAssets.blend.

This script is intentionally self-contained and only replaces the
RUM_Monsters_ConceptV3 collection. Existing legacy and V2 monsters are preserved.
"""

import math
import os

import bpy
from mathutils import Vector

ROOT_NAME = "RUM_Monsters_ConceptV3"
OUTPUT_DIR = os.path.join(os.path.dirname(bpy.data.filepath), "concept_v3_previews")


def remove_collection(name):
    collection = bpy.data.collections.get(name)
    if not collection:
        return
    for obj in list(collection.all_objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    descendants = []

    def collect_children(parent):
        for child in parent.children:
            collect_children(child)
            descendants.append(child)

    collect_children(collection)
    for child in descendants:
        bpy.data.collections.remove(child)
    bpy.data.collections.remove(collection)


def collection(name, parent):
    result = bpy.data.collections.new(name)
    parent.children.link(result)
    return result


def material(name, base, roughness=0.75, metallic=0.0, emission=None, strength=0.0, stone=False):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Base Color"].default_value = (*base, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if emission:
        shader.inputs["Emission Color"].default_value = (*emission, 1)
        shader.inputs["Emission Strength"].default_value = strength
    links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    if stone:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 4.5
        noise.inputs["Detail"].default_value = 3.0
        noise.inputs["Roughness"].default_value = 0.72
        ramp = nodes.new("ShaderNodeValToRGB")
        dark = tuple(max(0.0, channel * 0.72) for channel in base)
        light = tuple(min(1.0, channel * 1.22 + 0.025) for channel in base)
        ramp.color_ramp.elements[0].color = (*dark, 1)
        ramp.color_ramp.elements[1].color = (*light, 1)
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.18
        bump.inputs["Distance"].default_value = 0.12
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return mat


STONE_DARK = material("RUM_V3_StoneDark", (0.12, 0.13, 0.16), stone=True)
STONE_MID = material("RUM_V3_StoneMid", (0.28, 0.30, 0.34), stone=True)
STONE_LIGHT = material("RUM_V3_StoneLight", (0.46, 0.48, 0.51), stone=True)
STONE_PALE = material("RUM_V3_StonePale", (0.61, 0.62, 0.63), stone=True)
CREVICE = material("RUM_V3_Crevice", (0.025, 0.03, 0.04), roughness=0.95)
MOSS = material("RUM_V3_Moss", (0.18, 0.34, 0.07), roughness=1.0, stone=True)
GOLD = material("RUM_V3_OldGold", (0.52, 0.27, 0.07), roughness=0.4, metallic=0.65)
GREEN = material(
    "RUM_V3_GreenGem",
    (0.005, 0.42, 0.055),
    roughness=0.18,
    metallic=0.05,
    emission=(0.005, 0.82, 0.075),
    strength=0.9,
)
BLUE = material(
    "RUM_V3_BlueGem",
    (0.005, 0.22, 0.72),
    roughness=0.15,
    metallic=0.05,
    emission=(0.005, 0.42, 1.0),
    strength=1.05,
)
PURPLE = material(
    "RUM_V3_PurpleGem",
    (0.28, 0.008, 0.56),
    roughness=0.16,
    metallic=0.08,
    emission=(0.56, 0.012, 1.0),
    strength=1.0,
)
PINK = material(
    "RUM_V3_PinkGem",
    (0.64, 0.008, 0.25),
    roughness=0.15,
    metallic=0.06,
    emission=(1.0, 0.015, 0.34),
    strength=1.0,
)
ORANGE = material(
    "RUM_V3_OrangeGem",
    (0.82, 0.08, 0.004),
    roughness=0.14,
    metallic=0.04,
    emission=(1.0, 0.16, 0.005),
    strength=1.1,
)
RED = material(
    "RUM_V3_RedObelisk",
    (0.52, 0.004, 0.035),
    roughness=0.24,
    metallic=0.04,
    emission=(0.9, 0.008, 0.045),
    strength=0.55,
)


def link_only(obj, target):
    for owner in list(obj.users_collection):
        owner.objects.unlink(obj)
    target.objects.link(obj)


def add_bevel(obj, width=0.08):
    modifier = obj.modifiers.new("ConceptBevel", "BEVEL")
    modifier.width = width
    modifier.segments = 1


def cube(name, loc, scale, mat, target, rot=(0, 0, 0), bevel=0.08):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    add_bevel(obj, bevel)
    obj.data.materials.append(mat)
    link_only(obj, target)
    return obj


def rock(name, loc, scale, mat, target, rot=(0, 0, 0), subdivisions=1):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdivisions, radius=1, location=loc, rotation=rot
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    link_only(obj, target)
    return obj


def crystal(name, loc, radius, height, mat, target, rot=(0, 0, 0), vertices=5):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices,
        radius1=radius,
        radius2=0.04 * radius,
        depth=height,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    link_only(obj, target)
    return obj


def gem(name, loc, scale, mat, target, rot=(0, 0, 0)):
    return rock(name, loc, scale, mat, target, rot, subdivisions=2)


def curve_line(name, points, mat, target, bevel=0.028):
    data = bpy.data.curves.new(name + "Curve", "CURVE")
    data.dimensions = "3D"
    data.bevel_depth = bevel
    data.bevel_resolution = 0
    spline = data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, coordinate in zip(spline.points, points):
        point.co = (*coordinate, 1)
    obj = bpy.data.objects.new(name, data)
    data.materials.append(mat)
    target.objects.link(obj)
    return obj


def moss_patch(name, loc, scale, target, rot=(0, 0, 0)):
    obj = rock(name, loc, scale, MOSS, target, rot)
    return obj


def rune_spiral(prefix, center, width, height, z, target, mirror=1):
    cx, cy = center
    points = []
    for index in range(22):
        t = index / 21 * math.tau * 1.55
        radius = (1 - index / 24) * 0.42
        x = cx + mirror * math.cos(t) * radius * width
        y = cy + math.sin(t) * radius * height
        points.append((x, z, y))
    return curve_line(prefix + "Rune", points, STONE_PALE, target, bevel=0.035)


def crawler(parent):
    target = collection("RUM_CaveCrawler_ConceptV3", parent)
    # Low layered fortress-shell and broad face.
    rock("Crawler_Base", (0, 0, 0.72), (2.45, 1.75, 0.72), STONE_MID, target)
    cube(
        "Crawler_ShellLower",
        (0, 0.15, 1.25),
        (1.95, 1.35, 0.36),
        STONE_LIGHT,
        target,
        rot=(0.04, 0, 0),
        bevel=0.18,
    )
    cube(
        "Crawler_ShellUpperL",
        (-0.92, 0.38, 1.88),
        (0.95, 0.85, 0.55),
        STONE_LIGHT,
        target,
        rot=(0.03, -0.15, -0.06),
        bevel=0.16,
    )
    cube(
        "Crawler_ShellUpperR",
        (0.92, 0.38, 1.86),
        (0.95, 0.85, 0.55),
        STONE_LIGHT,
        target,
        rot=(0.02, 0.16, 0.05),
        bevel=0.16,
    )
    rock("Crawler_Head", (0, -1.55, 0.82), (1.55, 0.78, 0.68), STONE_LIGHT, target)
    cube("Crawler_Brow", (0, -2.17, 1.02), (1.18, 0.18, 0.23), STONE_LIGHT, target, bevel=0.1)
    for side in (-1, 1):
        gem(
            "Crawler_EyeSocket" + str(side),
            (side * 0.55, -2.36, 0.88),
            (0.43, 0.12, 0.43),
            CREVICE,
            target,
        )
        gem("Crawler_Eye" + str(side), (side * 0.55, -2.49, 0.88), (0.32, 0.1, 0.32), GREEN, target)
        rock(
            "Crawler_Jaw" + str(side),
            (side * 0.78, -2.0, 0.43),
            (0.65, 0.45, 0.36),
            STONE_MID,
            target,
            rot=(0, 0, side * 0.16),
        )
    cube("Crawler_MouthVoid", (0, -2.26, 0.43), (0.34, 0.11, 0.12), CREVICE, target, bevel=0.06)
    # Four large articulated stone legs per side silhouette.
    leg_data = [(-1.5, -1.22, 0.55), (-2.15, -0.28, 0.42), (-2.05, 0.8, 0.38), (-1.35, 1.35, 0.44)]
    for side in (-1, 1):
        for index, (x, y, z) in enumerate(leg_data):
            sx = side * abs(x)
            cube(
                f"Crawler_Leg_{side}_{index}",
                (sx, y, z),
                (0.78, 0.44, 0.34),
                STONE_MID if index % 2 else STONE_LIGHT,
                target,
                rot=(0.05, side * (0.22 + index * 0.05), side * 0.22),
                bevel=0.14,
            )
            rock(
                f"Crawler_Foot_{side}_{index}",
                (sx + side * 0.62, y - 0.12, 0.25),
                (0.65, 0.5, 0.28),
                STONE_LIGHT,
                target,
            )
    crystal("Crawler_RedObelisk", (0, 0.2, 3.25), 0.42, 2.55, RED, target, vertices=6)
    crystal_specs = [
        (-1.6, -0.65, 1.4, 0.28, 1.1),
        (1.55, -0.55, 1.32, 0.25, 0.9),
        (-1.75, 0.75, 1.25, 0.24, 0.82),
        (1.82, 0.82, 1.2, 0.22, 0.75),
        (-0.95, -1.1, 1.08, 0.18, 0.58),
        (0.95, -1.12, 1.05, 0.18, 0.55),
    ]
    for index, (x, y, z, radius, height) in enumerate(crystal_specs):
        crystal(
            f"Crawler_GreenCrystal_{index}",
            (x, y, z),
            radius,
            height,
            GREEN,
            target,
            rot=(0.08 * (-1) ** index, 0.1 * x, 0),
        )
    moss_patch("Crawler_MossL", (-1.15, -0.1, 1.62), (0.72, 0.34, 0.06), target)
    moss_patch("Crawler_MossR", (1.18, 0.15, 1.55), (0.58, 0.28, 0.05), target)
    curve_line(
        "Crawler_Crack",
        [(-0.55, -2.37, 1.22), (-0.28, -2.39, 1.06), (-0.42, -2.4, 0.92)],
        CREVICE,
        target,
        0.022,
    )
    target["ConceptReference"] = "green gem stone crawler with red dorsal obelisk"
    return target


def brute(parent):
    target = collection("RUM_StoneBrute_ConceptV3", parent)
    # Feet and short legs.
    for side in (-1, 1):
        rock(
            "Brute_Foot" + str(side),
            (side * 0.92, -0.08, 0.5),
            (0.9, 0.85, 0.52),
            STONE_LIGHT,
            target,
        )
        cube(
            "Brute_Shin" + str(side),
            (side * 0.92, 0.08, 1.22),
            (0.68, 0.72, 0.72),
            STONE_MID,
            target,
            rot=(0, side * 0.06, 0),
            bevel=0.16,
        )
    cube("Brute_Waist", (0, 0.05, 1.85), (1.75, 0.9, 0.45), STONE_MID, target, bevel=0.18)
    cube("Brute_Torso", (0, 0.05, 3.45), (1.95, 1.02, 1.55), STONE_LIGHT, target, bevel=0.24)
    cube(
        "Brute_ChestPlate",
        (0, -1.02, 3.55),
        (1.56, 0.22, 1.08),
        STONE_PALE,
        target,
        rot=(-0.06, 0, 0),
        bevel=0.15,
    )
    rock(
        "Brute_ChestFacetL",
        (-0.86, -1.28, 4.16),
        (0.82, 0.18, 0.55),
        STONE_LIGHT,
        target,
        rot=(0.05, 0, -0.14),
    )
    rock(
        "Brute_ChestFacetR",
        (0.86, -1.28, 4.16),
        (0.82, 0.18, 0.55),
        STONE_LIGHT,
        target,
        rot=(0.05, 0, 0.14),
    )
    rock("Brute_Head", (0, -0.04, 5.18), (1.16, 0.85, 0.78), STONE_LIGHT, target)
    cube(
        "Brute_Helmet",
        (0, 0.04, 5.72),
        (1.15, 0.8, 0.36),
        STONE_PALE,
        target,
        rot=(0.08, 0, 0),
        bevel=0.16,
    )
    cube("Brute_FaceVoid", (0, -0.83, 5.08), (0.92, 0.1, 0.34), CREVICE, target, bevel=0.08)
    for side in (-1, 1):
        rock(
            "Brute_ShoulderCap" + str(side),
            (side * 1.82, -0.03, 4.62),
            (0.85, 0.94, 0.72),
            STONE_LIGHT,
            target,
        )
        gem("Brute_Eye" + str(side), (side * 0.42, -0.96, 5.13), (0.2, 0.1, 0.2), BLUE, target)
        cube(
            "Brute_UpperArm" + str(side),
            (side * 2.28, 0, 3.75),
            (0.78, 0.85, 1.18),
            STONE_MID,
            target,
            rot=(0, side * 0.04, side * 0.05),
            bevel=0.18,
        )
        cube(
            "Brute_Forearm" + str(side),
            (side * 2.62, -0.08, 2.25),
            (0.88, 0.92, 1.2),
            STONE_LIGHT,
            target,
            rot=(0, side * 0.05, side * 0.02),
            bevel=0.2,
        )
        cube(
            "Brute_Fist" + str(side),
            (side * 2.62, -0.16, 1.25),
            (0.94, 0.98, 0.52),
            STONE_MID,
            target,
            bevel=0.18,
        )
        crystal(
            "Brute_ShoulderCrystal" + str(side),
            (side * 1.7, 0.05, 5.05),
            0.38,
            1.65,
            BLUE,
            target,
            rot=(0, side * 0.11, 0),
        )
        rune_spiral("Brute_" + str(side), (side * 2.62, 2.25), 1.0, 1.0, -1.02, target, mirror=side)
    gem(
        "Brute_ChestGem",
        (0, -1.36, 3.54),
        (0.62, 0.2, 0.82),
        BLUE,
        target,
        rot=(0, 0, math.radians(45)),
    )
    gem(
        "Brute_ForeheadGem",
        (0, -0.9, 5.63),
        (0.24, 0.1, 0.3),
        BLUE,
        target,
        rot=(0, 0, math.radians(45)),
    )
    for x in (-0.78, 0, 0.78):
        rock("Brute_WaistRune" + str(x), (x, -0.88, 1.72), (0.48, 0.2, 0.38), STONE_PALE, target)
    moss_patch("Brute_MossL", (-1.38, -0.84, 4.55), (0.72, 0.32, 0.07), target, rot=(0.08, 0, 0))
    moss_patch("Brute_MossR", (1.12, -1.17, 2.7), (0.55, 0.28, 0.06), target)
    curve_line(
        "Brute_ChestCrack",
        [(-0.8, -1.27, 4.15), (-0.45, -1.3, 3.83), (-0.58, -1.31, 3.58)],
        CREVICE,
        target,
        0.025,
    )
    target["ConceptReference"] = "friendly pale stone golem with blue crystals and spiral runes"
    return target


def guardian(parent):
    target = collection("RUM_CaveGuardian_ConceptV3", parent)
    for side in (-1, 1):
        rock(
            "Guardian_Foot" + str(side),
            (side * 1.0, -0.08, 0.5),
            (1.0, 0.9, 0.52),
            STONE_MID,
            target,
        )
        cube(
            "Guardian_Shin" + str(side),
            (side * 1.0, 0.04, 1.4),
            (0.75, 0.76, 0.9),
            STONE_DARK,
            target,
            rot=(0, side * 0.05, 0),
            bevel=0.17,
        )
    cube("Guardian_Waist", (0, 0.05, 2.1), (1.85, 0.98, 0.48), STONE_DARK, target, bevel=0.18)
    cube("Guardian_Torso", (0, 0.05, 3.9), (2.15, 1.15, 1.7), STONE_DARK, target, bevel=0.26)
    rock("Guardian_ChestArmor", (0, -1.05, 4.05), (1.72, 0.32, 1.28), STONE_MID, target)
    rock(
        "Guardian_ChestPlateL",
        (-0.9, -1.28, 4.62),
        (0.92, 0.22, 0.62),
        STONE_DARK,
        target,
        rot=(0.08, -0.08, -0.18),
    )
    rock(
        "Guardian_ChestPlateR",
        (0.9, -1.28, 4.62),
        (0.92, 0.22, 0.62),
        STONE_DARK,
        target,
        rot=(0.08, 0.08, 0.18),
    )
    rock(
        "Guardian_ChestPlateLowerL",
        (-0.82, -1.3, 3.55),
        (0.82, 0.2, 0.55),
        STONE_DARK,
        target,
        rot=(-0.05, 0, -0.12),
    )
    rock(
        "Guardian_ChestPlateLowerR",
        (0.82, -1.3, 3.55),
        (0.82, 0.2, 0.55),
        STONE_DARK,
        target,
        rot=(-0.05, 0, 0.12),
    )
    rock("Guardian_Head", (0, -0.03, 5.95), (1.18, 0.88, 0.82), STONE_MID, target)
    cube("Guardian_FaceVoid", (0, -0.84, 5.82), (0.92, 0.12, 0.34), CREVICE, target, bevel=0.08)
    for side in (-1, 1):
        rock(
            "Guardian_Brow" + str(side),
            (side * 0.45, -1.0, 6.18),
            (0.62, 0.13, 0.26),
            STONE_DARK,
            target,
            rot=(0.05, 0, side * -0.22),
        )
        gem(
            "Guardian_Eye" + str(side), (side * 0.43, -0.98, 5.9), (0.22, 0.1, 0.22), PURPLE, target
        )
        cube(
            "Guardian_UpperArm" + str(side),
            (side * 2.55, 0.02, 4.05),
            (0.86, 0.95, 1.32),
            STONE_MID,
            target,
            rot=(0, side * 0.04, side * 0.06),
            bevel=0.2,
        )
        cube(
            "Guardian_Forearm" + str(side),
            (side * 2.9, -0.06, 2.35),
            (1.0, 1.02, 1.4),
            STONE_MID,
            target,
            rot=(0, side * 0.05, side * 0.03),
            bevel=0.22,
        )
        rock(
            "Guardian_Fist" + str(side),
            (side * 2.9, -0.18, 1.15),
            (1.02, 1.0, 0.68),
            STONE_DARK,
            target,
        )
        moss_patch(
            "Guardian_MossArm" + str(side), (side * 2.55, -0.92, 4.72), (0.5, 0.25, 0.06), target
        )
    # Layered gold socket and large purple chest gem.
    gem(
        "Guardian_GoldSocket",
        (0, -1.48, 4.0),
        (0.95, 0.18, 1.12),
        GOLD,
        target,
        rot=(0, 0, math.radians(45)),
    )
    gem(
        "Guardian_ChestGem",
        (0, -1.66, 4.0),
        (0.68, 0.2, 0.86),
        PURPLE,
        target,
        rot=(0, 0, math.radians(45)),
    )
    # Crown and back silhouette: alternating purple, pink, and orange spires.
    spikes = [
        (-1.5, 0.1, 6.15, 0.36, 1.8, PINK, -0.2),
        (-0.85, 0.2, 6.65, 0.38, 2.45, ORANGE, -0.12),
        (0, 0.25, 6.9, 0.4, 2.8, PINK, 0),
        (0.9, 0.2, 6.55, 0.38, 2.25, ORANGE, 0.12),
        (1.55, 0.1, 6.1, 0.34, 1.75, PURPLE, 0.2),
        (-2.25, 0.25, 5.3, 0.36, 1.55, PURPLE, -0.3),
        (2.25, 0.25, 5.28, 0.36, 1.55, PINK, 0.3),
        (-2.7, 0.15, 3.85, 0.32, 1.3, PINK, -0.35),
        (2.7, 0.15, 3.82, 0.32, 1.3, PURPLE, 0.35),
    ]
    for index, (x, y, z, radius, height, mat, tilt) in enumerate(spikes):
        crystal(f"Guardian_Spike_{index}", (x, y, z), radius, height, mat, target, rot=(0, tilt, 0))
    cube(
        "Guardian_HelmetPlate",
        (0, -0.05, 6.45),
        (1.0, 0.78, 0.38),
        STONE_DARK,
        target,
        rot=(0.08, 0, 0),
        bevel=0.15,
    )
    curve_line(
        "Guardian_CrackL",
        [(-1.2, -1.34, 4.65), (-0.82, -1.4, 4.25), (-1.0, -1.42, 3.95)],
        CREVICE,
        target,
        0.028,
    )
    moss_patch("Guardian_MossWaist", (1.25, -0.88, 2.4), (0.58, 0.3, 0.06), target)
    target["ConceptReference"] = "dark massive guardian with purple-orange crystal crown"
    return target


def setup_preview(root, model_collections):
    preview = collection("RUM_ConceptV3_Preview", root)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    floor = bpy.context.object
    floor.name = "RUM_ConceptV3_Floor"
    floor.data.materials.append(material("RUM_V3_Floor", (0.075, 0.08, 0.09), roughness=0.92))
    link_only(floor, preview)

    bpy.ops.object.camera_add(location=(0, -14, 5.1))
    camera = bpy.context.object
    camera.name = "RUM_ConceptV3_Camera"
    camera.data.lens = 58
    link_only(camera, preview)

    def point_object(obj, target):
        direction = Vector(target) - obj.location
        obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.light_add(type="AREA", location=(-5, -7, 9))
    key = bpy.context.object
    key.name = "RUM_ConceptV3_Key"
    key.data.energy = 760
    key.data.shape = "DISK"
    key.data.size = 5
    link_only(key, preview)
    point_object(key, (0, 0, 3.0))

    bpy.ops.object.light_add(type="AREA", location=(5, -2, 6))
    fill = bpy.context.object
    fill.name = "RUM_ConceptV3_Fill"
    fill.data.energy = 430
    fill.data.color = (0.58, 0.68, 1.0)
    fill.data.size = 4
    link_only(fill, preview)
    point_object(fill, (0, 0, 3.0))

    bpy.ops.object.light_add(type="AREA", location=(0, 4, 8))
    rim = bpy.context.object
    rim.name = "RUM_ConceptV3_Rim"
    rim.data.energy = 520
    rim.data.color = (1.0, 0.38, 0.24)
    rim.data.size = 3
    link_only(rim, preview)
    point_object(rim, (0, 0, 3.4))

    bpy.ops.object.light_add(type="SUN", location=(0, -4, 8))
    sun = bpy.context.object
    sun.name = "RUM_ConceptV3_Sun"
    sun.data.energy = 0.42
    sun.rotation_euler = (math.radians(28), math.radians(-18), math.radians(-24))
    link_only(sun, preview)

    scene = bpy.context.scene
    scene.camera = camera
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (0.028, 0.032, 0.04, 1)
    background.inputs["Strength"].default_value = 0.58
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 0.0
    scene.render.image_settings.color_mode = "RGBA"
    os.makedirs(OUTPUT_DIR, exist_ok=True)

    settings = {
        "CaveCrawler": ((6.2, -12.5, 4.4), (0, 0, 1.45)),
        "StoneBrute": ((4.2, -14.5, 5.15), (0, 0, 3.0)),
        "CaveGuardian": ((6.0, -16.0, 5.9), (0, 0, 3.75)),
    }
    outputs = {}
    # Render only this comparison line. Old Blender collections remain untouched,
    # but must not leak into the preview background.
    external_states = {}
    for top_level in bpy.context.scene.collection.children:
        if top_level != root:
            external_states[top_level] = top_level.hide_render
            top_level.hide_render = True
    for name, target_collection in model_collections.items():
        for other in model_collections.values():
            other.hide_render = other is not target_collection
        camera.location = settings[name][0]
        target = Vector(settings[name][1])
        point_object(camera, target)
        view_direction = (camera.location - target).normalized()
        key.location = target + view_direction * 7.5 + Vector((-3.2, 0, 3.2))
        fill.location = target + view_direction * 6.0 + Vector((4.5, 0, 1.2))
        rim.location = target + Vector((0, 4.8, 5.0))
        point_object(key, target)
        point_object(fill, target)
        point_object(rim, target)
        filepath = os.path.join(OUTPUT_DIR, f"RUM_{name}_ConceptV3.png")
        scene.render.filepath = filepath
        bpy.ops.render.render(write_still=True)
        outputs[name] = filepath
    for target_collection in model_collections.values():
        target_collection.hide_render = False
    for top_level, previous_state in external_states.items():
        top_level.hide_render = previous_state
    return outputs


remove_collection(ROOT_NAME)
root = collection(ROOT_NAME, bpy.context.scene.collection)
root["ReferenceSet"] = "User-provided green crawler, blue brute, purple guardian concepts"
models = {
    "CaveCrawler": crawler(root),
    "StoneBrute": brute(root),
    "CaveGuardian": guardian(root),
}
outputs = setup_preview(root, models)
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)

stats = {}
for name, target in models.items():
    meshes = [obj for obj in target.all_objects if obj.type == "MESH"]
    for obj in meshes:
        obj.data.calc_loop_triangles()
    triangles = sum(len(obj.data.loop_triangles) for obj in meshes)
    stats[name] = {"objects": len(meshes), "triangles": triangles}

result = {
    "collection": root.name,
    "previews": outputs,
    "stats": stats,
    "blend": bpy.data.filepath,
}
