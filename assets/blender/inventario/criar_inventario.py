"""Cria a mochila articulada e os clipes R6 em arquivos novos, sem alterar a origem."""

import importlib.util
import json
import math
from pathlib import Path
import xml.etree.ElementTree as xml

import bpy
from mathutils import Euler, Matrix, Vector

pasta = Path(__file__).resolve().parent
origem = Path.home() / "OneDrive/Desktop/RobloxStarter/assets/blender"
arquivo_rigue = origem / "combate_estados_2026_10_21/Combate_Estados_R6.blend"
arquivo_exportador = (
    Path.home()
    / "AppData/Roaming/Blender Foundation/Blender/5.2/scripts/addons"
    / "RBX_Animation_Importer-Cautioned.py"
)
bpy.ops.wm.open_mainfile(filepath=str(arquivo_rigue))
especificacao = importlib.util.spec_from_file_location("exportador_r6", arquivo_exportador)
exportador = importlib.util.module_from_spec(especificacao)
especificacao.loader.exec_module(exportador)
rigue = bpy.data.objects["__Rig"]
cena = bpy.context.scene
cena.render.fps = 24
for objeto in cena.objects:
    if objeto.type == "MESH" and (objeto.parent == rigue or any(
        getattr(restricao, "target", None) == rigue for restricao in objeto.constraints
    ) or any(getattr(modificador, "object", None) == rigue for modificador in objeto.modifiers)):
        acabamento = bpy.data.materials.new("ManequimInventario_" + objeto.name)
        acabamento.diffuse_color = (0.35, 0.40, 0.43, 1)
        objeto.data.materials.clear()
        objeto.data.materials.append(acabamento)
for faixa in rigue.animation_data.nla_tracks:
    faixa.mute = True

identidade = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
ossos = ["Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]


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


def aplicar_rotacao(nome, angulos):
    osso = rigue.pose.bones[nome]
    repouso = osso.bone.matrix_local.to_3x3()
    osso.rotation_mode = "QUATERNION"
    osso.rotation_quaternion = (
        repouso.inverted()
        @ Euler(tuple(math.radians(a) for a in angulos), "XYZ").to_matrix()
        @ repouso
    ).to_quaternion()


def postura(torso=0, direita=0, esquerda=0, giro=0):
    return {
        "Torso": (torso, 0, giro),
        "Head": (-torso * 0.4, 0, 0),
        "Right Arm": (direita, -12, -14),
        "Left Arm": (esquerda, 12, 14),
        "Right Leg": (-torso, 0, -3),
        "Left Leg": (-torso, 0, 3),
    }


repouso = postura()
busca = postura(-52, 100, 105)
clipes = {
    "AbrirMochila": [(1, repouso), (8, postura(-8, -35, 18)),
                     (16, postura(-32, 85, 82)), (25, busca)],
    "ProcurarMochila": [(1, busca), (13, postura(-54, 112, 96, -2)),
                        (25, postura(-50, 90, 112, 2)), (37, busca)],
    "GuardarMochila": [(1, busca), (9, postura(-34, 85, 82)),
                       (18, postura(-6, 45, 30)), (25, repouso)],
    "DemonstrarInicial": [(1, postura(-3, 62, 12, -4)),
                          (25, postura(-4, 64, 13, -3)),
                          (49, postura(-3, 62, 12, -4))],
    "DemonstrarAprimorada": [(1, postura(-5, 102, 35, 7)),
                            (25, postura(-6, 104, 37, 6)),
                            (49, postura(-5, 102, 35, 7))],
}
resumo = []
for nome, chaves in clipes.items():
    rigue.animation_data.action = None
    for osso in rigue.pose.bones:
        osso.matrix_basis = Matrix.Identity(4)
    acao = bpy.data.actions.new(nome)
    acao.use_fake_user = True
    rigue.animation_data.action = acao
    for quadro in range(1, chaves[-1][0] + 1):
        anterior, proximo = next(
            (a, b) for a, b in zip(chaves, chaves[1:]) if a[0] <= quadro <= b[0]
        )
        fator = (quadro - anterior[0]) / (proximo[0] - anterior[0])
        fator = fator * fator * (3 - 2 * fator)
        for nome_osso in ossos:
            angulos = tuple(a + (b - a) * fator for a, b in
                            zip(anterior[1][nome_osso], proximo[1][nome_osso]))
            aplicar_rotacao(nome_osso, angulos)
            rigue.pose.bones[nome_osso].keyframe_insert(
                "rotation_quaternion", frame=quadro, group=nome_osso
            )
        torso = rigue.pose.bones["Torso"]
        inclinacao = anterior[1]["Torso"][0] + (
            proximo[1]["Torso"][0] - anterior[1]["Torso"][0]
        ) * fator
        torso.location = torso.bone.matrix_local.to_3x3().inverted() @ Vector(
            (0, 0, -(1 - math.cos(math.radians(inclinacao))))
        )
        torso.keyframe_insert("location", frame=quadro, group="Torso")
    documento = xml.Element("roblox", version="4")
    sequencia = xml.SubElement(documento, "Item", {"class": "KeyframeSequence"})
    propriedades = xml.SubElement(sequencia, "Properties")
    propriedade(propriedades, "string", "Name", nome)
    repeticao = nome not in {"AbrirMochila", "GuardarMochila"}
    propriedade(propriedades, "bool", "Loop", str(repeticao).lower())
    propriedade(propriedades, "token", "Priority", 5)
    for numero in range(1, chaves[-1][0] + 1):
        cena.frame_set(numero)
        bpy.context.view_layer.update()
        estado = exportador.serialize_animation_state(rigue)
        assert all(math.isfinite(v) for n in ossos for v in estado[n])
        quadro = xml.SubElement(sequencia, "Item", {"class": "Keyframe"})
        propriedades = xml.SubElement(quadro, "Properties")
        propriedade(propriedades, "string", "Name", f"Quadro_{numero:03d}")
        propriedade(propriedades, "float", "Time", (numero - 1) / 24)
        marcadores = {"AbrirMochila": {8: "Pegar", 16: "Apoiar", 21: "Abrir"},
                      "GuardarMochila": {7: "Fechar", 13: "Recolher", 25: "Guardar"}}
        if numero in marcadores.get(nome, {}):
            marcador = xml.SubElement(quadro, "Item", {"class": "KeyframeMarker"})
            propriedades_marcador = xml.SubElement(marcador, "Properties")
            propriedade(propriedades_marcador, "string", "Name", marcadores[nome][numero])
            propriedade(propriedades_marcador, "string", "Value", nome)
        raiz = criar_pose(quadro, "HumanoidRootPart", identidade, 0)
        torso = criar_pose(raiz, "Torso", estado["Torso"])
        for nome_osso in ossos[1:]:
            criar_pose(torso, nome_osso, estado[nome_osso])
    xml.ElementTree(documento).write(pasta / f"{nome}.rbxmx", encoding="utf-8")
    resumo.append({"nome": nome, "duracao": (chaves[-1][0] - 1) / 24,
                   "repeticao": repeticao, "quadros": chaves[-1][0]})

rigue.animation_data.action = bpy.data.actions["ProcurarMochila"]
cena.frame_set(1)
cena.frame_start = 1
cena.frame_end = 37
bpy.ops.wm.save_as_mainfile(filepath=str(pasta / "AnimacoesInventarioR6.blend"))

# A mochila recebe uma cena própria, sem modificar o arquivo do rigue de origem.
bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene
cena.unit_settings.system = "METRIC"
cena.unit_settings.scale_length = 0.28
materiais = {}
pecas = []


def material(nome, cor, metal=0):
    novo = bpy.data.materials.new(nome)
    novo.diffuse_color = (*cor, 1)
    novo.use_nodes = True
    superficie = novo.node_tree.nodes.get("Principled BSDF")
    superficie.inputs["Base Color"].default_value = (*cor, 1)
    superficie.inputs["Roughness"].default_value = 0.78
    superficie.inputs["Metallic"].default_value = metal
    materiais[nome] = novo


def bloco(nome, posicao, tamanho, acabamento, grupo="Corpo"):
    bpy.ops.mesh.primitive_cube_add(size=1, location=posicao)
    objeto = bpy.context.object
    objeto.name = nome
    objeto.dimensions = tamanho
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    objeto.data.materials.append(materiais[acabamento])
    objeto["grupo"] = grupo
    pecas.append(objeto)
    return objeto


material("Couro", (0.16, 0.065, 0.026))
material("Borda", (0.085, 0.031, 0.014))
material("Forro", (0.045, 0.025, 0.013))
material("Bronze", (0.46, 0.25, 0.07), 0.6)
material("Costura", (0.52, 0.35, 0.17))
bloco("Base", (0, 0, 0.10), (1.3, 0.75, 0.20), "Borda")
bloco("Frente", (0, -0.32, 0.67), (1.3, 0.12, 1.16), "Couro")
bloco("Costas", (0, 0.32, 0.67), (1.3, 0.12, 1.16), "Couro")
for lado in [-1, 1]:
    bloco("Lateral", (lado * 0.60, 0, 0.67), (0.12, 0.64, 1.16), "Couro")
    bloco("Bolso", (lado * 0.74, 0, 0.45), (0.22, 0.53, 0.55), "Borda")
    bloco("AlcaVertical", (lado * 0.34, 0.43, 0.66), (0.13, 0.12, 1.16), "Borda", "Alca")
    for altura in range(8):
        bloco("Costura", (lado * 0.51, -0.39, 0.22 + altura * 0.12),
              (0.06, 0.018, 0.035), "Costura")
bloco("AlcaSuperior", (0, 0.43, 1.29), (0.78, 0.12, 0.13), "Borda", "Alca")
bloco("BolsoFrontal", (0, -0.43, 0.40), (0.83, 0.21, 0.53), "Couro")
bloco("FechoFrontal", (0, -0.55, 0.52), (0.18, 0.05, 0.20), "Bronze")
bloco("Tampa", (0, 0, 1.29), (1.38, 0.83, 0.16), "Couro", "Tampa")
bloco("LinguaTampa", (0, -0.43, 1.11), (0.25, 0.11, 0.44), "Borda", "Tampa")
bloco("FivelaTampa", (0, -0.50, 1.02), (0.30, 0.06, 0.20), "Bronze", "Tampa")
for lado in [-1, 1]:
    bloco("Rebite", (lado * 0.51, -0.445, 1.29), (0.08, 0.025, 0.07), "Bronze", "Tampa")

for grupo in ["Corpo", "Tampa", "Alca"]:
    bpy.ops.object.select_all(action="DESELECT")
    objetos = [objeto for objeto in bpy.data.objects if objeto.get("grupo") == grupo]
    for objeto in objetos:
        objeto.select_set(True)
    bpy.context.view_layer.objects.active = objetos[0]
    bpy.ops.object.join()
    objeto = bpy.context.object
    objeto.name = grupo
    cena.cursor.location = (0, 0.36, 1.24) if grupo == "Tampa" else (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=str(pasta / "MochilaAventureiro.glb"),
                          export_format="GLB", use_selection=True, export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=str(pasta / "MochilaAventureiro.blend"))
resumo_modelo = {"altura_studs": 1.37, "largura_studs": 1.70,
                 "frente": "Y negativo: bolso e fivelas", "pecas": []}
for objeto in bpy.context.selected_objects:
    triangulos = sum(len(poligono.vertices) - 2 for poligono in objeto.data.polygons)
    assert triangulos < 20000
    resumo_modelo["pecas"].append({"nome": objeto.name, "triangulos": triangulos})
(pasta / "manifesto.json").write_text(
    json.dumps({"clipes": resumo, "modelo": resumo_modelo}, indent=2), encoding="utf-8"
)
print(json.dumps({"clipes": resumo, "modelo": resumo_modelo}), flush=True)
