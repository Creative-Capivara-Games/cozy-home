---
name: cozy-story
description: Write or review Vila do Ipê dialogue, resident identities, home visits, keepsake memories and story unlocks in Brazilian Portuguese.
---

# Resident stories

Read docs/V02_DIRECTION.md and the relevant cast entries in content/narrative/npcs. Check content/first_slice.tres for the homes that can launch this episode. Read the actual line order in the episode or activity resources before editing content/ui/shell.pt_BR.po.

1. Identify what each speaker wants, a specific physical detail and what the player already knows on every permitted path. Keep a mystery open when accounts disagree. Separate future ideas from established facts.
2. Open with a problem the player can act on. Give each reply a reason to follow the previous one. Let a prop, family habit or interruption reveal character. For instance, Bia can rehearse her own interview out loud, correct herself and recognize her nonna's music in a whistle. Let the listener react. Vary the joke across visits.
3. Read the lines aloud without speaker names. Make voices distinguishable through word choice, rhythm and point of view. Keep the humor affectionate. Avoid forced accents, diagnoses, exposition and generic praise. Tie a keepsake to a detail from the activity and let its inventory memory recall the moment.
4. Keep stable episode, speaker, item and translation IDs. Place pt_BR lines in the translation catalog. Use one shared episode for multiple entrances and one completion path. Check the portrait, prerequisite chains, replay and reward idempotency. Do not require a clue from an optional episode.
5. Run ./tools/build.sh test and the corresponding Web narrative and mechanics checks. Verify the rendered dialogue on a short phone, including text reveal, skip, action labels and a replay. Report missing context, unresolved character decisions and evidence of both root orders.
