"""Original CaveGuardian geometry. Run in a fresh Blender background instance."""

import bpy, bmesh, math, os, random
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
R = random.Random(7921)
if bpy.data.collections.get("CG_CREATURE"):
    raise RuntimeError("Build in a fresh file to preserve existing work.")
scene = bpy.data.scenes.new("CaveGuardian | Stone Sentinel")
bpy.context.window.scene = scene
scene.unit_settings.system = "METRIC"
creature = bpy.data.collections.new("CG_CREATURE")
scene.collection.children.link(creature)
stage = bpy.data.collections.new("CG_STUDIO")
scene.collection.children.link(stage)
groups = {}
for name in ["Torso", "Head", "Arm.L", "Arm.R", "Leg.L", "Leg.R", "Crystals", "Moss"]:
    col = bpy.data.collections.new("CG_" + name)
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
    material("CG Granite " + str(i), c, noise=True)
    for i, c in enumerate(
        [(0.38, 0.42, 0.46), (0.46, 0.49, 0.51), (0.32, 0.36, 0.4), (0.52, 0.55, 0.56)]
    )
]
dark = material("CG Deep joints", (0.027, 0.042, 0.05))
runemat = material("CG Rune recess", (0.16, 0.185, 0.20))
gems = [
    material("CG Azure facet " + str(i), c, 0.24, 0.25)
    for i, c in enumerate(
        [
            (0.005, 0.32, 0.72),
            (0.015, 0.62, 0.95),
            (0.03, 0.8, 1),
            (0.006, 0.19, 0.48),
            (0.1, 0.67, 0.91),
        ]
    )
]
eye = material("CG Cyan eyes", (0.005, 0.63, 1), 0.2, 4)
mossm = [
    material("CG Moss " + str(i), c)
    for i, c in enumerate([(0.10, 0.20, 0.027), (0.19, 0.29, 0.035), (0.24, 0.34, 0.055)])
]


def active(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def rock(name, loc, scale, group, mat=0, bevel=0.12, rot=(0, 0, 0), weather=True):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = "CG_" + name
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
    ob = bpy.data.objects.new("CG_" + name, mesh)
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
    line_mesh("CG_Recessed rune patina", bottom, 0.025 * size, ob.users_collection[0], runemat)


# Compact lower body, feet planted at ground level.
rock("Inner body", (0, 0.0, 2.65), (2.65, 1.1, 3.25), "Torso", 2, 0.26)
for i, z in enumerate([1.94, 2.92, 3.91]):
    rock(
        "Dorsal armor " + str(i),
        (0, 0.64, z),
        (2.75, 0.83, 0.90),
        "Torso",
        i % 3,
        0.16,
        rot=(0, 0.025 * (-1) ** i, 0),
    )
    rock("Dorsal keystone " + str(i), (0, 1.08, z), (0.57, 0.28, 0.58), "Torso", 2, 0.07)
for side, s in [("L", -1), ("R", 1)]:
    leg = "Leg." + side
    arm = "Arm." + side
    rock("Foot." + side, (s * 1.12, -0.15, 0.36), (1.62, 1.8, 0.7), leg, 0, 0.17)
    rock(
        "Shin." + side,
        (s * 1.12, 0.02, 0.81),
        (1.25, 1.27, 0.86),
        leg,
        1,
        0.15,
        rot=(0, s * 0.11, s * 0.025),
    )
    hip = rock(
        "Belt flank." + side,
        (s * 1.14, -0.03, 1.52),
        (1.29, 1.3, 0.79),
        leg,
        1,
        0.13,
        rot=(0, -s * 0.24, s * 0.08),
    )
    bpy.context.view_layer.update()
    engrave(hip, 0.45)
    rock(
        "Shoulder core." + side,
        (s * 2.06, 0.04, 3.78),
        (1.40, 1.60, 1.49),
        arm,
        0,
        0.21,
        rot=(0, s * 0.17, 0),
    )
    rock(
        "Shoulder cap." + side,
        (s * 2.06, -0.02, 4.49),
        (1.73, 1.78, 0.48),
        arm,
        1,
        0.13,
        rot=(0, s * 0.10, 0),
    )
    rock(
        "Upper arm." + side,
        (s * 2.80, 0.08, 3.53),
        (1.13, 1.37, 1.15),
        arm,
        1,
        0.16,
        rot=(0, s * 0.13, 0),
    )
    rock("Elbow." + side, (s * 2.95, 0.08, 2.92), (0.97, 1.20, 0.45), arm, 2, 0.1)
    fist = rock(
        "Monolithic fist." + side,
        (s * 3.20, -0.14, 1.87),
        (1.65, 1.8, 2.29),
        arm,
        0,
        0.19,
        rot=(0, s * 0.10, -s * 0.04),
    )
    bpy.context.view_layer.update()
    engrave(fist, 0.85)
    gem("Shoulder spire." + side, (s * 2.01, -0.06, 5.04), 0.90, 1.69, 0.88, tilt=s * 0.17)

rock("Abdomen", (0, -0.24, 2.30), (3.42, 1.60, 0.94), "Torso", 2, 0.19)
rock("Breastplate", (0, -0.39, 3.63), (2.33, 1.60, 1.64), "Torso", 1, 0.14)
for s in [-1, 1]:
    rock(
        "Chest side " + str(s),
        (s * 1.51, -0.31, 3.56),
        (0.83, 1.36, 1.64),
        "Torso",
        0,
        0.12,
        rot=(0, s * 0.13, 0),
    )
belt = rock("Central belt seal", (0, -0.65, 1.33), (1.10, 0.65, 1.06), "Torso", 0, 0.12)
bpy.context.view_layer.update()
engrave(belt, 0.55)
rock("Belt base", (0, -0.54, 0.92), (0.89, 0.66, 0.27), "Torso", 2, 0.06)

# Recess, rim and a large focal crystal, mounted into the breastplate.
socket = gem("Chest cavity", (0, -1.19, 3.06), 1.48, 1.78, 0.29, "Torso")
socket.data.materials.clear()
socket.data.materials.append(dark)
for p in socket.data.polygons:
    p.material_index = 0
gem("Heart crystal", (0, -1.38, 3.08), 1.23, 1.56, 0.64)

# Small inset head with a dark eye slit and layered helmet stones.
face = rock("Face shadow", (0, -0.25, 4.65), (1.49, 1.06, 0.77), "Head", 2, 0.13, weather=False)
face.data.materials.clear()
face.data.materials.append(dark)
for p in face.data.polygons:
    p.material_index = 0
for s in [-1, 1]:
    rock(
        "Temple " + str(s),
        (s * 0.88, -0.25, 4.72),
        (0.43, 1.16, 0.66),
        "Head",
        1,
        0.10,
        rot=(0, s * 0.14, 0),
    )
    rock(
        "Brow side " + str(s),
        (s * 0.66, -0.30, 5.05),
        (0.88, 1.22, 0.34),
        "Head",
        1,
        0.10,
        rot=(0, -s * 0.20, 0),
    )
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=16, ring_count=8, location=(s * 0.39, -0.815, 4.70)
    )
    ob = bpy.context.object
    ob.name = "CG_Eye." + str(s)
    move(ob, groups["Head"])
    ob.scale = (0.145, 0.078, 0.185)
    ob.data.materials.append(eye)
    for p in ob.data.polygons:
        p.use_smooth = True
rock("Crown rear", (0, 0.17, 5.12), (1.49, 1.38, 0.75), "Head", 0, 0.22)
crown = rock(
    "Crown keystone", (0, -0.43, 5.26), (1.48, 1.2, 0.74), "Head", 1, 0.20, rot=(0, 0, 0.07)
)
gem("Forehead sigil", (0, -1.047, 5.15), 0.32, 0.46, 0.18)

# Sparse organic moss patches, concentrated in protected joints.
for x, y, z, spread in [
    (-2.02, -0.13, 4.75, 0.65),
    (2.12, -0.05, 4.71, 0.64),
    (-1.47, -0.97, 2.83, 0.25),
    (1.42, -0.97, 2.84, 0.25),
    (-1.3, -0.28, 1.09, 0.36),
    (1.13, -0.23, 1.12, 0.33),
    (0, 0.70, 4.37, 0.45),
]:
    for i in range(13):
        bpy.ops.mesh.primitive_ico_sphere_add(
            subdivisions=1,
            radius=1,
            location=(
                x + R.uniform(-spread, spread),
                y + R.uniform(-0.30, 0.30),
                z + R.uniform(-0.015, 0.025),
            ),
        )
        ob = bpy.context.object
        ob.name = "CG_Moss"
        move(ob, groups["Moss"])
        ob.scale = (R.uniform(0.08, 0.18), R.uniform(0.07, 0.16), R.uniform(0.025, 0.052))
        ob.data.materials.append(R.choice(mossm))

# A few shallow weathering fissures on exposed front surfaces.
for x, z in [(-0.75, 3.99), (0.76, 3.67), (-3.63, 2.59), (3.49, 1.10)]:
    y = -1.205 if abs(x) < 1 else -1.064
    line_mesh(
        "CG_Hairline fissure",
        [(x, y, z), (x + 0.065, y, z - 0.14), (x + 0.02, y, z - 0.23), (x + 0.09, y, z - 0.32)],
        0.011,
        groups["Torso"],
        stones[2],
    )

# Presentation stage is excluded from the model export.
floor = material("Studio charcoal", (0.068, 0.084, 0.099), 0.91)
bpy.ops.mesh.primitive_plane_add(size=200)
ob = bpy.context.object
ob.name = "Studio floor"
move(ob, stage)
ob.location.z = -0.02
ob.data.materials.append(floor)
world = bpy.data.worlds.new("CG Studio World")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.19, 0.23, 0.30, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.4


def aim(ob, point):
    ob.rotation_euler = (Vector(point) - ob.location).to_track_quat("-Z", "Y").to_euler()


for name, loc, power, size, color in [
    ("Key", (-5, -7, 10), 1150, 7, (0.89, 0.94, 1)),
    ("Fill", (6, -4, 5), 500, 5, (0.54, 0.76, 1)),
    ("Rim", (2, 5, 9), 1400, 5, (1, 0.85, 0.66)),
]:
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.shape = "DISK"
    data.size = size
    data.color = color
    ob = bpy.data.objects.new(name, data)
    stage.objects.link(ob)
    ob.location = loc
    aim(ob, (0, 0, 2.7))


def camera(name, loc, ortho):
    data = bpy.data.cameras.new(name)
    ob = bpy.data.objects.new(name, data)
    stage.objects.link(ob)
    ob.location = loc
    aim(ob, (0, 0, 2.75))
    data.type = "ORTHO"
    data.ortho_scale = ortho
    return ob


hero = camera("Hero", (8, -22, 11), 10.2)
front = camera("Front", (0, -25, 7.5), 9.9)
rear = camera("Rear", (-9, 20, 9), 10.2)
scene.camera = hero
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.render.resolution_x = 1200
scene.render.resolution_y = 1200
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = -0.3
for area in bpy.context.screen.areas:
    if area.type == "VIEW_3D":
        area.spaces.active.region_3d.view_distance = 12
        area.spaces.active.region_3d.view_location = (0, 0, 2.7)
        area.spaces.active.region_3d.view_rotation = hero.rotation_euler.to_quaternion()
        area.spaces.active.shading.type = "MATERIAL"
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "CaveGuardian.blend"))
for cam, label in [(hero, "Hero"), (front, "Front"), (rear, "Rear")]:
    scene.camera = cam
    scene.render.filepath = os.path.join(OUT, "CaveGuardian_" + label + ".png")
    bpy.ops.render.render(write_still=True)
print("CAVEGUARDIAN BUILD COMPLETE")
