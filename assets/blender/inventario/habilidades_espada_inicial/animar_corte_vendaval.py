"""C (Corte de Vendaval) a partir das poses-chave do usuário na própria ação CorteVendaval.

Quadro 1 = guarda com o braço no lugar, 10 = fim da preparação (braço e perna erguidos),
25 = fim do golpe (com inércia até 30). O marcador Lancar (quadro 26 = 0,25 s) é quando o servidor solta a onda.
Os quadros 11-24 do usuário exageravam o recuo; aqui viram uma antecipação curta e o arco.
Uso: blender -b HabilidadesEspadaInicialR6.blend --python animar_corte_vendaval.py
"""

import importlib.util
import math
from pathlib import Path
import xml.etree.ElementTree as xml

import bpy
from mathutils import Matrix, Quaternion, Vector

pasta = Path(__file__).resolve().parent
FPS = 100
BAIXO = Vector((0, 0, -1))

exportador_caminho = (
    Path.home() / "AppData/Roaming/Blender Foundation/Blender/5.2/scripts/addons"
    / "RBX_Animation_Importer-Cautioned.py"
)
especificacao = importlib.util.spec_from_file_location("exportador_habilidades", exportador_caminho)
exportador = importlib.util.module_from_spec(especificacao)
especificacao.loader.exec_module(exportador)

if bpy.context.mode != "OBJECT":
    bpy.ops.object.mode_set(mode="OBJECT")
cena = bpy.context.scene
cena.render.fps = FPS
rigue = bpy.data.objects["__Rig"]
ossos = ["Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]
for faixa in rigue.animation_data.nla_tracks:
    faixa.mute = True


ARCO_POR_FORA = True  # False volta ao sentido anterior
EXAGERO = 0.10  # antecipação e overshoot além das poses do usuário


def ler_pose(acao, quadro: int) -> dict:
    rigue.animation_data.action = acao
    cena.frame_set(quadro)
    bpy.context.view_layer.update()
    return {
        n: (rigue.pose.bones[n].rotation_quaternion.copy(), rigue.pose.bones[n].location.copy())
        for n in ossos
    }


def misturar(a: dict, b: dict, t: float) -> dict:
    """Slerp/lerp por osso; t fora de [0, 1] extrapola (antecipação/overshoot)."""
    saida = {}
    for n in ossos:
        qa, la = a[n]
        qb, lb = b[n]
        if qa.dot(qb) < 0:
            qb = Quaternion(-qb)
        if 0 <= t <= 1:
            q = qa.slerp(qb, t)
        else:
            eixo, angulo = (qa.inverted() @ qb).to_axis_angle()
            q = qa @ Quaternion(eixo, angulo * t)
        saida[n] = (q.normalized(), la.lerp(lb, t))
    return saida


def aplicar_basis(pose: dict):
    for n in ossos:
        osso = rigue.pose.bones[n]
        osso.rotation_mode = "QUATERNION"
        osso.rotation_quaternion, osso.location = pose[n]
    bpy.context.view_layer.update()


def matriz_braco(pose: dict) -> Matrix:
    aplicar_basis(pose)
    return rigue.pose.bones["Right Arm"].matrix.copy()


def arco_braco(inicio: dict, fim: dict):
    """Separa a rotação do braço direito em giro horizontal (eixo Z) + resto, escolhendo
    o sentido em que a mão passa pela FRENTE do corpo: corte curvo, não deslize para cima."""
    ri = matriz_braco(inicio).to_quaternion()
    rf = matriz_braco(fim).to_quaternion()
    delta = rf @ ri.inverted()
    # Swing-twist em torno de Z.
    torcao = Quaternion((delta.w, 0, 0, delta.z)).normalized()
    giro = torcao.angle if torcao.z >= 0 else -torcao.angle
    giro = (giro + math.pi) % (2 * math.pi) - math.pi
    # delta = torcao @ resto: o giro horizontal é aplicado por fora (mesma ordem usada no arco).
    resto = torcao.inverted() @ delta
    candidatos = []
    for candidato in (giro, giro - 2 * math.pi, giro + 2 * math.pi):
        if abs(candidato) > 2 * math.pi:
            continue
        meio = Quaternion((0, 0, 1), candidato / 2) @ Quaternion().slerp(resto, 0.5) @ ri
        mao = meio.to_matrix() @ BAIXO  # direção ombro -> mão
        candidatos.append((mao.y, candidato))
    candidatos.sort(reverse=True)
    # Revisado com o usuário: o caminho "pela frente" atravessava o corpo; o arco vai por fora.
    return ri, resto, candidatos[-1 if ARCO_POR_FORA else 0][1]


def pose_com_arco(base_pose: dict, ri, resto, giro: float, t: float) -> dict:
    aplicar_basis(base_pose)
    braco = rigue.pose.bones["Right Arm"]
    rot = Quaternion((0, 0, 1), giro * t) @ Quaternion().slerp(resto, max(0.0, min(1.0, t))) @ ri
    braco.matrix = Matrix.Translation(braco.head) @ rot.to_matrix().to_4x4()
    bpy.context.view_layer.update()
    return capturar()


def capturar() -> dict:
    return {
        n: (rigue.pose.bones[n].rotation_quaternion.copy(), rigue.pose.bones[n].location.copy())
        for n in ossos
    }


def misturar_basis(a: dict, b: dict, t: float) -> dict:
    saida = {}
    for n in ossos:
        qa, la = a[n]
        qb, lb = b[n]
        if qa.dot(qb) < 0:
            qb = Quaternion(-qb)
        saida[n] = (qa.slerp(qb, t), la.lerp(lb, t))
    return saida


def suave(t: float) -> float:
    return t * t * (3 - 2 * t)


def guardar_copia(nome: str, sufixo: str):
    if nome in bpy.data.actions and f"{nome}_{sufixo}" not in bpy.data.actions:
        copia = bpy.data.actions[nome].copy()
        copia.name = f"{nome}_{sufixo}"
        copia.use_fake_user = True


fonte = bpy.data.actions.get("PosesUsuario_CorteVendaval") or bpy.data.actions["CorteVendaval"]
if "PosesUsuario_CorteVendaval" not in bpy.data.actions:
    copia = fonte.copy()
    copia.name = "PosesUsuario_CorteVendaval"
    copia.use_fake_user = True
    fonte = copia
inicio = ler_pose(fonte, 1)
preparo = ler_pose(fonte, 10)
golpe = ler_pose(fonte, 25)
guarda = ler_pose(fonte, 51)
antecipacao = misturar(golpe, preparo, 1.05)  # aperta só um pouco além da preparação
ri, resto, giro = arco_braco(antecipacao, golpe)
rigue.animation_data.action = None


INERCIA = 0.14  # quanto o golpe continua além da pose 25 (fração do arco)
ESTICAR = 0.35  # studs: o braço se afasta do ombro nos quadros mais rápidos (efeito de borrão)


def esticar(pose: dict, quanto: float) -> dict:
    """Desloca o braço direito ao longo do próprio eixo. O R6 não aceita escala em
    animações (Motor6D é rígido), então o "borrão" é simulado separando o braço do ombro."""
    if quanto <= 0:
        return pose
    aplicar_basis(pose)
    braco = rigue.pose.bones["Right Arm"]
    eixo = (braco.tail - braco.head).normalized()
    braco.matrix = Matrix.Translation(eixo * quanto) @ braco.matrix
    bpy.context.view_layer.update()
    return capturar()


def poses_vendaval():
    # 1-10 sobe braço e perna; 10-16 antecipação curta; 16-25 golpe em arco acelerando;
    # 25-30 inércia: o golpe continua para baixo desacelerando; 30-51 volta à guarda.
    # A onda é lançada no quadro 26 (0,25 s).
    fim_inercia = None
    for quadro in range(1, 52):
        if quadro <= 10:
            yield quadro, misturar(inicio, preparo, suave((quadro - 1) / 9))
        elif quadro <= 16:
            yield quadro, misturar(preparo, antecipacao, suave((quadro - 10) / 6))
        elif quadro <= 30:
            if quadro <= 25:
                t = ((quadro - 16) / 9) ** 1.6
            else:
                u = (quadro - 25) / 5
                t = 1 + INERCIA * (1 - (1 - u) ** 2)  # desacelera até parar no 30
            pose = pose_com_arco(misturar(antecipacao, golpe, t), ri, resto, giro, t)
            # Esticamento proporcional à velocidade: máximo perto do impacto, some na inércia.
            velocidade = max(0.0, min(1.0, (t - 0.35) / 0.55)) if quadro <= 25 else 1 - (quadro - 25) / 4
            pose = esticar(pose, ESTICAR * max(0.0, velocidade))
            if quadro == 30:
                fim_inercia = pose
            yield quadro, pose
        else:
            yield quadro, misturar(fim_inercia, guarda, suave((quadro - 30) / 21))


def criar_acao(nome: str, quadros):
    quadros = list(quadros)
    antiga = bpy.data.actions.get(nome)
    if antiga:
        antiga.name = f"{nome}_Removida"
    acao = bpy.data.actions.new(nome)
    acao.use_fake_user = True
    rigue.animation_data.action = acao
    for quadro, pose in quadros:
        for n in ossos:
            osso = rigue.pose.bones[n]
            osso.rotation_mode = "QUATERNION"
            osso.rotation_quaternion, osso.location = pose[n]
            osso.keyframe_insert("rotation_quaternion", frame=quadro, group=n)
            osso.keyframe_insert("location", frame=quadro, group=n)
    if antiga:
        bpy.data.actions.remove(antiga)
    rigue.animation_data.action = None
    return acao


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


def exportar(acao, total: int, marcadores: dict, repetir: bool):
    identidade = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
    documento = xml.Element("roblox", version="4")
    sequencia = xml.SubElement(documento, "Item", {"class": "KeyframeSequence"})
    props = xml.SubElement(sequencia, "Properties")
    propriedade(props, "string", "Name", acao.name)
    propriedade(props, "bool", "Loop", str(repetir).lower())
    propriedade(props, "token", "Priority", 5)
    rigue.animation_data.action = acao
    for numero in range(1, total + 1):
        cena.frame_set(numero)
        bpy.context.view_layer.update()
        estado = exportador.serialize_animation_state(rigue)
        assert all(math.isfinite(v) for osso in ossos for v in estado[osso])
        quadro = xml.SubElement(sequencia, "Item", {"class": "Keyframe"})
        qprops = xml.SubElement(quadro, "Properties")
        propriedade(qprops, "string", "Name", f"Quadro_{numero:03d}")
        propriedade(qprops, "float", "Time", (numero - 1) / FPS)
        if numero in marcadores:
            marcador = xml.SubElement(quadro, "Item", {"class": "KeyframeMarker"})
            mprops = xml.SubElement(marcador, "Properties")
            propriedade(mprops, "string", "Name", marcadores[numero])
            propriedade(mprops, "string", "Value", acao.name)
        raiz = criar_pose(quadro, "HumanoidRootPart", identidade, 0)
        torso = criar_pose(raiz, "Torso", estado["Torso"])
        for osso in ossos[1:]:
            criar_pose(torso, osso, estado[osso])
    xml.ElementTree(documento).write(pasta / f"{acao.name}.rbxmx", encoding="utf-8")


vendaval = criar_acao("CorteVendaval", poses_vendaval())
exportar(vendaval, 51, {26: "Lancar"}, False)
rigue.animation_data.action = vendaval
cena.frame_start = 1
cena.frame_end = 51
cena.frame_set(1)
bpy.ops.wm.save_mainfile()
print("VENDAVAL_PRONTO", giro)
