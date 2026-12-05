# First-slice gameplay refinement — Phase A.4

Status: consolidated proposal in PR #13, pending human approval; no gameplay implementation. GAME_DESIGN.md reflects this proposal. README reconciled with the validated bootstrap main in PR #13. Existing 50 team-hour estimate is provisional.

## Loop and scope
Home is the primary gameplay surface. Four starter objects (sofa, shelf, plant, floor lamp), two earned keepsakes, one frontal room, two active NPCs and two reusable minigame templates. Home -> activity menu -> brief dialogue -> minigame -> reward with memory text -> home. Both activities replayable without duplicate rewards. No currency, XP, rotation, rescaling, additional rooms or friendship systems. No walking avatar.

## Proposed content reassignment
Davi: "The show poster" — 6–9 rectangular image pieces, drag and snap, no rotation or time pressure; reward is the assembled poster framed for the wall.
Dona Nataliana: "The lake creature" — find three recognizable objects in a static scene (candidate lantern, book and magnifying glass), no time pressure or penalty; reward is a vintage myth-inspired figurine. Bunyip is a candidate reference, not an approved depiction. This replaces the earlier shopkeeper context if approved, preserving the same mechanics and item count.
Third activity: configure Dona Bia's dream-house puzzle in a test catalogue using existing template without core changes; document effort. Not mandatory shipped content.

## Decoration
Free placement in valid floor, wall and shelf regions, stable anchors, intentional same-layer overlap allowed; invalid drop restores previous placement or inventory. Allow removal and rearrangement of movable objects; save confirmed changes. One instance per object. Proposed fixed shelf: separate visible starter furnishing, stable support region, non-draggable and non-removable; five other objects movable. Confirm at creative review. No physical simulation.
Targets: activity 30–120 seconds; complete loop 2–4 minutes; first reward preferably within 2 minutes but never force the player to leave decoration. These are hypotheses, not measured results.

## Validation
Observe touch/mouse placement, invalid drops, both activities, idempotent reward, save/restore and third configured activity. Evaluate decoration enjoyment, collectible meaning, character recall and real production effort. No backend analytics in the POC. Defer additional content and systems until validation.
