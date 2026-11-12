exec(open("assets/blender/crystal_elemental/inspect_revision.py").read().lstrip(chr(65279)))
m = bpy.data.objects["CrystalElementalMesh"]
ev = m.evaluated_get(bpy.context.evaluated_depsgraph_get())
me = ev.to_mesh()
mins = {}
for v, src in zip(me.vertices, m.data.vertices):
    n = m.vertex_groups[src.groups[0].group].name
    mins[n] = min(mins.get(n, 999), v.co.z)
print(mins)
