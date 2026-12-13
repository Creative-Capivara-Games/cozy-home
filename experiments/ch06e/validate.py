#!/usr/bin/env python3
"""Replay the locked owner review archive in disposable workspaces.

No extraction, build, or output is ever written into the source archive or
the Godot production project. This is technical validation, not promotion.
"""
import argparse
import hashlib
import json
import platform
import stat
import subprocess
import sys
import tempfile
import time
import zipfile
from importlib.metadata import version
from pathlib import Path, PurePosixPath

import numpy as np
from PIL import Image, features

HERE = Path(__file__).resolve().parent
EXPECTED = {
    "decoration/room", "decoration/sofa", "decoration/fixed_shelf",
    "decoration/plant", "decoration/floor_lamp", "decoration/framed_show_poster",
    "decoration/vintage_figure", "portraits/davi", "portraits/dona_bia",
    "portraits/dona_nataliana", "portraits/roberto", "portraits/tita",
    "minigames/davi_poster", "minigames/nataliana_room",
}
OPAQUE = {"decoration/room", "decoration/framed_show_poster",
          "minigames/davi_poster", "minigames/nataliana_room"}
TARGETS = {"lantern", "book", "magnifying_glass"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def checked_extract(archive, destination, lock):
    require(archive.stat().st_size == lock["archive_bytes"], "Archive byte length differs")
    require(digest(archive.read_bytes()) == lock["archive_sha256"], "Archive SHA-256 differs")
    prefix = lock["root_prefix"]
    files = {}
    with zipfile.ZipFile(archive) as source:
        for entry in source.infolist():
            path = PurePosixPath(entry.filename)
            require(not path.is_absolute() and ".." not in path.parts
                    and "\\" not in entry.filename and not stat.S_ISLNK(entry.external_attr >> 16),
                    f"Unsafe ZIP entry: {entry.filename}")
            require(entry.filename.startswith(prefix), f"Unexpected root: {entry.filename}")
            if entry.is_dir():
                continue
            relative = entry.filename.removeprefix(prefix)
            require(relative not in files, f"Duplicate member: {relative}")
            files[relative] = entry
        require(set(files) == set(lock["members"]), "ZIP member set differs")
        for rel, entry in files.items():
            expected = lock["members"][rel]
            require(entry.file_size == expected["bytes"], f"Size mismatch: {rel}")
            data = source.read(entry)
            require(digest(data) == expected["sha256"], f"Hash mismatch: {rel}")
            out = destination / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_bytes(data)


def verify_declared(root, manifest, v6):
    require(set(manifest["assets"]) == EXPECTED and manifest["asset_count"] == 14,
            "Unexpected candidate asset identifiers")
    require(set(v6["sha256"]) == {p.name for p in (root / "reference_v6/assets").glob("*.png")}
            and len(v6["sha256"]) == 10, "Unexpected v6 asset set")
    require(set(manifest["provenance"]["source_sha256"]) ==
            {p.name for p in (root / "sources").glob("*.png")}, "Source PNG set differs")
    for name, expected in manifest["provenance"]["source_sha256"].items():
        require(digest((root / "sources" / name).read_bytes()) == expected,
                f"Source hash mismatch: {name}")
    for name, expected in v6["sha256"].items():
        require(digest((root / "reference_v6/assets" / name).read_bytes()) == expected,
                f"v6 hash mismatch: {name}")
    require({p.relative_to(root).as_posix() for p in (root / "assets").rglob("*.png")} ==
            {entry["file"] for entry in manifest["assets"].values()}, "Asset files differ from manifest")
    palette = {tuple(bytes.fromhex(color.lstrip("#"))) for color in manifest["palette"]}
    require(len(palette) == len(manifest["palette"]) == 160, "Candidate palette differs")
    rows, union = {}, set()
    for key, entry in manifest["assets"].items():
        path = root / entry["file"]
        require(entry["file"] == f"assets/{key}.png", f"Unexpected file for {key}")
        require(digest(path.read_bytes()) == entry["sha256"], f"Asset hash mismatch: {key}")
        with Image.open(path) as im:
            im.verify()
        with Image.open(path) as im:
            require(im.format == "PNG" and im.mode == "RGBA", f"Not an RGBA PNG: {key}")
            require(list(im.size) == entry["raster_size"], f"Size mismatch: {key}")
            require(list(im.getchannel("A").getbbox() or ()) == entry["visible_bbox"],
                    f"Visible bounds differ: {key}")
            data = np.asarray(im)
        alpha = data[:, :, 3]
        values = set(map(int, np.unique(alpha)))
        require(values == ({255} if key in OPAQUE else {0, 255}), f"Unexpected alpha: {key}")
        require(not np.any(data[alpha == 0, :3]), f"Nonzero invisible RGB: {key}")
        colors = set(map(tuple, np.unique(data[alpha == 255, :3], axis=0).tolist()))
        require(colors <= palette, f"Out-of-palette visible pixels: {key}")
        union |= colors
        if "raster_pivot" in entry:
            w, h = entry["raster_size"]
            x, y = entry["raster_pivot"]
            require(0 <= x <= w and 0 <= y <= h, f"Pivot out of bounds: {key}")
            require(entry["candidate_logical_size"] == [w / 2, h / 2],
                    f"Candidate density mismatch: {key}")
            ax, ay = entry["preview_anchor"]
            require(0 <= ax-x and 0 <= ay-y and ax-x+w <= 360 and ay-y+h <= 360,
                    f"Preview fits incorrectly: {key}")
        rows[key] = {
            "sha256": entry["sha256"], "size": entry["raster_size"],
            "visible_bbox": entry["visible_bbox"], "transparent_pixels": int(np.sum(alpha == 0)),
            "visible_colors": len(colors), "status_in_supplied_manifest": entry["status"],
        }
    return {"assets": rows, "palette_colors": len(palette), "used_palette_colors": len(union),
            "body_study_assets_not_for_promotion": 3, "v6_asset_hashes": 10, "source_hashes": 6}


def verify_art_relationships(root, manifest):
    def asset(key):
        with Image.open(root / manifest["assets"][key]["file"]) as im:
            return im.copy()
    poster = asset("minigames/davi_poster")
    frame = asset("decoration/framed_show_poster")
    entry = manifest["assets"]["minigames/davi_poster"]
    require(poster.size == (288, 192) and entry["grid"] == [3, 2]
            and entry["piece_size"] == [96, 96], "Puzzle grid differs")
    assembled = Image.new("RGBA", poster.size)
    for y in range(2):
        for x in range(3):
            box = (x*96, y*96, (x+1)*96, (y+1)*96)
            assembled.paste(poster.crop(box), box[:2])
    require(assembled.tobytes() == poster.tobytes(), "Puzzle pieces do not reassemble")
    # Independently verify the visible poster inset in the frame. The approved
    # recipe uses area resampling followed by nearest-palette quantization.
    palette = np.array([tuple(bytes.fromhex(c[1:])) for c in manifest["palette"]], dtype=np.int32)
    inset = np.asarray(poster.resize((42, 28), Image.Resampling.BOX))[:, :, :3]
    pixels = inset.reshape(-1, 3).astype(np.int32)
    nearest = palette[((pixels[:, None, :] - palette[None, :, :])**2).sum(axis=2).argmin(axis=1)]
    actual = np.asarray(frame.crop((8, 23, 50, 51)))
    require(frame.size == (58, 74) and np.array_equal(actual[:, :, :3], nearest.reshape(28, 42, 3))
            and np.all(actual[:, :, 3] == 255), "Framed artwork differs from puzzle inset")
    require(288*28 == 192*42, "Poster aspect ratio changed")

    rects = manifest["search_regions_normalized"]
    require(set(rects) == TARGETS, "Search target IDs differ")
    require(asset("minigames/nataliana_room").size == (480, 320), "Search raster differs")
    for name, (x, y, w, h) in rects.items():
        require(all(np.isfinite([x, y, w, h])) and x >= 0 and y >= 0
                and w > 0 and h > 0 and x+w <= 1 and y+h <= 1, f"Invalid region: {name}")
    keys = list(rects)
    for i, name in enumerate(keys):
        x, y, w, h = rects[name]
        for other in keys[i+1:]:
            a,b,c,d = rects[other]
            overlap = min(x+w,a+c)-max(x,a), min(y+h,b+d)-max(y,b)
            require(overlap[0] <= 1e-8 or overlap[1] <= 1e-8, f"Overlapping regions: {name}/{other}")
    with Image.open(root / "previews/composition.png") as composition, Image.open(
            root / "previews/composition_2x.png") as doubled:
        expected_2x = np.repeat(np.repeat(np.asarray(composition), 2, axis=0), 2, axis=1)
        require(np.array_equal(np.asarray(doubled), expected_2x),
                "2x review composition is not exact nearest-neighbor replication")
    # Automated checks compare exact crop coordinates; visual target alignment
    # and true touch tolerance are separate review/integration gates.
    return {"puzzle_pieces": 6, "puzzle_reassembled_pixels": True,
            "reward_inset_xywh": [8,23,42,28], "reward_inset_pixel_match": True,
            "search_targets": {k: {"normalized": r, "raster_xywh": [r[0]*480,r[1]*320,r[2]*480,r[3]*320]}
                               for k,r in rects.items()},
            "search_normalized_non_overlap": True, "nearest_2x_preview_pixel_replication": True,
            "search_crop_source_size": [420,280], "search_raster_size": [480,320]}


def replay(root, manifest, v6, lock):
    # Remove generated outputs before invoking the supplied scripts. A hash
    # match must arise from real reconstruction, not from preexisting PNGs.
    for rel in [entry["file"] for entry in manifest["assets"].values()]:
        (root / rel).unlink()
    for name in v6["sha256"]:
        (root / "reference_v6/assets" / name).unlink()
    (root / "manifest.json").unlink()
    (root / "reference_v6/manifest.json").unlink()
    for rel in lock["members"]:
        if rel.startswith("previews/"):
            (root / rel).unlink()
    durations = {}
    for script in ("reference_v6/build.py", "build.py"):
        start = time.monotonic()
        result = subprocess.run([sys.executable, str(root / script)], cwd=root, capture_output=True,
                                text=True, timeout=120)
        require(result.returncode == 0, f"Replay failed: {script}: {result.stderr[-1500:]}")
        durations[script] = round(time.monotonic()-start, 3)
    require(read_json(root/"manifest.json") == manifest, "Rebuilt manifest content differs")
    require(read_json(root/"reference_v6/manifest.json") == v6, "Rebuilt v6 manifest content differs")
    details = verify_declared(root, manifest, v6)
    for rel, entry in lock["members"].items():
        if rel.startswith("previews/"):
            require(digest((root/rel).read_bytes()) == entry["sha256"], f"Preview mismatch: {rel}")
        # Check all supplied source images/scripts, even those without a
        # declared source hash in historic v6 manifest.
        if rel.startswith(("sources/", "reference_v6/sources/")) or rel.endswith("build.py"):
            require(digest((root/rel).read_bytes()) == entry["sha256"], f"Input changed: {rel}")
    return {"seconds": durations, "candidate_hashes": len(details["assets"]), "v6_hashes": 10,
            "preview_hashes": 6, "manifests_equal_as_json": True}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--godot", default="godot", help="Pinned Godot executable")
    parser.add_argument("--render", choices=("required", "isolated", "off"), default="required",
                        help="Require real display rendering, create an isolated Linux display, or run import-only")
    parser.add_argument("--assets-only", action="store_true", help="Focused checks; skips Godot")
    args = parser.parse_args()
    if args.report.suffix.lower() != ".json" or args.report.resolve() == args.archive.resolve():
        parser.error("Report must be a separate .json file, never the canonical archive")
    report = {"status": "failed", "scope": "CH-06E review only; not runtime approval"}
    try:
        pins = dict(line.split("==") for line in (HERE/"requirements.txt").read_text().splitlines() if line)
        versions = {k: version(k) for k in pins}
        require(versions == pins, f"Install exactly the supplied dependencies: {pins}")
        report["environment"] = {"python": platform.python_version(), "platform": platform.platform(),
                                 "packages": versions, "zlib": features.version_codec("zlib"),
                                 "freetype": features.version_module("freetype2")}
        lock = read_json(HERE/"input-lock.json")
        manifest, v6 = read_json(HERE/"review-manifest.json"), read_json(HERE/"v6-manifest.json")
        report["canonical_input"] = {"archive_sha256": lock["archive_sha256"], "members": len(lock["members"])}
        with tempfile.TemporaryDirectory(prefix="ch06e-validation-") as tmp:
            base = Path(tmp)
            original = base/"original"
            checked_extract(args.archive, original, lock)
            require(read_json(original/"manifest.json") == manifest and
                    read_json(original/"reference_v6/manifest.json") == v6, "Manifest lock differs")
            report["input_checks"] = verify_declared(original, manifest, v6)
            report["art_relationships"] = verify_art_relationships(original, manifest)
            report["replays"] = []
            for i in range(2):
                candidate = base/f"replay-{i+1}"
                checked_extract(args.archive, candidate, lock)
                report["replays"].append(replay(candidate, manifest, v6, lock))
            if not args.assets_only:
                godot_report = base/"godot.json"
                common = ["--asset-root", str(original), "--output", str(godot_report), "--godot", args.godot]
                command = (["bash", str(HERE/"godot/render_isolated.sh"), *common]
                           if args.render == "isolated" else
                           [sys.executable, str(HERE/"godot/validate_imports.py"), *common,
                            "--render", args.render])
                result = subprocess.run(command, capture_output=True, text=True, timeout=240)
                if godot_report.exists():
                    report["godot"] = read_json(godot_report)
                require(result.returncode == 0, f"Godot validator failed: {result.stderr[-1800:]}")
                require(godot_report.exists(), "Godot validator did not produce a report")
                result_data = report["godot"]
                expected_hashes = {entry["file"]: entry["sha256"] for entry in manifest["assets"].values()}
                def verify_import_records(record):
                    require(record["passed"] and record["asset_count"] == 14, "Godot record incomplete")
                    actual_hashes = {a["path"]: a["source_sha256"] for a in record["assets"]}
                    require(actual_hashes == expected_hashes, "Godot source hashes differ from canonical manifest")
                    require(all(a["rgba_exact"] and a["nearest_filter_configured"] and not a["has_mipmaps"]
                                for a in record["assets"]), "Godot texture properties differ")
                verify_import_records(result_data["import_verification"])
                if args.render != "off":
                    require(result_data["status"] == "render_passed" and
                            result_data["actual_render"]["status"] == "passed", "Real Godot rendering unverified")
                    rendered = result_data["actual_render"]["verification"]
                    verify_import_records(rendered)
                    checks = [a["rendered"] for a in rendered["assets"]]
                    require(all(c["mismatch_pixels"] == 0 and c["scale"] == 2 for c in checks),
                            "Nearest rendered pixels differ")
                    report["render_summary"] = {
                        "alpha_pixels_checked": sum(c["alpha_pixels_checked"] for c in checks),
                        "opaque_rgb_pixels_checked": sum(c["opaque_pixels_checked"] for c in checks),
                        "mismatch_pixels": 0,
                    }
            else:
                report["godot"] = {"status": "not_run_assets_only"}
            require(digest(args.archive.read_bytes()) == lock["archive_sha256"], "Canonical archive changed")
        report["status"] = ("asset_import_render_checks_passed_review_gates_remain"
                            if "render_summary" in report else "focused_checks_passed_render_not_verified")
        report["provenance"] = {
            "provider": manifest["provenance"]["provider"],
            "model_version_and_seed": manifest["provenance"]["model_version_and_seed"],
            "commercial_terms_review": "general provider terms checked; specific rights clearance pending",
            "palette_status": manifest["palette_status"],
            "art_status": manifest["status"],
        }
    except Exception as error:
        report["error"] = str(error)
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
    print(f"{report['status']}: {args.report}")
    if "error" in report:
        print(report["error"], file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
