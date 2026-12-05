"""Replay the archived A.9 generators twice in clean, isolated directories."""

import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
import time
import wave
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
BUILD = ROOT / "build"
BASELINE = ROOT / "validation/validation_report.json"
STAGE_INPUTS = {
    "source_processing/build_preview.py": "cozy_art_expansion/build_preview.py",
    "source_processing/build_expansion.py": "cozy_art_expansion/build_expansion.py",
    "source_processing/source_sheet.png": "cozy_art_expansion/source_sheet.png",
    "source_processing/expansion_source.png": "cozy_art_expansion/expansion_source.png",
    "refine_room.py": "cozy_art_refinement/refine_room.py",
    "audio/generate_audio.py": "cozy_audio/generate_audio.py",
    "audio/generate_sfx.py": "cozy_sfx/generate_sfx.py",
    "mockups/render_mockups.py": "cozy_ux_v2/render_mockups.py",
    "references/character_board.png": "a_detailed_polished_pixel_art_character_portrait.png",
}
ROOM_LAYERS = (
    "poster", "shelf", "sofa", "plant", "lamp", "figurine", "radio", "flower_vase", "crt_tv"
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def rgba(path):
    with Image.open(path) as image:
        return image.convert("RGBA")


def run_stage(workspace, script):
    start = time.perf_counter()
    subprocess.run(
        [sys.executable, str(workspace / script)],
        cwd=workspace,
        check=True,
        stdout=subprocess.DEVNULL,
    )
    return round(time.perf_counter() - start, 3)


def replay(workspace):
    for source, destination in STAGE_INPUTS.items():
        path = workspace / destination
        path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / source, path)

    art = workspace / "cozy_art_expansion"
    room = workspace / "cozy_art_refinement"
    times = {"art": run_stage(workspace, "cozy_art_expansion/build_expansion.py")}
    manifest = json.loads((art / "manifest.json").read_text())
    shutil.copyfile(art / "manifest.json", room / "manifest.json")
    (room / "sprites").mkdir()
    for item in manifest["sprites"].values():
        shutil.copyfile(art / item["file"], room / item["file"])

    times["background"] = run_stage(workspace, "cozy_art_refinement/refine_room.py")
    times["music"] = run_stage(workspace, "cozy_audio/generate_audio.py")
    times["sfx"] = run_stage(workspace, "cozy_sfx/generate_sfx.py")
    times["mockups"] = run_stage(workspace, "cozy_ux_v2/render_mockups.py")

    output_files = sorted(
        path for path in workspace.rglob("*")
        if path.suffix in {".png", ".wav", ".json"}
        and path.relative_to(workspace).as_posix() not in STAGE_INPUTS.values()
    )
    hashes = {path.relative_to(workspace).as_posix(): digest(path) for path in output_files}
    return times, hashes


def visible_colors(image):
    pixels = np.asarray(image)
    return set(map(tuple, pixels[pixels[:, :, 3] == 255, :3].tolist()))


def compare_pixels(actual, expected, label):
    require(
        actual.size == expected.size and actual.tobytes() == expected.tobytes(),
        f"Decoded RGBA pixels differ: {label}",
    )


def check_room(background, placements, catalog, sprites, expected, palette):
    require(background.size == (180, 180), "Unexpected room background dimensions")
    require(background.getchannel("A").getextrema() == (255, 255), "Room background is transparent")
    require(visible_colors(background) <= palette, "Room background uses an out-of-palette color")
    for item in ROOM_LAYERS:
        if item not in placements:
            continue
        x, y = placements[item]
        ax, ay = catalog[item]["anchor"]
        sprite = sprites[item]
        left, top = x - ax, y - ay
        require(
            0 <= left <= background.width - sprite.width and 0 <= top <= background.height - sprite.height,
            f"Placement is outside the room: {item}",
        )
        background.alpha_composite(sprite, (left, top))
    compare_pixels(background, rgba(expected), expected.name)


def check_art(workspace):
    art = workspace / "cozy_art_expansion"
    refined = workspace / "cozy_art_refinement"
    manifest = json.loads((art / "manifest.json").read_text())
    expansion = json.loads((art / "expansion_manifest.json").read_text())
    committed = json.loads((ROOT / "manifest.json").read_text())
    palette = {tuple(bytes.fromhex(color[1:])) for color in manifest["palette"]}
    require(
        len(palette) == 42
        and manifest["palette"] == committed["palette"]
        and manifest["palette"] == ["#" + color.upper() for color in expansion["palette"]],
        "Experimental palettes differ or do not contain 42 colors",
    )
    require(
        manifest["placements_anchor_xy"] == committed["placements_anchor_xy"],
        "First-slice placements differ from the committed manifest",
    )

    catalog = manifest["sprites"] | expansion["new_sprites"]
    require(len(catalog) == 9, "Expected nine independent sprites")
    committed_catalog = committed["sprites"] | committed["expansion_only"]
    sprites = {}
    for item, spec in catalog.items():
        with Image.open(art / spec["file"]) as image:
            require(image.mode == "RGBA" and list(image.size) == spec["size"], f"Invalid sprite: {item}")
            require(set(image.getchannel("A").get_flattened_data()) == {0, 255}, f"Nonbinary alpha: {item}")
            colors = visible_colors(image)
            require(colors <= palette and len(colors) == spec["colors_used"], f"Invalid colors: {item}")
            require(all(0 <= value < limit for value, limit in zip(spec["anchor"], image.size)),
                    f"Anchor outside sprite: {item}")
            metadata = committed_catalog[item]
            require(all(spec[key] == metadata[key] for key in ("size", "anchor", "surface") if key in metadata),
                    f"Committed sprite metadata differs: {item}")
            compare_pixels(image, rgba(ROOT / spec["file"]), item)
            sprites[item] = image.copy()

    original_bg = art / "room_background.png"
    refined_bg = refined / "room_background_refined.png"
    compare_pixels(rgba(refined_bg), rgba(ROOT / refined_bg.name), refined_bg.name)
    for directory, background in ((art, original_bg), (refined, refined_bg)):
        native = directory / "room_composite_native.png"
        check_room(rgba(background), manifest["placements_anchor_xy"], catalog, sprites, native, palette)
        compare_pixels(
            rgba(native).resize((720, 720), Image.Resampling.NEAREST),
            rgba(directory / "room_composite_4x.png"),
            f"{directory.name}/room_composite_4x.png",
        )
    for variant, placements in expansion["variants"].items():
        check_room(rgba(original_bg), placements, catalog, sprites, art / f"variant_{variant}.png", palette)


def check_audio(path, channels):
    with wave.open(str(path), "rb") as stream:
        require(
            (stream.getnchannels(), stream.getsampwidth(), stream.getframerate(), stream.getcomptype())
            == (channels, 2, 44100, "NONE"),
            f"Unexpected WAV format: {path.name}",
        )
        frames = stream.getnframes()
        require(frames > 0 and (channels == 1 or frames == 20 * 44100), f"Invalid duration: {path.name}")
        samples = np.frombuffer(stream.readframes(frames), dtype="<i2").astype(np.int32)
    require(samples.size == frames * channels, f"Truncated PCM data: {path.name}")
    peak = int(np.abs(samples).max())
    require(0 < peak < 32767, f"Silent or clipped PCM data: {path.name}")
    return {"channels": channels, "frames": frames, "peak_pcm16": peak}


def validate(workspace, outputs):
    pngs = [workspace / name for name in outputs if name.endswith(".png")]
    for path in pngs:
        with Image.open(path) as image:
            require(image.format == "PNG", f"Unexpected image format: {path.name}")
            image.verify()
        with Image.open(path) as image:
            image.load()

    screens = sorted((workspace / "cozy_ux_v2").glob("0*.png"))
    require(len(screens) == 6, "Expected six mockup screens")
    for screen in screens:
        require(rgba(screen).size == (720, 1280), f"Unexpected mockup dimensions: {screen.name}")

    audio = {}
    for directory, channels, expected in (("cozy_audio", 2, 3), ("cozy_sfx", 1, 7)):
        waves = sorted((workspace / directory).glob("*.wav"))
        require(len(waves) == expected, f"Unexpected number of WAV files in {directory}")
        for path in waves:
            audio[path.name] = check_audio(path, channels)

    check_art(workspace)
    return {"png_outputs": len(pngs), "committed_png_pixel_matches": 10, "audio": audio}


def compare_hashes(expected, actual, label):
    missing = sorted(expected.keys() - actual.keys())
    extra = sorted(actual.keys() - expected.keys())
    changed = sorted(name for name in expected.keys() & actual.keys() if expected[name] != actual[name])
    require(not (missing or extra or changed), f"{label}. Missing {missing}, extra {extra}, changed {changed}")


def main():
    start = time.perf_counter()
    baseline = json.loads(BASELINE.read_text())["sha256"]
    with tempfile.TemporaryDirectory(prefix="cozy-a9-") as temp:
        first, second = Path(temp) / "first", Path(temp) / "second"
        first_times, first_hashes = replay(first)
        first_checks = validate(first, first_hashes)
        second_times, second_hashes = replay(second)
        validate(second, second_hashes)
        compare_hashes(first_hashes, second_hashes, "The two clean runs differ")
        compare_hashes(baseline, second_hashes, "The original A.9 report differs")
        for name in second_hashes:
            destination = BUILD / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(second / name, destination)
    report = {
        "status": "passed",
        "runs_seconds": [first_times, second_times],
        "wall_seconds": round(time.perf_counter() - start, 3),
        "matching_output_files": len(second_hashes),
        "matching_original_files": len(baseline),
        **first_checks,
        "sha256": second_hashes,
    }
    (BUILD / "validation_report.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({key: value for key, value in report.items() if key not in {"audio", "sha256"}}, indent=2))


if __name__ == "__main__":
    main()
