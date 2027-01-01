---
name: cozy-blender-production
description: Edit the original offline Vila do Ipê 0.3 Blender diorama or author matching furniture.
---

Read AGENTS.md, art/diorama/README.md and art/diorama/manifest.json. Keep Godot's frontal artwork separate. Start with the furnished master in Blender 4.3.2. Use one metre per unit, shared material assets and the existing camera and light. Duplicate the master into build/ for experiments.

Create a named collection and a root Empty per object. Keep local mesh transforms under that root. Parent supported objects to the cabinet or shelf preserving world transforms. Separate the silhouette from its contact patch. Record the intended dimensions before modeling. Check nearby furniture and the hidden scale figures. Keep the master self-contained. Save compressed, hide the scale collection and review the actual saved file.

Use cozy-diorama-review after a change. A new composition needs a fresh review even if the previous version was approved.
