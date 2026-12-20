# Narrative bible — CH-09

> For the current illustrated portrait slice, see [Vila do Ipê v0.2](V02_DIRECTION.md). Earlier proposals below remain for historical context.

Status: design proposal for owner review ([#35](https://github.com/Creative-Capivara-Games/cozy-home/issues/35)). It builds on Phase A.3 and the integrated CH-04/05 encounters. The owner approved the display name **Dona Natalina**; existing internal identifiers remain unchanged. New arcs, scripts, assets and episode counts below are proposals, not implemented or approved release canon.

## From a house to a home

Vila do Ipê is a fictional Brazilian neighborhood with the familiarity of the 1990s/2000s, not a fixed historical date. The player arrives with a few belongings and nobody they know well. They meet residents through small invitations rather than a compulsory arrival sequence. At first they help with practical things; later, residents remember the encounters, ask for an opinion, and introduce the newcomer to their own relationships. The emotional destination is being treated as a neighbor, not a hero who fixes everyone.

- **Arrival:** the starter room is comfortable but impersonal. Two independent visits are available immediately: a child's theater poster and an elderly storyteller's lake tale. Either can be first; the player can stay home instead.
- **Participation:** the same faces return with new concerns. The player sees their plans, disagreements and small acts of care; a keepsake recalls a specific moment, not an achievement rank.
- **Belonging:** a local story resolves (e.g., a little show finally happens), and a shared encounter makes the connections visible. There is no global ending flag, imposed order across arcs, or required decoration layout. A player who never finishes a story can still enjoy Home.

The room is the player's personal record of selected memories. Placing, removing or rearranging any keepsake never affects narrative eligibility. A player may decline an invitation, leave an unfinished episode, revisit familiar stories or stop at any time. No calendar, deadlines, lost opportunities, friendship score or mandatory main quest. The resident's need is an invitation, not an emergency.

Tone: warm, affectionate situational humor; small human stakes; curiosity and positive nostalgia. Residents are eccentric without being caricatures. Folklore can be eerie but never punishes the player; leave supernatural claims ambiguous. Each arc has a small tension, change and resolution, not a string of errands. Write the residents as people with independent lives; the player helps but does not replace their relationships.

## Founding cast and story reservoir

Only Davi and Dona Natalina are already active. Roberto and Tita share Davi's home; other residents may visit. A character may lead several independent arcs or appear in another character's episode. A location is a static narrative backdrop, not a new decoratable room.

| Resident / voice | Arc A — tension and resolution | Arc B — independent candidate |
|---|---|---|
| Davi — eight, brown skin, shaved hair; enthusiastic little director, dramatic declarations and quick changes of plan | **O espetáculo:** wants a perfect production; learns to improvise and share the stage; the show goes on because everyone participates. Poster, costume/rehearsal and premiere beats. | **A emissora do quintal:** a pretend news show starts with grand headlines, then discovers the neighborhood's ordinary stories are worth telling. Bia and Natalina can be guests. |
| Dona Natalina — elderly folkloric storyteller; deliberate suspense, sly qualifications; enjoys a good fright without cruelty | **A criatura do lago:** invokes a mysterious sighting; the recovered objects let her finish the tale, leaving the truth wonderfully uncertain. | **Retrato da varanda:** wants to identify an old photograph; recovers the context and shares a copy, turning a puzzling object into a memory of welcoming neighbors. |
| Dona Bia — daydreamer in her fifties, television dramas, Italian ancestry and harmless hypothetical lottery plans; theatrical digressions | **Uma casa na Itália:** dreams of an elaborate house; arranging an imagined picture lets her cherish an everyday corner instead. Candidate puzzle/print. Keep the separate #8 configuration experiment, not a promised shipped episode. | **A novela da vizinhança:** interprets a harmless misunderstanding as soap-opera drama, then laughs over tea with its actual participants. |
| Roberto — outgoing older musician/dancer, expressive voice, interrupts with enthusiasm | **O ensaio:** wants to contribute, learns to leave room for Davi's cues and enjoys the ensemble. He can have an independent follow-up about helping another neighbor perform. | **A fita do baile:** recalls dances from his youth and shares a memory rather than recreating a famous song; candidate miniature guitar keepsake later. No music gameplay required. |
| Tita — calm, cheerful cook, Davi's mother and Roberto's wife; practical and dryly affectionate | **Mesa para mais um:** prepares a shared snack, welcomes an extra guest and shares a recipe/memory; candidate serving dish keepsake later. | **Uma tarde para Tita:** others insist she sit down while they prepare refreshments; she accepts their care and enjoys being a guest in her own home. |

Each future arc may be one self-contained episode or several short ones with a local resolution. For Roberto, Tita and Bia, these are writing seeds and supporting roles, not commitments to full story trees, new templates, rewards or portraits in the POC. Preserve supplied character traits, fictionalize identifying likenesses before commercial release, and use original dialogue and in-world music only.

## Proposed narrative POC

Retain the two existing playable roots, their current rewards, and all mechanics and save IDs. Following CH-10/11, propose four additional episodes in CH-12: three dialogue-only episodes and a second search configured from the existing template. Six episodes, four arcs, three activity-backed episodes and three rewardless conversations exercise the system without new mechanics. CH-11 configures four validation episodes: both roots, O ensaio and A emissora do quintal. The premiere, extra search/keepsake, final copy and supporting cast artwork remain CH-12/asset review scope. The three dialogue-only episodes use reusable neutral backgrounds and approved portraits or clearly marked placeholders. No interactive stage performance or music template.

| Candidate episode ID | Arc / participants | Prerequisites (all) | Story and resolution | Activity / keepsake |
|---|---|---|---|---|
| `episode_davi_poster` | `arc_davi_show` / Davi | none | Davi recruits the newcomer to help announce his show; the poster becomes a tangible sign that rehearsals are real. | Existing `davi_show_poster` / `framed_show_poster` (wall) |
| `episode_natalina_lake` | `arc_natalina_lake` / Dona Natalina | none | She needs her lampião, livro and lupa to tell the story properly. The found objects lead to an ambiguous tale, not proof of a monster. | Existing `nataliana_lake_creature` / `vintage_figure` (shelf) |
| `episode_davi_rehearsal` | `arc_davi_show` / Davi, Tita, Roberto | `episode_davi_poster` | Missing costumes and a noisy rehearsal threaten Davi's perfect plan. Tita proposes fabric at hand; Roberto listens to Davi's cue. The show is theirs together. | None; dialogue only |
| `episode_davi_premiere` | `arc_davi_show` / Davi, Tita, Roberto | `episode_davi_rehearsal` | A small successful premiere; Davi thanks the newcomer for the poster and celebrates everyone playing their part. The poster can recall this moment regardless of whether it is placed. | None; dialogue only |
| `episode_natalina_portrait` | `arc_natalina_portrait` / Dona Natalina | `episode_natalina_lake` | A photograph, envelope and empty frame are mixed among her belongings. The recovered photo reminds her of neighbors who welcomed her; she offers the newcomer a copy. | Candidate `natalina_portrait_search` / `porch_photo` (wall); existing SearchConfig template with three distinct targets |
| `episode_davi_broadcast` | `arc_davi_broadcast` / Davi, Dona Bia, Dona Natalina | `episode_davi_poster`, `episode_natalina_lake` | A pretend broadcast needs a headline. Bia embellishes the lake story, Natalina corrects her own details, and Davi turns it into a story about the neighbors. A playful cross-arc resolution, no requirement to finish the premiere or photograph. | None; dialogue only |

Two arcs per active resident demonstrate multiple independent continuations. The proposed show sequence compresses costumes and rehearsal into one episode. Split them only if the approved playtest suggests value. The cross-character broadcast uses both roots as prerequisites but never blocks either resident's main resolution. Replaying a root does not reveal duplicate keepsakes or reset subsequent episodes. The story graph is data, not an authored global timeline.

If approved assets, readability or content throughput are weak, prioritize the two roots, Davi's short dialogue resolution and one cross-character dialogue; defer the extra photograph encounter rather than rush art. That reduced pilot is not full CH-12 acceptance unless the owner approves revised scope; the full expansion proves reuse of a minigame template and multiple stories per resident.

## Episode writing and keepsake rules

A typical episode has an invitation (what this person wants today), a short conversation with a small tension, an optional activity, and local resolution. Dialogue-only episodes finish through an explicit acknowledgement. Activity-backed episodes commit their existing unique reward at gameplay completion, then show the reward memory and a short resolution; narrative text cannot grant items or hold the reward hostage. The player can leave at safe points. Completed episodes are replayable without duplicate rewards or any new progression write; avoid reward-grant phrasing on replay. See [architecture](ARCHITECTURE.md#proposed-narrative-content-and-progression-ch-1012).

A keepsake is justified only when it tells a story that remains meaningful at Home. The poster recalls helping Davi find his courage; the vintage figurine recalls Natalina's uncertain tale; the proposed photograph recalls hospitality. A conversation can feel rewarding without making another item necessary. No currency, loot table, quest inventory, friendship levels or reward for visiting every resident. Each new activity must still have its own distinct reward under the existing activity contract; rewardless episodes use dialogue only in this POC.

### Sample source copy (pt-BR; review in CH-12)

These lines show intended beats and voices, not final localization or required new assets. Use short lines, one idea per advance, speaker names, and no assumptions that items are visibly placed. Existing introductory and memory copy may be enriched in CH-12 without changing translation IDs.

**O cartaz do espetáculo — introduction and resolution**
- Davi: “Finalmente! Você pode me ajudar com o cartaz? Sem cartaz ninguém vai saber que tem espetáculo.”
- Davi: “Agora sim! Vou guardar outro pra anunciar a peça. Esse aqui é seu!”
- Memory: “O cartaz da peça que ajudei o Davi a preparar.”

**A criatura do lago — introduction and resolution**
- Dona Natalina: “Eu estava perto do lago quando vi uma sombra enorme. Cadê meu lampião? E o livro? Preciso da lupa também.”
- Dona Natalina: “Era bicho, sim. Ou a sombra de uma árvore… Isso já é outra história. Leve esta estatueta pra lembrar do meu causo.”
- Memory: “Uma lembrança do causo que Dona Natalina contou sobre o lago.”

**O ensaio / A estreia**
- Davi: “Sumiram os figurinos! E o ensaio nem começou!”
- Tita: “Fantasia não precisa ser chique. Precisa deixar você brincar.”
- Roberto: “E se eu cantar? Só um refrão.”
- Davi: “Tá, mas dessa vez eu começo!”
- Davi (at the premiere): “A peça saiu diferente do que eu imaginei. Ficou até melhor. Valeu por me ajudar!”

**Retrato da varanda / A emissora do quintal**
- Dona Natalina: “Essa varanda era o lugar de conversar com quem passava. Me ajuda a encontrar a foto?”
- Dona Natalina: “Olha só! Foi nessa varanda que me deram as boas-vindas. Pode levar uma cópia.”
- Memory (candidate photo): “Uma varanda onde sempre cabia mais alguém.”
- Davi: “Notícia urgente: um mistério no lago!”
- Dona Bia: “Na novela, isso rendia uns três capítulos.”
- Dona Natalina: “Calma, menino. Eu disse que vi uma sombra.”
- Davi: “Então a notícia de hoje é que ninguém conta a mesma história igual!”

## Authoring and review

For every episode, record stable IDs, arc and participants, prerequisite IDs, one-sentence emotional change, ordered intro/closing or standalone dialogue, optional existing activity/reward references, memory copy, static backdrop/portrait needs, replay behavior and localized text keys. The writer drafts in pt-BR; the reviewer tests narrative consistency, distinct voices, mobile legibility, cultural sensitivity and asset provenance. The developer configures typed Resources (not a universal quest DSL), validates references and tries fresh/reloaded/replayed paths. Measure actual active authoring, configuration, asset, review and rework time separately. See [validation](PRODUCT_VALIDATION.md#narrative-poc-validation-ch-0912).

## Deferred expansion and media references

Additional rooms, many stories per resident, larger cross-character webs, optional cosmetics and new templates follow measured interest and throughput. No branching consequences, dialogue choices, social simulation, XP, schedules, voice acting, open world or automatic progression. A local arc can conclude without a single overarching finale. The [MythTag roster reference](https://github.com/Creative-Capivara-Games/MythTag/blob/develop/Docs/Product/GDD/CharactersItemsAndSystems.md) is prior research only; no shared universe, copied sprites, commercial songs or unapproved depiction. Respect cultural origins and fictionalization; MythClash roster not independently verified.

## Name decision and implementation handoff

Owner-approved display name: **Dona Natalina** (formerly Dona Nataliana). Update narrative/design prose now. Retain `dona_nataliana`, `nataliana_lake_creature`, `vintage_figure`, existing translation keys, resource/texture filenames and all saved IDs. Do not rename existing assets, paths or fixtures. The new proposed story IDs are independent of the legacy activity identity. CH-09 changes no runtime text; in CH-10, update the four displayed pt-BR msgstrs in `content/ui/shell.pt_BR.po` and adjust protected visible-text expectations in a separately reviewed PR before integration:

| Existing key | Required display replacement |
|---|---|
| `SHELL_NATALIANA` | Dona Natalina |
| `MEMORY_LAKE_CREATURE` | Uma lembrança da história que Dona Natalina contou sobre o lago. |
| `ACTIVITY_NATALIANA_INTRO` | Dona Natalina quer ajuda para encontrar objetos da sua história sobre o lago. |
| `SEARCH_INSTRUCTIONS` | Encontre os três objetos na cena para ouvir a história da Dona Natalina. |

`SHELL_NATALIANA_ACTIVITY` remains “A criatura do lago”. `tests/web/web-export.spec.mjs` expects the old displayed name in `encounterLabels`; `tests/web/README.md` also uses the old display name. Stage these protected updates separately at the runtime rename gate: verify the exact old label on the isolated baseline and the exact new label on the matched runtime (use the reviewed candidate identity/fixture contract, not an OCR assertion accepting either indiscriminately). Keep the existing IDs in test fixtures. Archived A.9 experiments (README, renderer and generated references) retain the historical name for reproduction/provenance; they are not runtime localization. CH-12 can review richer copy as content; the rename alone is not a save migration.
