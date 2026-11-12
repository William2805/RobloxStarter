"""Cria seis clipes R6 inéditos para as habilidades, sem modificar os arquivos de origem."""

import importlib.util
import json
import math
from pathlib import Path
import xml.etree.ElementTree as xml

import bpy
from mathutils import Euler, Matrix, Vector

pasta = Path(__file__).resolve().parent
destino = pasta / "habilidades_espada_inicial"
destino.mkdir(exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(pasta / "AnimacoesInventarioR6.blend"))
arquivo_exportador = (
    Path.home() / "AppData/Roaming/Blender Foundation/Blender/5.2/scripts/addons"
    / "RBX_Animation_Importer-Cautioned.py"
)
especificacao = importlib.util.spec_from_file_location("exportador_habilidades", arquivo_exportador)
exportador = importlib.util.module_from_spec(especificacao)
especificacao.loader.exec_module(exportador)
rigue = bpy.data.objects["__Rig"]
cena = bpy.context.scene
cena.render.fps = 100
ossos = ["Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]
malhas_visiveis = set(ossos) | {"Cabo_Espada", "Guarda_Espada", "Lamina_Espada"}
for objeto in cena.objects:
    if objeto.type == "MESH":
        objeto.hide_viewport = objeto.name not in malhas_visiveis
        objeto.hide_render = objeto.name not in malhas_visiveis
identidade = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
for faixa in rigue.animation_data.nla_tracks:
    faixa.mute = True


def postura(inclinacao=0, giro=0, direita=80, arco=0, esquerda=25, passo=0):
    return {
        "Torso": (inclinacao, 0, giro),
        "Head": (-inclinacao * 0.45, 0, -giro * 0.35),
        "Right Arm": (direita, -20, arco),
        "Left Arm": (esquerda, -arco * 0.3, -arco * 0.65 + 20),
        "Right Leg": (-inclinacao * 0.4 + passo, 0, -giro * 0.25 - 16),
        "Left Leg": (-inclinacao * 0.4 - passo, 0, -giro * 0.25 + 16),
    }


guarda = postura(-8, -12, 75, -20, 40, 8)
carga = postura(-32, -75, 175, -110, 110, 48)
clipes = {
    "AvancoOnda": [(1, carga), (6, postura(-48, -55, 155, -90, 95, 65)),
                   (18, postura(-42, -35, 135, -65, 80, -55)),
                   (32, postura(-35, -22, 125, -40, 65, 58)), (47, guarda)],
    "SequenciaOnda": [(1, carga), (14, postura(-25, -90, 185, -125, 95, 48)),
                      (18, postura(-34, -15, 120, -15, 80, 20)),
                      (21, postura(-38, 85, 30, 115, 120, -55)),
                      (27, postura(-20, 105, 15, 135, 130, -60)),
                      (35, postura(-28, 80, 65, 100, 90, -45)),
                      (38, postura(-38, 0, 115, 0, 80, 15)),
                      (41, postura(-22, -90, 175, -125, 120, 60)),
                      (47, postura(-12, -105, 195, -140, 135, 65)),
                      (55, postura(-32, -75, 185, -90, 90, 35)),
                      (58, postura(-45, 0, 115, 10, 75, -10)),
                      (61, postura(-35, 95, 25, 125, 115, -60)),
                      (67, postura(-18, 110, 5, 140, 125, -65)),
                      (75, postura(-25, 80, 80, 90, 90, -40)),
                      (78, postura(-38, 0, 130, -20, 100, 15)),
                      (81, postura(-18, -85, 190, -115, 130, 60)),
                      (87, postura(8, -100, 205, -125, 140, 70)),
                      (94, postura(-15, -70, 200, -85, 130, 45)),
                      (98, postura(-45, 0, 100, 10, 80, 0)),
                      (101, postura(-42, 95, 5, 125, 130, -70))],
    "RecuperacaoOnda": [(1, postura(-28, 55, 70, 95, 90, -35)),
                        (9, postura(42, 75, 140, 140, 150, -65)),
                        (22, postura(28, 40, 35, 110, 100, -45)),
                        (48, postura(14, -25, -15, 50, 65, 35)),
                        (72, postura(-15, 15, 55, -35, 70, -20)), (101, guarda)],
    "PreparacaoRapida": [(1, carga), (21, postura(-36, -82, 185, -118, 120, 52)),
                         (41, postura(-30, -72, 170, -105, 105, 45)),
                         (61, postura(-35, -80, 182, -115, 118, 50)), (81, carga)],
    "DisparoRapido": [(1, carga), (5, postura(-45, -95, 205, -135, 140, 65)),
                      (9, postura(-52, -15, 130, -15, 100, 35)),
                      (13, postura(-38, 100, 20, 130, 130, -70)),
                      (21, postura(-25, 115, 0, 145, 140, -65)),
                      (27, postura(-18, 55, 30, 60, 75, -30)), (36, guarda)],
    "CorteVendaval": [(1, guarda), (10, postura(12, -50, 150, -70, 95, 35)),
                      (19, postura(-22, -100, 215, -135, 140, 65)),
                      (23, postura(-35, -40, 170, -65, 115, 35)),
                      (26, postura(-40, 70, 40, 105, 120, -55)),
                      (31, postura(-22, 115, -10, 145, 150, -70)),
                      (39, postura(-12, 65, 20, 80, 90, -40)), (51, guarda)],
}
marcadores = {
    "SequenciaOnda": {21: "Corte1", 41: "Corte2", 61: "Corte3", 81: "Corte4", 101: "Corte5"},
    "CorteVendaval": {26: "Lancar"},
    "DisparoRapido": {1: "Avancar", 21: "Recuperar"},
}


def propriedade(pai, tipo, nome, valor):
    xml.SubElement(pai, tipo, name=nome).text = str(valor)


def criar_pose(pai, nome, valores, peso=1):
    item = xml.SubElement(pai, "Item", {"class": "Pose"})
    propriedades = xml.SubElement(item, "Properties")
    propriedade(propriedades, "string", "Name", nome)
    propriedade(propriedades, "float", "Weight", peso)
    propriedade(propriedades, "token", "EasingStyle", 0)
    quadro = xml.SubElement(propriedades, "CoordinateFrame", name="CFrame")
    chaves = ["X", "Y", "Z"] + [f"R{i}{j}" for i in range(3) for j in range(3)]
    for chave, valor in zip(chaves, valores):
        xml.SubElement(quadro, chave).text = str(round(valor, 7))
    return item


manifesto = []
for nome, chaves in clipes.items():
    rigue.animation_data.action = None
    for osso in rigue.pose.bones:
        osso.matrix_basis = Matrix.Identity(4)
    acao = bpy.data.actions.new(nome)
    acao.use_fake_user = True
    rigue.animation_data.action = acao
    for quadro in range(1, chaves[-1][0] + 1):
        anterior, proximo = next((a, b) for a, b in zip(chaves, chaves[1:])
                                 if a[0] <= quadro <= b[0])
        fator = (quadro - anterior[0]) / (proximo[0] - anterior[0])
        # Trechos curtos concentram a aceleracao; antecipacoes longas sustentam a pose.
        duracao_trecho = proximo[0] - anterior[0]
        fator = fator ** 2 if duracao_trecho <= 5 else 1 - (1 - fator) ** 3
        for nome_osso in ossos:
            angulos = tuple(a + (b - a) * fator for a, b in
                            zip(anterior[1][nome_osso], proximo[1][nome_osso]))
            osso = rigue.pose.bones[nome_osso]
            repouso = osso.bone.matrix_local.to_3x3()
            osso.rotation_mode = "QUATERNION"
            osso.rotation_quaternion = (
                repouso.inverted() @ Euler(tuple(math.radians(a) for a in angulos), "XYZ").to_matrix()
                @ repouso
            ).to_quaternion()
            osso.keyframe_insert("rotation_quaternion", frame=quadro, group=nome_osso)
        torso = rigue.pose.bones["Torso"]
        inclinacao = anterior[1]["Torso"][0] + (proximo[1]["Torso"][0] - anterior[1]["Torso"][0]) * fator
        torso.location = torso.bone.matrix_local.to_3x3().inverted() @ Vector(
            (0, -math.sin(math.radians(inclinacao)) * 0.3,
             -(1 - math.cos(math.radians(inclinacao))) * 0.6)
        )
        torso.keyframe_insert("location", frame=quadro, group="Torso")
    documento = xml.Element("roblox", version="4")
    sequencia = xml.SubElement(documento, "Item", {"class": "KeyframeSequence"})
    propriedades = xml.SubElement(sequencia, "Properties")
    propriedade(propriedades, "string", "Name", nome)
    propriedade(propriedades, "bool", "Loop", str(nome == "PreparacaoRapida").lower())
    propriedade(propriedades, "token", "Priority", 5)
    for numero in range(1, chaves[-1][0] + 1):
        cena.frame_set(numero)
        bpy.context.view_layer.update()
        estado = exportador.serialize_animation_state(rigue)
        assert all(math.isfinite(v) for osso in ossos for v in estado[osso])
        quadro = xml.SubElement(sequencia, "Item", {"class": "Keyframe"})
        propriedades = xml.SubElement(quadro, "Properties")
        propriedade(propriedades, "string", "Name", f"Quadro_{numero:03d}")
        propriedade(propriedades, "float", "Time", (numero - 1) / cena.render.fps)
        if numero in marcadores.get(nome, {}):
            marcador = xml.SubElement(quadro, "Item", {"class": "KeyframeMarker"})
            propriedades = xml.SubElement(marcador, "Properties")
            propriedade(propriedades, "string", "Name", marcadores[nome][numero])
            propriedade(propriedades, "string", "Value", nome)
        raiz = criar_pose(quadro, "HumanoidRootPart", identidade, 0)
        torso = criar_pose(raiz, "Torso", estado["Torso"])
        for osso in ossos[1:]:
            criar_pose(torso, osso, estado[osso])
    xml.ElementTree(documento).write(destino / f"{nome}.rbxmx", encoding="utf-8")
    manifesto.append({"nome": nome, "duracao": (chaves[-1][0] - 1) / cena.render.fps,
                       "quadros": chaves[-1][0], "marcadores": marcadores.get(nome, {})})

rigue.animation_data.action = bpy.data.actions["SequenciaOnda"]
cena.frame_start = 1
cena.frame_end = 101
cena.frame_set(21)
bpy.ops.wm.save_as_mainfile(filepath=str(destino / "HabilidadesEspadaInicialR6.blend"))
(destino / "manifesto.json").write_text(json.dumps(manifesto, indent=2, ensure_ascii=False), encoding="utf-8")
print("HABILIDADES_EXPORTADAS", json.dumps(manifesto, ensure_ascii=False))
