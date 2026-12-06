# CH-05 — Hidden objects

Dona Nataliana's activity registers a static search scene through its ActivityDefinition. SearchConfig supplies the image and the ordered required IDs. Each SearchTarget supplies a stable ID, a localized name key and a normalized rectangle. The template checks that each required ID has exactly one valid region. The lake-story scene uses a lampião, a livro and a lupa. ActivityFlow uses the existing completion, cancel, reward and replay contract.

A tap or mouse click must begin and end inside the scene with limited movement. Exact hits take priority. Nearby taps count for the nearest still-unfound target within a 10 logical pixel margin. Each target counts once. Incorrect taps carry no penalty. Resize and focus loss cancel a pending tap; previously found targets stay marked. Leaving and replaying starts a fresh search.

The 240 × 160 nataliana_room.png is an original static placeholder drawn for this PR with Pillow 13.0.0 using fixed pixel coordinates and colors, without a model, prompt, random seed or third-party art. Final replacement and artistic approval belong to CH-06. New artwork must update the normalized regions to match target locations.

The pinned Web template translates DOM touchcancel to a release. The view clears the active gesture in capture phase before Godot handles the event. Native events still use Godot cancellation and resize notifications.

Exact target rectangles must have no positive-area intersection. Adjacent rectangles may share an edge. The template rejects ambiguous configurations before play, while the existing forgiveness margin still uses the nearest eligible target when only padded regions overlap.
