"""Converte Actions do CrystalElementalRig (37 ossos) para KeyframeSequence (.rbxmx) do rig
de gaiola importado no Roblox (Root + 4 cantos Deformacao_<Osso>_1..4 por osso).

Cada canto só translada: sua posição segue a transformação rígida do osso de origem
(M * p - p), menos o avanço horizontal da raiz, igual aos clipes já publicados.

Uso: blender -b CrystalElemental_Reacoes.blend --python converter_reacoes_roblox.py -- Nome1 Nome2
"""

import json
import sys
import xml.etree.ElementTree as xml
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

PASTA = Path(__file__).resolve().parent
FPS = 30
PRIORIDADE_ACTION2 = 3
nomes = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
assert nomes, "Informe os nomes das Actions após --"

rig = bpy.data.objects["CrystalElementalRig"]
malha_rig = bpy.data.objects["CrystalElementalMesh"]
gaiola = bpy.data.objects["Elemental"]
malha_gaiola = bpy.data.objects["Rocha_Elemental"]
cena = bpy.data.scenes["Crystal Elemental | Animated"]
bpy.context.window.scene = cena
for trilha in rig.animation_data.nla_tracks:
    trilha.mute = True
dados = json.loads((PASTA / "rig_importado.json").read_text(encoding="utf-8"))


def ajustar(origem, destino):
    """Afim por mínimos quadrados: destino ≈ A @ [origem, 1]."""
    o = np.hstack([np.asarray(origem), np.ones((len(origem), 1))])
    a, _, _, _ = np.linalg.lstsq(o, np.asarray(destino), rcond=None)
    erro = float(np.max(np.linalg.norm(o @ a - destino, axis=1)))
    m = Matrix.Identity(4)
    for linha in range(3):
        for coluna in range(4):
            m[linha][coluna] = float(a[coluna][linha])
    return m, erro


# Espaço do rig de animação -> espaço da armature de exportação (mesma malha, vértice a vértice).
va = [list(malha_rig.matrix_world @ v.co) for v in malha_rig.data.vertices]
vb = [list(malha_gaiola.matrix_world @ v.co) for v in malha_gaiola.data.vertices]
rig_para_exportacao, erro_malha = ajustar(va, vb)
# Espaço da exportação -> espaço Roblox (cabeças dos ossos de gaiola x CFrames do Studio).
ossos = dados["ossos"]
cabecas = [list(gaiola.matrix_world @ gaiola.data.bones[o["nome"]].head_local) for o in ossos]
roblox = [o["mundo"][:3] for o in ossos]
exportacao_para_roblox, erro_ossos = ajustar(cabecas, roblox)
conversao = exportacao_para_roblox @ rig_para_exportacao
escala = conversao.to_3x3().to_scale()
print("AJUSTE erro_malha", erro_malha, "erro_ossos", erro_ossos, "escala", tuple(escala))
assert erro_malha < 0.01 and erro_ossos < 0.01, "Espaços não batem"
assert max(escala) - min(escala) < 1e-3, "Conversão não é similaridade"
s = escala[0]
rotacao = conversao.to_3x3().normalized().to_4x4()
inversa = conversao.inverted()


def matriz(c):
    m = Matrix.Identity(4)
    for linha in range(3):
        m[linha][3] = c[linha]
        for coluna in range(3):
            m[linha][coluna] = c[3 + linha * 3 + coluna]
    return m


def componentes(m):
    return [round(float(m[i][3]), 6) for i in range(3)] + [
        round(float(m[i][j]), 6) for i in range(3) for j in range(3)
    ]


mundo = {o["nome"]: matriz(o["mundo"]) for o in ossos}
origem_de = {}
for o in ossos:
    if o["nome"].startswith("Deformacao_"):
        origem_de[o["nome"]] = o["nome"][len("Deformacao_") : -2]
repouso = {b.name: rig.matrix_world @ b.matrix_local for b in rig.data.bones}


def delta_roblox(osso):
    """Delta rígido do osso (pose x repouso) no espaço Roblox, sem escala."""
    atual = rig.matrix_world @ rig.pose.bones[osso].matrix
    d = conversao @ atual @ repouso[osso].inverted() @ inversa
    r = d.to_3x3().normalized().to_4x4()
    r.translation = d.translation
    return r


def deslocamento(canto, osso, deltas, avanco):
    """Cantos da gaiola só transladam (rotação identidade): o par de 4 cantos reproduz
    a rotação do osso. O avanço horizontal da raiz é removido; o servidor move o modelo."""
    p = mundo[canto].translation
    return Matrix.Translation(deltas[osso] @ p - p - avanco)


def prop(pai, tipo, nome, valor):
    e = xml.SubElement(pai, tipo, name=nome)
    e.text = str(valor)


def pose(pai, nome, c, peso=1):
    item = xml.SubElement(pai, "Item", {"class": "Pose"})
    p = xml.SubElement(item, "Properties")
    prop(p, "string", "Name", nome)
    prop(p, "float", "Weight", peso)
    prop(p, "token", "EasingStyle", 0)
    prop(p, "token", "EasingDirection", 0)
    q = xml.SubElement(p, "CoordinateFrame", name="CFrame")
    for chave, valor in zip(
        ["X", "Y", "Z"] + ["R" + str(i) + str(j) for i in range(3) for j in range(3)], c
    ):
        xml.SubElement(q, chave).text = str(valor)
    return item


identidade = componentes(Matrix.Identity(4))
relatorio = {"erro_malha": erro_malha, "erro_ossos": erro_ossos, "escala": s, "clipes": {}}
for nome in nomes:
    acao = bpy.data.actions[nome]
    rig.animation_data.action = acao
    inicio, fim = (int(round(v)) for v in acao.frame_range)
    doc = xml.Element("roblox", version="4")
    seq = xml.SubElement(doc, "Item", {"class": "KeyframeSequence"})
    p = xml.SubElement(seq, "Properties")
    prop(p, "string", "Name", nome)
    prop(p, "bool", "Loop", "false")
    prop(p, "token", "Priority", PRIORIDADE_ACTION2)
    amostras = {}
    for quadro in range(inicio, fim + 1):
        cena.frame_set(quadro)
        bpy.context.view_layer.update()
        deltas = {b.name: delta_roblox(b.name) for b in rig.data.bones}
        k = xml.SubElement(seq, "Item", {"class": "Keyframe"})
        kp = xml.SubElement(k, "Properties")
        prop(kp, "string", "Name", "Quadro")
        prop(kp, "float", "Time", round((quadro - inicio) / FPS, 6))
        hrp = pose(k, "HumanoidRootPart", identidade)
        m = pose(hrp, dados["nomeMalha"], identidade)
        raiz = pose(m, "Root", identidade)
        avanco = deltas["Root"].translation.copy()
        avanco.y = 0
        for canto, osso in origem_de.items():
            pose(raiz, canto, componentes(deslocamento(canto, osso, deltas, avanco)))
        if quadro in (inicio, inicio + 2):
            amostras[quadro] = {
                c: componentes(deslocamento(c, o, deltas, avanco))
                for c, o in origem_de.items()
                if c in ("Deformacao_Body_1", "Deformacao_Body_3", "Deformacao_Hand_L_2")
            }
    xml.ElementTree(doc).write(PASTA / (nome + ".rbxmx"), encoding="utf-8", xml_declaration=True)
    relatorio["clipes"][nome] = {
        "quadros": fim - inicio + 1,
        "duracao": (fim - inicio) / FPS,
        "amostras": amostras,
    }
    print("GERADO", nome, fim - inicio + 1, "quadros")
(PASTA / "conversao_reacoes.json").write_text(json.dumps(relatorio, indent=1), encoding="utf-8")
