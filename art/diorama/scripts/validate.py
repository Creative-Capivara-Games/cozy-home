"""Validate the authored metric scene independently of the Godot catalog."""
import hashlib
import json
import math
from pathlib import Path

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT.parents[1] / "build/diorama"
SCENE = bpy.context.scene
CAM = SCENE.camera
# Dimensions are in Blender world axes. Measure only the parent's own geometry.
# For example the plant must never inflate the height of the cabinet.
SIZES = {
    "sofa": (0.801, 1.79, 0.89),
    "cabinet": (1.32, None, 0.95),
    "fixed_shelf": (1.21, 0.29, None),
    "framed_show_poster": (0.76, None, 0.97),
    "plant": (None, None, 0.84),
    "floor_lamp": (None, None, 1.42),
    "vintage_figure": (None, None, 0.47),
    "books": (None, None, 0.33),
    "radio": (0.475, None, 0.407),
    "clock": (None, 0.448, 0.448),
    "rug": (1.56, 2.288, 0.018),
    "Adult": (None, None, 1.70),
    "Child": (None, None, 1.25),
    "Seated": (None, None, 1.30),
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def near(value, reference, label, tolerance=0.005):
    require(abs(value - reference) <= tolerance,
            f"{label}: expected {reference} +/- {tolerance}, got {value}")


def bounds(objects):
    points = [obj.matrix_world @ Vector(vertex)
              for obj in objects if obj.type == "MESH" for vertex in obj.bound_box]
    require(points, "Missing mesh geometry")
    return Vector(map(min, zip(*points))), Vector(map(max, zip(*points)))


def project(position):
    return world_to_camera_view(SCENE, CAM, Vector(position)).xy * 320


def check_camera():
    require(CAM.data.type == "ORTHO", "Expected orthographic camera")
    near(CAM.data.ortho_scale, 5.68, "Camera scale")
    require(SCENE.render.resolution_x == SCENE.render.resolution_y == 1200
            and SCENE.render.resolution_percentage == 100, "Expected 1200px square")
    for y in (0, 3):
        start = project((0, y, 0))
        for end, direction in [((.2, y, 0), (1, -1, 0)),
                               ((0, y+.2, 0), (1, 1, 0)),
                               ((0, y, .2), (0, 0, 1))]:
            edge = project(end) - start
            near(edge.length, 320 * .2 * math.sqrt(2/3) / 5.68, f"20cm at {y}m")
            near(edge.x, direction[0] * 320 * .2 / (5.68 * math.sqrt(2)), "X component")
            require(edge.y * (direction[1] or direction[2]) > 0, "Reversed projection")
    for obj in SCENE.objects:
        if obj.type == "MESH":
            for corner in obj.bound_box:
                pixel = project(obj.matrix_world @ Vector(corner))
                require(min(pixel) > 2 and max(pixel) < 318, f"Clipped mesh: {obj.name}")


def check_sources():
    manifest = json.loads((ROOT / "manifest.json").read_text())
    for file, checksum in manifest["files"].items():
        actual = hashlib.sha256((ROOT / file).read_bytes()).hexdigest()
        require(actual == checksum, f"Review changed source before recording hash: {file}")
    require(SCENE.cycles.seed == manifest["seed"], "Unexpected seed")
    require(SCENE.cycles.samples == manifest["samples"], "Unexpected Cycles samples")
    finishes = json.loads((ROOT / "references/finishes.json").read_text())
    for name, spec in finishes.items():
        require(0 <= spec["fill"] <= 1 and spec["ink"] > 0, f"Bad finish: {name}")
        for paint, value in spec["colors"].items():
            require(paint in bpy.data.materials and len(value) == 6
                    and 0 <= int(value, 16) <= 0xffffff, f"Bad color: {paint}")


def main():
    require(SCENE.unit_settings.system == "METRIC", "Expected metric units")
    near(SCENE.unit_settings.scale_length, 1, "Metres per unit", 1e-6)
    refs = bpy.data.collections["Scale references"]
    require(refs.hide_render, "Reference figures must be hidden for normal renders")
    refs.hide_viewport = False
    bpy.context.view_layer.update()
    check_camera()
    # Exclude the plinth and trim. Two full-height walls define the interior.
    walls = [o for o in SCENE.objects["architecture"].children
             if o.type == "MESH" and abs(o.dimensions.z - 2.7) < .005]
    require(len(walls) == 2, "Expected two 2.70 m walls")
    side, back = sorted(walls, key=lambda o: o.dimensions.x)
    near(bounds([side])[1].x, 0, "Left wall plane")
    near(side.dimensions.y, 3.2, "Room depth")
    near(bounds([back])[1].x, 3.6, "Room width")
    near(bounds([back])[0].y, 3.2, "Back wall plane")
    shapes = {}
    report = {}
    for name, size in SIZES.items():
        obj = SCENE.objects[name]
        lo, hi = shapes[name] = bounds(obj.children)
        report[name] = [round(v, 4) for v in hi - lo]
        for axis, expected in enumerate(size):
            if expected is not None:
                near((hi - lo)[axis], expected, name + " " + "xyz"[axis])
    for name in ("sofa", "cabinet", "floor_lamp", "rug", "Adult", "Seated"):
        near(shapes[name][0].z, 0, name + " floor contact")
    for name, owner in {"plant": "cabinet", "radio": "cabinet", "books": "fixed_shelf",
                        "vintage_figure": "fixed_shelf"}.items():
        require(SCENE.objects[name].parent == SCENE.objects[owner], f"Detached {name}")
        bottom = shapes[name][0].z
        near(bottom, shapes[owner][1].z, name + " support height")
        feet = [obj for obj in SCENE.objects[name].children if obj.type == "MESH"
                and abs(bounds([obj])[0].z - bottom) < .002]
        top = [obj for obj in SCENE.objects[owner].children if obj.type == "MESH"
               and abs(bounds([obj])[1].z - bottom) < .002]
        low, high = bounds(feet)
        left, right = bounds(top)
        for i in (0, 1):
            require(left[i] <= low[i] and high[i] <= right[i], f"Overhang: {name}")
    near(shapes["fixed_shelf"][1].z, 1.71, "Shelf height")
    near(shapes["framed_show_poster"][1].y, 3.2, "Back wall")
    near(shapes["clock"][0].x, 0, "Left wall")
    cushions = [obj for obj in SCENE.objects["sofa"].children
                if obj.type == "MESH" and obj.active_material.name == "melon"]
    require(len(cushions) == 2, "Missing seat cushions")
    near(bounds(cushions)[1].z, .42, "Seat height")
    window = max(SCENE.objects["window"].children, key=lambda o: o.dimensions.y * o.dimensions.z)
    near(window.dimensions.y, 1.21, "Window width")
    near(window.dimensions.z, 1.13, "Window height")
    near(bounds([window])[0].z, 1.03, "Window sill")
    require(not bpy.data.libraries, "Master should open without linked files")
    mats = set(bpy.data.materials)
    require(len(mats) == 18 and all(m.asset_data for m in mats), "Material library mismatch")
    check_sources()
    refs.hide_viewport = True
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "dimensions-m.json").write_text(json.dumps(report, indent=2) + "\n")
    bpy.data.libraries.write(str(OUT / "materials.blend"), mats, fake_user=True, compress=True)
    print(f"Validated {len(shapes)} groups, 18 materials, supports and camera.")


if __name__ == "__main__":
    main()
