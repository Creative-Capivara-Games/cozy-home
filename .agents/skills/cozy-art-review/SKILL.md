---
name: cozy-art-review
description: Review Cozy Home artwork for physical scale, style consistency, asset provenance, masks, story continuity, phone readability and placement regressions before accepting new art.
---

# Reviewing a Vila do Ipê batch

Run from the repository root. Read docs/V02_DIRECTION.md and inspect the changed manifest entries and the actual SVGs.

1. Run `node .agents/skills/cozy-art-review/scripts/review.mjs`. Compare the master, build/scale.svg, build/finishes.svg, build/cast.svg and the game at phone size. Check the cornice at y=0 and plinth at y=127. Follow the boards past y=180. Keep the foreground free of baked rugs. For the extended placement study check the last usable row at y=247.4, both front corners and the tray at 1×. Keep the shipping placement limits until the new mapping is integrated. Inspect moving shadows and check that the empty architecture has no furniture or shadows left behind. The renderings are working references. Check the actor silhouettes, seated eye line, knees, floor contacts and reach. A decorative close-up, a world map and a physical object have different scales.
2. If a file changed, review the reason before updating its recorded hash. Never regenerate the baseline merely to make a failing check pass. Verify the room projection and the real pivot/contact/selection regions in content/first_slice.tres. Add an explicit measured size range to the native scale test for each new item.
3. Check a pale and a dark swatch on each mask. Skin, highlights, outlines, floor and accessories must retain their color. Inspect inventory thumbnail, live drop preview, saved furniture, zoom, cancel, returning to inventory, reload and an older save. Try the smallest phone and a desktop mouse. Check the rotation prompt during a drag.
4. Compare the cast without reading names. Verify distinguishing clothing, posture, facial expression and consistent identity. Read the conversation aloud in pt-BR and try both root orders. Each story must make sense without optional visits. For a mystery, keep room for uncertainty.
5. Run `./tools/build.sh all` and the relevant Web checks in docs/CLOUD_DEVELOPMENT.md. Run the full serial suite on the integrated candidate. Inspect screenshots and evidence. Report observed defects with screen, size and reproduction, separating blockers from polish.
6. Confirm provenance, rights, final art review and physical device evidence separately. Keep unresolved items in draft. Never mark artistic approval based on the script or on a generated illustration alone.
