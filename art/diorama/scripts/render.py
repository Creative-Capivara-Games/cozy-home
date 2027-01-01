"""Blender 4.3.2, offline only. Reopen the master for each finish."""
import argparse
import json
import sys
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[1]
FINISHES = json.loads((ROOT / "references/finishes.json").read_text())
OUT = ROOT.parents[1] / "build/diorama"


def color(hex_code):
    def linear(i):
        x = int(hex_code[i:i+2], 16) / 255
        return x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4

    return (*map(linear, (0, 2, 4)), 1.0)


def finish_scene(scene, finish):
    # The paint layer preserves the silhouette and some soft contact lighting.
    scene.render.line_thickness = finish["ink"]
    for name, value in finish["colors"].items():
        bpy.data.materials[name].diffuse_color = color(value)
    if not finish["fill"]:
        return
    for mat in bpy.data.materials:
        mat.use_nodes = True
        tree = mat.node_tree
        tree.nodes.clear()
        diffuse = tree.nodes.new("ShaderNodeBsdfDiffuse")
        flat = tree.nodes.new("ShaderNodeEmission")
        diffuse.inputs["Color"].default_value = mat.diffuse_color
        flat.inputs["Color"].default_value = mat.diffuse_color
        mix = tree.nodes.new("ShaderNodeMixShader")
        mix.inputs[0].default_value = finish["fill"]
        output = tree.nodes.new("ShaderNodeOutputMaterial")
        tree.links.new(diffuse.outputs[0], mix.inputs[1])
        tree.links.new(flat.outputs[0], mix.inputs[2])
        tree.links.new(mix.outputs[0], output.inputs["Surface"])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("finish", choices=FINISHES)
    parser.add_argument("--scale", action="store_true")
    parser.add_argument("--quick", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    scene = bpy.context.scene
    finish_scene(scene, FINISHES[args.finish])
    name = args.finish
    if args.scale:
        references = bpy.data.collections["Scale references"]
        references.hide_viewport = references.hide_render = False
        name += "-scale"
    if args.quick:
        scene.render.resolution_percentage = 50
        scene.cycles.samples = 10
        scene.render.line_thickness *= .5
        name += "-quick"
    OUT.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(OUT / (name + ".png"))
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
