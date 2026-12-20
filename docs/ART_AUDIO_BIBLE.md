# Art & audio bible — initial contract, pending approval

> For the current illustrated portrait slice, see [Vila do Ipê v0.2](V02_DIRECTION.md). Earlier proposals below remain for historical context.

## Visual direction
Selected style: Cozy Retro Hybrid (see VISUAL_DIRECTION.md and UX_UI_DIRECTION.md). The A.9 repository pipeline has reproduced the experimental assets; review the 42-color candidate palette and anchors in its manifest before freezing them. Replay and promotion instructions: PRODUCTION_PIPELINE.md.
Original 2D pixel art inspired by EarthBound's everyday charm, compact forms and expressive colors; not a copy of its assets. Frontal dollhouse room, fixed furniture orientation, consistent floor/wall perspective, upper-left light and selective one-pixel outlines. Avoid pseudo-pixel art, random detail, inconsistent scale and AI artifacts.

Candidate logical portrait canvas 360×640, room art on a consistent native pixel grid (e.g. 180×180 room region at 2x); validate against real phone UI before freezing. Start with a curated 24–48 color palette; save exact palette as machine-readable file after artist approval. Define size/pivot for each object and reference sheet with room, sofa, plant, framed puzzle and NPC portrait before batch generation. Pixel art uses nearest filtering; text may render at native UI resolution for legibility.

## Pipeline
1. Approve canonical reference sheet and palette. Record model/provider terms and commercial usage review.
2. Generate candidates using fixed references, prompt template, seed/version if supported; specialized pixel-art tools or other providers evaluated rather than mandated.
3. Offline Python (Pillow/NumPy if needed): exact grid/dimensions, transparency, controlled palette, trim/pad with stable anchors. Never blindly downsample generated art or auto-approve a normalized image.
4. Automated check: RGBA, permitted palette (including explicit transparency), dimensions, anchor bounds, filenames, manifest and duplicate IDs. Preview contact sheet on canonical room at native size and intended scale.
5. Human review: coherent perspective, light, silhouettes, no artifacts, anatomical oddities, seams, unintentional noise or derivative IP. Reject/regenerate or manually correct. Approved only enters release assets.
6. Preserve approved assets, source/recipe and manifest; avoid storing bulky raw batches in git. Do not commit secrets. Separate placeholder and approved assets.

Manifest fields: id, path, type, dimensions, pivot, palette_version, provider/tool/version, prompt/reference/seed or generation recipe, license/terms review, reviewer, status. Unavailable seed must be recorded as such. Assets with uncertain rights stay out of distribution.

## Audio
Selected direction C: Cozy Retro Hybrid, with gentle synthesized flute, guitar-like plucks, bass and subtle Brazilian syncopation. Reuse the original A.9 synthesis scripts and audition the C track and seven cues; individual tracks remain candidates. See AUDIO_DIRECTION.md.
Original cozy 8/16-bit-inspired sound palette; choose a consistent timbre (triangle/square/pulse, soft noise, envelopes). Prefer procedural synthesis via Python standard wave/math or NumPy; evaluate open-source tools if needed and record licenses. Seed noise for repeatability. Export short mono WAV SFX (e.g. 22.05/44.1 kHz, 16-bit PCM), music loop WAV/OGG as appropriate. Generate click, pickup, snap, invalid drop, success, reward and optional transitions. Music: original short ambient loop, no recognizable copyrighted melodies. Normalize perceptual levels, prevent clipping, click-free loop points, separate music/SFX volume and mute. Browser audio starts after user interaction. Human listening test on phone speaker and headphones.

## Approval
This is a candidate standard, not a guarantee of quality. Freeze exact dimensions, palette and tool choices only after in-context visual/audio review. Track accepted assets/hour and rejection/rework reasons.
