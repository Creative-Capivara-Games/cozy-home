#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
    check) script=validate; shift ;;
    layers) script=layers; shift ;;
    materials) script=materials; shift ;;
    *) script=render ;;
esac
exec blender -b rooms/living_room.blend --python-exit-code 1 -P "scripts/$script.py" -- "$@"
