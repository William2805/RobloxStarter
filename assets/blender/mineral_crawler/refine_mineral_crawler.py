"""Visual refinement pass; run after build_mineral_crawler.py in the created scene."""

import bpy, bmesh, math, random, os
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
scene = bpy.data.scenes["Mineral Crawler | Concept"]
bpy.context.window.scene = scene

# Keep the stone midtones cool and visible under soft studio lights.
for name, factor in [
    ("Stone | cool granite", 0.66),
    ("Stone | light plane", 0.74),
    ("Stone | blue shadow", 0.60),
    ("Stone | worn pale edges", 0.80),
]:
    mat = bpy.data.materials["MC_" + name]
    mat.diffuse_color = (*(c * factor for c in mat.diffuse_color[:3]), 1)
    for node in mat.node_tree.nodes:
        if node.type == "VALTORGB":
            for e in node.color_ramp.elements:
                e.color = (*(c * factor for c in e.color[:3]), 1)
        if node.type == "BSDF_PRINCIPLED":
            node.inputs["Specular IOR Level"].default_value = 0.22
    # Narrower veins disappear into the broad planes instead of drawing a grid.
    for node in mat.node_tree.nodes:
        if node.type == "MATH" and node.operation == "GREATER_THAN":
            node.inputs[1].default_value = 0.64

colors = [
    (0.002, 0.32, 0.025),
    (0.007, 0.60, 0.024),
    (0.025, 0.85, 0.045),
    (0.20, 1, 0.08),
    (0.49, 1, 0.17),
    (0.002, 0.17, 0.04),
    (0.005, 0.47, 0.055),
]
for i, c in enumerate(colors):
    mat = bpy.data.materials["MC_Emerald facet %02d" % i]
    mat.diffuse_color = (*c, 1)
    p = mat.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*c, 1)
    p.inputs["Emission Color"].default_value = (*c, 1)
    p.inputs["Emission Strength"].default_value = 0.42
    p.inputs["Specular IOR Level"].default_value = 0.06
    p.inputs["Roughness"].default_value = 0.45
colors = [
    (0.28, 0.003, 0.028),
    (0.43, 0.006, 0.052),
    (0.64, 0.015, 0.076),
    (0.14, 0.002, 0.024),
    (0.49, 0.02, 0.083),
    (0.80, 0.035, 0.115),
]
for i, c in enumerate(colors):
    mat = bpy.data.materials["MC_Ruby facet %02d" % i]
    mat.diffuse_color = (*c, 1)
    p = mat.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*c, 1)
    p.inputs["Emission Color"].default_value = (*c, 1)
    p.inputs["Emission Strength"].default_value = 0.055
    p.inputs["Specular IOR Level"].default_value = 0.12
    p.inputs["Roughness"].default_value = 0.42

# Craggy, sloping boulder feet replace the construction-like rectangular blocks.
rng = random.Random(128)
for ob in list(bpy.data.collections["MC_02 Six Stone Limbs"].objects):
    if "boulder foot" in ob.name or "Rear - foot" in ob.name:
        old = ob.data
        dims = ob.dimensions.copy()
        x, y, z = dims.x * 0.5, dims.y * 0.5, dims.z
        v = []
        N = 7
        phase = rng.uniform(-0.2, 0.2)
        for level, scale in [(-0.40, 0.80), (-0.13, 1), (0.32, 0.77)]:
            for i in range(N):
                a = math.tau * i / N + phase
                rr = scale * rng.uniform(0.90, 1.08)
                v.append(
                    (
                        math.cos(a) * x * rr,
                        math.sin(a) * y * rr,
                        z * (level + rng.uniform(-0.045, 0.045)),
                    )
                )
        v.append((-0.11 * x, 0.07 * y, 0.59 * z))
        faces = [tuple(range(N - 1, -1, -1))]
        for k in range(2):
            faces.extend(
                [
                    (k * N + i, k * N + (i + 1) % N, (k + 1) * N + (i + 1) % N, (k + 1) * N + i)
                    for i in range(N)
                ]
            )
        faces.extend([(2 * N + i, 2 * N + (i + 1) % N, 3 * N) for i in range(N)])
        mesh = bpy.data.meshes.new(ob.name + " refined mesh")
        mesh.from_pydata(v, [], faces)
        mesh.update()
        for m in old.materials:
            mesh.materials.append(m)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bmesh.ops.bevel(
            bm, geom=list(bm.edges), offset=0.04, segments=1, affect="EDGES", material=3
        )
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        for p in mesh.polygons:
            if p.material_index != 3:
                p.material_index = 1 if p.normal.z > 0.5 else (2 if p.normal.z < 0 else 0)
        ob.data = mesh
    elif "angular toe" in ob.name:
        ob.scale = (0.83, 0.82, 0.70)
        ob.location.y += 0.07
    elif "broad shin" in ob.name or "tall outer slab" in ob.name:
        # Wedge-shaped slabs: taper toward the ground, offset individual top corners.
        zs = [v.co.z for v in ob.data.vertices]
        lo, hi = min(zs), max(zs)
        for v in ob.data.vertices:
            t = (v.co.z - lo) / (hi - lo)
            v.co.x *= 0.74 + 0.34 * t
            v.co.x += 0.055 * (t - 0.5)
        ob.data.update()

beak = bpy.data.objects["MC_Face - short mineral beak"]
beak.scale = (0.65, 0.7, 0.8)
beak.location.z -= 0.065
for side in ("left", "right"):
    ob = bpy.data.objects["MC_Face - lower " + side + " stone lobe"]
    ob.scale = (0.85, 0.9, 0.75)
    ob.location.z += 0.055

for ob in bpy.data.collections["MC_03 Mineral Crystals"].objects:
    if "Emerald cluster Rear L" in ob.name:
        ob.location.x -= 0.40
        ob.location.y -= 0.40
    elif "Emerald cluster Rear R" in ob.name:
        ob.location.x += 0.23
        ob.location.y -= 0.10
    elif "Emerald cluster Cheek" in ob.name:
        ob.location.z += 0.38
        ob.location.y -= 0.16

left = bpy.data.objects["MC_Rear armor L - tall slanted monolith"]
left.scale.z = 0.90
left.location.z -= 0.10
right = bpy.data.objects["MC_Rear armor R - compact monolith"]
right.scale.z = 0.94
right.location.z -= 0.04

# Lower, nearly frontal view, like the reference illustration.
cam = scene.camera
cam.location = (4.7, -16.4, 8.2)
cam.rotation_euler = (Vector((0, -0.1, 2.05)) - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = 9.85
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "Medium High Contrast"
scene.view_settings.exposure = -0.6
scene.view_settings.gamma = 1
scene.cycles.samples = 64
scene.render.resolution_x = 1400
scene.render.resolution_y = 1400
scene.render.filepath = os.path.join(OUT, "MineralCrawler_Hero.png")

# Put the lowest supporting vertex on the floor without flattening the feet.
bpy.context.view_layer.update()
col = bpy.data.collections["MC_CREATURE"]
low = min(
    (o.matrix_world @ v.co).z for o in col.all_objects if o.type == "MESH" for v in o.data.vertices
)
bpy.data.objects["MineralCrawler_ROOT"].location.z -= low
bpy.data.objects["MC_Studio Ground"].location.z = 0.065
for area in bpy.context.screen.areas:
    if area.type == "VIEW_3D":
        sp = area.spaces.active
        sp.region_3d.view_rotation = cam.rotation_euler.to_quaternion()
        sp.region_3d.view_distance = 12
        sp.region_3d.view_location = (0, 0, 2)
        sp.shading.type = "MATERIAL"
        sp.shading.studiolight_rotate_z = 0.55
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "MineralCrawler.blend"))
result = {"refined": True, "file": bpy.data.filepath}
