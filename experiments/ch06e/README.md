# CH-06E — isolated asset preparation and validation

Refs [#6](https://github.com/Creative-Capivara-Games/cozy-home/issues/6) and the [production pipeline](../../docs/PRODUCTION_PIPELINE.md). This is the owner-approved **review input**, not permission to distribute the artwork or promote it into the runtime. Baseline: `089a7b2b0019fe94306402fcac4cd7c3ba8318a5` (CH-10). No dependency on CH-11 or CH-13 runtime work.

## Canonical input and offline replay

Retain the original owner archive `CozyHome_CH06.zip` (the upload is displayed as `CozyHome_CH06 (1).zip`). Its SHA-256 is `598a77a3ffcccc7f557e7d0aed53462d21fae3663b5db54d9982d91db7fb77c9`. The [lock](input-lock.json) records the exact archive and all 48 file members, including both rebuild scripts, all inputs, outputs and previews. The two immutable manifest copies preserve the supplied metadata verbatim. Do not substitute a repacked ZIP or download any imagery from an external source. If the owner approves a new revision, lock and review that revision explicitly.

The archive is not checked into this public repository: its own README and manifest still contain review-only/rights-pending markers. Store the canonical archive in the owner-approved private location. The repository contains the complete validation harness and reference metadata, but reproducing the artwork requires access to that locked archive. No raw image, generated output, preview or production texture is committed by this PR. The .gdignore at this directory's root excludes all experiments from production Godot import/export. Temporary project and working copies are outside the production project.

Tested cloud interpreter: CPython 3.13.5, Pillow 12.3.0, NumPy 2.3.5, SciPy 1.17.0; install exactly the supplied pins. DejaVu Sans is required only for preview annotations. Use the repository-pinned Godot 4.7.2-stable executable (`4.7.2.stable.official.ed1daf0bf`).

```sh
cd experiments/ch06e
uv venv --python /usr/bin/python3.13 .venv
uv pip install --python .venv/bin/python -r requirements.txt
uv pip check --python .venv/bin/python
.venv/bin/python validate.py --archive "/absolute/path/CozyHome_CH06.zip" \
  --godot /absolute/path/to/godot --render isolated --report "/tmp/ch06e-validation.json"
```

The `--render isolated` option starts an ephemeral authenticated Xorg dummy display inside an isolated user/network namespace with only loopback. It needs Linux unshare, Xorg dummy driver, xauth, xdpyinfo and Mesa software GL (the observed cloud runner provides them); it does not expose or publish images. The display is cleaned up by the helper. With a display-enabled runner, use `--render required` (default) with its authorized display configured; this fails rather than claiming a dummy/headless renderer pass. `--render off` imports only; `--assets-only` is an explicit focused mode. Neither is final rendered validation. See [Godot validator](godot/validate_imports.py) and [isolated display helper](godot/render_isolated.sh). Use `unshare -Urn` on supporting runners to repeat the offline asset step; installation of pinned packages may need an approved package index first.

The harness checks the archive and every member before extraction (rejects an unexpected root, unsafe paths, links, duplicate members or mismatched hashes), validates original assets and sources, then recreates generated v6 images and all 14 outputs twice in independent disposable copies after deleting the preexisting generated files. It compares the actual hashes of each candidate/v6/preview and parsed manifests to the locked original; source PNGs and scripts remain unchanged. It also independently verifies RGBA, visible alpha bounds, binary alpha and zero invisible RGB, dimensions, exact candidate palette membership, pivots and preview placement, puzzle slicing/reassembly, framed poster inset and aspect, search region bounds and non-overlap, and 2x preview nearest-pixel replication. The supplied scripts run unchanged; there is no silent re-quantization, crop or artwork correction. The Godot harness imports exactly the 14 final textures in a disposable project, not obsolete v6 characters or review sources.

The validator exits nonzero for validation errors and writes a JSON report (including the reason). A technical pass is not commercial, artistic, physical-device, geometry or gameplay approval. See [technical integration mapping](INTEGRATION.md), the JSON evidence under `validation/`, and [CH-06E terms/provenance review](PROVENANCE.md).

## Integration workflow, not performed here

1. Resolve approval and terms discrepancies; final art and palette decision, no extra assets or expression variants by implication.
2. CH-13 must approve geometry/anchors/horizon and legacy placement compatibility. CH-11/CH-12 own narrative content references; no progression or UI changes here.
3. In a separately approved integration task copy only cleared production PNGs; wire existing stable IDs and resource references; verify mobile placement, reward reveal, portrait readability and exact/tolerant search behavior.
4. Review and stage protected pixel/target tests separately if/when production art changes. Run full CI and real-device validation. No preview or stable release is authorized by CH-06E.
