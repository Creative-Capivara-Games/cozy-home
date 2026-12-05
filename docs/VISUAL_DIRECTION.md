# Visual direction — Phase A.5

Status: creative concept C (Cozy Retro Hybrid) selected by the project owner; technical asset pipeline and team review pending. This proposal supplements ART_AUDIO_BIBLE.md; exact production standards are not frozen.

## Style
Original expressive 16-bit-inspired pixel art; frontal room, warm consistent upper-left lighting, moderate saturation, selective dark colored outlines, rounded stylized silhouettes and restrained texture. Nostalgic Brazilian domestic details from the 1990s/2000s. Preserve clarity on phone screens. Avoid copied game sprites, pseudo-pixel noise and mismatched scale.

## Initial content
Keep the existing first-slice asset count: sofa, shelf, plant, floor lamp, framed theater poster and myth-inspired vintage figurine. Davi and Dona Nataliana are the proposed two NPCs; portrait style studies are not final character likenesses. No mandatory extra expressions, animation sets, rugs or additional movable objects. Window and any room details belong to the background. The A.4 encounter reassignment remains pending synchronized game design and issue updates.

## Visual experiment
Three comparable room concepts were generated and direction C was chosen. Subsequent art boards and a six-object sprite sheet were generated in ChatGPT for exploration. The sheet is 1536 x 1024 RGBA and contains transparent background pixels plus partially transparent edges; it is not a validated native-resolution sprite atlas. Concept images are not yet checked into the repository, do not establish final palette/dimensions, and do not establish repeatable independent asset generation. The depicted figurine is a style placeholder, not an approved Bunyip design.

## Next technical gate
Extract six separate RGBA sprites; inspect edge halos, trim/pad, set anchors and compatible native scale; normalize to a curated palette and exact logical grid without blind downsampling. Generate at least one independently prompted asset to assess consistency. Rebuild the room from a separate background and actual sprites; inspect at target phone scale and in Godot during integration. Approve palette, dimensions, perspective, silhouettes, lighting and provenance before production. Record human approval and applicable commercial-use terms. Preserve the original 50-hour gameplay timebox as provisional; no added gameplay scope.
