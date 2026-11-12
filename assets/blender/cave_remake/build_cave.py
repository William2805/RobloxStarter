import bpy, math, random, json, os
from mathutils import Vector

random.seed(73)
OUT = os.path.dirname(os.path.abspath(__file__))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
mats = {}
for name, col in {
    "Slate": (0.19, 0.235, 0.28, 1),
    "Rock": (0.25, 0.29, 0.34, 1),
    "Floor": (0.28, 0.30, 0.32, 1),
    "Ruin": (0.37, 0.35, 0.30, 1),
    "Crystal": (0.13, 0.63, 0.67, 1),
    "Amber": (0.95, 0.47, 0.12, 1),
}.items():
    m = bpy.data.materials.new(name)
    m.diffuse_color = col
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = col
    bs.inputs["Roughness"].default_value = 0.88
    if name in ("Crystal", "Amber"):
        bs.inputs["Emission Color"].default_value = col
        bs.inputs["Emission Strength"].default_value = 0.5
    mats[name] = m


def mesh(name, verts, faces, mat):
    # Design coordinates are Roblox X,Y,Z; Blender uses X,-Z,Y.
    data = bpy.data.meshes.new(name)
    data.from_pydata([(x, -z, y) for x, y, z in verts], [], faces)
    data.update()
    ob = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mats[mat])
    return ob


def rock(name, x, y, z, sx, sy, sz, mat="Rock", sub=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1, location=(x, -z, y))
    ob = bpy.context.object
    ob.name = name
    for v in ob.data.vertices:
        v.co *= random.uniform(0.87, 1.13)
    ob.scale = (sx, sz, sy)
    ob.rotation_euler = (
        random.uniform(-0.2, 0.2),
        random.uniform(-0.2, 0.2),
        random.uniform(-0.5, 0.5),
    )
    ob.data.materials.append(mats[mat])
    return ob


def cone(name, x, y, z, r, h, mat="Rock", down=False):
    bpy.ops.mesh.primitive_cone_add(
        vertices=5,
        radius1=r if not down else 0.05,
        radius2=0.05 if not down else r,
        depth=h,
        location=(x, -z, y + h / 2),
    )
    ob = bpy.context.object
    ob.name = name
    ob.rotation_euler = (
        random.uniform(-0.15, 0.15),
        random.uniform(-0.15, 0.15),
        random.random() * 3,
    )
    ob.data.materials.append(mats[mat])
    return ob


def width(z):
    if z > -198:
        return 16 + 1.0 * math.sin(z * 0.12)
    return 17 + 13 * max(0, math.sin(math.pi * min(1, (-z - 198) / 82)))


# Faceted inward-facing shell, with real holes at all three gameplay connectors.
stations = sorted(
    set(
        [
            -45,
            -50,
            -60,
            -70,
            -78,
            -92,
            -103,
            -114,
            -118,
            -132,
            -143,
            -150,
            -158,
            -172,
            -183,
            -194,
            -200,
            -210,
            -220,
            -230,
            -240,
            -250,
            -260,
            -270,
            -280,
        ]
    ),
    reverse=True,
)
angles = [0, 0.42, 0.84, 1.23, 1.57, 1.93, 2.30, 2.72, math.pi]
rings = []
for j, z in enumerate(stations):
    w = width(z)
    h = 17.5 + 1.4 * math.sin(z * 0.067)
    rings.append(
        [
            (
                math.cos(a) * w,
                math.sin(a) * h + (0.45 * math.sin(j * 4 + i) if i not in (0, 8) else 0),
                z,
            )
            for i, a in enumerate(angles)
        ]
    )
for j in range(len(stations) - 1):
    va = rings[j] + rings[j + 1]
    faces = []
    mid = (stations[j] + stations[j + 1]) / 2
    for i in range(8):
        if (i == 0 and -132 < mid < -118) or (i == 7 and (-92 < mid < -78 or -172 < mid < -158)):
            continue
        # Interior normals.
        faces.extend([(i, i + 9, i + 1), (i + 1, i + 9, i + 10)])
    mesh("Shell_%02d" % j, va, faces, "Slate")
# Final closure and wide, walkable floor.
mesh("Shell_End", rings[-1] + [(0, 0, -280)], [(9, i + 1, i) for i in range(8)], "Slate")
mesh(
    "Floor_Chamber",
    [
        (-33, -0.12, -198),
        (33, -0.12, -198),
        (33, -0.12, -281),
        (-33, -0.12, -281),
        (-33, -2, -198),
        (33, -2, -198),
        (33, -2, -281),
        (-33, -2, -281),
    ],
    [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)],
    "Floor",
)
# Layered walls and clustered scree: keep connector gaps and central travel lane clear.
for z in range(-52, -276, -9):
    for side in (-1, 1):
        if (side < 0 and (abs(z + 85) < 12 or abs(z + 165) < 12)) or (
            side > 0 and abs(z + 125) < 12
        ):
            continue
        w = width(z)
        rock(
            "Rock_Wall",
            side * (w - 0.3),
            4.5 + random.random() * 1.5,
            z,
            random.uniform(2.2, 3.2),
            random.uniform(5, 7),
            random.uniform(5, 7),
        )
        rock(
            "Rock_Scree",
            side * (w - 2),
            0.5,
            z + 2,
            random.uniform(1, 2.2),
            random.uniform(0.5, 1.1),
            random.uniform(1.5, 3),
        )
    if z % 3 == 0:
        cone(
            "Rock_Stalactite",
            random.choice([-1, 1]) * random.uniform(5, 10),
            12,
            z,
            random.uniform(0.6, 1.2),
            random.uniform(2, 4),
            down=True,
        )
# Tall asymmetrical landmark creates two usable routes in the expanded chamber.
rock("Spire_Center", 0, 6, -227, 4.6, 9, 5.5, sub=2)
rock("Spire_Foot", 1, 1.0, -227, 6.5, 1.4, 7.3)
cone("Spire_Tip", -1, 10, -228, 2.5, 6)
for z, side in [(-61, -1), (-97, 1), (-140, -1), (-181, 1), (-212, -1), (-238, 1), (-263, -1)]:
    x = side * (width(z) - 4)
    for k in range(4):
        cone(
            "Crystal_Cluster",
            x + random.uniform(-1.6, 1.6),
            0.1,
            z + random.uniform(-2, 2),
            random.uniform(0.3, 0.65),
            random.uniform(1.5, 3.6),
            "Crystal",
        )
    rock("Rock_CrystalBed", x, 0, z, 2.8, 0.5, 3)
# Broken sanctuary: restrained human-made forms embedded in natural stone.
for side in (-1, 1):
    for i in range(4 if side < 0 else 3):
        rock("Ruin_Pillar", side * 7, 1.1 + i * 2.1, -260, 1.8, 1.4, 1.7, "Ruin")
rock("Ruin_FallenLintel", 3, 1, -256, 4.4, 1.2, 1.5, "Ruin")
rock("Ruin_Altar", 0, 0.6, -268, 4, 0.7, 2.4, "Ruin")
for x in [-1, 0, 1]:
    cone("Amber_Altar", x, 1.2, -268, 0.22, 1.6, "Amber")
# Triangulate and consolidate by semantic/material category for cheap rendering/import.
groups = {}
for ob in list(bpy.context.scene.objects):
    if ob.type != "MESH":
        continue
    key = ob.name.split("_")[0]
    if key == "Shell":
        key = (
            "Shell_" + str(int(ob.name.split("_")[1]) // 6)
            if ob.name.split("_")[1].isdigit()
            else "Shell_End"
        )
    groups.setdefault(key, []).append(ob)
payload = []
for key, obs in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = key if "_" in key else key + "_Main"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mod = ob.modifiers.new("Triangulated", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier=mod.name)
    vertices = [[round(v.co.x, 4), round(v.co.z, 4), round(-v.co.y, 4)] for v in ob.data.vertices]
    tris = [list(p.vertices) for p in ob.data.polygons]
    color = list(ob.data.materials[0].diffuse_color)[:3]
    payload.append({"name": ob.name, "vertices": vertices, "triangles": tris, "color": color})
with open(os.path.join(OUT, "geometry.json"), "w") as f:
    json.dump(payload, f, separators=(",", ":"))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "CaveRemake.blend"))
bpy.ops.export_scene.fbx(
    filepath=os.path.join(OUT, "CaveRemake.fbx"),
    use_selection=False,
    object_types={"MESH"},
    axis_forward="-Z",
    axis_up="Y",
    add_leaf_bones=False,
)
with open(os.path.join(OUT, "validation.json"), "w") as f:
    json.dump(
        {
            "meshes": len(payload),
            "triangles": sum(len(o["triangles"]) for o in payload),
            "vertices": sum(len(o["vertices"]) for o in payload),
            "seed": 73,
        },
        f,
        indent=2,
    )
print("CAVE_EXPORT_COMPLETE", len(payload), sum(len(o["triangles"]) for o in payload))
