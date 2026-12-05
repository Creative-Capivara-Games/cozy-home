# Creative vision — Phase A.1

Status: direction endorsed in principle in planning; pending team review and merge. Character details and numerical targets are working hypotheses, not release commitments.

## Product
Cozy Home (working title) is a single-player, mobile-first, web-first 2D decorating and collecting game. Turn a house into a home by collecting keepsakes from small everyday encounters in a community with personality. Core audience: casual decorating and collecting players; retro RPG familiarity is not required. The house is the hub; activities are reached via a static map/menu, not a walking avatar.
Emotional targets: comfort, positive nostalgia, discovery, belonging and satisfaction. Warm, affectionate situational humor; ordinary people with uncommon personalities. Avoid generic cozy imagery and offensive caricatures.
Pillars: enjoyable decoration independent of rewards; meaningful collectibles; extraordinary everyday moments; freedom without pressure; simple satisfying interactions; distinctive personalities.

## Setting and narrative
A fictional community with Brazilian influences, nostalgic for the 1990s/2000s without a fixed historical date. Eccentric everyday life; folklore and subtle ambiguous fantasy are candidates, not a requirement for a shared canon. A newcomer builds a sense of home and belonging through episodic encounters and recurring residents. Original art, music and fictional media; no copied assets or commercial songs.
Founding fictional cast (working names):
- Dona Bia: woman in her fifties, domestic cleaner, daydreamer, passionate about television dramas and their leading actors; talks to herself while doing chores, speaks of Italian descent, makes elaborate plans for a hypothetical lottery win. Fair skin, straight shoulder-length gray hair held with a ring, slightly rounded build and gently stooped posture. Lottery is a running joke, not a gambling mechanic.
- Roberto: outgoing, cheerful older man who loves singing, guitar and dancing to music from his youth; distinctive singing voice and a habit of joining other people's conversations.
- Dona Nataliana: elderly storyteller who enjoys frightening children with tales of folklore and mythical creatures. Subtle references to MythTag/MythClash may be explored after verifying their actual lore; no shared universe assumed.
- Davi: eight-year-old boy, brown skin, shaved hair, son of Roberto and Tita. Leads children's games, writes and directs pretend plays, soap operas and reality shows; adapts songs with playful lyrics about friends. Use original in-world melodies for parodies.
- Tita: Roberto's wife and Davi's mother. Calm, cheerful, rarely complains, gives Davi freedom to play and cooks very well.
Additional fictional residents remain candidates. Character names, visual likeness and identifying details must be reviewed and fictionalized as appropriate before commercial publication; no real-person identification or biography required. NPCs should have interests and relationships independent of the player. See NARRATIVE_BIBLE.md and SLICE_DESIGN.md for proposed first-slice episodes.

## Gameplay and UX
Home → activity selection → brief encounter → minigame → unique keepsake → decorate. Starter furnishings available; special keepsakes earned through experiences; further acquisition methods are candidates for later design. No grind, timers as pressure, mandatory daily streaks or energy gates. Touch-first, forgiving controls, readable UI, local automatic persistence. Target typical session 5–10 min, complete loop 2–4 min, activity 30–120 s, first reward preferably within 2 min; all are playtest hypotheses, no imposed maximum session. Decoration remains open-ended.
Cozy retro hybrid visual/audio direction: original expressive 2D pixel art, frontal room, warm retro-inspired music and satisfying effects. The selected C art/audio direction and proposed V2 UI are documented; final palette, assets and layout remain subject to in-game review.

## Production and scope
Phase A runs in parallel with infrastructure Phase 0; do not change the current CH-00A bootstrap scope. Proposed gate before definitive gameplay: infrastructure validated and minimal creative/product direction reviewed. Preserve existing first playable scope: one room, four starter objects, two earned keepsakes, two active NPC encounters, puzzle and hidden-object templates, static activity menu, local save, one music loop and 5–8 SFX. GAME_DESIGN.md and SLICE_DESIGN.md now record the proposed Davi and Dona Nataliana encounters for team approval in PR #13. Five founding characters do not imply five implemented NPCs. No ads, backend, multiplayer or economy in the first slice.
Modular data-driven content, reproducible asset/audio production, provenance and human review. Measure accepted assets and activities per hour, rework and consistency; validate a third activity without core changes. Product hypotheses: enjoyable decorating, interest in activities, meaningful rewards, interest in recurring residents, quality on real phones, scalable production. Web first, native mobile and optional monetization only after validation. Original 50 team-hour gameplay estimate remains provisional; re-estimate after both gates.

## Creative preproduction roadmap (proposed)
A.1 Product & Creative Vision; A.2 Worldbuilding & Setting; A.3 Narrative & Characters; A.4 Game Design & Mechanics; A.5 Visual & Art Direction; A.6 Music & Sound Direction; A.7 UX/UI, Accessibility & Game Feel; A.8 Content, Progression & Retention; A.9 Production & Scalability Validation; A.10 Product Validation & Business Strategy.
Keep deliverables small and decide only what is needed for the first slice. The consolidation updates gameplay, art/audio and backlog documents. README and ARCHITECTURE.md overlap PR #12 and must be reconciled after both PRs are reviewed, before gameplay. See IMPLEMENTATION_RUNBOOK.md.
