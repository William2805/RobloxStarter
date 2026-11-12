"""Modela o kit original da Mina do Veio Perdido no Blender, em studs de projeto."""

import bpy
import math
import random
import json
from pathlib import Path
from mathutils import Vector

pasta = Path(__file__).resolve().parent
random.seed(418)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
materiais = {}
for nome, cor in {
    "Pedra": (0.23, 0.27, 0.28, 1),
    "Ruina": (0.39, 0.40, 0.35, 1),
    "Madeira": (0.28, 0.16, 0.075, 1),
    "Ferro": (0.12, 0.13, 0.14, 1),
    "Turquesa": (0.13, 0.69, 0.65, 1),
    "Ambar": (0.88, 0.43, 0.12, 1),
}.items():
    material = bpy.data.materials.new(nome)
    material.diffuse_color = cor
    material.use_nodes = True
    material.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = cor
    material.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.82
    materiais[nome] = material


def criar_malha(nome, vertices, faces, material):
    dados = bpy.data.meshes.new(nome)
    dados.from_pydata([(x, -z, y) for x, y, z in vertices], [], faces)
    dados.update()
    objeto = bpy.data.objects.new(nome, dados)
    bpy.context.collection.objects.link(objeto)
    dados.materials.append(materiais[material])
    return objeto


def criar_bloco(nome, centro, tamanho, material, chanfro=0.15):
    x, y, z = centro
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -z, y))
    objeto = bpy.context.object
    objeto.name = nome
    objeto.scale = (tamanho[0], tamanho[2], tamanho[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    objeto.data.materials.append(materiais[material])
    if chanfro:
        modificador = objeto.modifiers.new("ArestasGastadas", "BEVEL")
        modificador.width = chanfro
        modificador.segments = 1
        bpy.ops.object.modifier_apply(modifier=modificador.name)
    return objeto


def criar_rocha(nome, centro, tamanho, subdivisoes=1):
    x, y, z = centro
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisoes, radius=1, location=(x, -z, y))
    objeto = bpy.context.object
    objeto.name = nome
    for vertice in objeto.data.vertices:
        vertice.co *= random.uniform(0.82, 1.12)
    objeto.scale = (tamanho[0] / 2, tamanho[2] / 2, tamanho[1] / 2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    objeto.data.materials.append(materiais["Pedra"])
    return objeto


def unir_asset(nome, objetos):
    bpy.ops.object.select_all(action="DESELECT")
    for objeto in objetos:
        objeto.select_set(True)
    bpy.context.view_layer.objects.active = objetos[0]
    bpy.ops.object.join()
    objeto = bpy.context.object
    objeto.name = nome
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    modificador = objeto.modifiers.new("Triangulacao", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier=modificador.name)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=0.025)
    bpy.ops.object.mode_set(mode="OBJECT")
    # Material unico por asset facilita recoloracao e reutilizacao no Studio.
    objeto.data.materials.clear()
    objeto.data.materials.append(
        materiais[
            (
                "Turquesa"
                if "Turquesa" in nome
                else (
                    "Ambar"
                    if "Ambar" in nome
                    else (
                        "Madeira"
                        if "Placa" in nome or "Madeira" in nome
                        else "Ruina" if "Ruina" in nome else "Pedra"
                    )
                )
            )
        ]
    )
    for poligono in objeto.data.polygons:
        poligono.material_index = 0
    return objeto


assets = []
for nome, material in [("CristaisTurquesa", "Turquesa"), ("CristaisAmbar", "Ambar")]:
    objetos = []
    for indice, (x, z, h, r) in enumerate(
        [
            (0, 0, 6, 1),
            (-1.8, 0.8, 3.7, 0.7),
            (1.7, 0.4, 4.6, 0.8),
            (0.7, -1.3, 2.8, 0.55),
            (-1.2, -1.1, 2.4, 0.5),
        ]
    ):
        vertices = []
        inclinacao = (x * 0.22, z * 0.22)
        for altura, raio in [(0, r * 0.85), (h * 0.73, r), (h * 0.91, r * 0.58)]:
            for lado in range(6):
                angulo = lado * math.tau / 6 + indice * 0.47
                vertices.append(
                    (
                        x + math.cos(angulo) * raio + inclinacao[0] * altura / h,
                        altura,
                        z + math.sin(angulo) * raio + inclinacao[1] * altura / h,
                    )
                )
        vertices.append((x + inclinacao[0], h, z + inclinacao[1]))
        faces = [(5, 4, 3, 2, 1, 0)]
        for anel in range(2):
            for lado in range(6):
                seguinte = (lado + 1) % 6
                faces.append(
                    (
                        anel * 6 + lado,
                        anel * 6 + seguinte,
                        (anel + 1) * 6 + seguinte,
                        (anel + 1) * 6 + lado,
                    )
                )
        faces += [(12 + lado, 12 + (lado + 1) % 6, 18) for lado in range(6)]
        objetos.append(criar_malha(nome, vertices, faces, material))
    assets.append(unir_asset(nome, objetos))

objetos = [
    criar_bloco("Base", (0, 0.5, 0), (4, 1, 4), "Ruina", 0.25),
    criar_bloco("Capitel", (0, 12.5, 0), (4, 1, 4), "Ruina", 0.22),
]
for indice in range(5):
    bloco = criar_bloco(
        "Tambor",
        (random.uniform(-0.12, 0.12), 1.2 + indice * 2.2, 0),
        (2.7, 2.15, 2.8),
        "Ruina",
        0.24,
    )
    bloco.rotation_euler.z = random.uniform(-0.045, 0.045)
    objetos.append(bloco)
assets.append(unir_asset("PilastraRuina", objetos))

objetos = []
for lado in (-1, 1):
    for nivel in range(4):
        objetos.append(
            criar_bloco("Pilar", (lado * 10, 1.15 + nivel * 2.25, 0), (2.5, 2.2, 3), "Ruina", 0.22)
        )
for indice in range(11):
    inicio = indice * math.pi / 11
    fim = (indice + 1) * math.pi / 11 - 0.016
    vertices = []
    for z in (-1.65, 1.65):
        for raio, angulo in [(8.8, inicio), (11.2, inicio), (11.2, fim), (8.8, fim)]:
            vertices.append((math.cos(angulo) * raio, 8.7 + math.sin(angulo) * raio * 0.65, z))
    objetos.append(
        criar_malha(
            "Aduela",
            vertices,
            [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)],
            "Ruina",
        )
    )
assets.append(unir_asset("ArcoRuina", objetos))

objetos = [
    criar_bloco("Esteio", (lado * 9, 7.5, 0), (1.3, 15, 1.6), "Madeira", 0.12) for lado in (-1, 1)
]
objetos.append(criar_bloco("Travessa", (0, 15.2, 0), (20, 1.4, 1.8), "Madeira", 0.16))
for lado in (-1, 1):
    mao = criar_bloco("MaoFrancesa", (lado * 7.6, 13.4, 0), (0.7, 4.3, 0.9), "Madeira", 0.08)
    mao.rotation_euler.y = lado * 0.7
    objetos.append(mao)
assets.append(unir_asset("ArcoMadeira", objetos))

objetos = [criar_bloco("Haste", (0, 2.4, 0.25), (0.5, 4.8, 0.5), "Madeira", 0.06)]
for nivel in range(2):
    vertices = [
        (-4, 4.1 + nivel * 0.82, -0.18),
        (3.1, 4.1 + nivel * 0.82, -0.18),
        (4.1, 4.5 + nivel * 0.82, -0.18),
        (3.1, 4.9 + nivel * 0.82, -0.18),
        (-4, 4.9 + nivel * 0.82, -0.18),
    ]
    vertices += [(x, y, 0.18) for x, y, z in vertices]
    objetos.append(
        criar_malha(
            "Tabua",
            vertices,
            [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)]
            + [(i, (i + 1) % 5, (i + 1) % 5 + 5, i + 5) for i in range(5)],
            "Madeira",
        )
    )
assets.append(unir_asset("PlacaDirecional", objetos))

objetos = []
for indice in range(7):
    objetos.append(
        criar_rocha(
            "Estrato",
            ((indice % 2) * 0.8, 1.4 + indice * 2.4, 0),
            (4.2, 4.4, 9.5 + random.random() * 1.5),
            2,
        )
    )
assets.append(unir_asset("ParedeEstratificada", objetos))
assets.append(
    unir_asset(
        "PedrasSoltas",
        [
            criar_rocha("Pedra", (x, 0.4, z), (r, random.uniform(0.5, 1.3), r * 0.8))
            for x, z, r in [(-2, 0, 2.8), (0, 0.7, 2.4), (1.8, -0.2, 1.6), (-0.4, -1.5, 1.1)]
        ],
    )
)

# Abobada aberta nas duas extremidades; laterais quase verticais e topo facetado.
secao = [
    (-10, 0),
    (-10, 10),
    (-8.4, 14),
    (-5, 17),
    (0, 18.4),
    (5, 17),
    (8.4, 14),
    (10, 10),
    (10, 0),
]
vertices = []
for z in (-8, 0, 8):
    for indice, (x, y) in enumerate(secao):
        vertices.append((x + random.uniform(-0.22, 0.22), y + random.uniform(-0.12, 0.12), z))
faces = []
for anel in range(2):
    for indice in range(8):
        faces.append(
            (
                anel * 9 + indice,
                anel * 9 + indice + 1,
                (anel + 1) * 9 + indice + 1,
                (anel + 1) * 9 + indice,
            )
        )
assets.append(unir_asset("AbobadaGaleria", [criar_malha("Casca", vertices, faces, "Pedra")]))

manifesto = []
for indice, objeto in enumerate(assets):
    pontos = [objeto.matrix_world @ Vector(canto) for canto in objeto.bound_box]
    manifesto.append(
        {
            "nome": objeto.name,
            "triangulos": len(objeto.data.polygons),
            "dimensoes_blender": list(objeto.dimensions),
        }
    )
    objeto.location = ((indice % 5) * 30, (indice // 5) * 35, 0)
bpy.context.scene.unit_settings.system = "NONE"
bpy.ops.wm.save_as_mainfile(filepath=str(pasta / "KitMina.blend"))
bpy.ops.object.select_all(action="DESELECT")
for objeto in assets:
    objeto.select_set(True)
bpy.ops.export_scene.fbx(
    filepath=str(pasta / "KitMina.fbx"),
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
(pasta / "geometria.json").write_text(json.dumps(manifesto, indent=2), encoding="utf-8")
print(
    "KIT_MINA_EXPORTADO",
    len(assets),
    "assets",
    sum(item["triangulos"] for item in manifesto),
    "triangulos",
)

# Prancha de revisao visual com todos os modulos, sem alterar o arquivo de exportacao.
bpy.ops.object.light_add(type="AREA", location=(35, -20, 70))
bpy.context.object.data.energy = 3500
bpy.context.object.data.shape = "DISK"
bpy.context.object.data.size = 65
bpy.ops.object.camera_add(location=(105, -90, 100))
camera = bpy.context.object
camera.rotation_euler = (Vector((60, 15, 5)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.type = "ORTHO"
camera.data.ortho_scale = 165
bpy.context.scene.camera = camera
bpy.context.scene.render.engine = "CYCLES"
bpy.context.scene.cycles.samples = 16
bpy.context.scene.world.color = (0.32, 0.32, 0.32)
bpy.context.scene.render.resolution_x = 1440
bpy.context.scene.render.resolution_y = 900
bpy.context.scene.render.resolution_percentage = 100
bpy.context.scene.render.filepath = str(pasta / "KitMina_Revisao.png")
bpy.ops.render.render(write_still=True)
