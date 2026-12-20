# V0.2 · Vila do Ipê

This is the current visual and product direction. It supersedes earlier pixel-art, horizontal layout and card-list proposals. Older experiments remain reproducible. The owner approved the [portrait room composition](gameplay/room-art-handoff.md#checkpoints) at 9879f94. Physical-phone acceptance remains pending.

## Compose once, then separate the parts

A sunny Brazilian neighborhood in the late 1990s or early 2000s. Use illustrated static scenes, an everyday mystery, short visits and rewards that carry a story. The player decorates their own home. No timed events, currency or advertising in this slice. Keep the original music and seven cues. Use the local Lucide icons with their license.

For the room start with [the portrait master](../art/room/portrait.svg) and [its extraction guide](gameplay/room-art-handoff.md). The remaining SVG sources and exported sheets are in `assets/art/v02`. Start with the living-room composition and the six cast portraits. Use brown ink #593c38, dark plum #442c35 for faces, warm cream, muted leaf greens, terracotta, ochre and blue-green. Primary actions use #23656e. Keep small strokes rounded and near 1 logical unit on room objects. Use upper-left sunlight, quiet backgrounds and distinctly readable silhouettes. Do not bake labels into art. Color IDs live in PaintPalette. Neutral white alpha masks go underneath transparent line and detail layers.

Design in portrait. The Web canvas fills tall safe areas and centers a portrait field on wide screens. Coarse-pointer landscape displays a localized prompt while cancelling gestures. Inspect 320×568, 390×844 and desktop 1280×720. Keep touch targets at least 44 CSS pixels across on supported phones. Optical checks include the open tray and the zoomed view.

## Scale

Use a frontal projection at **38 logical units per metre**. A change in floor depth changes the point of contact, never the height of a person. A 1.70 m adult spans about 65 units. Seated on a 0.42 m cushion, their crown is about 1.30 m above the floor and their eyes are around 1.15 m. Use a 1.25 m schoolchild as an additional reference for Davi. Measure vertical openings from the back wall at y=127. Measure a freestanding object from its own bottom pivot. Keep the 240×180 room and 4× art density. Preserve normalized placements.

| Component | Authoring dimensions | Reference |
| --- | --- | --- |
| Window | 46 × 43 at (19,45) | 1.21 × 1.13 m, sill 1.03 m, lintel 2.16 m |
| Sofa | 68 × 34, seat y=18 locally | 1.79 × 0.89 m, seat 0.42 m |
| Floor cabinet | 50 × 36, pivot (25,36), feet (4,32,42,4) | 1.32 × 0.95 m, usable top 1.16 m wide |
| Shelf | 46 × 12 at y=62 | 1.21 m wide, top 1.71 m |
| Floor lamp | 22 × 54 | 1.42 m high |
| Potted plant | 22 × 32 | 0.84 m high, pot base fits the ledge |
| Framed poster | 29 × 37 | 0.76 × 0.97 m |
| Lake figure | 16 × 18 | 0.42 × 0.47 m including its stand |

For new rooms, also check doors against the standing adult, countertops against elbows, beds against head-to-toe length, chairs against table height and clearance. Keep distinct plans for the map, close-up puzzles, portraits and inventory icons. Never stretch one asset independently to fill a layout gap.

## Character continuity and story

Use fictional characters. Keep semantic IDs, including the historical internal spelling of Dona Natalina. Put all translated lines in the Portuguese catalog. Introduce a concrete problem in the first two lines. Use a callback when handing over the item.

* Davi improvises as director, actor and announcer. The flying poster leads to a framed copy and his backyard broadcast. His cast gets a chance to interrupt him.
* Tita offers practical solutions with dry affection. A tablecloth becomes a royal cape. Roberto bursts into song before his cue.
* Dona Natalina tells the lake story with mock solemnity. She whistles back out of courtesy. The miniature hints at a creature without resolving the mystery.
* Dona Bia interviews herself and pauses to negotiate who answers. She is proud of her Italian grandparents and recognizes her nonna's music everywhere. Use a concrete family detail and a theatrical aside. Keep her the author of the joke. Avoid caricaturing an accent or assigning her a diagnosis. Preserve the coral flower, pearls and pale curls.
* Dona Chica makes an improbable account persuasive with very specific kitchen details. She knows what the whistling animal ate. Keep her independent of the radio episode.
* Reserve Rufus and Mônica for later residences. Their biographies and portraits are unconfirmed. Do not invent facts about real people.

Davi and Natalina are available in either order. The rehearsal needs the poster. The broadcast has entrances at Davi and Bia and needs both activities. Chica opens after both activities too. Finishing a conversation never grants a duplicate reward. Several visits can share a home.

## Implementation and handoff

Save v3 stores optional overrides under personalization → living_room → wall or sofa. Missing overrides use cream and coral. Reset removes an override. Reads of v1 and v2 migrate in memory only. Keep IndexedDB CAS, backup and revision checks. Back out of the editor without writing. A sofa shown only for preview does not create a placement.

The shelf and cabinet move as units with their decorations. The first successful move or storage of a support opts into v4. Opening older saves, changing paint or moving a loose object alone does not opt in. The room art introduces no save fields.

Use $cozy-art-production and $cozy-art-review. Run the review script before the runtime suite. Keep a single batch review. Compare the rendered phone screenshots with the scale study and desktop before publication. A final human check includes the two endings, touch, writing, audio, motion preferences and five-player pilot in PRODUCT_VALIDATION.md.

## Reusing this direction

Use [production](../.agents/skills/cozy-art-production/SKILL.md) for new objects, [review](../.agents/skills/cozy-art-review/SKILL.md) for illustrations and [story](../.agents/skills/cozy-story/SKILL.md) for voices and visits. Refer to [the manifest](../assets/art/v02/manifest.json) for exact source hashes, logical and exported dimensions, pivots, recipe and draft status. Batch metadata applies to every entry. Record any different generator, terms, prompt, seed and reference on that entry. Keep the editable source for reproducibility. A prompt alone cannot ensure the same drawing.

From a clean checkout run `node .agents/skills/cozy-art-review/scripts/review.mjs`. Open `build/scale.svg`, `build/finishes.svg` and `build/cast.svg` together. The scale study assembles the separate game layers and overlays two comparison figures. The script checks registration, geometry and file identity. Judge the drawing, expression, reach, contrast and interactions in the rendered build. To inspect a changed digest use `sha256sum assets/art/v02/<file>.svg` and review the source diff before recording it.

## Scope and integration

* The room candidate has one living room, a shelf initially on the wall, a cabinet initially in inventory, three other movable starter items, two activity rewards, six speaking residents and five visits. The map has four resident homes and the player's home. The village and illustrated puzzles use separate compositions. See the manifest for individual visual approvals.
* Next, review the characters and their clothing together. Keep the bedroom, kitchen and bathroom, about ten residents, about ten polished activities and additional streets as expansion targets. Consider portal and advertising support only after product validation and an explicit distribution decision. No production ad SDK or analytics in this build.
* Run the [five-player pilot](PRODUCT_VALIDATION.md) after technical and phone review. Observe unassisted decoration, time to first reward, placement and voluntary return. Keep a single feedback round before expanding.
* The starting UI was taken from [#82](https://github.com/Creative-Capivara-Games/cozy-home/pull/82) at `65105aa4922142f83197c1b12a003da22311b415`, including #80. Retain motion preferences, dialogue reveal, icons and both reward exits. The illustrated backdrop supersedes the earlier pixel-art tile.
* The remaining open evidence branches (#77, #72, #69, #58, #57, #56, #54, #53 and #52) had no unique gameplay change at review. After integration, compare current heads again, link each superseding change, then close only obsolete PRs and verify preview cleanup. Preserve branches and history.
