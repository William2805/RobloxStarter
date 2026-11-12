import bpy, json

scene = bpy.data.scenes["Crystal Elemental | Animated"]
bpy.context.window.scene = scene
rig = bpy.data.objects["CrystalElementalRig"]
mesh = bpy.data.objects["CrystalElementalMesh"]
rig.animation_data.action = bpy.data.actions["Idle"]
rig.animation_data.action_slot = bpy.data.actions["Idle"].slots[0]
scene.frame_set(1)
ev = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
me = ev.to_mesh()
mins = {}
for v, src in zip(me.vertices, mesh.data.vertices):
    n = mesh.vertex_groups[src.groups[0].group].name
    mins[n] = min(mins.get(n, 999), v.co.z)
print("MINIMUMS", json.dumps(mins))
print("ENERGY", rig["Energy"])
ev.to_mesh_clear()
