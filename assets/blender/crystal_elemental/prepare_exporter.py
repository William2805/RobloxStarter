from pathlib import Path

root = Path(__file__).resolve().parent
src = (root.parent / "cave_guardian/animations/export_animations.py").read_text(encoding="utf-8")
src = src[: src.index("# Quick Workbench previews")]
src = src.replace("CaveGuardian", "CrystalElemental").replace(
    "Cave Guardian | Animated", "Crystal Elemental | Animated"
)
src = src.replace(
    "OUT=os.path.dirname(os.path.abspath(__file__))",
    "OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)), 'animations')",
)
src = src.replace(
    "specs={'Idle':121,'Walk':73,'Attack1':61,'Attack2':61,'Attack3':91,'Death':106}",
    "specs={n:c['frames'][1] for n,c in json.load(open(os.path.join(OUT,'clips.json'),encoding='utf-8'))['clips'].items()}",
)
src = src.replace(
    "actions={n:bpy.data.actions[n] for n in specs}",
    """actions={n:bpy.data.actions[n] for n in specs}
# FBX carries the texture, not Blender material drivers or multiplication nodes.
for mat in mesh.data.materials:
    tex=next(n for n in mat.node_tree.nodes if n.type=='TEX_IMAGE')
    mat.node_tree.links.new(tex.outputs['Color'],mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
""",
)
(root / "export_animations.py").write_text(src, encoding="utf-8")
