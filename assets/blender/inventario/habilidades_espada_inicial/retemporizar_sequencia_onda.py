"""Retemporiza SequenciaOnda: pose inicial do usuário (quadro 0), preparação mais lenta e golpe com a mesma velocidade.

Uso: blender -b HabilidadesEspadaInicialR6.blend --python retemporizar_sequencia_onda.py
"""

import importlib.util
import json
import math
from pathlib import Path
import xml.etree.ElementTree as xml

import bpy
from mathutils import Quaternion, Vector

pasta = Path(__file__).resolve().parent
FPS = 100
CICLO_ANTIGO = 20  # 0,2 s por corte
CICLO_NOVO = 26  # 0,26 s por corte (ConfiguracaoHabilidadesEspadas.OndaCortes.IntervaloCortes)
GOLPE = 6  # últimos quadros de cada ciclo: o golpe mantém a velocidade original
CORTES = 5
QUADROS_ANTIGOS = 1 + CICLO_ANTIGO * CORTES  # 101
QUADROS_NOVOS = 1 + CICLO_NOVO * CORTES  # 131
MISTURA_INICIAL = 14  # quadros para sair da pose do usuário e entrar no 1º corte
SUAVIZACAO = 1  # raio da média de rotações fora dos golpes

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
for faixa in rigue.animation_data.nla_tracks:
    faixa.mute = True

original = bpy.data.actions["SequenciaOnda"]
if "SequenciaOnda_Antes_Retemporizar" not in bpy.data.actions:
    copia = original.copy()
    copia.name = "SequenciaOnda_Antes_Retemporizar"
    copia.use_fake_user = True


def amostrar(acao, quadro: float):
    rigue.animation_data.action = acao
    inteiro = math.floor(quadro)
    cena.frame_set(inteiro, subframe=quadro - inteiro)
    return {
        nome: (
            rigue.pose.bones[nome].rotation_quaternion.copy(),
            rigue.pose.bones[nome].location.copy(),
        )
        for nome in ossos
    }


def quadro_antigo(novo: int) -> float:
    """Mapeia o quadro novo para o antigo: preparação esticada, golpe com o mesmo ritmo."""
    if novo <= 1:
        return 1.0
    ciclo = min((novo - 1) // CICLO_NOVO, CORTES - 1)
    local = (novo - 1) - ciclo * CICLO_NOVO
    preparo_novo = CICLO_NOVO - GOLPE
    preparo_antigo = CICLO_ANTIGO - GOLPE
    if local <= preparo_novo:
        t = local / preparo_novo
        # Ease-in-out: sai devagar da pose e acelera rumo ao golpe.
        t = t * t * (3 - 2 * t)
        antigo_local = t * preparo_antigo
    else:
        antigo_local = preparo_antigo + (local - preparo_novo)
    return 1 + ciclo * CICLO_ANTIGO + antigo_local


def em_golpe(novo: int) -> bool:
    local = (novo - 1) % CICLO_NOVO
    return novo > 1 and (local == 0 or local > CICLO_NOVO - GOLPE)


pose_usuario = amostrar(original, 0)
base = [amostrar(original, quadro_antigo(f)) for f in range(1, QUADROS_NOVOS + 1)]
# A chave de posição do quadro 0 (pose do usuário) se estenderia pela ação inteira:
# fora da mistura inicial, só o Torso tem deslocamento.
for pose in base:
    for nome in ossos[1:]:
        pose[nome] = (pose[nome][0], Vector())

# Suaviza a preparação e a continuação (fluidez), preservando os quadros de golpe (impacto).
suave = []
for indice, pose in enumerate(base):
    quadro = indice + 1
    if em_golpe(quadro):
        suave.append(pose)
        continue
    vizinhos = [
        base[j] for j in range(max(0, indice - SUAVIZACAO), min(len(base), indice + SUAVIZACAO + 1))
    ]
    nova = {}
    for nome in ossos:
        q = pose[nome][0].copy()
        for k, vizinho in enumerate(vizinhos):
            q = q.slerp(vizinho[nome][0], 1 / (k + 2))
        loc = sum((v[nome][1] for v in vizinhos), Vector()) / len(vizinhos)
        nova[nome] = (q, loc)
    suave.append(nova)

# Mistura a pose inicial do usuário nos primeiros quadros.
for indice in range(MISTURA_INICIAL):
    t = indice / MISTURA_INICIAL
    peso = 1 - t * t * (3 - 2 * t)
    for nome in ossos:
        q_u, loc_u = pose_usuario[nome]
        q, loc = suave[indice][nome]
        if q.dot(q_u) < 0:
            q_u = Quaternion(-q_u)
        suave[indice][nome] = (q.slerp(q_u, peso), loc.lerp(loc_u, peso))

nova_acao = bpy.data.actions.new("SequenciaOnda_Nova")
nova_acao.use_fake_user = True
rigue.animation_data.action = nova_acao
for indice, pose in enumerate(suave):
    quadro = indice + 1
    for nome in ossos:
        osso = rigue.pose.bones[nome]
        osso.rotation_mode = "QUATERNION"
        osso.rotation_quaternion, osso.location = pose[nome]
        osso.keyframe_insert("rotation_quaternion", frame=quadro, group=nome)
        osso.keyframe_insert("location", frame=quadro, group=nome)

# Substitui a ação ativa mantendo o nome que o pipeline usa.
original.name = "SequenciaOnda_Substituida"
nova_acao.name = "SequenciaOnda"
bpy.data.actions.remove(original)

marcadores = {1 + CICLO_NOVO * i: f"Corte{i}" for i in range(1, CORTES + 1)}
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
rigue.animation_data.action = bpy.data.actions["SequenciaOnda"]
for numero in range(1, QUADROS_NOVOS + 1):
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

manifesto_caminho = pasta / "manifesto.json"
manifesto = json.loads(manifesto_caminho.read_text(encoding="utf-8"))
for item in manifesto:
    if item["nome"] == "SequenciaOnda":
        item["duracao"] = (QUADROS_NOVOS - 1) / FPS
        item["quadros"] = QUADROS_NOVOS
        item["marcadores"] = {str(k): v for k, v in marcadores.items()}
manifesto_caminho.write_text(json.dumps(manifesto, indent=2, ensure_ascii=False), encoding="utf-8")

cena.frame_start = 1
cena.frame_end = QUADROS_NOVOS
cena.frame_set(1)
bpy.ops.wm.save_mainfile()
print("SEQUENCIA_RETEMPORIZADA", QUADROS_NOVOS, marcadores)
