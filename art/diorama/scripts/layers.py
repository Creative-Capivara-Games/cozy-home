"""Render isolated Mel geometry, masks and projected anchor information."""
import json
import math
from pathlib import Path
import sys

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from render import ROOT, OUT, FINISHES, finish_scene

SCENE = bpy.context.scene
SIZE = SCENE.render.resolution_x
STAGE = OUT / "passes"
# Root rotations are relative to the approved pose. For each wall-facing item
# export the alternate visible side, without reflecting the artwork.
ANGLES = {"cabinet": 90, "fixed_shelf": 90, "framed_show_poster": 90,
          "sofa": -90, "radio": 90, "rug": 90}
MOUNTS = {"clock": "left", "fixed_shelf": "back", "framed_show_poster": "back"}
ORDER = ["room", "clock", "framed_show_poster", "fixed_shelf", "books",
         "vintage_figure", "rug", "cabinet", "radio", "plant", "sofa", "floor_lamp"]
# Support plane centre relative to the Blender pivot, width and depth in metres.
TOPS = {"cabinet": [[0, 0, .95], [1.32, .50]], "fixed_shelf": [[0, -.145, 0], [1.21, .29]]}
TURN_GROUPS = ("sofa", "cabinet", "rug", "radio", "books", "plant", "vintage_figure")


def point(location):
    uv = world_to_camera_view(SCENE, SCENE.camera, Vector(location))
    return Vector((uv.x * SIZE, (1 - uv.y) * SIZE))


def numbers(v):
    return [round(value, 5) for value in v]


def paintable(obj):
    group = obj.parent.name
    mat = obj.active_material.name
    if group == "cabinet":
        return mat in ("aqua", "turq") and obj.location.y < -.2
    if group == "sofa":
        return mat in ("coral", "melon", "brick") and obj.dimensions.y > .1
    if group == "floor_lamp":
        return mat == "yellow" and obj.location.z > 1
    if group == "architecture":
        return abs(obj.dimensions.z - 2.7) < .005
    return (group, mat) in (("plant", "coral"), ("fixed_shelf", "wood"))


def matte(visible):
    material = bpy.data.materials.new("Paint" if visible else "Occluder")
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = tree.nodes.new("ShaderNodeEmission" if visible else "ShaderNodeHoldout")
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs[0], output.inputs["Surface"])
    return material


def save(name):
    SCENE.render.filepath = str(STAGE / (name + ".png"))
    bpy.ops.render.render(write_still=True)


def room_masks(meshes, mats):
    """Use the actual window, panelling and trim as holdouts for each finish."""
    original = [o.active_material for o in meshes]
    SCENE.render.use_freestyle = False
    SCENE.cycles.samples = 6
    for surface in ("left", "back", "floor"):
        for o, material in zip(meshes, original):
            wall = abs(o.dimensions.z - 2.7) < .005
            board = material.name in ("oak", "plank") and abs(o.dimensions.z - .028) < .001
            region = ("left" if o.dimensions.x < .2 else "back") if wall else "floor"
            o.active_material = mats[o.parent.name == "architecture" and (wall or board) and region == surface]
        save("room_" + surface)
    for o, mat in zip(meshes, original):
        o.active_material = mat
    SCENE.cycles.samples = 48
    SCENE.render.use_freestyle = True


def render_part(group, angle, mats, decor=False):
    render = SCENE.render
    key = group if angle == 0 else group + "_turn"
    if angle and angle != ANGLES.get(group):
        key = group + "_q" + str(angle // 90 % 4)
    names = {"architecture", "window"} if group == "room" else {group}
    meshes = []
    for o in SCENE.objects:
        if o.type == "MESH":
            o.hide_render = o.parent.name not in names
            if not o.hide_render:
                meshes.append(o)
    root = SCENE.objects["architecture" if group == "room" else group]
    original = root.rotation_euler.copy()
    root.rotation_euler.z += math.radians(angle)
    bpy.context.view_layer.update()
    anchor = root.matrix_world.translation
    corners = [point(o.matrix_world @ Vector(v)) for o in meshes for v in o.bound_box]
    # Integer-aligned render border. Quarter-pixel inset compensates for float
    # quantization on the Blender side, which truncates border * size.
    x, y = [max(0, math.floor(min(c)) - 12) for c in zip(*corners)]
    right, bottom = [min(SIZE, math.ceil(max(c)) + 12) for c in zip(*corners)]
    render.use_border = render.use_crop_to_border = group != "room"
    if group == "room":
        x, y, right, bottom = 0, 0, SIZE, SIZE
    else:
        render.border_min_x = (x + .25) / SIZE
        render.border_min_y = (SIZE - bottom + .25) / SIZE
        render.border_max_x = min(1, (right + .25) / SIZE)
        render.border_max_y = min(1, (SIZE - y + .25) / SIZE)
    record = {"id": group, "rotation_deg": angle, "anchor_m": numbers(anchor),
              "anchor_px": numbers(point(anchor)), "rect_px": [x, y, right-x, bottom-y],
              "surface": root.parent.name if root.parent else MOUNTS.get(group, "floor")}
    if group == "room":
        record["surface"] = "fixed"
    if angle and record["surface"] == "back":
        record["surface"] = "left"
    if group in TOPS:
        offset, area = TOPS[group]
        record["top_m"] = [numbers(root.matrix_world.to_3x3() @ Vector(offset)),
                           area[::-1] if angle % 180 else area]
    save(key)
    if group == "room" and decor:
        room_masks(meshes, mats)
    marked = [paintable(o) for o in meshes]
    record["paint"] = any(marked) and (not angle or angle == ANGLES.get(group))
    if record["paint"]:
        # Opaque paint emits white. Every other visible mesh subtracts its own
        # silhouette, including the knobs, curtains, flowers, trim and leaves.
        old = [o.active_material for o in meshes]
        for o, flag in zip(meshes, marked):
            o.active_material = mats[flag]
        render.use_freestyle = False
        SCENE.cycles.samples = 6
        save(key + "_mask")
        SCENE.cycles.samples = 48
        render.use_freestyle = True
        for o, mat in zip(meshes, old):
            o.active_material = mat
    root.rotation_euler = original
    bpy.context.view_layer.update()
    return key, record


def main():
    manifest = json.loads((ROOT / "manifest.json").read_text())
    if manifest["approved_finish"] != "mel":
        raise ValueError("Layer recipe expects the selected Mel finish")
    finish_scene(SCENE, FINISHES["mel"])
    STAGE.mkdir(parents=True, exist_ok=True)
    origin = point((0, 0, 0))
    data = {"finish": "mel", "canvas_px": SIZE, "origin_px": numbers(origin),
            "axes_px_per_m": [numbers(point(axis) - origin) for axis in
                              [(1, 0, 0), (0, 1, 0), (0, 0, 1)]],
            "proof_order": ORDER, "parts": {}}
    mats = [matte(False), matte(True)]
    decor = "--decor" in sys.argv
    for group in ORDER:
        angles = [0, ANGLES[group]] if group in ANGLES else [0]
        if decor and group in TURN_GROUPS:
            angles = [0, 90, 180, -90]
        for angle in angles:
            key, part = render_part(group, angle, mats, decor)
            data["parts"][key] = part
    if decor:
        data["turn_groups"] = TURN_GROUPS
    (STAGE / "layout.json").write_text(json.dumps(data, indent=2) + "\n")


if __name__ == "__main__":
    main()
