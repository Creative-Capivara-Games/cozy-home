#!/usr/bin/env bash
# Optional Linux helper: real OpenGL Compatibility rendering without a host
# desktop. Requires unshare, Xorg dummy driver, Xauth, xdpyinfo, Mesa and Python.
# The display is reachable ONLY inside a new user + network namespace.
set -euo pipefail
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec unshare -Urn bash -s -- "$here" "$@" <<'INNER'
set -euo pipefail
here="$1"
shift

# The new network namespace has no external interfaces. Bring its loopback up
# using SIOCSIFFLAGS; this does not alter the host network and also works on
# review runners where the netlink socket used by ip(8) is unavailable.
python - <<'PY'
import fcntl
import socket
import struct

with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
    request = struct.pack("16sh", b"lo", 0)
    flags = struct.unpack("16sh", fcntl.ioctl(sock, 0x8913, request)[:18])[1]
    fcntl.ioctl(sock, 0x8914, struct.pack("16sh", b"lo", flags | 1))
PY

work="$(mktemp -d /tmp/cozy-ch06e-display.XXXXXX)"
pid=""
cleanup() {
    if [[ -n "$pid" ]]; then
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT

# Namespace isolation already restricts TCP to loopback. Also require the
# ephemeral Xauth cookie; do not disable X server access control.
export DISPLAY=127.0.0.1:97 XAUTHORITY="$work/Xauthority" LIBGL_ALWAYS_SOFTWARE=1
touch "$XAUTHORITY"
chmod 600 "$XAUTHORITY"
xauth -f "$XAUTHORITY" add "$DISPLAY" MIT-MAGIC-COOKIE-1 "$(python -c 'import secrets; print(secrets.token_hex(16))')"
Xorg :97 -config "$here/xorg_dummy.conf" -logfile "$work/xorg.log"     -noreset -nolisten unix -nolisten local -listen tcp -pn     -auth "$XAUTHORITY" >"$work/xorg.out" 2>&1 &
pid=$!
ready=false
for attempt in $(seq 1 50); do
    if xdpyinfo >/dev/null 2>"$work/xdpyinfo.err"; then
        ready=true
        break
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
        break
    fi
    sleep 0.1
done
if [[ "$ready" != true ]]; then
    cat "$work/xorg.out" "$work/xdpyinfo.err" >&2
    [[ ! -f "$work/xorg.log" ]] || tail -50 "$work/xorg.log" >&2
    exit 1
fi
python "$here/validate_imports.py" "$@" --render required
INNER
