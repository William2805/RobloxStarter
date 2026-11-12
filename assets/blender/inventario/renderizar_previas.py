"""Renderiza o modelo e poses estáticas, sem reproduzir a timeline."""

from pathlib import Path
import bpy
from mathutils import Vector

pasta = Path(__file__).resolve().parent


def preparar_camera(centro, distancia, nome):
    cena = bpy.context.scene
    cena.render.engine = "CYCLES"
    cena.cycles.samples = 20
    cena.render.resolution_x = 1000
    cena.render.resolution_y = 1000
    cena.render.resolution_percentage = 100
    cena.render.image_settings.file_format = "PNG"
    cena.world = bpy.data.worlds.new("AmbientePrevia")
    cena.world.use_nodes = True
    cena.world.node_tree.nodes["Background"].inputs[0].default_value = (0.12, 0.10, 0.08, 1)
    cena.world.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    for objeto in list(cena.objects):
        if objeto.type in {"CAMERA", "LIGHT"}:
            bpy.data.objects.remove(objeto, do_unlink=True)
    bpy.ops.object.camera_add(location=centro + Vector((distancia, distancia * 1.7,
                                                      distancia * 0.8)))
    camera = bpy.context.object
    camera.name = "CameraPrevia"
    camera.rotation_euler = (centro - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = distancia * 2
    cena.camera = camera
    for posicao, potencia, tamanho in [((2, -3, 4), 350, 4), ((-3, -1, 2), 200, 3)]:
        bpy.ops.object.light_add(type="AREA", location=centro + Vector(posicao) * distancia)
        luz = bpy.context.object
        luz.data.energy = potencia * distancia * distancia
        luz.data.shape = "DISK"
        luz.data.size = tamanho * distancia
        luz.rotation_euler = (centro - luz.location).to_track_quat("-Z", "Y").to_euler()
    cena.render.filepath = str(pasta / nome)
    bpy.ops.render.render(write_still=True)


bpy.ops.wm.open_mainfile(filepath=str(pasta / "MochilaAventureiro.blend"))
preparar_camera(Vector((0, 0, 0.67)), 1.05, "previa-mochila.png")
bpy.ops.wm.open_mainfile(filepath=str(pasta / "AnimacoesInventarioR6.blend"))
rigue = bpy.data.objects["__Rig"]
for objeto in bpy.context.scene.objects:
    if objeto.type == "MESH":
        associado = objeto.parent == rigue or any(
            modificador.type == "ARMATURE" and modificador.object == rigue
            for modificador in objeto.modifiers
        ) or any(getattr(restricao, "target", None) == rigue for restricao in objeto.constraints)
        objeto.hide_render = not associado
centro = rigue.matrix_world @ rigue.pose.bones["Torso"].head
for nome in ["ProcurarMochila", "DemonstrarInicial", "DemonstrarAprimorada"]:
    acao = bpy.data.actions[nome]
    rigue.animation_data.action = acao
    rigue.animation_data.action_slot = acao.slots[0]
    bpy.context.scene.frame_set(13)
    preparar_camera(centro, 3.5, "previa-" + nome + ".png")
