"""Bake a portable atlas and export a static FBX, leaving the source blend intact.
Run with Blender in background after the visual refinement pass.
"""

import bpy, os, math, json
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
source = bpy.data.collections["CG_CREATURE"]
scene = bpy.data.scenes.new("Cave Guardian | Export Validation")
bpy.context.window.scene = scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 8
copies = []
for ob in source.all_objects:
    if ob.type != "MESH":
        continue
    clone = ob.copy()
    clone.data = ob.data.copy()
    clone.parent = None
    clone.matrix_world = ob.matrix_world.copy()
    scene.collection.objects.link(clone)
    copies.append(clone)
for ob in copies:
    ob.select_set(True)
bpy.context.view_layer.objects.active = copies[0]
bpy.ops.object.join()
model = bpy.context.object
model.name = "CaveGuardian"
bpy.context.scene.cursor.location = (0, 0, 0)
bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
tri = model.modifiers.new("Portable triangulation", "TRIANGULATE")
bpy.ops.object.modifier_apply(modifier=tri.name)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(
    angle_limit=math.radians(66), island_margin=0.008, area_weight=0.5, scale_to_bounds=True
)
bpy.ops.object.mode_set(mode="OBJECT")
model.data.uv_layers.active.name = "UVMap"

# Isolate material edits from all artist-editable source rocks.
originals = {}
for slot in model.material_slots:
    if slot.material is None:
        slot.material = bpy.data.materials["CG Granite 0"]
    key = slot.material.name
    if key not in originals:
        originals[key] = slot.material.copy()
        originals[key].name = key + " Bake"
    slot.material = originals[key]

color = bpy.data.images.new("CaveGuardian_Color", width=2048, height=2048, alpha=False)
color.colorspace_settings.name = "sRGB"
rough = bpy.data.images.new("CaveGuardian_Roughness", width=2048, height=2048, alpha=False)
rough.colorspace_settings.name = "Non-Color"


def bake_image(image, channel):
    for mat in originals.values():
        nt = mat.node_tree
        n, l = nt.nodes, nt.links
        p = n.get("Principled BSDF")
        output = next(node for node in n if node.type == "OUTPUT_MATERIAL")
        em = n.get("CG BAKE emission") or n.new("ShaderNodeEmission")
        em.name = "CG BAKE emission"
        for link in list(em.inputs[0].links):
            l.remove(link)
        inp = p.inputs["Base Color"] if channel == "color" else p.inputs["Roughness"]
        if inp.is_linked:
            l.new(inp.links[0].from_socket, em.inputs[0])
        elif channel == "color":
            em.inputs[0].default_value = inp.default_value
        else:
            em.inputs[0].default_value = (inp.default_value,) * 3 + (1,)
        em.inputs["Strength"].default_value = 1
        l.new(em.outputs[0], output.inputs["Surface"])
        tex = n.get("CG BAKE target") or n.new("ShaderNodeTexImage")
        tex.name = "CG BAKE target"
        tex.image = image
        for node in n:
            node.select = False
        tex.select = True
        n.active = tex
    scene.render.bake.margin = 12
    scene.render.bake.use_selected_to_active = False
    bpy.ops.object.bake(type="EMIT")
    image.filepath_raw = os.path.join(OUT, image.name + ".png")
    image.file_format = "PNG"
    image.save()


bake_image(color, "color")
bake_image(rough, "roughness")
mat = bpy.data.materials.new("CaveGuardian_Atlas")
mat.use_nodes = True
p = mat.node_tree.nodes.get("Principled BSDF")
for image, channel in [(color, "Base Color"), (rough, "Roughness")]:
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    mat.node_tree.links.new(tex.outputs["Color"], p.inputs[channel])
model.data.materials.clear()
model.data.materials.append(mat)
for poly in model.data.polygons:
    poly.material_index = 0
fbx = os.path.join(OUT, "CaveGuardian.fbx")
bpy.ops.export_scene.fbx(
    filepath=fbx,
    use_selection=True,
    object_types={"MESH"},
    global_scale=1,
    apply_unit_scale=True,
    axis_forward="-Z",
    axis_up="Y",
    use_mesh_modifiers=True,
    mesh_smooth_type="FACE",
    use_triangles=True,
    add_leaf_bones=False,
    bake_anim=False,
    path_mode="COPY",
    embed_textures=True,
)

bounds = [model.matrix_world @ v.co for v in model.data.vertices]
report = {
    "mesh": model.name,
    "triangles": len(model.data.polygons),
    "vertices": len(model.data.vertices),
    "bounds_m": [[min(v[i] for v in bounds), max(v[i] for v in bounds)] for i in range(3)],
    "uv_maps": len(model.data.uv_layers),
    "atlas_resolution": [2048, 2048],
    "degenerate_triangles": sum(p.area < 1e-9 for p in model.data.polygons),
    "source_pieces": len(copies),
    "rigged": False,
    "animated": False,
}
assert report["degenerate_triangles"] == 0, report

# Round-trip the delivered FBX into a new isolated scene; check topology and UVs.
check = bpy.data.scenes.new("CG FBX Roundtrip")
bpy.context.window.scene = check
bpy.ops.import_scene.fbx(filepath=fbx)
meshes = [o for o in check.objects if o.type == "MESH"]
tris = sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons)
assert len(meshes) == 1 and tris == report["triangles"], (len(meshes), tris, report)
assert all(len(o.data.uv_layers) > 0 for o in meshes)
report["fbx_roundtrip"] = {"meshes": len(meshes), "triangles": tris, "uv_preserved": True}
assert all(math.isfinite(c) for o in meshes for v in o.data.vertices for c in v.co)
images = [
    n.image
    for o in meshes
    for mat in o.data.materials
    if mat and mat.use_nodes
    for n in mat.node_tree.nodes
    if n.type == "TEX_IMAGE" and n.image
]
assert images and all(im.size[0] == 2048 and im.size[1] == 2048 for im in images)
report["fbx_roundtrip"]["texture_images"] = len(images)
report["fbx_roundtrip"]["finite_vertices"] = True
with open(os.path.join(OUT, "validation.json"), "w", encoding="utf-8") as f:
    json.dump(report, f, indent=2)
print("CAVE_GUARDIAN_EXPORT_VALIDATED", json.dumps(report))
