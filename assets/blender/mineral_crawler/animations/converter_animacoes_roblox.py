"""Amostra as Actions salvas no Blender para o rig realmente importado no Roblox."""

import bpy
import json
from pathlib import Path
import numpy as np
from mathutils import Matrix
import xml.etree.ElementTree as xml

pasta = Path(__file__).resolve().parent
dados_rig = json.loads((pasta / "rig_importado.json").read_text(encoding="utf-8"))
cena = bpy.data.scenes["Mineral Crawler | Animated"]
bpy.context.window.scene = cena
rig = bpy.data.objects["MineralCrawlerRig"]
for trilha in rig.animation_data.nla_tracks:
    trilha.mute = True


def obter_matriz(componentes):
    matriz = Matrix.Identity(4)
    for linha in range(3):
        matriz[linha][3] = componentes[linha]
        for coluna in range(3):
            matriz[linha][coluna] = componentes[3 + linha * 3 + coluna]
    return matriz


def obter_componentes(matriz):
    return [float(matriz[i][3]) for i in range(3)] + [
        float(matriz[i][j]) for i in range(3) for j in range(3)
    ]


ossos = {osso["nome"]: osso for osso in dados_rig["ossos"]}
referencias = {nome: rig.matrix_world @ rig.data.bones[nome].matrix_local for nome in ossos}
referencias_roblox = {nome: obter_matriz(osso["mundo"]) for nome, osso in ossos.items()}
locais_roblox = {nome: obter_matriz(osso["localizacao"]) for nome, osso in ossos.items()}
origem = np.array([list(referencias[nome].translation) + [1] for nome in ossos])
destino = np.array([list(referencias_roblox[nome].translation) for nome in ossos])
ajuste, _, _, _ = np.linalg.lstsq(origem, destino, rcond=None)
erro = float(np.max(np.linalg.norm(origem @ ajuste - destino, axis=1)))
assert erro < 0.002, ("Referencias do rig divergem", erro)
conversao = Matrix.Identity(4)
for linha in range(3):
    for coluna in range(4):
        conversao[linha][coluna] = float(ajuste[coluna][linha])
inversa = conversao.inverted()


def adicionar_propriedade(propriedades, tipo, nome, valor):
    elemento = xml.SubElement(propriedades, tipo, name=nome)
    elemento.text = str(valor)
    return elemento


def adicionar_pose(pai_xml, nome, componentes, peso=1):
    item = xml.SubElement(pai_xml, "Item", {"class": "Pose"})
    propriedades = xml.SubElement(item, "Properties")
    adicionar_propriedade(propriedades, "string", "Name", nome)
    adicionar_propriedade(propriedades, "float", "Weight", peso)
    adicionar_propriedade(propriedades, "token", "EasingStyle", 0)
    quadro = xml.SubElement(propriedades, "CoordinateFrame", name="CFrame")
    nomes = ["X", "Y", "Z"] + ["R" + str(i) + str(j) for i in range(3) for j in range(3)]
    for chave, valor in zip(nomes, componentes):
        xml.SubElement(quadro, chave).text = str(valor)
    return item


relatorio = {
    "erro_referencia": erro,
    "conversao": [list(linha) for linha in conversao],
    "clipes": {},
}
identidade = obter_componentes(Matrix.Identity(4))
for nome, fim, prioridade in [
    ("Idle", 91, 0),
    ("Walk", 37, 1),
    ("Attack", 40, 2),
    ("Death", 67, 5),
]:
    acao = bpy.data.actions[nome]
    rig.animation_data.action = acao
    rig.animation_data.action_slot = acao.slots[0]
    documento = xml.Element("roblox", version="4")
    sequencia = xml.SubElement(documento, "Item", {"class": "KeyframeSequence"})
    propriedades = xml.SubElement(sequencia, "Properties")
    adicionar_propriedade(propriedades, "string", "Name", "MineralCrawler_" + nome)
    adicionar_propriedade(
        propriedades, "bool", "Loop", "true" if nome in ["Idle", "Walk"] else "false"
    )
    adicionar_propriedade(propriedades, "token", "Priority", prioridade)
    quadros = []
    for numero in range(1, fim + 1):
        cena.frame_set(numero)
        bpy.context.view_layer.update()
        atuais = {}
        for osso_nome in ossos:
            atual_blender = rig.matrix_world @ rig.pose.bones[osso_nome].matrix
            atuais[osso_nome] = (
                conversao
                @ atual_blender
                @ referencias[osso_nome].inverted()
                @ inversa
                @ referencias_roblox[osso_nome]
            )
        poses = {}
        for osso_nome, osso in ossos.items():
            local_atual = atuais[osso_nome]
            if osso["pai"] in atuais:
                local_atual = atuais[osso["pai"]].inverted() @ local_atual
            transformacao = locais_roblox[osso_nome].inverted() @ local_atual
            poses[osso_nome] = obter_componentes(transformacao)
        tempo = (numero - 1) / 30
        quadros.append({"tempo": tempo, "poses": poses})
        quadro = xml.SubElement(sequencia, "Item", {"class": "Keyframe"})
        propriedades_quadro = xml.SubElement(quadro, "Properties")
        adicionar_propriedade(propriedades_quadro, "string", "Name", "Quadro_" + str(numero))
        adicionar_propriedade(propriedades_quadro, "float", "Time", tempo)
        raiz_pose = adicionar_pose(quadro, "HumanoidRootPart", identidade, 0)
        malha_pose = adicionar_pose(raiz_pose, dados_rig["nomeMalha"], identidade, 0)
        itens = {}
        for osso_nome, osso in ossos.items():
            pai = itens.get(osso["pai"], malha_pose)
            itens[osso_nome] = adicionar_pose(pai, osso_nome, poses[osso_nome])
        if nome == "Attack" and numero == 20:
            marcador = xml.SubElement(quadro, "Item", {"class": "KeyframeMarker"})
            propriedades_marcador = xml.SubElement(marcador, "Properties")
            adicionar_propriedade(propriedades_marcador, "string", "Name", "Hit")
            adicionar_propriedade(propriedades_marcador, "string", "Value", "")
    xml.ElementTree(documento).write(
        pasta / ("MineralCrawler_" + nome + ".rbxmx"), encoding="utf-8", xml_declaration=True
    )
    (pasta / (nome + "_poses.json")).write_text(
        json.dumps(quadros, separators=(",", ":")), encoding="utf-8"
    )
    relatorio["clipes"][nome] = {
        "quadros": len(quadros),
        "duracao": (fim - 1) / 30,
        "ossos": len(ossos),
    }
(pasta / "conversao_roblox.json").write_text(json.dumps(relatorio, indent=2), encoding="utf-8")
print("CONVERSAO_ROBLOX", json.dumps(relatorio))
