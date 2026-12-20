# Game design — week-one validation

> For the current illustrated portrait slice, see [Vila do Ipê v0.2](V02_DIRECTION.md). Earlier proposals below remain for historical context.

## Product hypothesis
People enjoy decorating a cozy room on its own; earning specific objects through meaningful encounters increases desire to collect. The POC tests this hypothesis, not commercial demand. Inspired by the supplied market research; its download estimates are not verified revenue forecasts.

## Flow
Start/continue → home (four starter objects) → activities/map → brief NPC dialogue → minigame → reward reveal with memory text → home → drag reward into room. Both activities are replayable without duplicating unique rewards; decoration remains available. These are the original two independently testable loops (#8).

## Controls and UI
Home is default hub. Room-first layout (CH-03A/B): continuous room environment, floating navigation/settings HUD, collapsible inventory bottom in portrait and lateral in landscape, and Room View. Preserve the 180 × 180 logical decoration region independently of the visual viewport. Tap/select, drag, release; invalid placement restores original position. No timer pressure or failure penalty. Large hit targets and readable text at actual phone size. Browser back/refresh must not duplicate rewards.

## Content
Starter: sofa (floor), shelf (floor/wall depending approved art), potted plant (floor/shelf), lamp (floor). Rewards: framed puzzle (wall), vintage ornament (shelf). The integrated first slice uses one fixed shelf with a stable support region; the other five objects can be repositioned on compatible surfaces. No furniture rotation.

Activity A: Davi asks for help assembling his show poster in six rectangular pieces (current 3 × 2 configuration; reusable template supports 6–9). Forgiving drag/snap, no rotation or timer. Reward is the assembled theater poster framed for the wall.
Activity B: Dona Natalina asks for help finding three recognizable objects in a static scene associated with her lake-creature story. Forgiving taps, no punishment. The current targets are lampião, livro and lupa; retain the search contract. Reward is a vintage myth-inspired figurine; final depiction subject to review. Davi shares a residence with Roberto and Tita. NPC interiors are static narrative contexts, not additional decoratable rooms.

## Narrative POC proposal (CH-09 → CH-10–12)

The [narrative bible](NARRATIVE_BIBLE.md) proposes six episodes total, four arcs and three activity-backed encounters (two existing, one new search configuration). The three new dialogue-only episodes need no new item or minigame. Davi's poster leads to rehearsal/costume improvisation and a premiere; a separate broadcast and Natalina's proposed photograph story demonstrate independent arcs and cross-character stories. Both existing activities are accessible at arrival in either order. The candidate expansion is an owner-review decision, not a change to current play.

- Home remains the primary room-first surface; Neighborhood becomes a resident/story hub. Show available stories first, completed stories with an explicit replay action, and locked stories with a short prerequisite hint without spoilers. A completed arc is local resolution, not a game-ending gate.
- Ordered localized conversations support multiple speakers, optional portraits or placeholders, explicit advance and Back. No timed text or compulsory choices. Use a readable dialogue viewport in portrait and landscape; preserve existing input, navigation and cancellation rules.
- Minigames retain the existing ActivityFlow completion/reward contract. Dialogue-only episodes complete on explicit confirmation and successful persistence; replay shows the story again without granting rewards or writing progression. Unlocks are derived from completed IDs, never from furniture placement, time or resource expenditure.
- Narrative works with the current room, inventory, unique items, surface-local coordinates and 180 × 180 logical geometry. No new room, landmark or furniture system; do not reserve playable room space for story UI. Proposed asset and story counts are subject to review in CH-12.

## Validation
Follow PRODUCT_VALIDATION.md for provisional targets and external pilot. Observe at least a small internal playtest: first-time completion without instructions, ability to place items, desire to keep decorating, perceived connection between item and encounter, visual consistency. Record completion and qualitative friction; no telemetry/backend in POC. Track real hours per feature and per accepted asset. Evaluate a third configured activity using the existing search or snap template.

## Beyond week one
Candidate: 3 rooms, ~40 objects, 10–15 encounters, 3–4 templates in a month, subject to measured throughput. Web distribution initially; consider native Android/iOS, optional rewarded ads and premium cosmetic content only after product validation.
