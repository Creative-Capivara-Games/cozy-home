---
name: cozy-art-production
description: Create or revise original Cozy Home illustrations, color masks, furniture, room layers, resident portraits and minigame art for the vertical Vila do Ipê game. Use for art direction, asset generation and integration.
---

# Producing Cozy Home art

Read AGENTS.md and docs/V02_DIRECTION.md. Look at the actual reference SVGs in assets/art/v02 and the corresponding entry in manifest.json. Treat the CH-06 images as references for identity only.

1. Identify the screen and the function of each element. Record the physical measurements, viewBox, export density, pivot, contact patch, available targets and the item or speaker ID before drawing. Work in the existing 240 × 180 room space for living-room furniture.
2. Start with a furnished composition using the same camera as the game. Include the phone controls and an adult reference at the relevant depth. For the first room, edit `art/room/portrait.svg` and follow `docs/gameplay/room-art-handoff.md`. The menu crop `living_room.svg` and runtime sheets are outputs. Keep furniture and its shadows in the proof group only. Continue the floorboards through the foreground. A future rug belongs to the decoration inventory and must stay separate from the architecture. Inspect the furnished master before `node art/room/derive.mjs --write`. For a portrait, start from the whole six-person cast sheet to avoid lookalike residents.
3. Use editable SVG paths, flat paint, warm ink, one light source and the existing silhouette language. If using an authorized image generator, attach the approved composition and the closest matching item as references. Use this brief and fill every bracket.

> Create an original [asset] for Vila do Ipê. Match [composition, character or material] in viewpoint, stroke, palette and lighting. Keep [specific identity features]. Frame [subject] in [size], at [metric scale], with [pivot] and [transparent or opaque areas]. Upper-left light, warm flat colors, one restrained shadow, smooth organic lines. Preserve [mask boundaries]. Leave typography, badges and controls to Godot. No pixel grid, photoreal textures, lettering or copied characters.

4. Split room architecture, furniture, white alpha masks and ink into aligned textures. Supply clean scenes and individual targets for search. Keep portrait and backdrop references separate. Use the runtime resources for placement and narrative definitions. Preserve saved IDs and coordinate meaning.
5. Update manifest.json with dimensions, origin, recipe, tool/version, seed if known, license review, references, status and hash. Keep raw candidates out of the public repository. Notify the reviewer of any planned changes to an existing anchor, slot or character identity.
6. Run $cozy-art-review before proposing the batch. Show the composition and scale study together. Technical success does not authorize distribution.
