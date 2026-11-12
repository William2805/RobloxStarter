"""Final silhouette, contact and surface-mark cleanup after visual review."""

import bpy, bmesh, math, os
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT = os.path.dirname(os.path.abspath(__file__))
scene = bpy.data.scenes["Mineral Crawler | Concept"]
bpy.context.window.scene = scene

# Broad front facet, narrower side facets, shallow chipped crown.
ruby = bpy.data.objects["MC_Crown - central ruby monolith"]
cross = [
    (0.43, 0.20),
    (0.29, 0.33),
    (-0.29, 0.33),
    (-0.43, 0.20),
    (-0.43, -0.22),
    (-0.29, -0.36),
    (0.29, -0.36),
    (0.43, -0.22),
]
for k, (scale, z) in enumerate([(0.82, 0), (1, 0.22), (0.94, 1.79), (0.78, 1.96)]):
    for i, (x, y) in enumerate(cross):
        ruby.data.vertices[k * 8 + i].co = (x * scale, y * scale, z)
ruby.rotation_euler.z = math.radians(-6)
ruby.data.update()

head = bpy.data.objects["MC_Face - sculpted single stone"]
head.scale.z = 1.10
head.location.z -= 0.18
for ob in bpy.data.collections["MC_03 Mineral Crystals"].objects:
    if "Eye " in ob.name:
        ob.location.z -= 0.13
for ob in bpy.data.collections["MC_01 Stone Armor"].objects:
    if "stone setting" in ob.name:
        ob.location.z -= 0.13
    if "lower left stone lobe" in ob.name or "lower right stone lobe" in ob.name:
        ob.location.z -= 0.27
bpy.data.objects["MC_Face - short mineral beak"].location.z -= 0.12

# The small top facets of the feet should not have a pale triangulation grid.
for ob in bpy.data.collections["MC_02 Six Stone Limbs"].objects:
    if "boulder foot" in ob.name or "Rear - foot" in ob.name:
        for p in ob.data.polygons:
            if p.material_index == 3 and p.normal.z > 0.45:
                p.material_index = 1

# Reproject flecks onto the refined surfaces, so none float above resized armor.
bpy.context.view_layer.update()
verts = []
faces = []
for colname in ("MC_01 Stone Armor", "MC_02 Six Stone Limbs"):
    for ob in bpy.data.collections[colname].objects:
        if ob.type != "MESH":
            continue
        offset = len(verts)
        verts.extend([ob.matrix_world @ v.co for v in ob.data.vertices])
        faces.extend([tuple(i + offset for i in p.vertices) for p in ob.data.polygons])
tree = BVHTree.FromPolygons(verts, faces)
marks = bpy.data.objects["MC_Sparse mineral flakes and olive flecks"]
inverse = marks.matrix_world.inverted()
for p in marks.data.polygons:
    points = [marks.matrix_world @ marks.data.vertices[i].co for i in p.vertices]
    center = sum(points, Vector()) / len(points)
    nearest, normal, index, distance = tree.find_nearest(center)
    for index, point in zip(p.vertices, points):
        delta = point - center
        delta -= normal * delta.dot(normal)
        marks.data.vertices[index].co = inverse @ (nearest + normal * 0.002 + delta)
marks.data.update()

# Save a second inspection camera with full rear limb visibility.
camdata = scene.camera.data.copy()
camdata.name = "MC Rear inspection Camera"
rear = bpy.data.objects.new("MC Rear inspection Camera", camdata)
bpy.data.collections["MC_STUDIO - excluded from export"].objects.link(rear)
rear.location = (7.8, 12.2, 6.8)
rear.rotation_euler = (Vector((0, 0, 2)) - rear.location).to_track_quat("-Z", "Y").to_euler()
rear.data.ortho_scale = 10.0
scene.render.resolution_x = 1400
scene.render.resolution_y = 1400
scene.render.resolution_percentage = 100
scene.cycles.samples = 64
scene.render.filepath = os.path.join(OUT, "MineralCrawler_Hero.png")
# Match the user's model view to the verified materials and studio lighting.
for area in bpy.context.screen.areas:
    if area.type == "VIEW_3D":
        sp = area.spaces.active
        sp.shading.type = "MATERIAL"
        sp.shading.use_scene_world = True
        sp.shading.use_scene_lights = True
        sp.region_3d.view_perspective = "ORTHO"
        sp.region_3d.view_location = (0, -0.1, 2.05)
        sp.region_3d.view_distance = 11
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "MineralCrawler.blend"))
result = {"saved": bpy.data.filepath, "final_review": True}
