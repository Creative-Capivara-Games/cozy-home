"""Copy only expected artifact entries, without using ZIP-supplied paths for extraction."""

import re
import shutil
import stat
import zipfile
from pathlib import Path

root = Path("build")
archives = list((root / "incoming").glob("*.zip"))
if len(archives) != 1:
    raise SystemExit("Expected one GitHub artifact archive")

allowed = re.compile(
    r"hosting-sha256\.txt|web/(?:build-info\.json|index\.html|"
    r"versions/[a-f0-9]{64}/index(?:\.html|\.js|\.pck|\.png|\.wasm|"
    r"\.audio(?:\.position)?\.worklet\.js))"
)
with zipfile.ZipFile(archives[0]) as archive:
    entries = [entry for entry in archive.infolist() if not entry.is_dir()]
    if len(entries) != 10 or len({entry.filename for entry in entries}) != len(entries):
        raise SystemExit("Unexpected artifact entry count")
    for entry in entries:
        if not allowed.fullmatch(entry.filename) or stat.S_ISLNK(entry.external_attr >> 16):
            raise SystemExit("Unexpected artifact entry")
    for entry in entries:
        target = root / entry.filename
        target.parent.mkdir(parents=True, exist_ok=True)
        with archive.open(entry) as source, target.open("xb") as destination:
            shutil.copyfileobj(source, destination)
