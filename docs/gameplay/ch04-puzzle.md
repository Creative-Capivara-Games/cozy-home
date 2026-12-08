# CH-04 — Poster puzzle

Davi's activity registers the poster template through its own ActivityDefinition. PuzzleConfig supplies the source texture and grid dimensions (six to nine rectangular pieces, at least two rows and columns). The tray uses a deterministic offset. The same image provides matching cells and a faded guide. The template reports completion or cancellation through Minigame. ActivityFlow and GameSession persist and reveal the unique framed poster.

Mouse and touch use the same press, move and release rules. Drop near the corresponding cell to snap. An optional two-tap route selects a piece and tries the destination. A wrong drop returns the piece to its tray. Resizing or losing focus cancels the current gesture, keeping already snapped pieces. There is no timer or rotation. Restarting the encounter presents a fresh puzzle.

The 144 × 96 davi_poster.png is an original procedural placeholder drawn for this PR with Pillow 13.0.0 using fixed pixel coordinates and colors, without a model, prompt, random seed or third-party art. Final replacement and visual approval belong to CH-06.

The pinned Web template translates DOM touchcancel to a release. The view clears the active gesture in capture phase before Godot handles the event. Native events still use Godot cancellation and resize notifications.
