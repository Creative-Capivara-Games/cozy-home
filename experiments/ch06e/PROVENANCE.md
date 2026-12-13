# CH-06E — provenance and terms review

Reviewed on 2026-12-13. The attached archive is the canonical owner-approved **technical review** input. Its manifest records `review_candidate_not_runtime_approved` and `commercial_terms_review: pending`. This review does not override these states or authorize public distribution of the images.

## Source chain and evidence

| Candidate group | Traceable source within locked archive |
|---|---|
| Room | `reference_v6/assets/room.png` ← `reference_v6/sources/room_reference.png` |
| Sofa, plant, floor lamp | Corresponding v6 PNGs ← `reference_v6/sources/asset_reference.png` |
| Fixed shelf, vintage figure | Corresponding v6 PNGs ← `reference_v6/sources/shelf_figure_reference.png` |
| Five portraits | `sources/portrait_source.png` (five source crops); `character_guide_v12.png` and approved portrait board are visual references |
| Puzzle | `sources/poster_source.png`, normalized 288×192 |
| Framed reward | Same final puzzle image, area downsampled and palette mapped inside vertical matte |
| Search scene | `sources/search_board_source.png`, crop 420×280, upscaled nearest to 480×320; minigame board is review reference |

The v6 assets carry source paths that are bare filenames in portions of the copied top-level manifest. Resolve them within `reference_v6/sources/`, not top-level `sources/`. The lock supplies observed hashes for all four v6 source images (the historic manifest only declares hashes of the 10 derived PNGs), six top-level source PNGs, every supplied output and both build recipes. The top manifest identifies three generation IDs (portrait, poster and search source), the v6 manifest four generation IDs; the guide and two approved reference boards have no generation IDs specified. No exact model version, prompts or seeds are recorded. The manifest does not contain a specific rights holder/assignment to the studio or per-asset reviewer/date record; owner approval is of this review input, not a guarantee covering rights and all future use.

## Commercial-use terms: checked, clearance pending

Consulted the [OpenAI Terms of Use (pt-BR, effective 2026-01-01)](https://openai.com/pt-BR/policies/terms-of-use/) and [Terms of Use (English)](https://openai.com/policies/terms-of-use/) on 2026-12-13. The consumer terms provide for ownership of output as between OpenAI and the user, subject to applicable law, and require the user to have necessary rights to the inputs and respect others' rights. They do not guarantee uniqueness, copyrightability or non-infringement. AI generation must not be represented as purely human creation. Those general provisions support possible commercial use of eligible output, but do not establish clearance of these specific images or identify whether an individual or business-account terms version applied when generated.

**Pending before promotion/distribution:** owner confirms generation-account terms applicable at creation, the right to use and transfer the specific generated imagery to CapiVarious, rights/permissions for all provided reference imagery/likenesses, and third-party-IP review of the actual assets. Record approval/reviewer/date as applicable. No unsupported claim that assets are copyright-free, hand-authored native pixel art, or commercially cleared. Actual output derived from approved sources is raster-normalized and palette-mapped. Do not commit or publish artwork while these records are unresolved.
