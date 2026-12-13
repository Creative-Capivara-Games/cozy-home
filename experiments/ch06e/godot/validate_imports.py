#!/usr/bin/env python3
"""Validate only canonical CH-06E PNGs in a disposable Godot project.

This does not execute supplied archive scripts, import into the game, or publish
candidates. It produces JSON evidence, never converted images in the repository.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

EXPECTED_ENGINE = "4.7.2.stable.official.ed1daf0bf"
ASSETS = (
    "assets/decoration/fixed_shelf.png",
    "assets/decoration/floor_lamp.png",
    "assets/decoration/framed_show_poster.png",
    "assets/decoration/plant.png",
    "assets/decoration/room.png",
    "assets/decoration/sofa.png",
    "assets/decoration/vintage_figure.png",
    "assets/minigames/davi_poster.png",
    "assets/minigames/nataliana_room.png",
    "assets/portraits/davi.png",
    "assets/portraits/dona_bia.png",
    "assets/portraits/dona_nataliana.png",
    "assets/portraits/roberto.png",
    "assets/portraits/tita.png",
)
HERE = Path(__file__).resolve().parent


def run(command: list[str], *, timeout: int = 120) -> subprocess.CompletedProcess[str]:
    return subprocess.run(command, capture_output=True, text=True, timeout=timeout, check=False)


def errors_from(result: subprocess.CompletedProcess[str]) -> list[str]:
    return [
        line.strip()
        for line in (result.stdout + "\n" + result.stderr).splitlines()
        if "ERROR:" in line or "SCRIPT ERROR:" in line or "Parse Error:" in line
    ]


def check_inventory(root: Path) -> None:
    candidate_dir = root / "assets"
    if candidate_dir.is_symlink() or not candidate_dir.is_dir():
        raise ValueError("Canonical review root must contain a regular assets directory")
    for path in candidate_dir.rglob("*"):
        if path.is_symlink():
            raise ValueError(f"Symlink in canonical assets: {path.relative_to(root)}")
    found = {
        path.relative_to(root).as_posix()
        for path in candidate_dir.rglob("*")
        if path.is_file() and path.suffix.lower() == ".png"
    }
    if found != set(ASSETS):
        raise ValueError(
            f"Expected exactly 14 canonical PNG files; "
            f"missing={sorted(set(ASSETS) - found)}, unexpected={sorted(found - set(ASSETS))}"
        )


def verify(
    godot: str, project: Path, inventory: Path, mode: str, *, headless: bool
) -> dict:
    result_file = project / f"{mode}-result.json"
    backend = ["--headless"] if headless else [
        "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3",
        "--audio-driver", "Dummy",
    ]
    result = run(
        [godot, *backend, "--path", str(project), "--script", "res://verify_imports.gd",
         "--", str(inventory), str(result_file), mode]
    )
    if not result_file.is_file():
        raise RuntimeError(
            f"Godot {mode} verification did not produce a report (exit {result.returncode}): "
            f"{(result.stderr + result.stdout)[-2500:]}"
        )
    data = json.loads(result_file.read_text(encoding="utf-8"))
    data["exit_code"] = result.returncode
    data["engine_errors"] = errors_from(result)
    data["passed"] = bool(data["passed"] and result.returncode == 0 and not data["engine_errors"])
    return data


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset-root", type=Path, required=True, help="Canonical review package root")
    parser.add_argument("--output", type=Path, required=True, help="Validation report JSON path")
    parser.add_argument("--godot", default="godot", help="Path to pinned Godot executable")
    parser.add_argument(
        "--render", choices=("auto", "off", "required"), default="auto",
        help="Actual viewport readback using DISPLAY/WAYLAND_DISPLAY; never claim headless rendering",
    )
    args = parser.parse_args()
    output = args.output.resolve()
    if output.suffix.lower() != ".json" or output.is_relative_to(args.asset_root.resolve()):
        parser.error("Report must be a separate .json file outside the canonical asset root")
    report: dict = {
        "status": "failed",
        "asset_count_expected": len(ASSETS),
        "engine_expected": EXPECTED_ENGINE,
        "actual_render": {"status": "not_performed", "reason": "Import did not complete"},
        "errors": [],
    }

    try:
        root = args.asset_root.resolve(strict=True)
        check_inventory(root)
        version = run([args.godot, "--version"], timeout=15)
        report["engine_actual"] = version.stdout.strip()
        if version.returncode != 0 or version.stdout.strip() != EXPECTED_ENGINE:
            raise ValueError(f"Expected pinned Godot {EXPECTED_ENGINE}; got {version.stdout.strip()!r}")
        # The project must be outside the source repository, and must never
        # write source PNG .import files into the uploaded review archive.
        with tempfile.TemporaryDirectory(prefix="cozy-ch06e-import-", dir="/tmp") as tmp:
            project = Path(tmp)
            for filename in ("project.godot", "verify_imports.gd"):
                shutil.copyfile(HERE / filename, project / filename)
            for filename in ASSETS:
                target = project / filename
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(root / filename, target)
            inventory = project / "assets.json"
            inventory.write_text(json.dumps(ASSETS), encoding="utf-8")

            imported = run([args.godot, "--headless", "--path", str(project), "--editor", "--import"])
            report["import_exit_code"] = imported.returncode
            report["import_errors"] = errors_from(imported)
            if imported.returncode != 0 or report["import_errors"]:
                raise RuntimeError(f"Godot import failed: {(imported.stderr + imported.stdout)[-2500:]}")
            report["import_verification"] = verify(args.godot, project, inventory, "import", headless=True)
            if not report["import_verification"]["passed"]:
                raise RuntimeError("Import verification failed (see per-asset evidence)")
            report["status"] = "import_passed"

            display = os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")
            if args.render == "off" or not display:
                reason = (
                    "Actual rendering explicitly disabled"
                    if args.render == "off"
                    else "DISPLAY/WAYLAND_DISPLAY absent. Godot headless exposes only the dummy renderer; no actual viewport readback."
                )
                report["actual_render"] = {"status": "not_performed", "reason": reason}
                if args.render == "required":
                    raise RuntimeError(reason)
            else:
                report["actual_render"] = {
                    "status": "failed",
                    "reason": "Compatibility viewport readback did not complete",
                }
                render_data = verify(args.godot, project, inventory, "render", headless=False)
                report["actual_render"] = {
                    "status": "passed" if render_data["passed"] else "failed",
                    "verification": render_data,
                }
                if not render_data["passed"]:
                    raise RuntimeError("Actual Compatibility viewport readback failed (see evidence)")
                report["status"] = "render_passed"

    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        report["errors"].append(str(exc))
        report["status"] = "failed"

    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"CH-06E import validation: {report['status']} ({output})")
    return 1 if report["status"] == "failed" else 0


if __name__ == "__main__":
    raise SystemExit(main())
