"""Renderiza um tufo de fumaça volumétrico (ruído 4D animado, Cycles) em 64 quadros com
fundo transparente para um flipbook 8x8 (1024x1024, 128 px por quadro) usado nos
ParticleEmitter da porta de névoa. O tufo ocupa o quadro inteiro, com borda difusa, e
evolui suavemente (a dimensão W do ruído avança a cada quadro).

Uso: blender -b --python gerar_fumaca.py
Saída: quadros/quadro_XX.png (montar com montar_folha.py).
"""

import math
from pathlib import Path

import bpy

PASTA = Path(__file__).resolve().parent
QUADROS = PASTA / "quadros"
QUADROS.mkdir(exist_ok=True)
TOTAL = 64

bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene

bpy.ops.mesh.primitive_cube_add(size=2, location=(0, 0, 0))
volume_obj = bpy.context.object

mat = bpy.data.materials.new("Fumaca")
mat.use_nodes = True
arvore = mat.node_tree
nos = arvore.nodes
nos.clear()
ligar = arvore.links.new

saida = nos.new("ShaderNodeOutputMaterial")
volume = nos.new("ShaderNodeVolumePrincipled")
volume.inputs["Color"].default_value = (0.9, 0.91, 0.93, 1)
volume.inputs["Anisotropy"].default_value = 0.3

coord = nos.new("ShaderNodeTexCoord")
ruido = nos.new("ShaderNodeTexNoise")
ruido.noise_dimensions = "4D"
ruido.inputs["Scale"].default_value = 1.6
ruido.inputs["Detail"].default_value = 8.0
ruido.inputs["Roughness"].default_value = 0.62
ligar(coord.outputs["Object"], ruido.inputs["Vector"])
w = ruido.inputs["W"]

# Falloff radial: densidade some suavemente até a borda da esfera de raio ~0.95.
comprimento = nos.new("ShaderNodeVectorMath")
comprimento.operation = "LENGTH"
ligar(coord.outputs["Object"], comprimento.inputs[0])
mapa = nos.new("ShaderNodeMapRange")
mapa.inputs["From Min"].default_value = 0.25
mapa.inputs["From Max"].default_value = 0.95
mapa.inputs["To Min"].default_value = 1.0
mapa.inputs["To Max"].default_value = 0.0
ligar(comprimento.outputs["Value"], mapa.inputs["Value"])

# Densidade = max(0, ruido - 0.42) * falloff^1.5 * ganho
sub = nos.new("ShaderNodeMath")
sub.operation = "SUBTRACT"
sub.inputs[1].default_value = 0.42
sub.use_clamp = True
ligar(ruido.outputs["Fac"], sub.inputs[0])
pot = nos.new("ShaderNodeMath")
pot.operation = "POWER"
pot.inputs[1].default_value = 1.5
ligar(mapa.outputs["Result"], pot.inputs[0])
mult = nos.new("ShaderNodeMath")
mult.operation = "MULTIPLY"
ligar(sub.outputs["Value"], mult.inputs[0])
ligar(pot.outputs["Value"], mult.inputs[1])
ganho = nos.new("ShaderNodeMath")
ganho.operation = "MULTIPLY"
ganho.inputs[1].default_value = 22.0
ligar(mult.outputs["Value"], ganho.inputs[0])
ligar(ganho.outputs["Value"], volume.inputs["Density"])
ligar(volume.outputs["Volume"], saida.inputs["Volume"])
volume_obj.data.materials.append(mat)

bpy.ops.object.light_add(type="SUN", location=(2, -3, 4))
sol = bpy.context.object
sol.data.energy = 2.6
sol.rotation_euler = (math.radians(45), 0, math.radians(25))
bpy.ops.object.camera_add(location=(0, -6, 0), rotation=(math.radians(90), 0, 0))
cena.camera = bpy.context.object
cena.camera.data.type = "ORTHO"
cena.camera.data.ortho_scale = 2.05
mundo = bpy.data.worlds.new("Mundo")
mundo.color = (0.35, 0.36, 0.38)
cena.world = mundo

cena.render.engine = "CYCLES"
cena.cycles.samples = 32
cena.cycles.volume_bounces = 2
cena.cycles.volume_step_rate = 0.5
cena.render.film_transparent = True
cena.render.resolution_x = cena.render.resolution_y = 128
cena.render.image_settings.file_format = "PNG"
cena.render.image_settings.color_mode = "RGBA"

for i in range(TOTAL):
    w.default_value = i * 0.045
    volume_obj.rotation_euler = (0, 0, i * 0.012)
    cena.render.filepath = str(QUADROS / f"quadro_{i:02d}.png")
    bpy.ops.render.render(write_still=True)
print("FUMACA_QUADROS", TOTAL)
