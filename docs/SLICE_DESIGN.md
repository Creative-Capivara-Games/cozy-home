# First-slice gameplay refinement — Phase A.4

Status: proposed refinement from creative planning; no gameplay implementation or issue changes. Requires reconciliation with GAME_DESIGN.md, README and relevant issues before implementation. Existing 50 team-hour estimate is provisional.

## Loop and scope
Home is the primary gameplay surface. Four starter objects (sofa, shelf, plant, floor lamp), two earned keepsakes, one frontal room, two active NPCs and two reusable minigame templates. Home -> activity menu -> brief dialogue -> minigame -> reward with memory text -> home. Both activities replayable without duplicate rewards. No currency, XP, rotation, rescaling, additional rooms or friendship systems. No walking avatar.

## Proposed content reassignment
Davi: "The show poster" — 6–9 rectangular image pieces, drag and snap, no rotation or time pressure; reward is the assembled poster framed for the wall.
Dona Nataliana: "The lake creature" — find three recognizable objects in a static scene (candidate lantern, book and magnifying glass), no time pressure or penalty; reward is a vintage myth-inspired figurine. Bunyip is a candidate reference, not an approved depiction. This replaces the shopkeeper context in the earlier GAME_DESIGN.md if approved, preserving the same mechanics and item count.
Third activity: configure Dona Bia's dream-house puzzle in a test catalogue using existing template without core changes; document effort. Not mandatory shipped content.

## Decoration
Free placement in valid floor, wall and shelf regions, stable anchors, intentional same-layer overlap allowed; invalid drop restores previous placement or inventory. Allow removal and rearrangement; save confirmed changes. One instance per object. Prefer simple fixed shelf surface if dependent movement is too costly. If fixed, explicitly document the shelf as a starter furnishing with a fixed location; retain the six-object scope and reconcile the original rearrangement acceptance criteria with the owner before implementation. No physical simulation.
Targets: activity 30–120 seconds; complete loop 2–4 minutes; first reward preferably within 2 minutes but never force the player to leave decoration. These are hypotheses, not measured results.

## Validation
Observe touch/mouse placement, invalid drops, both activities, idempotent reward, save/restore and third configured activity. Evaluate decoration enjoyment, collectible meaning, character recall and real production effort. No backend analytics in the POC. Defer additional content and systems until validation.
