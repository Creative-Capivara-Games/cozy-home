---
name: cozy-diorama-export
description: Rebuild offline diorama proofs and the reusable material library from the 0.3 Blender master.
---

Follow the commands in art/diorama/README.md from a clean checkout. Use Blender 4.3.2, CPU Cycles, transparent RGBA and the master's orthographic camera. Run each finish in a fresh process. Keep the comparison at full resolution and label quick renders. The check command writes the material library and dimensions under build/diorama. Confirm the library contains all 18 material assets.

Keep temporary renders out of res:// and stage only selected review proofs in the ignored-by-Godot art/diorama directory. The composition includes inter-object shadows. Do not slice it into playable sprites. Use the Mel layer recipe to render independent assets, support pivots, paint masks and contact shadows. Inspect the support swap and replay the offline packer before proposing gameplay changes. Revisit the approved scope and geometry contract before runtime integration.
