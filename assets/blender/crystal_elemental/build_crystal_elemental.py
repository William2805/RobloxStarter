"""Original crystal boss, rigid rig, baked actions and presentation. Blender 5.2."""

import bpy, math, os, json, sys
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion

OUT = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, OUT)
from geometry import *

pieces = []


def tag(ob, bone, energy=False):
    ob["Bone"] = bone
    ob["Energy"] = energy
    pieces.append(ob)
    return ob


def block(name, loc, size, bone, mat=0, rot=(0, 0, 0), bevel=0.13):
    return tag(rock(name, loc, size, "Torso", mat, bevel, rot), bone)


def crystal(name, base, width, height, bone, tilt=0, depth=None):
    # Spear-like hexagonal column with long pointed tip and contrasting facets.
    sides = 6
    depth = depth or width * 0.78
    verts = []
    for z, r in [(0, 0.68), (height * 0.25, 1), (height * 0.56, 0.82)]:
        for i in range(sides):
            a = math.tau * i / sides + 0.23
            verts.append((math.cos(a) * width * 0.5 * r, math.sin(a) * depth * 0.5 * r, z))
    verts.extend([(width * 0.08, -depth * 0.09, height), (0, 0, -0.08)])
    faces = []
    for i in range(sides):
        j = (i + 1) % sides
        faces.extend([(19, j, i), (12 + i, 12 + j, 18)])
        for row in range(2):
            a = row * sides + i
            b = row * sides + j
            c = (row + 1) * sides + i
            d = (row + 1) * sides + j
            faces.extend([(a, b, c), (b, d, c)])
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new("CE_" + name, me)
    groups["Crystals"].objects.link(ob)
    ob.location = base
    ob.rotation_euler = (R.uniform(-0.17, 0.17), tilt, R.uniform(-0.2, 0.2))
    for m in gems:
        me.materials.append(m)
    for p in me.polygons:
        z = p.center.z / height
        p.material_index = (
            4 if z > 0.68 and R.random() < 0.65 else R.choices(range(5), [5, 5, 2, 4, 0.3])[0]
        )
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    return tag(ob, bone, True)


# Short, articulated legs with broad flat soles and a high enough hip to kneel.
block("Core", (0, 0.08, 3.35), (3.1, 1.9, 2.9), "Body", 2, bevel=0.3)
block("Waist", (0, 0.05, 2.06), (2.4, 1.45, 0.74), "Body", 2)
for side, s in [("R", -1), ("L", 1)]:
    block(
        "Foot." + side, (s * 1.05, -0.36, 0.29), (1.62, 1.96, 0.58), "Foot_" + side, 0, bevel=0.17
    )
    block("Toe." + side, (s * 1.05, -1.13, 0.21), (1.57, 0.51, 0.4), "Foot_" + side, 1)
    block("Shin." + side, (s * 1.05, 0.02, 0.94), (1.12, 1.17, 0.92), "Shin_" + side, 0)
    block("Knee." + side, (s * 1.05, -0.24, 1.32), (1.25, 1.13, 0.62), "Shin_" + side, 1)
    block(
        "Thigh." + side,
        (s * 1.05, 0.10, 1.76),
        (1.28, 1.30, 0.90),
        "Thigh_" + side,
        2,
        rot=(0, -s * 0.13, 0),
    )
    block(
        "Hip plate." + side,
        (s * 0.98, -0.66, 2.10),
        (1.52, 0.62, 0.57),
        "Body",
        1,
        rot=(0, -s * 0.24, 0),
    )
    block(
        "Shoulder core." + side,
        (s * 2.07, 0.02, 4.33),
        (1.54, 1.92, 1.65),
        "Shoulder_" + side,
        2,
        rot=(0, s * 0.16, 0),
        bevel=0.26,
    )
    block(
        "Shoulder mantle." + side,
        (s * 1.83, -0.76, 4.59),
        (1.08, 0.8, 1.64),
        "Shoulder_" + side,
        1,
        rot=(0, s * 0.3, 0),
        bevel=0.18,
    )
    block(
        "Upper arm." + side,
        (s * 2.78, 0.10, 3.67),
        (1.36, 1.57, 1.35),
        "UpperArm_" + side,
        0,
        rot=(0, s * 0.14, 0),
        bevel=0.24,
    )
    block("Elbow." + side, (s * 2.96, 0.08, 3.09), (1.10, 1.24, 0.67), "Forearm_" + side, 2)
    block(
        "Gauntlet." + side,
        (s * 3.18, -0.21, 2.13),
        (1.89, 1.91, 1.94),
        "Forearm_" + side,
        0,
        rot=(0, s * 0.13, -s * 0.045),
        bevel=0.29,
    )
    block(
        "Gauntlet face." + side,
        (s * 3.17, -1.10, 2.43),
        (1.63, 0.30, 1.20),
        "Forearm_" + side,
        1,
        rot=(0.12, s * 0.10, 0),
    )
    block(
        "Palm." + side, (s * 3.22, -0.52, 1.12), (1.16, 1.24, 0.65), "Hand_" + side, 2, bevel=0.17
    )
    for j in range(3):
        block(
            "Knuckle." + side + str(j),
            (s * 3.22 + (j - 1) * 0.34, -1.06, 0.99),
            (0.35, 0.56, 0.46),
            "Hand_" + side,
            0,
            rot=(0.1, 0, 0),
            bevel=0.08,
        )
    block(
        "Thumb." + side,
        (s * 2.63, -0.70, 1.17),
        (0.42, 0.72, 0.56),
        "Hand_" + side,
        1,
        rot=(0, s * 0.23, 0),
        bevel=0.09,
    )
    crystal(
        "Shoulder lance." + side,
        (s * 2.05, 0.0, 4.94),
        0.92,
        2.18 if s < 0 else 2.46,
        "Shoulder_" + side,
        s * 0.36,
    )
    crystal(
        "Outer shoulder thorn." + side,
        (s * 2.86, 0.02, 4.16),
        0.72,
        1.62,
        "UpperArm_" + side,
        s * 0.61,
    )
    crystal(
        "Rear shoulder thorn." + side,
        (s * 2.17, 0.76, 4.57),
        0.77,
        1.74,
        "Shoulder_" + side,
        s * 0.25,
    )
    crystal(
        "Wrist splinter." + side, (s * 3.57, 0.11, 2.76), 0.44, 0.89, "Forearm_" + side, s * 0.50
    )
    for j, z in enumerate([2.66, 3.46, 4.16]):
        block(
            "Chest plate." + side + str(j),
            (s * (0.77 if j < 2 else 0.80), -0.84, z),
            (1.5, 0.68, 0.92),
            "Body",
            j % 2,
            rot=(0, -s * (0.12 if j == 2 else 0.04), s * 0.025),
            bevel=0.16,
        )
    block(
        "Collar." + side,
        (s * 0.71, -0.64, 4.56),
        (1.26, 0.87, 0.55),
        "Body",
        1,
        rot=(0, s * 0.15, 0),
    )
    for j in range(3):
        block(
            "Back armor." + side + str(j),
            (s * 0.79, 0.99, 2.66 + j * 0.82),
            (1.65, 0.52, 0.89),
            "Body",
            j % 3,
            rot=(0, s * 0.1, 0),
        )
    crystal(
        "Dorsal crown." + side,
        (s * 0.88, 0.55, 4.70),
        0.85,
        3.20 if s > 0 else 2.98,
        "Body",
        s * 0.24,
    )
    crystal("Back spine." + side, (s * 1.01, 1.10, 3.71), 0.64, 1.61, "Body", s * 0.34)

socket = tag(gem("Heart socket", (0, -1.235, 3.31), 1.56, 2.0, 0.42, "Torso"), "Body")
socket.data.materials.clear()
socket.data.materials.append(dark)
for p in socket.data.polygons:
    p.material_index = 0
heart = tag(gem("Heart crystal", (0, -1.51, 3.35), 1.25, 1.73, 0.70), "Body", True)
for p in heart.data.polygons:
    p.material_index = R.choices([0, 1, 2, 3], [5, 2, 1, 2])[0]
warm = material("CE Ember seams", (0.75, 0.22, 0.025), 0.5, 0.8)
for s in [-1, 1]:
    for z in [2.84, 3.65, 4.0]:
        tag(
            line_mesh(
                "CE Ember fissure",
                [(s * 0.56, -1.20, z), (s * 0.96, -1.20, z - 0.11), (s * 1.42, -1.12, z - 0.01)],
                0.018,
                groups["Torso"],
                warm,
            ),
            "Body",
            True,
        )
block("Face recess", (0, -0.40, 4.95), (1.72, 1.13, 0.92), "Head", 2, bevel=0.2)
for side, s in [("R", -1), ("L", 1)]:
    block(
        "Temple." + side,
        (s * 0.72, -0.42, 5.13),
        (0.49, 1.08, 0.91),
        "Head",
        0,
        rot=(0, s * 0.14, 0),
    )
    block(
        "Brow." + side,
        (s * 0.43, -0.89, 5.30),
        (0.86, 0.49, 0.40),
        "Head",
        1,
        rot=(0, -s * 0.32, 0),
        bevel=0.08,
    )
    ob = tag(gem("Eye." + side, (s * 0.43, -1.01, 5.04), 0.44, 0.39, 0.20, "Head"), "Head", True)
    ob.data.materials.clear()
    ob.data.materials.append(eye)
    for p in ob.data.polygons:
        p.material_index = 0
    crystal("Temple thorn." + side, (s * 0.78, -0.16, 5.33), 0.37, 0.81, "Head", s * 0.7)
block("Crown stone", (0, -0.16, 5.43), (1.49, 1.29, 0.81), "Head", 1, bevel=0.22)
# A wedge-shaped brow/nose creates the hostile V silhouette.
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=(0, -0.94, 5.26))
ob = bpy.context.object
ob.name = "CE Forehead keystone"
move(ob, groups["Head"])
ob.scale = (0.47, 0.42, 0.75)
ob.data.materials.append(stones[1])
tag(ob, "Head")
crystal("Central crown", (0, 0.23, 5.63), 0.62, 1.50, "Head", -0.12)
for side, s in [("R", -1), ("L", 1)]:
    for i in range(9):
        bpy.ops.mesh.primitive_ico_sphere_add(
            subdivisions=1,
            radius=1,
            location=(
                s * 2.42 + R.uniform(-0.35, 0.3),
                -0.65 + R.uniform(-0.24, 0.13),
                4.18 + R.uniform(-0.1, 0.1),
            ),
        )
        ob = bpy.context.object
        ob.name = "CE Moss." + side
        move(ob, groups["Moss"])
        ob.scale = (R.uniform(0.06, 0.14), 0.04, R.uniform(0.03, 0.06))
        ob.data.materials.append(R.choice(mossm))
        tag(ob, "Shoulder_" + side)
bpy.context.view_layer.update()
# Truly level soles, no hovering caused by chipped bottom vertices.
for ob in pieces:
    if ob["Bone"].startswith("Foot"):
        for v in ob.data.vertices:
            co = ob.matrix_world @ v.co
            if co.z < 0.11:
                co.z = 0
                v.co = ob.matrix_world.inverted() @ co

# Stage and cameras never enter the exported model.
floor = material("Studio charcoal", (0.055, 0.062, 0.078), 0.9)
bpy.ops.mesh.primitive_plane_add(size=200)
ob = bpy.context.object
ob.name = "Studio floor"
move(ob, stage)
ob.location.z = -0.025
ob.data.materials.append(floor)
world = bpy.data.worlds.new("CE World")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.18, 0.24, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.5


def aim(ob, point):
    ob.rotation_euler = (Vector(point) - ob.location).to_track_quat("-Z", "Y").to_euler()


for name, loc, power, size, color in [
    ("Key", (-6, -9, 12), 1900, 8, (0.91, 0.90, 1)),
    ("Fill", (7, -5, 7), 1300, 7, (0.66, 0.73, 1)),
    ("Rim", (2, 5, 11), 2300, 5, (1, 0.48, 0.19)),
]:
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.shape = "DISK"
    data.size = size
    data.color = color
    ob = bpy.data.objects.new(name, data)
    stage.objects.link(ob)
    ob.location = loc
    aim(ob, (0, 0, 3.5))


def camera(name, loc, scale, target=(0, 0, 3.6)):
    data = bpy.data.cameras.new(name)
    ob = bpy.data.objects.new(name, data)
    stage.objects.link(ob)
    ob.location = loc
    aim(ob, target)
    data.type = "ORTHO"
    data.ortho_scale = scale
    return ob


hero = camera("Hero", (10, -25, 12), 11.3)
front = camera("Front", (0, -27, 8.5), 11)
rear = camera("Rear", (-11, 24, 12), 11.7)
scene.camera = hero
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x = 1000
scene.render.resolution_y = 1000
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.render.fps = 30
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "CrystalElemental.blend"))
for cam, label in (
    [] if "--skip-renders" in sys.argv else [(hero, "Hero"), (front, "Front"), (rear, "Rear")]
):
    scene.camera = cam
    scene.render.filepath = os.path.join(OUT, "CrystalElemental_" + label + ".png")
    bpy.ops.render.render(write_still=True)

# Consolidate a copy of the parts, preserving exact rigid weights and a small color atlas.
source_scene = scene
scene = bpy.data.scenes.new("Crystal Elemental | Animated")
bpy.context.window.scene = scene
scene.world = world
scene.render.fps = 30
scene.unit_settings.system = "METRIC"
for ob in stage.objects:
    scene.collection.objects.link(ob)
scene.camera = hero
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
clones = []
for ob in pieces:
    cp = ob.copy()
    cp.data = ob.data.copy()
    scene.collection.objects.link(cp)
    cp.vertex_groups.clear()
    cp.vertex_groups.new(name=ob["Bone"]).add(list(range(len(cp.data.vertices))), 1, "REPLACE")
    clones.append(cp)
bpy.ops.object.select_all(action="DESELECT")
for ob in clones:
    ob.select_set(True)
bpy.context.view_layer.objects.active = clones[0]
bpy.ops.object.join()
mesh = bpy.context.object
mesh.name = "CrystalElementalMesh"
scene.cursor.location = (0, 0, 0)
bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
mod = mesh.modifiers.new("Triangulated facets", "TRIANGULATE")
bpy.ops.object.modifier_apply(modifier=mod.name)
oldmats = list(mesh.data.materials)
uv = (
    mesh.data.uv_layers.new(name="UVMap") if not mesh.data.uv_layers else mesh.data.uv_layers.active
)
palette = []
for m in oldmats:
    palette.append(tuple(m.diffuse_color))
size = 512
tile = 32
cells = size // tile
pixels = np.zeros((size, size, 4), dtype=np.float32)
pixels[:, :, 3] = 1
for i, c in enumerate(palette):
    y = (i // cells) * tile
    x = (i % cells) * tile
    pixels[y : y + tile, x : x + tile] = c
atlas = bpy.data.images.new("CrystalElemental_Color", width=size, height=size, alpha=False)
atlas.pixels.foreach_set(pixels.ravel())
atlas.filepath_raw = os.path.join(OUT, "CrystalElemental_Color.png")
atlas.file_format = "PNG"
atlas.save()
atlas.pack()
vc = mesh.data.color_attributes.new(name="PreviewColor", type="FLOAT_COLOR", domain="CORNER")
energy_loops = []
basecolors = []
polygon_materials = []
for p in mesh.data.polygons:
    i = p.material_index
    mat = oldmats[i]
    isenergy = "facet" in mat.name or "eyes" in mat.name or "Ember" in mat.name
    for j, li in enumerate(p.loop_indices):
        # Non-zero area UVs live inside padded constant-color swatches.
        dx, dy = [(0.25, 0.25), (0.75, 0.25), (0.50, 0.75)][j % 3]
        uv.data[li].uv = (((i % cells) + dx) / cells, ((i // cells) + dy) / cells)
        vc.data[li].color = palette[i]
        basecolors.append((li, palette[i]))
        if isenergy:
            energy_loops.append(li)
    polygon_materials.append(1 if isenergy else 0)
mesh.data.materials.clear()
for name, rough, em in [("Obsidian", 0.85, 0), ("Crystal", 0.24, 0.5)]:
    m = material("CE " + name + " atlas", (0.4, 0.4, 0.4), rough, em)
    n = m.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = atlas
    p = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(n.outputs["Color"], p.inputs["Base Color"])
    if em:
        m.node_tree.links.new(n.outputs["Color"], p.inputs["Emission Color"])
    mesh.data.materials.append(m)
for p, index in zip(mesh.data.polygons, polygon_materials):
    p.material_index = index

arm = bpy.data.armatures.new("CrystalElementalSkeleton")
rig = bpy.data.objects.new("CrystalElementalRig", arm)
scene.collection.objects.link(rig)
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")


def bone(n, h, t, parent=None):
    b = arm.edit_bones.new(n)
    b.head = h
    b.tail = t
    if parent:
        b.parent = arm.edit_bones[parent]
    b.use_connect = False


bone("Root", (0, 0, 0), (0, 0, 0.4))
bodycenter = Vector((0, 0, 2.1))
headcenter = Vector((0, 0, 4.67))
bone("Body", bodycenter, (0, 0, 4.2), "Root")
bone("Head", headcenter, (0, 0, 5.55), "Body")
limbs = {}
legs = {}
for side, s in [("R", -1), ("L", 1)]:
    sh = Vector((s * 1.63, 0, 4.37))
    h = Vector((s * 2.56, 0.06, 4.03))
    e = Vector((s * 2.99, 0.03, 3.03))
    w = Vector((s * 3.22, -0.34, 1.35))
    bone("Shoulder_" + side, sh, h, "Body")
    bone("UpperArm_" + side, h, e, "Shoulder_" + side)
    bone("Forearm_" + side, e, w, "UpperArm_" + side)
    bone("Hand_" + side, w, (s * 3.22, -0.60, 0.89), "Forearm_" + side)
    limbs[side] = {"shoulder": sh, "upper": h, "elbow": e, "wrist": w}
    h = Vector((s * 1.05, 0.08, 2.12))
    k = Vector((s * 1.05, -0.09, 1.26))
    a = Vector((s * 1.05, 0.0, 0.4))
    bone("Thigh_" + side, h, k, "Root")
    bone("Shin_" + side, k, a, "Thigh_" + side)
    bone("Foot_" + side, a, a + Vector((0, -0.7, 0)), "Shin_" + side)
    legs[side] = {"hip": h, "knee": k, "ankle": a}
bpy.ops.object.mode_set(mode="OBJECT")
mesh.parent = rig
mod = mesh.modifiers.new("Rigid stone skin", "ARMATURE")
mod.object = rig
for p in rig.pose.bones:
    p.rotation_mode = "QUATERNION"
rest = {b.name: b.matrix_local.copy() for b in arm.bones}
inv = {n: m.inverted() for n, m in rest.items()}
parents = {b.name: b.parent.name if b.parent else None for b in arm.bones}
weights = {g.name: [] for g in mesh.vertex_groups}
for v in mesh.data.vertices:
    assert len(v.groups) == 1 and abs(v.groups[0].weight - 1) < 1e-6
    weights[mesh.vertex_groups[v.groups[0].group].name].append(v.index)
coords = {
    n: np.array([list(mesh.data.vertices[i].co) + [1] for i in ids])
    for n, ids in weights.items()
    if ids
}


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
    d = legs[side]
    h = delta @ d["hip"]
    v = target - h
    distance = v.length
    l1 = (d["knee"] - d["hip"]).length
    l2 = (d["ankle"] - d["knee"]).length
    safe = min(l1 + l2 - 0.00001, max(abs(l1 - l2) + 0.00001, distance))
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
        "Foot_" + side: tr(a - d["ankle"]) @ rest["Foot_" + side],
    }, abs(distance - safe)


def arm_target(side, delta, target, bend=0.40):
    # Two-bone arm solution with the elbow outboard, baked to portable transforms.
    d = limbs[side]
    s = -1 if side == "R" else 1
    protract = max(0, min(1, (2.0 - s * target[0]) / 2.0))
    shoulder = delta @ around(d["shoulder"], rot(0, 0, -s * 48 * protract))
    h = shoulder @ d["upper"]
    w = delta @ Vector(target)
    v = w - h
    distance = v.length
    l1 = (d["elbow"] - d["upper"]).length
    l2 = (d["wrist"] - d["elbow"]).length
    safe = min(l1 + l2 - 0.00001, max(abs(l1 - l2) + 0.00001, distance))
    direction = v.normalized()
    pole = Vector((-1 if side == "R" else 1, bend, -0.25))
    pole -= direction * pole.dot(direction)
    pole.normalize()
    along = (l1 * l1 - l2 * l2 + safe * safe) / (2 * safe)
    e = h + direction * along + pole * math.sqrt(max(0, l1 * l1 - along * along))
    w = h + direction * safe
    upper = segment("UpperArm_" + side, h, e)
    fore = segment("Forearm_" + side, e, w)
    return {
        "Shoulder_" + side: shoulder @ rest["Shoulder_" + side],
        "UpperArm_" + side: upper,
        "Forearm_" + side: fore,
        "Hand_" + side: fore @ inv["Forearm_" + side] @ rest["Hand_" + side],
    }


SPECS = {
    "Idle": 121,
    "Rise": 121,
    "CombatIdle": 91,
    "Walk": 85,
    "Attack1": 55,
    "Attack2": 55,
    "Attack3": 61,
    "Attack4": 109,
    "bean": 181,
    "Death": 181,
}
STAND = [0, 0, 0, 0, 0, -2.86, -0.60, 1.68, 2.86, -0.60, 1.68, 0, 0]
# body pitch, yaw, roll, drop, forward; two wrist targets; head pitch/yaw.
KNEEL = [8, 0, 0, -0.87, 0.08, -1.92, -1.42, 1.90, 2.72, -0.49, 1.93, -8, 0]
LINK12 = [5, 14, 0, -0.06, 0, 0.16, -2.13, 3.70, 2.70, -0.70, 2.15, -2, -10]
LINK23 = [5, -14, 0, -0.07, 0, -2.66, -0.65, 2.10, -0.16, -2.13, 3.65, -2, 10]
LINK34 = [7, 16, 0, -0.12, 0, 0.24, -2.10, 3.60, 2.4, -0.70, 2.35, -3, -12]
CROSS = [-5, 0, 0, -0.16, 0, 0.72, -1.76, 4.16, -0.55, -2.75, 3.48, 5, 0]
TABLES = {
    "Rise": [
        (1, KNEEL),
        (14, KNEEL),
        (49, [-5, 0, 0, -0.08, 0, -2.6, -0.9, 2.5, 2.6, -0.9, 2.5, 5, 0]),
        (65, [-3, 0, 0, 0, 0, -1.7, -1.50, 3.4, 1.7, -1.50, 3.4, 3, 0]),
        (74, [4, 0, 0, -0.10, 0, -0.62, -2.1, 3.48, 0.62, -2.1, 3.48, -4, 0]),
        (79, [2, 0, 0, -0.05, 0, -0.79, -2.1, 3.48, 0.79, -2.1, 3.48, -2, 0]),
        (85, [3, 0, 0, -0.07, 0, -0.64, -2.1, 3.48, 0.64, -2.1, 3.48, -3, 0]),
        (112, STAND),
        (121, STAND),
    ],
    "Attack1": [
        (1, STAND),
        (19, [-7, 23, -3, -0.08, 0, -2.3, 0.48, 3.9, 2.1, -1.1, 2.6, 4, -15]),
        (27, LINK12),
        (33, LINK12),
        (55, LINK12),
    ],
    "Attack2": [
        (1, LINK12),
        (19, [-8, -24, 3, -0.10, 0, -2.1, -1.1, 2.6, 2.3, 0.48, 3.9, 4, 15]),
        (27, LINK23),
        (34, LINK23),
        (55, LINK23),
    ],
    "Attack3": [
        (1, LINK23),
        (22, [-9, 28, -4, -0.15, 0, -2.05, 0.65, 4.1, 2.1, -1.0, 2.8, 5, -19]),
        (31, LINK34),
        (38, LINK34),
        (61, LINK34),
    ],
    "Attack4": [
        (1, LINK34),
        (42, [-14, 36, -7, -0.38, -0.12, -2.5, 0.85, 4.28, 1.9, -1.2, 2.75, 10, -24]),
        (58, [-16, 40, -8, -0.42, -0.15, -2.5, 0.9, 4.30, 1.9, -1.2, 2.75, 10, -27]),
        (65, [22, -28, 5, -0.30, 0.44, 0.2, -2.18, 3.55, 2.4, -0.60, 2.13, -10, 20]),
        (70, [25, -31, 5, -0.33, 0.48, 0.35, -2.08, 3.3, 2.55, -0.6, 2, -12, 23]),
        (79, [13, -17, 2, -0.23, 0.28, -0.30, -2.13, 3.20, 2.65, -0.6, 1.9, -6, 13]),
        (102, STAND),
        (109, STAND),
    ],
    "bean": [
        (1, STAND),
        (24, CROSS),
        (106, CROSS),
        (112, [-13, 0, 0, -0.22, 0, -3.15, 0.55, 2.68, 3.15, 0.55, 2.68, 9, 0]),
        (143, [-10, 0, 0, -0.19, 0, -3.15, 0.55, 2.68, 3.15, 0.55, 2.68, 8, 0]),
        (154, [-6, 0, 0, -0.1, 0, -3, 0.15, 2.2, 3, 0.15, 2.2, 5, 0]),
        (175, STAND),
        (181, STAND),
    ],
    "Death": [
        (1, STAND),
        (20, [8, 0, 0, -0.12, 0, -2.4, -1.25, 1.95, 2.4, -1.25, 1.95, 7, 0]),
        (45, [29, 0, 0, -0.35, 0, -2.1, -1.85, 2.30, 2.1, -1.85, 2.30, 16, 0]),
        (65, [29, 0, 0, -0.35, 0, -2.1, -1.85, 2.30, 2.1, -1.85, 2.30, 16, 0]),
        (82, [15, 0, 0, -0.32, 0, -2.4, -1.3, 2, 2.4, -1.3, 2, -17, 0]),
        (94, [15, 0, 0, -0.32, 0, -2.4, -1.3, 2, 2.4, -1.3, 2, -17, 0]),
        (117, [84, 0, 0, -0.69, 0.3, -2.80, -0.10, 1.8, 2.80, -0.1, 1.8, -4, 0]),
        (123, [79, 0, 0, -0.64, 0.30, -2.85, -0.10, 1.8, 2.85, -0.1, 1.8, -4, 0]),
        (134, [84, 0, 0, -0.69, 0.3, -2.8, -0.1, 1.8, 2.8, -0.1, 1.8, -4, 0]),
        (181, [84, 0, 0, -0.69, 0.3, -2.8, -0.1, 1.8, 2.8, -0.1, 1.8, -4, 0]),
    ],
}

# Authored hinge rotations replace target solving for combat. Each elbow and
# wrist inherits its parent transform, so the forearm cannot flip independently.
FK_REST = (0, 0, 0, 0, 0, 0)
FK_HIT_R = (-52, 48, 0, -20, -8, -27)
FK_HIT_L = (-20, 8, -27, -52, -48, 0)
FK_HIT_R3 = (-57, 52, 2, -22, -10, -29)
FK_CROSS = (-42, 61, -12, -34, -67, -22)
FK_TABLES = {
    "Attack1": [
        (1, FK_REST),
        (19, (-20, -12, -35, -20, -8, -27)),
        (27, FK_HIT_R),
        (33, FK_HIT_R),
        (55, FK_HIT_R),
    ],
    "Attack2": [
        (1, FK_HIT_R),
        (19, (-20, 8, -27, -20, 12, -35)),
        (27, FK_HIT_L),
        (34, FK_HIT_L),
        (55, FK_HIT_L),
    ],
    "Attack3": [
        (1, FK_HIT_L),
        (22, (-24, -15, -38, -22, -8, -29)),
        (31, FK_HIT_R3),
        (38, FK_HIT_R3),
        (61, FK_HIT_R3),
    ],
    "Attack4": [
        (1, FK_HIT_R3),
        (42, (-18, -17, -42, -26, -10, -30)),
        (58, (-18, -17, -42, -26, -10, -30)),
        (65, (-60, 59, 4, -20, -9, -24)),
        (70, (-62, 61, 4, -18, -9, -22)),
        (79, (-44, 32, -12, -16, -6, -20)),
        (102, FK_REST),
        (109, FK_REST),
    ],
    "bean": [
        (1, FK_REST),
        (24, FK_CROSS),
        (106, FK_CROSS),
        (112, (18, -12, -18, 18, 12, -18)),
        (143, (18, -12, -18, 18, 12, -18)),
        (154, (8, -6, -12, 8, 6, -12)),
        (175, FK_REST),
        (181, FK_REST),
    ],
    "Death": [
        (1, FK_REST),
        (20, (-12, 0, -18, -8, 0, -12)),
        (45, (-40, 12, -28, -14, -5, -18)),
        (65, (-48, 4, -8, -14, -5, -18)),
        (82, (-58, 3, 0, -10, -5, -15)),
        (94, (-56, 3, 0, -8, -5, -12)),
        (117, (10, 8, 0, 14, -8, 0)),
        (123, (12, 8, 0, 16, -8, 0)),
        (134, (14, 8, 0, 18, -8, 0)),
        (181, (14, 8, 0, 18, -8, 0)),
    ],
}


def fk_arms(delta, values):
    result = {}
    for side, index in [("R", 0), ("L", 3)]:
        neutral = arm_target(side, Matrix.Identity(4), STAND[5:8] if side == "R" else STAND[8:11])
        pitch, yaw, elbow = values[index : index + 3]
        upper = around(neutral["UpperArm_" + side].translation, rot(pitch, 0, yaw))
        fore = upper @ around(neutral["Forearm_" + side].translation, rot(elbow))
        result["Shoulder_" + side] = delta @ neutral["Shoulder_" + side]
        result["UpperArm_" + side] = delta @ upper @ neutral["UpperArm_" + side]
        result["Forearm_" + side] = delta @ fore @ neutral["Forearm_" + side]
        result["Hand_" + side] = delta @ fore @ neutral["Hand_" + side]
    return result


# Torso winds away from the striking side, then drives that shoulder forward.
for attack, frames in [
    ("Attack1", {19}),
    ("Attack2", {19}),
    ("Attack3", {22}),
    ("Attack4", {42, 58, 65, 70, 79}),
]:
    for frame, pose in TABLES[attack]:
        if frame in frames:
            pose[1] *= -1
            pose[12] *= -1
            if attack == "Attack4":
                pose[1] *= 0.65
                pose[12] *= 0.65


def energy_for(name, f):
    if name == "Death":
        return curve(f, [(1, 1), (82, 0.9), (110, 0.5), (147, 0), (181, 0)])
    if name == "bean":
        return curve(f, [(1, 1), (24, 1.2), (106, 3.8), (112, 4.5), (143, 3), (160, 1), (181, 1)])
    return 1


def pose_for(name, f, end):
    phase = math.tau * (f - 1) / (end - 1)
    p = STAND.copy()
    feet = {s: d["ankle"].copy() for s, d in legs.items()}
    if name in TABLES:
        p = [curve(f, [(t, v[i]) for t, v in TABLES[name]]) for i in range(13)]
    kneel = (
        1
        if name == "Idle"
        else curve(f, [(1, 1), (14, 1), (56, 0), (121, 0)]) if name == "Rise" else 0
    )
    if name == "Idle":
        p = KNEEL.copy()
        p[0] += 0.32 * math.sin(phase)
        p[11] -= 0.32 * math.sin(phase)
    elif name == "CombatIdle":
        p[0] = 0.45 * math.sin(phase)
        p[11] = -0.45 * math.sin(phase)
        p[2] = 0.23 * math.sin(phase)
    elif name == "Walk":
        p[0] = 2 + 0.6 * math.sin(phase * 2)
        p[2] = 1.6 * math.sin(phase)
        p[3] = -0.09 + 0.025 * math.cos(phase * 2)
        p[6] += 0.24 * math.sin(phase)
        p[9] -= 0.24 * math.sin(phase)
        p[11] = -p[0] * 0.5
        for s in feet:
            t = ((f - 1) / (end - 1) + (0 if s == "L" else 0.5)) % 1
            if t < 0.62:
                travel = -0.30 + 0.60 * t / 0.62
                lift = 0
            else:
                q = (t - 0.62) / 0.38
                travel = 0.30 - 0.60 * ease(q)
                lift = 0.19 * math.sin(math.pi * q) ** 2
            feet[s].y += travel
            feet[s].z += lift
    elif name == "bean":
        amp = curve(
            f,
            [(1, 0), (24, 0.4), (95, 1.1), (106, 1.3), (112, 0.5), (142, 0.65), (156, 0), (181, 0)],
        )
        p[0] += amp * math.sin((f - 1) * 0.60)
        p[2] += amp * 0.7 * math.sin((f - 1) * 0.44)
    feet["R"].y -= 0.42 * kneel
    feet["L"].y += 0.60 * kneel
    offset = Vector((0, -p[4], p[3]))
    delta = tr(offset) @ around(bodycenter, rot(p[0], p[2], p[1]))
    desired = {
        "Root": rest["Root"].copy(),
        "Body": delta @ rest["Body"],
        "Head": delta @ around(headcenter, rot(p[11], 0, p[12])) @ rest["Head"],
    }
    if name in FK_TABLES:
        values = [curve(f, [(t, v[i]) for t, v in FK_TABLES[name]]) for i in range(6)]
        if name == "Death":
            tremor = curve(f, [(1, 0), (45, 0), (65, 1), (88, 1), (102, 0), (181, 0)])
            values[0] += 1.35 * tremor * math.sin(f * 0.48)
            values[1] += 0.85 * tremor * math.sin(f * 0.37)
        desired.update(fk_arms(delta, values))
    else:
        for s, idx in [("R", 5), ("L", 8)]:
            desired.update(arm_target(s, delta, p[idx : idx + 3]))
    clamp = 0
    for s in feet:
        poses, error = leg_pose(s, tr(offset), feet[s])
        desired.update(poses)
        clamp = max(clamp, error)
    if name == "Death":
        fall = curve(f, [(1, 0), (94, 0), (117, 1), (123, 0.95), (134, 1), (181, 1)])
        for side, s in [("R", -1), ("L", 1)]:
            d = legs[side]
            hip = delta @ d["hip"]
            # The thighs follow the pelvis; knees buckle and shins trail back.
            # Final leg segments lie near-horizontal rather than standing under
            # the fallen torso. The feet roll outward with relaxed ankles.
            knee = Vector((s * 1.13, hip.y + 0.54, 0.82))
            ankle = Vector((s * 1.28, hip.y + 1.35, 0.38))
            fallen = {
                "Thigh_" + side: segment("Thigh_" + side, hip, knee),
                "Shin_" + side: segment("Shin_" + side, knee, ankle),
                "Foot_"
                + side: tr(ankle - d["ankle"])
                @ around(d["ankle"], rot(0, s * 14, s * 10))
                @ rest["Foot_" + side],
            }
            for n, m in fallen.items():
                a = desired[n]
                desired[n] = (
                    tr(a.translation.lerp(m.translation, fall))
                    @ a.to_quaternion().slerp(m.to_quaternion(), fall).to_matrix().to_4x4()
                )
    if kneel:
        # Rear leg folds onto its knee, with toes trailing behind. Blend the
        # solved transforms into this authored kneeling support during Rise.
        s = "L"
        d = legs[s]
        h = tr(offset) @ d["hip"]
        knee = Vector((1.05, -0.44, 0.74))
        ankle = Vector((1.05, 0.42, 0.91))
        rear = {
            "Thigh_L": segment("Thigh_L", h, knee),
            "Shin_L": segment("Shin_L", knee, ankle),
            "Foot_L": tr(ankle - d["ankle"]) @ around(d["ankle"], rot(-90)) @ rest["Foot_L"],
        }
        for n, m in rear.items():
            a = desired[n]
            qa = a.to_quaternion()
            qb = m.to_quaternion()
            desired[n] = (
                tr(a.translation.lerp(m.translation, kneel))
                @ qa.slerp(qb, kneel).to_matrix().to_4x4()
            )
    return desired, clamp


def minimum(desired, names=None):
    return min(
        float(np.min(coords[n] @ np.array(desired[n] @ inv[n])[2, :]))
        for n in (names or coords)
        if n in coords
    )


def error(a, b):
    return max(abs(a[n][i][j] - b[n][i][j]) for n in rest for i in range(4) for j in range(4))


rig.animation_data_create()
rig["Energy"] = 1.0
# Material drivers make the darkening visible in the editable blend and renders.
crystalmat = mesh.data.materials[1]
pnode = crystalmat.node_tree.nodes["Principled BSDF"]
fc = pnode.inputs["Emission Strength"].driver_add("default_value")
d = fc.driver
d.expression = "power * 0.6"
v = d.variables.new()
v.name = "power"
v.targets[0].id = rig
v.targets[0].data_path = '["Energy"]'
# Multiply texture color so extinguished crystals remain dark even under studio light.
mix = crystalmat.node_tree.nodes.new("ShaderNodeMixRGB")
mix.blend_type = "MULTIPLY"
mix.inputs[0].default_value = 1
tex = next(n for n in crystalmat.node_tree.nodes if n.type == "TEX_IMAGE")
crystalmat.node_tree.links.new(tex.outputs["Color"], mix.inputs[1])
crystalmat.node_tree.links.new(mix.outputs[0], pnode.inputs["Base Color"])
for i in range(3):
    fc = mix.inputs[2].driver_add("default_value", i)
    d = fc.driver
    d.expression = "0.035 + 0.965 * min(power, 1.0)"
    v = d.variables.new()
    v.name = "power"
    v.targets[0].id = rig
    v.targets[0].data_path = '["Energy"]'
events = {
    "Rise": {"HandClap": 74},
    "Attack1": {"Impact": 27},
    "Attack2": {"Impact": 27},
    "Attack3": {"Impact": 31},
    "Attack4": {"Windup": 42, "Impact": 65, "Recoil": 70},
    "bean": {"ChargeStart": 1, "Release": 106, "BeamEnd": 145},
    "Death": {"Bow": 45, "LastLook": 82, "FallImpact": 117, "Hold": 134, "CrystalsOff": 147},
}
report = {
    "bones": len(arm.bones),
    "triangles": len(mesh.data.polygons),
    "vertices": len(mesh.data.vertices),
    "source_pieces": len(pieces),
    "clips": {},
    "max_influences": 1,
    "unweighted_vertices": 0,
}
allposes = {}
metadata = {}
for name, end in SPECS.items():
    loop = name in ("Idle", "CombatIdle", "Walk")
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
        if name == "Death":
            settle = curve(f, [(1, 0), (94, 0), (117, 1), (123, 0.95), (134, 1), (181, 1)])
            for side in ("R", "L"):
                foot = "Foot_" + side
                shin = "Shin_" + side
                drop = max(0, minimum(desired, [foot])) * settle
                desired[foot] = tr((0, 0, -drop)) @ desired[foot]
                desired[shin] = segment(shin, desired[shin].translation, desired[foot].translation)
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
                for k in fc.keyframe_points:
                    k.interpolation = "LINEAR"
                fc.update()
    fc = action.fcurve_ensure_for_datablock(rig, '["Energy"]', index=0, group_name="VFX reference")
    fc.keyframe_points.add(end)
    fc.keyframe_points.foreach_set(
        "co", [v for f in range(1, end + 1) for v in (f, energy_for(name, f))]
    )
    for k in fc.keyframe_points:
        k.interpolation = "LINEAR"
    fc.update()
    for marker, frame in events.get(name, {}).items():
        action.pose_markers.new(marker).frame = frame
    action["Looped"] = loop
    action["DurationSeconds"] = (end - 1) / 30
    looperror = error(poses[0], poses[-1]) if loop else None
    assert looperror is None or looperror < 1e-5, (name, looperror)
    assert all(np.isfinite(np.array(m)).all() for pose in poses for m in pose.values())
    assert min(minimum(p) for p in poses) > -1e-5
    allposes[name] = poses
    report["clips"][name] = {
        "frames": [1, end],
        "seconds": (end - 1) / 30,
        "loop": loop,
        "loop_matrix_error": looperror,
        "max_ground_correction": max(corrections),
        "max_ik_clamp": max(clamps),
    }
    metadata[name] = {
        "frames": [1, end],
        "seconds": (end - 1) / 30,
        "looped": loop,
        "priority": "Idle" if "Idle" in name else "Movement" if name == "Walk" else "Action",
        "events": {
            m: {"frame": f, "seconds": (f - 1) / 30} for m, f in events.get(name, {}).items()
        },
    }
    track = rig.animation_data.nla_tracks.new()
    track.name = name + " (muted)"
    track.strips.new(name, 1, action)
    track.mute = True
report["transitions"] = {}
for a, b in [
    ("Idle", "Rise"),
    ("Rise", "CombatIdle"),
    ("CombatIdle", "Attack1"),
    ("Attack1", "Attack2"),
    ("Attack2", "Attack3"),
    ("Attack3", "Attack4"),
    ("Attack4", "CombatIdle"),
    ("CombatIdle", "bean"),
    ("bean", "CombatIdle"),
    ("CombatIdle", "Death"),
]:
    err = error(allposes[a][-1], allposes[b][0])
    report["transitions"][a + " -> " + b] = err
    assert err < 1e-5, (a, b, err)
report["death_hold_error"] = error(allposes["Death"][133], allposes["Death"][-1])
assert report["death_hold_error"] < 1e-5
report["revision"] = "Combat hinge chains; reaching hand and full leg collapse"
report["combat_max_frame_rotation_degrees"] = {}
for name in FK_TABLES:
    maximum = max(
        math.degrees(2 * math.acos(min(1, abs(a[n].to_quaternion().dot(b[n].to_quaternion())))))
        for a, b in zip(allposes[name], allposes[name][1:])
        for n in rest
        if "Arm_" in n or "Hand_" in n
    )
    report["combat_max_frame_rotation_degrees"][name] = maximum
    assert maximum < 35, (name, "discontinuous arm rotation", maximum)
report["death_feet_floor"] = {s: minimum(allposes["Death"][-1], ["Foot_" + s]) for s in ("R", "L")}
assert all(abs(z) < 1e-5 for z in report["death_feet_floor"].values())
report["death_shin_vertical_ratio"] = {}
for s in ("R", "L"):
    pose = allposes["Death"][-1]
    v = pose["Foot_" + s].translation - pose["Shin_" + s].translation
    report["death_shin_vertical_ratio"][s] = abs(v.z) / v.length
    assert abs(v.z) / v.length < 0.65, ("shin remains upright", s)
report["bean_charge_seconds"] = (events["bean"]["Release"] - events["bean"]["ChargeStart"]) / 30
assert report["bean_charge_seconds"] == 3.5
report["death_energy_final"] = energy_for("Death", 181)
assert report["death_energy_final"] == 0
report["degenerate_triangles"] = sum(p.area < 1e-9 for p in mesh.data.polygons)
assert report["degenerate_triangles"] == 0
rig["Actions"] = " | ".join(SPECS)
rig["FPS"] = 30
rig["FrontAxis"] = "-Y"
rig["WalkSpeedAuthoring"] = 0.6 / (2.8 * 0.62)
rig["AnimationGuide"] = (
    "Idle (kneeling) -> Rise -> CombatIdle/Walk -> Attack1/2/3/4 or bean; Death holds. Energy drives crystal material; not carried by FBX."
)
rig.animation_data.action = bpy.data.actions["Idle"]
rig.animation_data.action_slot = bpy.data.actions["Idle"].slots[0]
scene.frame_start = 1
scene.frame_end = 121
scene.frame_set(1)
scene.camera = hero
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x = 800
scene.render.resolution_y = 800
scene.render.resolution_percentage = 100
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.shading.type = "MATERIAL"
            area.spaces.active.overlay.show_extras = False
            area.spaces.active.region_3d.view_distance = 16
            area.spaces.active.region_3d.view_location = (0, 0, 3.0)
            area.spaces.active.region_3d.view_rotation = hero.rotation_euler.to_quaternion()
        elif area.type == "DOPESHEET_EDITOR":
            area.spaces.active.mode = "ACTION"
os.makedirs(os.path.join(OUT, "animations"), exist_ok=True)
for filename, data in [
    ("rig_validation.json", report),
    (
        "clips.json",
        {
            "fps": 30,
            "front": "-Y",
            "combo": ["Attack1", "Attack2", "Attack3", "Attack4"],
            "clips": metadata,
            "energy_curves": {
                n: [{"frame": f, "value": energy_for(n, f)} for f in range(1, SPECS[n] + 1)]
                for n in ["bean", "Death"]
            },
        },
    ),
]:
    with open(os.path.join(OUT, "animations", filename), "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
bpy.ops.wm.save_as_mainfile(
    filepath=os.path.join(OUT, "animations", "CrystalElemental_Animated.blend")
)
print("CRYSTAL_ELEMENTAL_VALIDATED", json.dumps(report))
