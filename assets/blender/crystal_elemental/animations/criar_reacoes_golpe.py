"""Cria Reacao_Golpe_Esquerda/Direita a partir da pose de Guarda_Combate.

Reação curta (0,4 s): impacto seco, tronco gira para o lado e inclina para trás,
cabeça chicoteia com atraso, braços se abrem e tudo assenta com uma leve
oscilação de volta à guarda (último quadro = primeiro quadro de Guarda_Combate).
Sem deslocamento da raiz: o recuo é aplicado pelo servidor.

Uso:
  - No Blender aberto: aba Scripting > abrir este arquivo > Run Script (depois salve).
  - Em segundo plano: blender -b CrystalElemental_Animated.blend --python criar_reacoes_golpe.py
    (salva uma cópia em CrystalElemental_Reacoes.blend, sem tocar no arquivo original).
"""

import math
import os

import bpy
from mathutils import Matrix, Vector

PASTA = os.path.dirname(os.path.abspath(__file__))
FPS = 30
QUADROS = 13  # 0,4 s
cena = bpy.data.scenes["Crystal Elemental | Animated"]
rig = bpy.data.objects["CrystalElementalRig"]
guarda = bpy.data.actions["Guarda_Combate"]


def suave(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


def envelope(t, atraso=0.0):
    """Sobe rápido até 1 no impacto e assenta com uma oscilação amortecida até 0."""
    t -= atraso
    if t <= 0:
        return 0.0
    impacto = 0.06
    if t < impacto:
        return math.sin(t / impacto * math.pi / 2)
    u = t - impacto
    fim = (QUADROS - 1) / FPS
    janela = 1 - suave((t + atraso - 0.24) / (fim - 0.24))
    return math.exp(-u * 8) * math.cos(u * 13) * janela


def girar(osso, matriz_rotacao):
    """Gira o osso em espaço de armature em torno da própria cabeça."""
    pb = rig.pose.bones[osso]
    cabeca = pb.matrix.translation.copy()
    pb.matrix = (
        Matrix.Translation(cabeca) @ matriz_rotacao @ Matrix.Translation(-cabeca) @ pb.matrix
    )
    bpy.context.view_layer.update()


def rot(eixo, graus):
    return Matrix.Rotation(math.radians(graus), 4, eixo)


def criar(nome, lado):
    # lado = +1 vira para a esquerda (frente é -Y, esquerda é +X, giro +Z).
    acao = bpy.data.actions.get(nome)
    if acao:
        bpy.data.actions.remove(acao)
    anterior = rig.animation_data.action
    for quadro in range(1, QUADROS + 1):
        t = (quadro - 1) / FPS
        rig.animation_data.action = guarda
        cena.frame_set(1)
        bpy.context.view_layer.update()
        e = envelope(t)
        ec = envelope(t, 0.035)  # cabeça com atraso
        eb = envelope(t, 0.02)  # braços com atraso leve
        girar("Body", rot("Z", lado * 22 * e) @ rot("X", -11 * e))
        girar("Head", rot("Z", lado * 12 * ec) @ rot("X", -13 * ec))
        # Braço do lado que recua se abre; o outro cruza levemente à frente.
        atras = "Shoulder_L" if lado > 0 else "Shoulder_R"
        frente = "Shoulder_R" if lado > 0 else "Shoulder_L"
        sinal_atras = 1 if atras.endswith("_L") else -1
        girar(atras, rot("Y", -sinal_atras * 20 * eb) @ rot("Z", lado * 10 * eb))
        girar(frente, rot("Y", sinal_atras * 6 * eb) @ rot("Z", lado * 14 * eb))
        girar("Forearm_L", rot("Y", -12 * eb))
        girar("Forearm_R", rot("Y", 12 * eb))
        poses = {pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones}
        if quadro == 1:
            acao = bpy.data.actions.new(nome)
            acao.use_fake_user = True
        rig.animation_data.action = acao
        for pb in rig.pose.bones:
            pb.matrix_basis = poses[pb.name]
            pb.rotation_mode = "QUATERNION"
            for caminho in ("location", "rotation_quaternion", "scale"):
                pb.keyframe_insert(caminho, frame=quadro, group=pb.name)
    rig.animation_data.action = anterior
    return acao


for nome, lado in (("Reacao_Golpe_Esquerda", 1), ("Reacao_Golpe_Direita", -1)):
    criar(nome, lado)
    print("CRIADA", nome, QUADROS, "quadros", (QUADROS - 1) / FPS, "s")

if bpy.app.background:
    bpy.ops.wm.save_as_mainfile(
        filepath=os.path.join(PASTA, "CrystalElemental_Reacoes.blend"), copy=True
    )
