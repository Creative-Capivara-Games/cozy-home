#!/usr/bin/env python3
"""Audit and reproduce the owner-approved audio ZIP without publishing any audio."""

import argparse
import ast
import hashlib
import importlib.metadata
import json
import math
import platform
import stat
import shutil
import subprocess
import sys
import tempfile
import time
import wave
import zipfile
from pathlib import Path, PurePosixPath

HERE = Path(__file__).resolve().parent
MUSIC = "music/CozyHome_Tema_Principal.wav"
SFX = {f"sfx/{name}.wav" for name in (
    "01_select", "02_pickup", "03_place", "04_invalid", "05_puzzle_snap",
    "06_activity_complete", "07_keepsake_reward",
)}
DOCUMENTS = {
    "manifest.json": "review-manifest.json",
    "music/validation.json": "music-validation.json",
    "sfx/validation.json": "sfx-validation.json",
    "requirements.txt": "requirements.txt",
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def extract_locked(archive: Path, destination: Path):
    """Verify the complete ZIP and extract exact locked bytes into a new directory.

    No generator is invoked by this function. The whole archive is first locked
    in memory, eliminating a check/extract race. Existing directories are not
    accepted (including symlinks), and the fixed member set is checked before
    creating any destination files. The caller owns temporary cleanup.
    """
    archive, destination = Path(archive), Path(destination)
    lock = read_json(HERE / "input-lock.json")
    require(archive.stat().st_size == lock["archive_bytes"], "Archive size differs")
    raw = archive.read_bytes()
    require(digest(raw) == lock["archive_sha256"], "Archive SHA-256 differs")
    from io import BytesIO
    with zipfile.ZipFile(BytesIO(raw)) as source:
        names = set()
        entries = {}
        for entry in source.infolist():
            path = PurePosixPath(entry.filename)
            require(not path.is_absolute() and ".." not in path.parts and
                    "\\" not in entry.filename and path.as_posix() == entry.filename and
                    not entry.is_dir() and not stat.S_ISLNK(entry.external_attr >> 16),
                    f"Unsafe archive member: {entry.filename}")
            require(entry.filename not in names, f"Duplicate archive member: {entry.filename}")
            names.add(entry.filename)
            entries[entry.filename] = entry
        require(names == set(lock["members"]), "Archive member set differs")
        files = {}
        for name, entry in entries.items():
            expected = lock["members"][name]
            require(entry.file_size == expected["bytes"], f"Member length differs: {name}")
            data = source.read(entry)
            require(digest(data) == expected["sha256"], f"Member hash differs: {name}")
            if name in DOCUMENTS:
                require(data == (HERE / DOCUMENTS[name]).read_bytes(), f"Checked-in document differs: {name}")
            files[name] = data
    manifest = json.loads(files["manifest.json"])
    require(set(manifest["assets"]) == {MUSIC} | SFX, "Unexpected audio asset set")
    require(set(manifest["input_files"]) == names - {"README.md", "manifest.json"}, "Manifest input set differs")
    for name, expected in manifest["input_files"].items():
        require(digest(files[name]) == expected, f"Manifest input hash differs: {name}")
    destination.mkdir(parents=True, exist_ok=False)
    for name, data in files.items():
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("xb") as output:
            output.write(data)
    return manifest


def dbfs(value):
    return 20.0 * math.log10(value)


def inspect_wav(root, file_name, declaration, np):
    path = root / file_name
    raw = path.read_bytes()
    require(len(raw) == declaration["bytes"] and digest(raw) == declaration["sha256"],
            f"WAV hash/size differs: {file_name}")
    with wave.open(str(path), "rb") as source:
        params = source.getparams()
        require(params.comptype == "NONE" and params.sampwidth == 2 and params.framerate == 44100,
                f"Not 44.1 kHz PCM16 WAV: {file_name}")
        require(params.nchannels == (2 if file_name == MUSIC else 1) == declaration["channels"],
                f"Unexpected channels: {file_name}")
        require(params.nframes == declaration["frames"] and params.framerate == declaration["sample_rate"],
                f"Frame count/sample rate differs: {file_name}")
        encoded = source.readframes(params.nframes)
    require(len(encoded) == params.nframes * params.nchannels * 2,
            f"Truncated PCM: {file_name}")
    frames = np.frombuffer(encoded, dtype="<i2").reshape((-1, params.nchannels)).astype(np.int32)
    duration = params.nframes / params.framerate
    require(math.isclose(duration, declaration["duration_seconds"], abs_tol=1e-12),
            f"Duration differs: {file_name}")
    peak = int(np.abs(frames).max())
    clipped = int((np.abs(frames) >= 32767).sum())
    require(peak > 0 and clipped == 0, f"Silent or clipped PCM: {file_name}")
    rms = float(np.sqrt(np.mean((frames / 32768.0) ** 2)))
    stats = {
        "sha256": digest(raw), "bytes": len(raw), "sample_rate": params.framerate,
        "bits": params.sampwidth * 8, "channels": params.nchannels, "frames": params.nframes,
        "duration_seconds": duration, "peak_pcm": peak, "peak_dbfs": dbfs(peak / 32768),
        "rms_dbfs": dbfs(rms), "clipped_samples": clipped,
        "first_sample": frames[0].tolist(), "last_sample": frames[-1].tolist(),
    }
    if file_name == MUSIC:
        require(params.nframes == 80 * 44100, "Theme duration is not 80 seconds")
        steps = np.abs(np.diff(frames, axis=0))
        seam = np.abs(frames[0] - frames[-1])
        p99 = float(np.percentile(steps, 99))
        require(bool(np.all(seam <= np.percentile(steps, 99, axis=0))),
                "Loop join exceeds interior adjacent-difference p99")
        # Independent local context: 20 ms of adjacent differences on each side.
        edge_frames = round(0.020 * params.framerate)
        local = np.concatenate((steps[:edge_frames], steps[-edge_frames:]))
        stats["loop"] = {
            "boundary_delta_pcm": seam.tolist(), "boundary_delta_dbfs": [dbfs(v / 32768) if v else None for v in seam],
            "adjacent_delta_p99_pcm": p99, "adjacent_delta_max_pcm": steps.max(axis=0).tolist(),
            "adjacent_delta_p99_by_channel_pcm": np.percentile(steps, 99, axis=0).tolist(),
            "local_20ms_each_side_delta_max_pcm": local.max(axis=0).tolist(),
            "local_20ms_each_side_delta_p99_pcm": np.percentile(local, 99, axis=0).tolist(),
            "seam_below_interior_p99": True,
            "interpretation": "Sample continuity check only; engine loop playback and human listening are separate gates.",
        }
    else:
        require(stats["first_sample"] == [0] and stats["last_sample"] == [0],
                f"SFX endpoint differs: {file_name}")
    return stats


def verify_original_reports(root, stats, original_music, original_sfx, np):
    music = stats[MUSIC]
    for field in ("duration_seconds", "sample_rate", "bits", "channels", "clipped_samples", "sha256"):
        require(music[field] == original_music[field], f"Music report {field} differs")
    for field in ("peak_dbfs", "rms_dbfs"):
        require(math.isclose(music[field], original_music[field], abs_tol=1e-10),
                f"Music report {field} differs")
    for field in ("boundary_delta_pcm", "adjacent_delta_p99_pcm"):
        require(music["loop"][field] == original_music[field], f"Music report {field} differs")
    require(original_music["bpm"] == 96 and original_music["bars"] == 32 and
            original_music["structure"] == ["A", "B", "A prime", "C"] and original_music["deterministic_pcm"],
            "Historical music structure/recipe declaration differs")
    require(set(original_sfx["assets"]) == {Path(name).name for name in SFX}, "SFX report asset set differs")
    for name in SFX:
        s = stats[name]
        report = original_sfx["assets"][Path(name).name]
        expected = {"duration_s": s["duration_seconds"], "peak": s["peak_pcm"], "sha256": s["sha256"],
                    "first_sample": s["first_sample"][0], "last_sample": s["last_sample"][0]}
        require(all(report[k] == v for k, v in expected.items()), f"SFX report differs: {name}")
    # No audition WAV is supplied. Independently reconstruct a 20 s mix using
    # the declared gain and cue timings on the selected V1 theme's first 20 s.
    # Truncation matches the recorded audition's PCM peak; no asset is changed.
    with wave.open(str(root / MUSIC), "rb") as source:
        mixed = np.frombuffer(source.readframes(20 * 44100), dtype="<i2").reshape(-1, 2).astype(float)
    mixed *= original_sfx["mix_music_gain"]
    for name, entry in original_sfx["assets"].items():
        with wave.open(str(root / "sfx" / name), "rb") as source:
            cue = np.frombuffer(source.readframes(source.getnframes()), dtype="<i2")
        start = round(entry["start_s"] * 44100)
        require(0 <= start < len(mixed) and start + len(cue) <= len(mixed), "Audition timing out of bounds")
        mixed[start:start + len(cue), :] += cue[:, None] * original_sfx["mix_sfx_gain"]
    peak = int(np.abs(np.trunc(mixed)).max())
    require(peak == original_sfx["mix_peak"] and peak < 32767, "Historical audition peak differs")
    return {"music_pcm_metrics_match": True, "sfx_7_individual_pcm_metrics_match": True,
            "historical_audition_mix_peak_pcm": original_sfx["mix_peak"],
            "reconstructed_20s_audition_peak_pcm": peak,
            "reconstructed_20s_audition_peak_dbfs": dbfs(peak / 32768),
            "historical_audition_note": original_sfx["note"],
            "scope": "Historical SFX mix peak reconstructed from declared timings/gains and V1; no original audition WAV for byte comparison. Not a runtime constraint."}


def mix_bounds(stats):
    """Bounds from triangle inequality; no assumption about phase, panning attenuation or timing."""
    music = stats[MUSIC]["peak_pcm"] / 32768
    peaks = sorted((stats[name]["peak_pcm"] / 32768 for name in SFX), reverse=True)
    result = {}
    for name, music_gain, sfx_gain in (("owner_defaults", 0.5, 0.7), ("unity", 1.0, 1.0)):
        # Repeated loudest cue is a conservative bound even if distinct cues are used.
        values = {
            "gain_music": music_gain, "gain_sfx": sfx_gain,
            "music_plus_one_sfx": music * music_gain + peaks[0] * sfx_gain,
            "music_plus_two_sfx": music * music_gain + 2 * peaks[0] * sfx_gain,
            "music_plus_seven_distinct_sfx": music * music_gain + sum(peaks) * sfx_gain,
        }
        values["one_voice_bound_dbfs"] = dbfs(values["music_plus_one_sfx"])
        require(values["music_plus_one_sfx"] < 1.0, "One SFX voice plus music could clip at stated gains")
        result[name] = values
    return {"method": "Sum of normalized source sample peaks, assuming gains <= stated values and no post-gain effects. Not a true-peak/resampled/device loudness estimate.",
            "values": result, "policy": "Use one non-overlapping SFX voice or an explicitly revalidated mix policy. Two unity-gain voices cannot be guaranteed unclipped."}


def inspect_provenance(root, original_music, lock, work):
    a9_dir = HERE.parent / "creative_a9"
    a9_sfx = a9_dir / "audio/generate_sfx.py"
    a9_music = a9_dir / "audio/generate_audio.py"
    require(digest(a9_sfx.read_bytes()) == lock["members"]["sfx/generate_sfx.py"]["sha256"],
            "A.9 SFX generator differs from the supplied recipe")
    a9_report = read_json(a9_dir / "validation/validation_report.json")
    # The historical validation report carries the exact reference-track hash.
    hashes = a9_report["sha256"]
    require(hashes["cozy_audio/C_cozy_retro_hibrido.wav"] == original_music["original_reference_sha256"],
            "A.9 selected reference hash differs from the owner manifest")
    trees = [ast.parse(p.read_text(encoding="utf-8")) for p in (a9_music, root / "music/generate_theme.py")]
    symbols = ("MELODY", "CHORDS", "tone", "mix", "percussion")
    def definitions(tree):
        values = {}
        for node in tree.body:
            if isinstance(node, ast.FunctionDef) and node.name in symbols:
                values[node.name] = ast.dump(node, include_attributes=False)
            elif isinstance(node, ast.Assign):
                for target in node.targets:
                    if isinstance(target, ast.Name) and target.id in symbols:
                        values[target.id] = ast.dump(node.value, include_attributes=False)
        return values
    require(definitions(trees[0]) == definitions(trees[1]) and len(definitions(trees[0])) == len(symbols),
            "V1 changed the original A.9 musical material or shared synthesis functions")
    for name in SFX:
        require(hashes[f"cozy_sfx/{Path(name).name}"] == lock["members"][name]["sha256"],
                f"A.9 SFX reference hash differs: {name}")
    # Replay the actual historical C reference in a fresh temporary directory,
    # using the trusted baseline script as imported code (not its other studies).
    work.mkdir()
    recipe = work / "generate_audio.py"
    shutil.copyfile(a9_music, recipe)
    reference = work / "C_cozy_retro_hibrido.wav"
    start = time.monotonic()
    check = subprocess.run([sys.executable, "-c",
                            "import runpy, sys; from scipy.io import wavfile; "
                            "m = runpy.run_path(sys.argv[1]); wavfile.write(sys.argv[2], m['SR'], m['render']('C'))",
                            str(recipe), str(reference)], cwd=work, capture_output=True, text=True, timeout=90)
    require(check.returncode == 0, f"A.9 recipe failed: {check.stderr[-1000:]}")
    require(digest(reference.read_bytes()) == original_music["original_reference_sha256"],
            "Fresh A.9 C reference hash differs")
    # The V1 recipe is locked and manually reviewed: only local synthesis, seeded
    # percussion RNG, circular buffer/echo, PCM output; no external sample loads.
    return {"sfx_generator_identical_to_a9": True, "a9_sfx_7_historical_hashes_match": True,
            "a9_reference_fresh_hash_matched": True, "a9_reference_rebuild_seconds": round(time.monotonic() - start, 3),
            "a9_reference_track_sha256": original_music["original_reference_sha256"],
            "a9_generator_sha256": digest(a9_music.read_bytes()),
            "shared_a9_ast_definitions_match": list(symbols),
            "music_rng_seed": 132, "external_sample_loads_found_in_recipe_review": False,
            "commercial_clearance": "Owner direction approval only; confirm studio rights/distribution and final listening before promotion."}


def run_replay(archive, root, lock, expected, original_music):
    extract_locked(archive, root)
    for name in expected:
        (root / name).unlink()
    # The original theme generator writes this report; the SFX generator does not.
    (root / "music/validation.json").unlink()
    durations = {}
    for script in ("music/generate_theme.py", "sfx/generate_sfx.py"):
        start = time.monotonic()
        process = subprocess.run([sys.executable, str(root / script)], cwd=root,
                                 capture_output=True, text=True, timeout=90)
        require(process.returncode == 0, f"Generator failed: {script}: {process.stderr[-1500:]}")
        durations[script] = round(time.monotonic() - start, 3)
    for name, entry in expected.items():
        require(digest((root / name).read_bytes()) == entry["sha256"], f"Replay hash differs: {name}")
    require(read_json(root / "music/validation.json") == original_music, "Rebuilt music report differs")
    for name, entry in lock["members"].items():
        # All original files except the rebuilt outputs/report must be unchanged.
        if name not in expected and name != "music/validation.json":
            require(digest((root / name).read_bytes()) == entry["sha256"], f"Generator modified input: {name}")
    require({str(p.relative_to(root)) for p in root.rglob("*.wav")} == set(expected), "Replay emitted extra WAVs")
    return {"seconds": durations, "wav_hashes_matched": len(expected), "music_report_semantically_equal": True}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    args.archive = args.archive.resolve()
    args.report = args.report.resolve()
    if args.report.suffix != ".json" or args.archive == args.report:
        parser.error("Report must be a separate .json file")
    if args.report.exists():
        parser.error("Refusing to overwrite an existing report (choose a new output path)")
    report = {"status": "failed", "scope": "CH-07D1 technical review input; not runtime promotion"}
    start = time.monotonic()
    try:
        pins = dict(line.split("==") for line in (HERE / "requirements.txt").read_text().splitlines() if line)
        versions = {name: importlib.metadata.version(name) for name in pins}
        require(platform.python_version() == "3.13.5" and versions == pins,
                "Use CPython 3.13.5 and the exact pinned requirements")
        import numpy as np
        report["environment"] = {"python": platform.python_version(), "platform": platform.platform(),
                                 "packages": versions, "package_license_classifiers": {
                                     name: [c for c in importlib.metadata.metadata(name).get_all("Classifier", []) if "License" in c]
                                     for name in pins}}
        lock = read_json(HERE / "input-lock.json")
        with tempfile.TemporaryDirectory(prefix="ch07d1-assets-") as tmp:
            base = Path(tmp)
            original = base / "input"
            manifest = extract_locked(args.archive, original)
            report["canonical_input"] = {"archive_sha256": lock["archive_sha256"], "archive_bytes": lock["archive_bytes"],
                                         "verified_members": len(lock["members"]), "declared_input_files": len(manifest["input_files"])}
            original_music = read_json(original / "music/validation.json")
            original_sfx = read_json(original / "sfx/validation.json")
            stats = {name: inspect_wav(original, name, entry, np) for name, entry in manifest["assets"].items()}
            report["assets"] = stats
            report["supplied_reports"] = verify_original_reports(original, stats, original_music, original_sfx, np)
            report["mix_headroom_bounds"] = mix_bounds(stats)
            report["provenance"] = inspect_provenance(original, original_music, lock, base / "a9-reference")
            report["replays"] = [run_replay(args.archive, base / f"replay-{i}", lock, manifest["assets"], original_music)
                                  for i in (1, 2)]
            require(digest(args.archive.read_bytes()) == lock["archive_sha256"], "Canonical input changed")
        report["status"] = "asset_replay_and_pcm_checks_passed_listening_and_clearance_pending"
    except Exception as error:
        report["error"] = str(error)
    report["elapsed_seconds"] = round(time.monotonic() - start, 3)
    args.report.parent.mkdir(parents=True, exist_ok=True)
    with args.report.open("x", encoding="utf-8") as output:
        output.write(json.dumps(report, indent=2) + "\n")
    print(f"{report['status']}: {args.report}")
    if "error" in report:
        print(report["error"], file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
