#!/usr/bin/env bash
# Optional Linux wrapper: no external interfaces, only loopback for the local
# browser server. No production Web build or preview is served.
set -euo pipefail
exec unshare -Urn bash -s -- "$@" <<'INNER'
set -euo pipefail
python - <<'PY'
import fcntl, socket, struct
with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
    request = struct.pack("16sh", b"lo", 0)
    flags = struct.unpack("16sh", fcntl.ioctl(sock, 0x8913, request)[:18])[1]
    fcntl.ioctl(sock, 0x8914, struct.pack("16sh", b"lo", flags | 1))
PY
"$@"
INNER
