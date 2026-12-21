#!/usr/bin/env bash
# Disposable source snapshot for the study. No change to the shipping preset.
set -euo pipefail
cd "$(dirname "$0")/../../.."
out="$(mktemp -d "$PWD/build/grid-export.XXXXXX")"
mkdir -p "$out/project/experiments/home" "$out/web"
cp -R project.godot export_presets.cfg default_bus_layout.tres assets content scripts scenes "$out/project/"
cp -R experiments/home/grid "$out/project/experiments/home/"
sed -i 's@res://scenes/shell/game_shell.tscn@res://experiments/home/grid/study.tscn@g' "$out/project"/{project.godot,export_presets.cfg}
sed -i 's@include_filter="@include_filter="experiments/home/grid/*.gd,experiments/home/grid/*.po,scenes/home/room_view.gd,@' "$out/project/export_presets.cfg"
export XDG_DATA_HOME="$out/test-profile"
for task in import export; do
    args=(--editor --import)
    if [[ "$task" = export ]]; then
        args=(--export-release Web "$out/web/index.html")
    fi
    .tools/godot/godot --headless --path "$out/project" "${args[@]}" >"$out/$task.log" 2>&1 || { tail -40 "$out/$task.log"; exit 1; }
    if grep -E '^(SCRIPT ERROR|ERROR|Parse Error)' "$out/$task.log"; then
        exit 1
    fi
done
echo "$out/web"
