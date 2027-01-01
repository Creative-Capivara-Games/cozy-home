"""Demonstrate the model, paint and lighting in the same camera as Mel."""
from pathlib import Path
import bpy

scene = bpy.context.scene
out = Path(__file__).resolve().parents[3] / "build/diorama"
out.mkdir(parents=True, exist_ok=True)
scene.render.resolution_percentage = 50
scene.cycles.samples = 24
scene.render.use_freestyle = False
materials = {mat: mat.diffuse_color[:] for mat in bpy.data.materials}
for mat in materials:
    mat.diffuse_color = (.78, .69, .54, 1)
scene.render.filepath = str(out / "clay.png")
bpy.ops.render.render(write_still=True)
for mat, color in materials.items():
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    shader = tree.nodes.new("ShaderNodeEmission")
    shader.inputs["Color"].default_value = color
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs[0], output.inputs["Surface"])
scene.cycles.samples = 6
scene.render.filepath = str(out / "flat.png")
bpy.ops.render.render(write_still=True)
