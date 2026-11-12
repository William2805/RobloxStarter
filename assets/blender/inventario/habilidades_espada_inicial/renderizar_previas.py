"""Renderiza poses dos seis clipes; não reproduz a timeline nem inicia o Roblox."""

from pathlib import Path
import bpy
from mathutils import Vector

pasta = Path(__file__).resolve().parent
bpy.ops.wm.open_mainfile(filepath=str(pasta / "HabilidadesEspadaInicialR6.blend"))
cena = bpy.context.scene
rigue = bpy.data.objects["__Rig"]
for objeto in cena.objects:
    if objeto.type == "MESH":
        associado = objeto.name in {"Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg",
                                     "Cabo_Espada", "Guarda_Espada", "Lamina_Espada"}
        objeto.hide_render = not associado
        if associado:
            acabamento = bpy.data.materials.new("CinzaPrevia_" + objeto.name)
            acabamento.use_nodes = True
            superficie = acabamento.node_tree.nodes["Principled BSDF"]
            superficie.inputs["Base Color"].default_value = (0.22, 0.25, 0.28, 1)
            superficie.inputs["Roughness"].default_value = 0.8
            objeto.data.materials.clear()
            objeto.data.materials.append(acabamento)
for objeto in list(cena.objects):
    if objeto.type in {"LIGHT", "CAMERA"}:
        bpy.data.objects.remove(objeto, do_unlink=True)
cena.render.engine = "CYCLES"
cena.cycles.samples = 8
cena.render.resolution_x = 420
cena.render.resolution_y = 420
cena.render.resolution_percentage = 100
cena.render.image_settings.file_format = "PNG"
cena.world = bpy.data.worlds.new("AmbientePreviaHabilidades")
cena.world.use_nodes = True
cena.world.node_tree.nodes["Background"].inputs[0].default_value = (0.08, 0.075, 0.065, 1)
cena.world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
centro = rigue.matrix_world @ rigue.pose.bones["Torso"].head
bpy.ops.object.camera_add(location=centro + Vector((5, 9, 4)))
camera = bpy.context.object
camera.rotation_euler = (centro - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.type = "ORTHO"
camera.data.ortho_scale = 9
cena.camera = camera
for posicao, energia in [((3, 5, 7), 1350), ((-4, 0, 3), 750)]:
    bpy.ops.object.light_add(type="AREA", location=centro + Vector(posicao))
    luz = bpy.context.object
    luz.data.energy = energia
    luz.data.size = 5
    luz.rotation_euler = (centro - luz.location).to_track_quat("-Z", "Y").to_euler()
for nome, quadros in [("AvancoOnda", [6, 18, 32]), ("SequenciaOnda", [14, 21, 41, 61, 81, 101]),
                       ("RecuperacaoOnda", [9, 48, 72]), ("PreparacaoRapida", [1, 21, 41]),
                       ("DisparoRapido", [5, 13, 21]), ("CorteVendaval", [19, 26, 31])]:
    acao = bpy.data.actions[nome]
    rigue.animation_data.action = acao
    rigue.animation_data.action_slot = acao.slots[0]
    for quadro in quadros:
        cena.frame_set(quadro)
        cena.render.filepath = str(pasta / f"previa-{nome}-{quadro:03d}.png")
        bpy.ops.render.render(write_still=True)
