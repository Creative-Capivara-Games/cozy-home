#!/usr/bin/env python3
"""Verify PCM imports and an isolated single-threaded Web playback fixture.

The archive is locked by validate_assets.py. All audio, import caches and exports
live in a disposable external workspace; only a numeric JSON report is retained.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import wave

from validate_assets import extract_locked

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
VERSION = "4.7.2.stable.official.ed1daf0bf"


def run(command, *, env=None, timeout=120):
    started = time.monotonic()
    result = subprocess.run([str(c) for c in command], text=True, capture_output=True,
                            env=env, timeout=timeout)
    log = result.stdout + result.stderr
    if result.returncode or re.search(r"(?:SCRIPT ERROR:|^ERROR:)", log, re.MULTILINE):
        raise RuntimeError(f"{Path(command[0]).name} exited {result.returncode}:\n{log[-5000:]}")
    return round(time.monotonic() - started, 3), log


def prepare_import_settings(project, paths):
    settings = {}
    for path in paths:
        import_path = project / (path + ".import")
        original = import_path.read_text()
        music = path.startswith("music/")
        pinned = {
            "force/8_bit": "false", "force/mono": "false", "force/max_rate": "false",
            "force/max_rate_hz": "44100", "edit/trim": "false", "edit/normalize": "false",
            "edit/loop_mode": "2" if music else "1", "edit/loop_begin": "0",
            "edit/loop_end": "3528000" if music else "-1", "compress/mode": "0",
        }
        for key, value in pinned.items():
            original, num = re.subn(rf"^{re.escape(key)}=.*$", f"{key}={value}",
                                    original, flags=re.MULTILINE)
            if num != 1:
                raise ValueError(f"Unexpected importer metadata: {path} {key}")
        import_path.write_text(original)
        settings[path] = pinned
    # Force the editor to rebuild all resources from the pinned metadata.
    shutil.rmtree(project / ".godot")
    return settings


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--godot", type=Path, default=ROOT/".tools/godot/godot")
    parser.add_argument("--node", default="node")
    parser.add_argument("--chromium", type=Path, required=True)
    parser.add_argument("--playwright", type=Path, default=ROOT/"node_modules/playwright")
    parser.add_argument("--imports-only", action="store_true", help="Focused import/native mode, not Web acceptance")
    args = parser.parse_args()
    report_path = args.report.resolve()
    if report_path.suffix != ".json" or report_path == args.archive.resolve() or report_path.exists():
        parser.error("Report must be a new, separate JSON file")
    report = {"status": "failed", "scope": "isolated CH-07D1 review only; no production audio or export"}
    try:
        _, version = run([args.godot, "--version"])
        if version.strip() != VERSION:
            raise ValueError(f"Wrong Godot: {version}")
        manifest = json.loads((HERE/"review-manifest.json").read_text())
        report["godot"] = version.strip()
        with tempfile.TemporaryDirectory(prefix="ch07d1-engine-") as directory:
            temp = Path(directory)
            source = temp/"input"
            extract_locked(args.archive.resolve(), source)
            project = temp/"project"
            shutil.copytree(HERE/"godot", project, ignore=shutil.ignore_patterns(".godot", "*.uid", "*.import", "__pycache__"))
            metadata = {}
            for path, entry in manifest["assets"].items():
                target = project/path
                target.parent.mkdir(exist_ok=True)
                shutil.copyfile(source/path, target)
                if hashlib.sha256(target.read_bytes()).hexdigest() != entry["sha256"]:
                    raise ValueError(f"Copied asset differs: {path}")
                with wave.open(str(target), "rb") as wav:
                    metadata[path] = {"frames": wav.getnframes(),
                                      "pcm_sha256": hashlib.sha256(wav.readframes(wav.getnframes())).hexdigest()}
            timings = report["seconds"] = {}
            env = dict(os.environ, XDG_DATA_HOME=str(temp/"native-data"), XDG_CONFIG_HOME=str(temp/"native-config"))
            editor = [args.godot,"--headless","--path",project,"--editor","--import"]
            timings["initial_import"], _ = run(editor, env=env)
            report["import_settings"] = prepare_import_settings(project, metadata)
            timings["lossless_import"], _ = run(editor, env=env)
            metadata_path, imports_report = temp/"metadata.json", temp/"imports.json"
            metadata_path.write_text(json.dumps(metadata))
            timings["pcm_check"], _ = run([args.godot,"--headless","--path",project,"--script","res://verify_imports.gd","--",metadata_path,imports_report],env=env)
            report["imports"] = json.loads(imports_report.read_text())
            native_report = temp/"native.json"
            # Independent native test owns its assertions and report.
            native_test = [args.godot,"--headless","--path",project,"--script","res://test_manager.gd","--",native_report]
            project_config = project/"project.godot"
            original_config = project_config.read_text()
            project_config.write_text(original_config.replace('ReviewHarness="*res://review.gd"\n', ""))
            try:
                timings["native_manager"], native_log = run(native_test, env=env)
            finally:
                project_config.write_text(original_config)
            report["native"] = json.loads(native_report.read_text())
            if args.imports_only:
                report["status"] = "focused_import_native_passed_web_not_run"
            else:
                web = temp/"web"
                web.mkdir()
                timings["isolated_web_export"], _ = run([args.godot,"--headless","--path",project,"--export-release","Web Review",web/"index.html"],env=env)
                report["web_artifact"] = {f.name:{"bytes":f.stat().st_size, "sha256":hashlib.sha256(f.read_bytes()).hexdigest()}
                                          for f in sorted(web.iterdir()) if f.is_file()}
                web_report = temp/"web.json"
                try:
                    timings["isolated_browser"], web_log = run([args.node,HERE/"validate_web.mjs",web,args.chromium,args.playwright,web_report],timeout=180)
                finally:
                    if web_report.exists():
                        report["web"] = json.loads(web_report.read_text())
                report["status"] = "asset_import_native_web_passed_device_gates_remain"
    except Exception as error:
        report["error"] = str(error)
    report_path.parent.mkdir(parents=True, exist_ok=True)
    with report_path.open("x", encoding="utf-8") as output:
        output.write(json.dumps(report, indent=2)+"\n")
    print(report["status"], report_path)
    if "error" in report:
        print(report["error"], file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
