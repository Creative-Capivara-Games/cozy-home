# Game design — week-one validation

## Product hypothesis
People enjoy decorating a cozy room on its own; earning specific objects through meaningful encounters increases desire to collect. The POC tests this hypothesis, not commercial demand. Inspired by the supplied market research; its download estimates are not verified revenue forecasts.

## Flow
Start/continue → home (four starter objects) → activities/map → brief NPC dialogue → minigame → reward reveal with memory text → home → drag reward into room. Both activities replayable without duplicating unique rewards. After both, show gentle completion acknowledgement; decoration remains available.

## Controls and UI
Home is default hub. Provisional portrait-first layout: room upper/middle, collapsible catalogue bottom, Home/Activities navigation, settings/audio. Desktop centers the room and adapts inventory layout. Test a landscape layout if portrait room becomes too narrow. Tap/select, drag, release; invalid placement restores original position. No timer pressure or failure penalty. Large hit targets and readable text at actual phone size. Browser back/refresh must not duplicate rewards.

## Content
Starter: sofa (floor), shelf (floor/wall depending approved art), potted plant (floor/shelf), lamp (floor). Rewards: framed puzzle (wall), vintage ornament (shelf). A fixed shelf surface can be used if movable parent-child placement is too costly; decide in initial implementation and document. No furniture rotation.

Activity A: child requests help completing 6–9 piece puzzle. Correct slot snap, forgiving tolerance, no time limit. Reward is the assembled image framed.
Activity B: shopkeeper asks player to locate three recognizable objects in a static scene. Taps identify targets; optional hint, no punishment. Reward is a vintage ornament from the shop.

## Validation
Observe at least a small internal playtest: first-time completion without instructions, ability to place items, desire to keep decorating, perceived connection between item and encounter, visual consistency. Record completion and qualitative friction; no telemetry/backend in POC. Track real hours per feature and per accepted asset. Evaluate a third configured activity using the existing search or snap template.

## Beyond week one
Candidate: 3 rooms, ~40 objects, 10–15 encounters, 3–4 templates in a month, subject to measured throughput. Web distribution initially; consider native Android/iOS, optional rewarded ads and premium cosmetic content only after product validation.
