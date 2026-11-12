"""Original CrystalElemental geometry. Run in a fresh Blender background instance."""

import bpy, bmesh, math, os, random
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
R = random.Random(93871)
if bpy.data.collections.get("CE_CREATURE"):
    raise RuntimeError("Build in a fresh file to preserve existing work.")
scene = bpy.data.scenes.new("CrystalElemental | Obsidian Sovereign")
bpy.context.window.scene = scene
scene.unit_settings.system = "METRIC"
creature = bpy.data.collections.new("CE_CREATURE")
scene.collection.children.link(creature)
stage = bpy.data.collections.new("CE_STUDIO")
scene.collection.children.link(stage)
groups = {}
for name in ["Torso", "Head", "Arm.L", "Arm.R", "Leg.L", "Leg.R", "Crystals", "Moss"]:
    col = bpy.data.collections.new("CE_" + name)
    creature.children.link(col)
    groups[name] = col


def move(ob, col):
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    col.objects.link(ob)


def material(name, color, rough=0.8, emission=0, noise=False):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    n = m.node_tree.nodes
    l = m.node_tree.links
    p = n.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Emission Color"].default_value = (*color, 1)
    p.inputs["Emission Strength"].default_value = emission
    if noise:
        tex = n.new("ShaderNodeTexNoise")
        tex.inputs["Scale"].default_value = 4.5
        tex.inputs["Detail"].default_value = 2
        ramp = n.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (*(c * 0.77 for c in color), 1)
        ramp.color_ramp.elements[1].color = (*(min(c * 1.17, 1) for c in color), 1)
        l.new(tex.outputs["Fac"], ramp.inputs[0])
        l.new(ramp.outputs[0], p.inputs["Base Color"])
        fine = n.new("ShaderNodeTexNoise")
        fine.inputs["Scale"].default_value = 95
        bump = n.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.16
        bump.inputs["Distance"].default_value = 0.025
        l.new(fine.outputs["Fac"], bump.inputs["Height"])
        l.new(bump.outputs[0], p.inputs["Normal"])
    return m


stones = [
    material("CE Granite " + str(i), c, noise=True)
    for i, c in enumerate(
        [(0.105, 0.10, 0.125), (0.17, 0.16, 0.185), (0.055, 0.06, 0.085), (0.235, 0.22, 0.24)]
    )
]
dark = material("CE Deep joints", (0.027, 0.042, 0.05))
runemat = material("CE Rune recess", (0.16, 0.185, 0.20))
gems = [
    material("CE Prismatic facet " + str(i), c, 0.24, 0.25)
    for i, c in enumerate(
        [
            (0.28, 0.015, 0.63),
            (0.63, 0.018, 0.48),
            (0.92, 0.065, 0.40),
            (0.105, 0.008, 0.25),
            (1, 0.32, 0.045),
        ]
    )
]
eye = material("CE Magenta eyes", (0.82, 0.025, 0.68), 0.2, 3)
mossm = [
    material("CE Moss " + str(i), c)
    for i, c in enumerate([(0.10, 0.20, 0.027), (0.19, 0.29, 0.035), (0.24, 0.34, 0.055)])
]


def active(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def rock(name, loc, scale, group, mat=0, bevel=0.12, rot=(0, 0, 0), weather=True):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = "CE_" + name
    move(ob, groups[group])
    ob.scale = scale
    active(ob)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    # Unequal corners and broad chips retain a heavy block silhouette.
    for v in ob.data.vertices:
        for k in range(3):
            v.co[k] += R.uniform(-0.065, 0.065) * min(scale)
    mod = ob.modifiers.new("Chipped stone edges", "BEVEL")
    mod.width = bevel
    mod.segments = 1
    bpy.ops.object.modifier_apply(modifier=mod.name)
    if weather:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=1, use_grid_fill=True)
        bm.normal_update()
        for v in bm.verts:
            v.co += v.normal * R.uniform(-0.035, 0.035)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.to_mesh(ob.data)
        bm.free()
    ob.rotation_euler = rot
    ob["front_depth"] = scale[1] / 2
    for m in stones:
        ob.data.materials.append(m)
    for p in ob.data.polygons:
        p.material_index = mat if R.random() < 0.88 else R.choice([mat, mat, 1, 2])
    return ob


def gem(name, loc, width, height, depth, group="Crystals", tilt=0, seed=0):
    # Three irregular rings and offset apices; each triangle is a real gemstone facet.
    verts = []
    count = 7
    for z, radius in [(-0.42, 0.54), (-0.03, 1), (0.28, 0.61)]:
        for j in range(count):
            a = 2 * math.pi * j / count + 0.12
            verts.append(
                (math.cos(a) * width * 0.5 * radius, math.sin(a) * depth * 0.5 * radius, z * height)
            )
    verts += [(-width * 0.12, 0, height * 0.57), (width * 0.08, 0, -height * 0.56)]
    faces = []
    for j in range(count):
        k = (j + 1) % count
        faces.extend([(22, k, j), (14 + j, 14 + k, 21)])
        for row in range(2):
            a = row * count + j
            b = row * count + k
            c = (row + 1) * count + j
            d = (row + 1) * count + k
            faces.extend([(a, b, c), (b, d, c)])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    ob = bpy.data.objects.new("CE_" + name, mesh)
    groups[group].objects.link(ob)
    ob.location = loc
    ob.rotation_euler[1] = tilt
    for m in gems:
        mesh.materials.append(m)
    for p in mesh.polygons:
        p.material_index = R.choices(range(5), [4, 4, 2, 2, 2])[0]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    return ob


def line_mesh(name, points, radius, col, mat=None):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius
    curve.resolution_u = 1
    curve.bevel_resolution = 0
    curve.use_fill_caps = True
    sp = curve.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for p, co in zip(sp.points, points):
        p.co = (*co, 1)
    ob = bpy.data.objects.new(name, curve)
    col.objects.link(ob)
    active(ob)
    bpy.ops.object.convert(target="MESH")
    if mat:
        ob.data.materials.append(mat)
    return ob


def engrave(ob, size, zoffset=0):
    # Angular continuous spiral, cut into the front face rather than glowing paint.
    xy = [
        (-0.47, -0.44),
        (-0.60, 0.18),
        (-0.33, 0.56),
        (0.30, 0.55),
        (0.56, 0.17),
        (0.48, -0.40),
        (0.02, -0.48),
        (-0.20, -0.24),
        (-0.18, 0.10),
        (0.13, 0.17),
        (0.20, -0.08),
        (0.06, -0.14),
    ]
    y = -ob["front_depth"] + 0.015
    pts = [ob.matrix_world @ Vector((x * size, y, z * size + zoffset)) for x, z in xy]
    cutter = line_mesh("Rune cutter", pts, 0.086 * size, groups["Torso"])
    active(ob)
    mod = ob.modifiers.new("Carved ancient spiral", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.object = cutter
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)
    bottom = [
        ob.matrix_world @ Vector((x * size, y + 0.069 * size, z * size + zoffset)) for x, z in xy
    ]
    line_mesh("CE_Recessed rune patina", bottom, 0.025 * size, ob.users_collection[0], runemat)
