#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd -- "$project_root"

task="${1:-all}"
if [[ $# -gt 1 || ! "$task" =~ ^(all|import|test|web)$ ]]; then
    printf 'Usage: %s [all|import|test|web]\n' "$0" >&2
    exit 2
fi

tools/setup.sh
godot="$project_root/.tools/godot/godot"
mkdir -p -- build
exec 9>.tools/build.lock
flock -x 9
touch build/.gdignore

log_file="$(mktemp "$project_root/build/.godot.XXXXXX")"
staged_web=""
test_profile=""
cleanup() {
    rm -f -- "$log_file"
    if [[ -n "$staged_web" ]]; then
        rm -rf -- "$staged_web"
    fi
    if [[ -n "$test_profile" ]]; then
        rm -rf -- "$test_profile"
    fi
}
trap cleanup EXIT

run_godot() {
    local duration="$1"
    shift
    timeout --kill-after=10s "$duration" "$godot" --headless --path "$project_root" \
        "$@" 2>&1 | tee "$log_file"
    if grep -Eq '^[[:space:]]*(ERROR:|SCRIPT ERROR:|Parse Error:)' "$log_file"; then
        printf 'Godot reported an error.\n' >&2
        return 1
    fi
}

run_godot 180s --editor --import

if [[ "$task" == all || "$task" == test ]]; then
    test_profile="$(mktemp -d "$project_root/build/.test-profile.XXXXXX")"
    XDG_DATA_HOME="$test_profile" COZY_HOME_TEST_PROFILE="$test_profile" \
        run_godot 60s --script res://tests/run_tests.gd
fi

if [[ "$task" == all || "$task" == web ]]; then
    staged_web="$(mktemp -d "$project_root/build/.web.XXXXXX")"
    run_godot 180s --export-release Web "$staged_web/index.html"

    for extension in html js pck wasm; do
        if [[ ! -s "$staged_web/index.$extension" ]]; then
            printf 'Missing or empty Web export: index.%s\n' "$extension" >&2
            exit 1
        fi
    done
    wasm_magic="$(od -An -N4 -tx1 "$staged_web/index.wasm")"
    if [[ "${wasm_magic//[[:space:]]/}" != 0061736d || "$(head -c 4 "$staged_web/index.pck")" != GDPC ]]; then
        printf 'Unexpected WebAssembly or Godot PCK signature.\n' >&2
        exit 1
    fi

    rm -rf -- build/web
    mv -T -- "$staged_web" build/web
    printf 'Web export verified: %s/build/web/index.html\n' "$project_root"
fi
