"""Kit autoral de decoração da caverna: cristais, musgo, rochas, estalactites e estalagmites.

Gera em studs (1 unidade Blender = 1 stud), eixo Y do Roblox = Z do Blender, origem na base
de cada peça (estalactites e cristais de teto: origem no topo, crescendo para baixo).
Cada asset é um objeto com UM material (o Studio define Material/Color: cristais em Neon ou
Glass com PointLight; rochas em Slate/Basalt; musgo em Grass/LeafyGrass).

Uso: blender -b --python gerar_kit.py
Saída: KitDecoracaoCaverna.blend, KitDecoracaoCaverna.fbx, geometria.json, KitDecoracao_Revisao.png
"""

import json
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

PASTA = Path(__file__).resolve().parent
random.seed(2611)

bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene
cena.unit_settings.system = "NONE"

CORES = {
    "Cristal_Turquesa": (0.10, 0.85, 0.80, 1),
    "Cristal_Ambar": (1.00, 0.55, 0.12, 1),
    "Cristal_Violeta": (0.62, 0.28, 1.00, 1),
    "Rocha": (0.22, 0.24, 0.26, 1),
    "Musgo": (0.20, 0.36, 0.14, 1),
}
materiais = {}
for nome, cor in CORES.items():
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = cor
    bsdf.inputs["Roughness"].default_value = 0.25 if nome.startswith("Cristal") else 0.9
    if nome.startswith("Cristal"):
        bsdf.inputs["Emission Color"].default_value = cor
        bsdf.inputs["Emission Strength"].default_value = 1.5
    m.diffuse_color = cor
    materiais[nome] = m


def novo_objeto(nome, bm, material):
    malha = bpy.data.meshes.new(nome)
    bm.to_mesh(malha)
    bm.free()
    malha.materials.append(materiais[material])
    obj = bpy.data.objects.new(nome, malha)
    cena.collection.objects.link(obj)
    return obj


# ---------- Cristais ----------
def lasca(bm, base, direcao, comprimento, raio, lados, giro):
    """Prisma facetado com ponta piramidal, levemente afunilado, ao longo de `direcao`."""
    eixo = direcao.normalized()
    rot = eixo.to_track_quat("Z", "Y").to_matrix().to_4x4()
    aneis = [(0.0, raio * 0.8), (comprimento * 0.70, raio), (comprimento * 0.86, raio * 0.62)]
    vs = []
    for altura, r in aneis:
        anel = []
        for i in range(lados):
            a = giro + i * math.tau / lados
            jitter = 1 + random.uniform(-0.08, 0.08)
            p = Vector((math.cos(a) * r * jitter, math.sin(a) * r * jitter, altura))
            anel.append(bm.verts.new(base + rot @ p))
        vs.append(anel)
    ponta = bm.verts.new(base + rot @ Vector((random.uniform(-0.1, 0.1) * raio, 0, comprimento)))
    bm.faces.new(list(reversed(vs[0])))
    for k in range(len(vs) - 1):
        for i in range(lados):
            j = (i + 1) % lados
            bm.faces.new((vs[k][i], vs[k][j], vs[k + 1][j], vs[k + 1][i]))
    for i in range(lados):
        bm.faces.new((vs[-1][i], vs[-1][(i + 1) % lados], ponta))


def cristal_cluster(nome, material, n, altura, raio, espalhamento, para_baixo=False):
    bm = bmesh.new()
    sinal = -1 if para_baixo else 1
    lasca(bm, Vector((0, 0, 0)), Vector((0, 0, sinal)), altura, raio, 6, random.uniform(0, 1))
    for i in range(n - 1):
        a = i * math.tau / (n - 1) + random.uniform(-0.3, 0.3)
        d = espalhamento * random.uniform(0.45, 1.0)
        base = Vector((math.cos(a) * d, math.sin(a) * d, 0))
        incl = random.uniform(0.25, 0.75)
        direcao = Vector((math.cos(a) * incl, math.sin(a) * incl, sinal))
        lasca(
            bm,
            base,
            direcao,
            altura * random.uniform(0.35, 0.75),
            raio * random.uniform(0.45, 0.8),
            random.choice((5, 6)),
            random.uniform(0, 1),
        )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return novo_objeto(nome, bm, material)


# ---------- Rochas (ico com ruído) ----------
def rocha(nome, tamanho, subdiv=3, rugosidade=0.28, achatar_base=True, semente=0.0):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    for v in bm.verts:
        n = v.co.normalized()
        d = noise.noise(n * 1.6 + Vector((semente, 0, 0))) * rugosidade
        d += noise.noise(n * 4.2 + Vector((0, semente, 0))) * rugosidade * 0.35
        v.co = n * (1 + d)
        v.co.x *= tamanho[0] / 2
        v.co.y *= tamanho[1] / 2
        v.co.z *= tamanho[2] / 2
        if achatar_base and v.co.z < -tamanho[2] * 0.15:
            v.co.z = -tamanho[2] * 0.15 + (v.co.z + tamanho[2] * 0.15) * 0.15
    # Origem na base.
    menor = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= menor
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return novo_objeto(nome, bm, "Rocha")


def espeleotema(nome, altura, raio, para_baixo, semente):
    """Estalactite/estalagmite: cone irregular com anéis de gotejamento."""
    bm = bmesh.new()
    lados, aneis = 9, 7
    sinal = -1 if para_baixo else 1
    camadas = []
    for k in range(aneis):
        t = k / (aneis - 1)
        r = raio * (1 - t) ** 1.35 + 0.05
        anel = []
        for i in range(lados):
            a = i * math.tau / lados
            ruido = 1 + noise.noise(Vector((math.cos(a), math.sin(a), t * 3 + semente))) * 0.25
            anel.append(
                bm.verts.new((math.cos(a) * r * ruido, math.sin(a) * r * ruido, sinal * t * altura))
            )
        camadas.append(anel)
    ponta = bm.verts.new((0, 0, sinal * altura * 1.04))
    tampa = bm.faces.new(camadas[0] if para_baixo else list(reversed(camadas[0])))
    for k in range(aneis - 1):
        for i in range(lados):
            j = (i + 1) % lados
            f = (camadas[k][i], camadas[k][j], camadas[k + 1][j], camadas[k + 1][i])
            bm.faces.new(f if not para_baixo else tuple(reversed(f)))
    for i in range(lados):
        f = (camadas[-1][i], camadas[-1][(i + 1) % lados], ponta)
        bm.faces.new(f if not para_baixo else tuple(reversed(f)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return novo_objeto(nome, bm, "Rocha")


# ---------- Musgo ----------
def musgo_tapete(nome, largura, profundidade, semente):
    """Manta baixa de borda irregular, espessura ~0.35 stud, para pousar no chão/rochas."""
    bm = bmesh.new()
    lados = 22
    topo, base = [], []
    for i in range(lados):
        a = i * math.tau / lados
        r = 1 + noise.noise(Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, semente))) * 0.45
        x, y = math.cos(a) * largura / 2 * r, math.sin(a) * profundidade / 2 * r
        h = 0.25 + abs(noise.noise(Vector((x * 0.4, y * 0.4, semente)))) * 0.25
        base.append(bm.verts.new((x, y, 0.0)))
        topo.append(bm.verts.new((x * 0.92, y * 0.92, h)))
    centro = bm.verts.new((0, 0, 0.45))
    bm.faces.new(list(reversed(base)))
    for i in range(lados):
        j = (i + 1) % lados
        bm.faces.new((base[i], base[j], topo[j], topo[i]))
        bm.faces.new((topo[i], topo[j], centro))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return novo_objeto(nome, bm, "Musgo")


def musgo_pendente(nome, largura, comprimento, fios, semente):
    """Cortina de fios de musgo pendurados (origem no topo, cresce para -Z)."""
    bm = bmesh.new()
    for f in range(fios):
        x = (f / max(1, fios - 1) - 0.5) * largura + random.uniform(-0.2, 0.2)
        c = comprimento * random.uniform(0.45, 1.0)
        w = random.uniform(0.25, 0.45)
        segs = 5
        esq, dir_ = [], []
        for s in range(segs + 1):
            t = s / segs
            dx = noise.noise(Vector((x, t * 2, semente))) * 0.35
            largura_t = w * (1 - t * 0.8)
            esq.append(bm.verts.new((x + dx - largura_t / 2, random.uniform(-0.05, 0.05), -t * c)))
            dir_.append(bm.verts.new((x + dx + largura_t / 2, random.uniform(-0.05, 0.05), -t * c)))
        for s in range(segs):
            bm.faces.new((esq[s], dir_[s], dir_[s + 1], esq[s + 1]))
    return novo_objeto(nome, bm, "Musgo")


assets = []
for cor in ("Turquesa", "Ambar", "Violeta"):
    m = "Cristal_" + cor
    assets.append(cristal_cluster(f"CristalGrande_{cor}", m, 9, 9.0, 1.3, 2.6))
    assets.append(cristal_cluster(f"CristalPequeno_{cor}", m, 5, 3.6, 0.6, 1.1))
    assets.append(cristal_cluster(f"CristalTeto_{cor}", m, 6, 5.0, 0.8, 1.6, para_baixo=True))
assets.append(rocha("Rocha_A", (5, 4, 3.2), semente=1.1))
assets.append(rocha("Rocha_B", (8, 6, 4.5), semente=2.7))
assets.append(rocha("Rocha_C", (3, 2.6, 2.0), subdiv=2, semente=4.3))
assets.append(rocha("Rocha_Parede", (12, 3, 9), rugosidade=0.2, achatar_base=False, semente=6.2))
assets.append(espeleotema("Estalactite_A", 8, 1.4, True, 0.3))
assets.append(espeleotema("Estalactite_B", 14, 2.1, True, 1.7))
assets.append(espeleotema("Estalagmite_A", 6, 1.6, False, 2.9))
assets.append(espeleotema("Estalagmite_B", 10, 2.4, False, 3.8))
assets.append(musgo_tapete("Musgo_Tapete_A", 6, 4, 0.5))
assets.append(musgo_tapete("Musgo_Tapete_B", 10, 6, 2.2))
assets.append(musgo_pendente("Musgo_Pendente", 5, 6, 9, 1.4))

# Converte para o eixo do Roblox na exportação (Y up) e organiza numa grade para revisão.
manifesto = []
for i, obj in enumerate(assets):
    obj.location = ((i % 6) * 16, (i // 6) * 16, 6 if ("Teto" in obj.name or "Estalactite" in obj.name or "Pendente" in obj.name) else 0)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    dims = obj.dimensions
    manifesto.append({"nome": obj.name, "triangulos": tris, "tamanho": [round(dims.x, 2), round(dims.z, 2), round(dims.y, 2)]})

bpy.ops.wm.save_as_mainfile(filepath=str(PASTA / "KitDecoracaoCaverna.blend"))

# Exporta cada peça centrada na própria origem.
for obj in assets:
    obj.select_set(False)
posicoes = {obj.name: obj.location.copy() for obj in assets}
for obj in assets:
    obj.location = (0, 0, 0)
    obj.select_set(True)
bpy.ops.export_scene.fbx(
    filepath=str(PASTA / "KitDecoracaoCaverna.fbx"),
    use_selection=True,
    object_types={"MESH"},
    axis_forward="-Z",
    axis_up="Y",
    apply_unit_scale=True,
    bake_anim=False,
    use_mesh_modifiers=True,
    path_mode="COPY",
    embed_textures=False,
)
for obj in assets:
    obj.location = posicoes[obj.name]
(PASTA / "geometria.json").write_text(json.dumps(manifesto, indent=2), encoding="utf-8")
print("KIT_DECORACAO_EXPORTADO", len(assets), "assets", sum(i["triangulos"] for i in manifesto), "triangulos")

# Prancha de revisão.
bpy.ops.object.light_add(type="SUN", location=(40, -40, 60))
bpy.context.object.data.energy = 3.5
bpy.context.object.rotation_euler = (math.radians(50), 0, math.radians(35))
bpy.ops.object.camera_add(location=(40, -78, 58), rotation=(math.radians(55), 0, 0))
cena.camera = bpy.context.object
cena.camera.data.type = "ORTHO"
cena.camera.data.ortho_scale = 100
cena.world = bpy.data.worlds.new("Fundo")
cena.world.color = (0.03, 0.035, 0.045)
cena.render.engine = "BLENDER_WORKBENCH"
cena.display.shading.light = "STUDIO"
cena.display.shading.color_type = "MATERIAL"
cena.display.shading.show_cavity = True
cena.render.resolution_x, cena.render.resolution_y = 1400, 900
cena.render.filepath = str(PASTA / "KitDecoracao_Revisao.png")
bpy.ops.render.render(write_still=True)
