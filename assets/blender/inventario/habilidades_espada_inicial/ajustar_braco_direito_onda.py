"""SequenciaOnda: abaixa e abre o braço direito quando ele sobe demais, dando amplitude ao corte.

Uso: blender -b HabilidadesEspadaInicialR6.blend --python ajustar_braco_direito_onda.py
"""

import importlib.util
import math
from pathlib import Path
import xml.etree.ElementTree as xml

import bpy
from mathutils import Matrix, Vector

pasta = Path(__file__).resolve().parent
FPS = 100
ELEVACAO_LIVRE = math.radians(15)  # acima disso o braço é abaixado
FATOR_ELEVACAO = 0.45  # mantém 45% da elevação excedente
ABERTURA = 0.35  # quanto a direção horizontal gira para fora do corpo
marcadores = {27: "Corte1", 53: "Corte2", 79: "Corte3", 105: "Corte4", 131: "Corte5"}

exportador_caminho = (
    Path.home() / "AppData/Roaming/Blender Foundation/Blender/5.2/scripts/addons"
    / "RBX_Animation_Importer-Cautioned.py"
)
especificacao = importlib.util.spec_from_file_location("exportador_habilidades", exportador_caminho)
exportador = importlib.util.module_from_spec(especificacao)
especificacao.loader.exec_module(exportador)

cena = bpy.context.scene
cena.render.fps = FPS
rigue = bpy.data.objects["__Rig"]
ossos = ["Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]
acao = bpy.data.actions["SequenciaOnda"]
if "SequenciaOnda_Antes_BracoDireito" not in bpy.data.actions:
    copia = acao.copy()
    copia.name = "SequenciaOnda_Antes_BracoDireito"
    copia.use_fake_user = True
rigue.animation_data.action = acao
quadros = range(1, 132)

# Calcula todas as rotações novas antes de gravar, para não ler valores já alterados.
novas = {}
for quadro in quadros:
    cena.frame_set(quadro)
    bpy.context.view_layer.update()
    braco = rigue.pose.bones["Right Arm"]
    torso = rigue.pose.bones["Torso"]
    direcao = (braco.tail - braco.head).normalized()
    elevacao = math.asin(max(-1, min(1, direcao.z)))
    horizontal = Vector((direcao.x, direcao.y, 0))
    fora = Vector((braco.head.x - torso.head.x, braco.head.y - torso.head.y, 0))
    if fora.length < 1e-4 or horizontal.length < 1e-4:
        horizontal = fora if fora.length >= 1e-4 else Vector((1, 0, 0))
    horizontal.normalize()
    fora.normalize() if fora.length >= 1e-4 else None
    nova_elevacao = elevacao
    if elevacao > ELEVACAO_LIVRE:
        nova_elevacao = ELEVACAO_LIVRE + (elevacao - ELEVACAO_LIVRE) * FATOR_ELEVACAO
    # Abre mais quando o braço estava mais alto (transição contínua, sem saltos).
    peso_abertura = ABERTURA * max(0.0, min(1.0, (elevacao + math.radians(10)) / math.radians(60)))
    nova_horizontal = horizontal.lerp(fora, peso_abertura).normalized() if fora.length > 0 else horizontal
    nova_direcao = (
        nova_horizontal * math.cos(nova_elevacao) + Vector((0, 0, math.sin(nova_elevacao)))
    ).normalized()
    delta = direcao.rotation_difference(nova_direcao).to_matrix().to_4x4()
    pivo = braco.head.copy()
    matriz = Matrix.Translation(pivo) @ delta @ Matrix.Translation(-pivo) @ braco.matrix
    novas[quadro] = matriz

for quadro in quadros:
    cena.frame_set(quadro)
    bpy.context.view_layer.update()
    braco = rigue.pose.bones["Right Arm"]
    braco.matrix = novas[quadro]
    bpy.context.view_layer.update()
    braco.keyframe_insert("rotation_quaternion", frame=quadro, group="Right Arm")
    braco.keyframe_insert("location", frame=quadro, group="Right Arm")

identidade = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]


def propriedade(pai, tipo, nome, valor):
    xml.SubElement(pai, tipo, name=nome).text = str(valor)


def criar_pose(pai, nome, valores, peso=1):
    item = xml.SubElement(pai, "Item", {"class": "Pose"})
    props = xml.SubElement(item, "Properties")
    propriedade(props, "string", "Name", nome)
    propriedade(props, "float", "Weight", peso)
    propriedade(props, "token", "EasingStyle", 0)
    matriz = xml.SubElement(props, "CoordinateFrame", name="CFrame")
    chaves = ["X", "Y", "Z"] + [f"R{i}{j}" for i in range(3) for j in range(3)]
    for chave, valor in zip(chaves, valores):
        xml.SubElement(matriz, chave).text = str(round(valor, 7))
    return item


documento = xml.Element("roblox", version="4")
sequencia = xml.SubElement(documento, "Item", {"class": "KeyframeSequence"})
props = xml.SubElement(sequencia, "Properties")
propriedade(props, "string", "Name", "SequenciaOnda")
propriedade(props, "bool", "Loop", "false")
propriedade(props, "token", "Priority", 5)
for numero in quadros:
    cena.frame_set(numero)
    bpy.context.view_layer.update()
    estado = exportador.serialize_animation_state(rigue)
    assert all(math.isfinite(v) for osso in ossos for v in estado[osso])
    quadro = xml.SubElement(sequencia, "Item", {"class": "Keyframe"})
    props = xml.SubElement(quadro, "Properties")
    propriedade(props, "string", "Name", f"Quadro_{numero:03d}")
    propriedade(props, "float", "Time", (numero - 1) / FPS)
    if numero in marcadores:
        marcador = xml.SubElement(quadro, "Item", {"class": "KeyframeMarker"})
        mprops = xml.SubElement(marcador, "Properties")
        propriedade(mprops, "string", "Name", marcadores[numero])
        propriedade(mprops, "string", "Value", "SequenciaOnda")
    raiz = criar_pose(quadro, "HumanoidRootPart", identidade, 0)
    torso = criar_pose(raiz, "Torso", estado["Torso"])
    for osso in ossos[1:]:
        criar_pose(torso, osso, estado[osso])
xml.ElementTree(documento).write(pasta / "SequenciaOnda.rbxmx", encoding="utf-8")

cena.frame_start = 1
cena.frame_end = 131
cena.frame_set(1)
bpy.ops.wm.save_mainfile()
for quadro in (1, 14, 20, 27, 53):
    cena.frame_set(quadro)
    b = rigue.pose.bones["Right Arm"]
    d = (b.tail - b.head).normalized()
    print("BRACO", quadro, round(math.degrees(math.asin(d.z)), 1))
