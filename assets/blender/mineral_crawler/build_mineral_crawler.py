"""Mineral Crawler: editable, original geometry based on the supplied concept.

Run in Blender's Python environment. Creates a NEW scene; existing scenes survive.
Front is -Y, up is Z. No external assets or dependencies.
"""

import bpy
import bmesh
import math
import os
import random
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
RNG = random.Random(64129)
PREFIX = "MC_"

if bpy.data.collections.get("MC_CREATURE"):
    raise RuntimeError(
        "Mineral Crawler already exists. Rebuild in a new Blender file to preserve edits."
    )


def collection(name, parent):
    col = bpy.data.collections.new(PREFIX + name)
    parent.children.link(col)
    return col


scene = bpy.data.scenes.new("Mineral Crawler | Concept")
bpy.context.window.scene = scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1
root_col = collection("CREATURE", scene.collection)
stone_col = collection("01 Stone Armor", root_col)
leg_col = collection("02 Six Stone Limbs", root_col)
gem_col = collection("03 Mineral Crystals", root_col)
detail_col = collection("04 Subtle Weathering", root_col)
stage_col = collection("STUDIO - excluded from export", scene.collection)
root = bpy.data.objects.new("MineralCrawler_ROOT", None)
root_col.objects.link(root)
root.empty_display_type = "PLAIN_AXES"
root.empty_display_size = 0.6
root["design"] = "Low, friendly six-legged stone guardian. Supplied reference, original mesh."
root["front_axis"] = "-Y"
root["asset_status"] = "Static editable model; independent rock pieces; no animation rig."


def mat_simple(name, color, roughness=0.8, emission=0):
    mat = bpy.data.materials.new(PREFIX + name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    p = mat.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Roughness"].default_value = roughness
    p.inputs["Metallic"].default_value = 0
    if emission:
        p.inputs["Emission Color"].default_value = (*color, 1)
        p.inputs["Emission Strength"].default_value = emission
    return mat


def stone_material(name, base, edge=False):
    mat = mat_simple(name, base)
    nt = mat.node_tree
    n, l = nt.nodes, nt.links
    shader = n.get("Principled BSDF")
    geo = n.new("ShaderNodeNewGeometry")
    broad = n.new("ShaderNodeTexNoise")
    broad.inputs["Scale"].default_value = 3.4
    broad.inputs["Detail"].default_value = 2.0
    broad.inputs["Roughness"].default_value = 0.65
    l.new(geo.outputs["Position"], broad.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.28
    ramp.color_ramp.elements[0].color = (*(c * 0.82 for c in base), 1)
    ramp.color_ramp.elements[1].position = 0.74
    ramp.color_ramp.elements[1].color = (*(min(c * 1.14, 1) for c in base), 1)
    ramp.color_ramp.interpolation = "EASE"
    l.new(broad.outputs["Fac"], ramp.inputs[0])
    # Restrained, broken mineral veins; never a uniform wireframe pattern.
    vor = n.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 4.5
    l.new(geo.outputs["Position"], vor.inputs["Vector"])
    line = n.new("ShaderNodeMath")
    line.operation = "LESS_THAN"
    line.inputs[1].default_value = 0.012
    l.new(vor.outputs["Distance"], line.inputs[0])
    gate = n.new("ShaderNodeMath")
    gate.operation = "GREATER_THAN"
    gate.inputs[1].default_value = 0.58
    l.new(broad.outputs["Fac"], gate.inputs[0])
    mul = n.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    l.new(line.outputs[0], mul.inputs[0])
    l.new(gate.outputs[0], mul.inputs[1])
    mix = n.new("ShaderNodeMixRGB")
    mix.blend_type = "MIX"
    l.new(mul.outputs[0], mix.inputs[0])
    l.new(ramp.outputs[0], mix.inputs[1])
    mix.inputs[2].default_value = (*(c * 0.76 for c in base), 1)
    # Very sparse olive inclusions, much duller than the emerald crystals.
    moss = n.new("ShaderNodeMath")
    moss.operation = "LESS_THAN"
    moss.inputs[1].default_value = 0.28 if edge else 0.205
    l.new(broad.outputs["Fac"], moss.inputs[0])
    moss_mix = n.new("ShaderNodeMixRGB")
    l.new(moss.outputs[0], moss_mix.inputs[0])
    l.new(mix.outputs[0], moss_mix.inputs[1])
    moss_mix.inputs[2].default_value = (0.23, 0.265, 0.12, 1) if edge else (0.17, 0.20, 0.13, 1)
    l.new(moss_mix.outputs[0], shader.inputs["Base Color"])
    fine = n.new("ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 78
    fine.inputs["Detail"].default_value = 2
    l.new(geo.outputs["Position"], fine.inputs["Vector"])
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.13
    bump.inputs["Distance"].default_value = 0.022
    l.new(fine.outputs["Fac"], bump.inputs["Height"])
    l.new(bump.outputs[0], shader.inputs["Normal"])
    return mat


stone = stone_material("Stone | cool granite", (0.315, 0.343, 0.38))
stone_light = stone_material("Stone | light plane", (0.375, 0.395, 0.42))
stone_dark = stone_material("Stone | blue shadow", (0.20, 0.235, 0.275))
edge = stone_material("Stone | worn pale edges", (0.49, 0.51, 0.50), True)
stone_mats = [stone, stone_light, stone_dark, edge]
socket = mat_simple("Ruby socket | deep mineral", (0.065, 0.075, 0.075))
moss_mat = mat_simple("Moss | muted olive", (0.205, 0.245, 0.105))
chip_mat = mat_simple("Wear | limestone flecks", (0.50, 0.52, 0.49))

green_colors = [
    (0.025, 0.40, 0.10),
    (0.045, 0.66, 0.12),
    (0.14, 0.9, 0.18),
    (0.40, 1, 0.23),
    (0.65, 1, 0.36),
    (0.025, 0.29, 0.11),
    (0.11, 0.57, 0.17),
]
greens = [mat_simple("Emerald facet %02d" % i, c, 0.29, 0.19) for i, c in enumerate(green_colors)]
red_colors = [
    (0.48, 0.022, 0.10),
    (0.65, 0.035, 0.145),
    (0.83, 0.06, 0.18),
    (0.35, 0.013, 0.075),
    (0.72, 0.10, 0.23),
    (0.9, 0.16, 0.27),
]
reds = [mat_simple("Ruby facet %02d" % i, c, 0.38, 0.025) for i, c in enumerate(red_colors)]


def mesh_object(name, verts, faces, col, mats, bevel=0, facet=False):
    mesh = bpy.data.meshes.new(PREFIX + name + " Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(PREFIX + name, mesh)
    col.objects.link(obj)
    obj.parent = root
    for mat in mats:
        mesh.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if bevel:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel,
            segments=1,
            affect="EDGES",
            profile=0.5,
            clamp_overlap=True,
            material=3,
        )
    if facet:
        large = [f for f in bm.faces if f.material_index != 3 and f.calc_area() > 0.4]
        for f in large:
            normal = f.normal.copy()
            # A few broad facets with little depth, preserving the block silhouette.
            poked = bmesh.ops.poke(bm, faces=[f], offset=0, center_mode="MEAN_WEIGHTED")
            for v in poked["verts"]:
                v.co += normal * RNG.uniform(0.016, 0.047)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    if mats == stone_mats:
        for p in mesh.polygons:
            if p.material_index == 3:
                continue
            p.material_index = 1 if p.normal.z > 0.45 else (2 if p.normal.z < -0.35 else 0)
    return obj


def rock(name, loc, dims, col=stone_col, bevel=0.13, rot=(0, 0, 0), seed=None, facet=True):
    rng = random.Random(seed) if seed is not None else RNG
    x, y, z = (d / 2 for d in dims)
    verts = []
    for sz in (-1, 1):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            verts.append(
                (
                    sx * x + rng.uniform(-0.07, 0.07) * dims[0],
                    sy * y + rng.uniform(-0.045, 0.045) * dims[1],
                    sz * z + rng.uniform(-0.055, 0.055) * dims[2],
                )
            )
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    obj = mesh_object(name, verts, faces, col, stone_mats, bevel, facet)
    obj.location = loc
    obj.rotation_euler = tuple(math.radians(v) for v in rot)
    return obj


def limb(name, a, b, width, depth, bevel=0.12):
    av, bv = Vector(a), Vector(b)
    obj = rock(name, (av + bv) / 2, (width, depth, (bv - av).length), leg_col, bevel)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = (bv - av).to_track_quat("Z", "Y")
    return obj


# Three distinct armor layers, broad horizontal ledge and two split rear stones.
rock("Body - recessed foundation", (0, 0.1, 1.55), (3.85, 2.85, 1.5), bevel=0.26)
shell = rock(
    "Shell - broad overhanging slab", (0, -0.02, 2.34), (4.85, 3.15, 0.78), bevel=0.19, seed=76
)
rock(
    "Rear armor L - tall slanted monolith",
    (-1.02, 0.92, 3.46),
    (2.32, 1.12, 2.07),
    bevel=0.15,
    rot=(-13, -11, -3),
    seed=4,
)
rock(
    "Rear armor R - compact monolith",
    (1.18, 1.0, 3.35),
    (2.02, 1.19, 1.83),
    bevel=0.17,
    rot=(-12, 6, -4),
    seed=7,
)

# A bespoke face with broad forehead, cut corners and no mouth or black face cavity.
outline = [
    (-1.53, 0.05),
    (-1.40, 0.66),
    (-0.67, 1.08),
    (0.0, 1.23),
    (0.85, 0.9),
    (1.55, 0.46),
    (1.45, -0.43),
    (0.89, -0.76),
    (-0.86, -0.73),
    (-1.40, -0.39),
]
verts = []
for yy, scale in ((-0.46, 1), (0.38, 0.91)):
    verts.extend([(x * scale, yy, z * scale) for x, z in outline])
n = len(outline)
faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, n * 2))] + [
    (i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)
]
head = mesh_object("Face - sculpted single stone", verts, faces, stone_col, stone_mats, 0.115, True)
head.location = (0, -1.73, 1.18)
rock(
    "Face - short mineral beak",
    (0, -2.25, 0.92),
    (0.47, 0.30, 0.37),
    bevel=0.105,
    rot=(0, 0, 3),
    facet=False,
)
rock(
    "Face - lower left stone lobe",
    (-0.43, -2.05, 0.48),
    (0.44, 0.39, 0.44),
    bevel=0.085,
    rot=(0, -24, -3),
    facet=False,
)
rock(
    "Face - lower right stone lobe",
    (0.44, -2.04, 0.48),
    (0.44, 0.39, 0.41),
    bevel=0.085,
    rot=(0, 25, 4),
    facet=False,
)

# Six complete stone limbs. Each foot overlaps its shin, with no floating fragments.
for side, sgn in [("L", -1), ("R", 1)]:
    d = 0.06 if sgn == 1 else 0
    limb(
        "Leg " + side + " 01 Front - upper",
        (sgn * 1.30, -0.78, 1.45),
        (sgn * 1.97, -1.58, 1.05),
        0.82,
        0.78,
    )
    limb(
        "Leg " + side + " 01 Front - broad shin",
        (sgn * 1.91, -1.52, 1.24),
        (sgn * (1.48 + d), -2.36, 0.29),
        0.85,
        0.63,
    )
    rock(
        "Leg " + side + " 01 Front - angular toe",
        (sgn * (1.47 + d), -2.35, 0.28),
        (0.92, 0.8, 0.5),
        leg_col,
        0.12,
        rot=(0, sgn * 9, sgn * 7),
    )
    limb(
        "Leg " + side + " 02 Middle - inner joint",
        (sgn * 1.6, 0.04, 1.58),
        (sgn * 2.98, -0.18, 1.49),
        0.93,
        0.88,
    )
    limb(
        "Leg " + side + " 02 Middle - tall outer slab",
        (sgn * 3.02, -0.02, 2.21 + d),
        (sgn * 2.28, -1.13, 0.50),
        1.06,
        0.85,
        0.16,
    )
    rock(
        "Leg " + side + " 02 Middle - boulder foot",
        (sgn * 3.20, -1.02, 0.33),
        (1.48, 1.26, 0.66),
        leg_col,
        0.19,
        rot=(0, sgn * 5, sgn * 11),
    )
    limb(
        "Leg " + side + " 03 Rear - upper",
        (sgn * 1.64, 1.05, 1.49),
        (sgn * 2.85, 1.35, 0.99),
        0.81,
        0.76,
    )
    limb(
        "Leg " + side + " 03 Rear - support",
        (sgn * 2.83, 1.3, 1.07),
        (sgn * 3.26, 1.66, 0.30),
        0.88,
        0.76,
    )
    rock(
        "Leg " + side + " 03 Rear - foot",
        (sgn * 3.31, 1.67, 0.28),
        (1.08, 1.03, 0.50),
        leg_col,
        0.16,
        rot=(0, 0, sgn * 15),
    )


def eye(name, x, z):
    # Octagonal cut gem, wide table and triangular crown; never a UV sphere.
    N = 8
    verts = []
    rings = [(0.40, 0.445, -2.235), (0.367, 0.411, -2.345), (0.235, 0.265, -2.52)]
    for rx, rz, y in rings:
        for i in range(N):
            a = 2 * math.pi * i / N + math.pi / 8
            verts.append((x + rx * math.cos(a), y, z + rz * math.sin(a)))
    faces = []
    indices = []
    for k in range(2):
        for i in range(N):
            j = (i + 1) % N
            if k == 0:
                faces.append((i, j, N + j, N + i))
                indices.append(0 if i > 3 else 1)
            else:
                faces.extend([(N + i, N + j, 2 * N + i), (N + j, 2 * N + j, 2 * N + i)])
                indices.extend(([3, 2] if math.sin(2 * math.pi * i / N) > 0.0 else [1, 6]))
    # A noncentral point makes the bright table read as a cut crystal.
    verts.append((x - 0.038, -2.536, z + 0.055))
    for i in range(N):
        faces.append((2 * N + i, 2 * N + (i + 1) % N, 3 * N))
        indices.append([3, 4, 4, 3, 2, 1, 2, 3][i])
    faces.append(tuple(range(N - 1, -1, -1)))
    indices.append(5)
    ob = mesh_object(name, verts, faces, gem_col, greens)
    for p, idx in zip(ob.data.polygons, indices):
        p.material_index = idx
    # Extremely narrow mineral setting, matching the head instead of a dark mask.
    rimverts = []
    for rx, rz, y in ((0.433, 0.477, -2.222), (0.398, 0.444, -2.25)):
        for i in range(N):
            a = 2 * math.pi * i / N + math.pi / 8
            rimverts.append((x + rx * math.cos(a), y, z + rz * math.sin(a)))
    mesh_object(
        name + " - stone setting",
        rimverts,
        [(i, (i + 1) % N, (i + 1) % N + N, i + N) for i in range(N)],
        stone_col,
        [stone_dark],
    )
    return ob


eye("Eye L - cut emerald", -0.68, 1.22)
eye("Eye R - cut emerald", 0.68, 1.22)


def crystal(name, base, radius, height, mats, lean=(0, 0), ruby=False):
    N = 6 if not ruby else 8
    verts = []
    rings = [(0, 0.82), (height * 0.14, 1), (height * (0.84 if ruby else 0.60), 0.92)]
    for z, r in rings:
        for i in range(N):
            a = 2 * math.pi * i / N + math.pi / 8
            verts.append((math.cos(a) * radius * r, math.sin(a) * radius * r, z))
    if ruby:
        for i in range(N):
            a = 2 * math.pi * i / N + math.pi / 8
            verts.append((math.cos(a) * radius * 0.64, math.sin(a) * radius * 0.64, height))
    else:
        verts.append((-0.14 * radius, 0.06 * radius, height))
    faces = [tuple(range(N - 1, -1, -1))]
    inds = [0]
    for k in range(2):
        for i in range(N):
            faces.append(
                (k * N + i, k * N + (i + 1) % N, (k + 1) * N + (i + 1) % N, (k + 1) * N + i)
            )
            inds.append(([1, 0, 3, 3, 0, 1, 2, 1] if ruby else [1, 0, 5, 0, 1, 2])[i])
    for i in range(N):
        if ruby:
            faces.append((2 * N + i, 2 * N + (i + 1) % N, 3 * N + (i + 1) % N, 3 * N + i))
        else:
            faces.append((2 * N + i, 2 * N + (i + 1) % N, 3 * N))
        inds.append(([2, 4, 1, 1, 4, 2, 5, 2] if ruby else [3, 2, 1, 2, 3, 4])[i])
    if ruby:
        faces.append(tuple(range(3 * N, 4 * N)))
        inds.append(5)
    ob = mesh_object(name, verts, faces, gem_col, mats)
    ob.location = base
    ob.rotation_euler = (math.radians(lean[0]), math.radians(lean[1]), 0)
    for p, i in zip(ob.data.polygons, inds):
        p.material_index = i
    return ob


# Socket is an actual open octagonal well surrounding the inserted ruby.
N = 8
verts = []
for r, z in ((0.67, 2.69), (0.51, 2.705), (0.50, 2.45)):
    for i in range(N):
        a = 2 * math.pi * i / N + math.pi / 8
        verts.append((math.cos(a) * r, -0.48 + math.sin(a) * r, z))
faces = []
for k in range(2):
    faces += [
        (k * N + i, k * N + (i + 1) % N, (k + 1) * N + (i + 1) % N, (k + 1) * N + i)
        for i in range(N)
    ]
well = mesh_object("Ruby - octagonal inset collar", verts, faces, stone_col, [edge, socket])
for p in well.data.polygons:
    p.material_index = 0 if p.index < N else 1
# Recess shell locally using a real boolean, then remove only our temporary cutter.
bpy.ops.mesh.primitive_cylinder_add(
    vertices=8, radius=0.505, depth=1.8, location=(0, -0.48, 2.6), rotation=(0, 0, math.pi / 8)
)
cutter = bpy.context.object
cutter.name = "MC_TEMP_RubyWellCutter"
bpy.context.view_layer.objects.active = shell
mod = shell.modifiers.new("True recessed ruby socket", "BOOLEAN")
mod.operation = "DIFFERENCE"
mod.object = cutter
bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.data.objects.remove(cutter, do_unlink=True)
for slot_index in reversed(range(len(shell.data.materials))):
    if shell.data.materials[slot_index] is None:
        shell.data.materials.pop(index=slot_index)
crystal("Crown - central ruby monolith", (0, -0.48, 2.49), 0.46, 1.96, reds, lean=(0, 2), ruby=True)

clusters = [
    ("Rear L", (-2.04, 0.85, 2.48), 0.265, 1.18, (-10, -20)),
    ("Rear R", (2.09, 0.88, 2.30), 0.22, 0.98, (6, 23)),
    ("Cheek L", (-1.77, -1.65, 0.83), 0.18, 0.77, (0, -10)),
    ("Cheek R", (1.75, -1.62, 0.86), 0.18, 0.79, (-7, 12)),
    ("Side L", (-2.26, 0.1, 1.9), 0.15, 0.65, (-7, -25)),
    ("Side R", (2.22, 0.3, 1.92), 0.145, 0.69, (4, 20)),
]
for label, base, r, h, lean in clusters:
    crystal("Emerald cluster " + label + " - main", base, r, h, greens, lean)
    b = (base[0] + (-0.20 if base[0] < 0 else 0.18), base[1] - 0.09, base[2] - 0.035)
    crystal(
        "Emerald cluster " + label + " - small",
        b,
        r * 0.52,
        h * 0.43,
        greens,
        (lean[0] + 8, lean[1] - 9),
    )

# Add sparse tiny flaked paint-like mineral marks on the broad visible rock faces.
bpy.context.view_layer.update()
marks_v = []
marks_f = []
marks_i = []
for ob in list(stone_col.objects) + list(leg_col.objects):
    if ob.type != "MESH" or len(ob.data.materials) != 4:
        continue
    for p in ob.data.polygons:
        if p.area < 0.07 or p.normal.y > 0.8 or p.normal.z < -0.3:
            continue
        count = 2 if p.material_index == 3 and p.area > 0.12 else (1 if RNG.random() < 0.22 else 0)
        vs = [ob.data.vertices[i].co for i in p.vertices]
        for _ in range(count):
            a, b = RNG.sample(vs, 2)
            center = p.center * 0.30 + a * 0.40 + b * 0.30 + p.normal * 0.0025
            u = (a - center).normalized()
            v = p.normal.cross(u).normalized()
            size = RNG.uniform(0.012, 0.037)
            pts = [
                center - u * size - v * size * 0.22,
                center + u * size * 0.9 - v * size * 0.4,
                center + u * size * 0.24 + v * size * 0.7,
            ]
            off = len(marks_v)
            marks_v.extend([ob.matrix_world @ co for co in pts])
            marks_f.append((off, off + 1, off + 2))
            marks_i.append(0 if RNG.random() < 0.74 else 1)
marks = mesh_object(
    "Sparse mineral flakes and olive flecks", marks_v, marks_f, detail_col, [chip_mat, moss_mat]
)
for p, i in zip(marks.data.polygons, marks_i):
    p.material_index = i

# Neutral studio, not part of the game model.
floor_mat = mat_simple("Studio | charcoal slate", (0.072, 0.086, 0.10), 0.91)
floor = mesh_object(
    "Studio Ground",
    [(-200, -200, -0.07), (200, -200, -0.07), (200, 200, -0.07), (-200, 200, -0.07)],
    [(0, 1, 2, 3)],
    stage_col,
    [floor_mat],
)
floor.parent = None


def aim(obj, point):
    obj.rotation_euler = (Vector(point) - obj.location).to_track_quat("-Z", "Y").to_euler()


def area(name, loc, power, size, color, target=(0, 0, 1.7)):
    data = bpy.data.lights.new(PREFIX + name, "AREA")
    data.energy = power
    data.shape = "DISK"
    data.size = size
    data.color = color
    ob = bpy.data.objects.new(PREFIX + name, data)
    stage_col.objects.link(ob)
    ob.location = loc
    aim(ob, target)


area("Key softbox", (-4.5, -6, 10), 1500, 7, (1, 0.93, 0.84))
area("Cool fill", (6, -3, 5), 750, 6, (0.72, 0.85, 1))
area("Top rim", (1, 5, 8), 1600, 5, (0.82, 0.94, 1))
area("Face soft fill", (-1, -8, 3), 170, 4, (0.83, 1, 0.91))
world = bpy.data.worlds.new("MC Studio World")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.15, 0.17, 0.20, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.45
scene.world = world
camdata = bpy.data.cameras.new("MC Hero Camera")
cam = bpy.data.objects.new("MC Hero Camera", camdata)
stage_col.objects.link(cam)
cam.location = (6.2, -14.5, 8.3)
aim(cam, (0, -0.1, 2.0))
camdata.type = "ORTHO"
camdata.ortho_scale = 10.5
scene.camera = cam
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.render.resolution_x = 1400
scene.render.resolution_y = 1400
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = os.path.join(OUT, "MineralCrawler_Hero.png")
scene.view_settings.view_transform = "AgX"
scene.render.film_transparent = False

# Open the new scene with useful framing and material colors.
bpy.ops.object.select_all(action="DESELECT")
for obj in root_col.all_objects:
    if obj.type == "MESH":
        obj.select_set(True)
bpy.context.view_layer.objects.active = head
for area_ui in bpy.context.screen.areas:
    if area_ui.type == "VIEW_3D":
        sp = area_ui.spaces.active
        sp.region_3d.view_rotation = cam.rotation_euler.to_quaternion()
        sp.region_3d.view_distance = 12
        sp.region_3d.view_location = (0, 0, 2)
        sp.region_3d.view_perspective = "PERSP"
        sp.shading.type = "MATERIAL"
        sp.overlay.show_extras = False
        sp.overlay.show_floor = False
        sp.overlay.show_axis_x = False
        sp.overlay.show_axis_y = False
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.update()
scene["asset_collection"] = root_col.name
scene["notes"] = (
    "Model based on user supplied reference. Original default scene is preserved. Studio collection is presentation only."
)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "MineralCrawler.blend"))
result = {
    "scene": scene.name,
    "file": bpy.data.filepath,
    "meshes": len([o for o in root_col.all_objects if o.type == "MESH"]),
    "triangles": sum(
        len(p.vertices) - 2
        for o in root_col.all_objects
        if o.type == "MESH"
        for p in o.data.polygons
    ),
}

# Reproduce the reviewed final model in one invocation. Each pass runs exactly once.
for pass_name in ("refine_mineral_crawler.py", "finalize_mineral_crawler.py"):
    pass_path = os.path.join(OUT, pass_name)
    exec(
        compile(open(pass_path, encoding="utf-8").read(), pass_path, "exec"),
        {"__file__": pass_path},
    )
