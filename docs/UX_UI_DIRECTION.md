# UX/UI and game feel — Phase A.7

> For the current illustrated portrait slice, see [Vila do Ipê v0.2](V02_DIRECTION.md). Earlier proposals below remain for historical context.

Status: V2 retro interface direction proposed after two static Python mockup iterations; not a functional Godot UI or final asset approval. The original mockup renderer is versioned and six static screens are reproducible; use the proposed V2 style, not an assumption that the archived renderer reproduces every V2 detail. No extra gameplay scope.

## Screens and interaction
Two primary destinations: Home and Neighborhood. Inventory integrated with Home; static activity menu with two encounters; short dialogue, puzzle, hidden objects and reward screens. No separate quest, character, collection or progression system required. Start/continue and settings remain minimal. Keep navigation shallow, readable and touch-first; no hover-only actions. Candidate portrait logical viewport 360x640, room region 180x180 native pixels displayed at 2x; validate responsive layout on actual phones before freezing. Desktop adapts without changing interaction rules.

## Visual direction
Cozy Retro Hybrid (V2): warm cream panels, dark colored pixel-style borders, restrained gold accents and beveled buttons. Conventional legible body type, retro titles if readable. Candidate colors: #3C2530, #F9E1BA, #FFF1D2, #527638, #C35C31. Reuse Godot Theme, StyleBoxTexture/nine-patch, StyleBoxFlat and Containers; avoid bespoke AI images per control. Pixel sprites use nearest filtering. Pagination is an optional presentation detail, not a new inventory requirement.

## Feedback and accessibility
Use short tweens (candidate 100–250 ms), selection highlight, drag pickup/scale, smooth placement and gentle invalid return; no punitive feedback. Reuse seven proposed sound cues in AUDIO_DIRECTION.md. Target at least 44x44 logical touch targets where practical and test actual CSS/physical size on phones. Avoid color-only state communication, maintain contrast, separate music/SFX controls, allow player-paced dialogue, handle cancellation and resize. No time pressure. Preserve earned rewards on interruption. Check first-time usability, actual legibility, touch accuracy and audio in the browser/Godot integration. No claim that static previews prove usability.

## CH-13C Home presentation

The first playable presentation uses a bottom inventory tray in portrait and a physically separate, vertically scrolling left tray in landscape. When the complete-fit stage leaves insufficient horizontal space, the tray defaults to closed. The Inventory control remains reachable and an explicit open shows the tray in front of the stage. The player's toggle survives layout and overview changes during the current session.

The landscape header is right-aligned and placement feedback stays above the floor at complete fit. Zoom controls stay in screen space and step the existing edit camera around the viewport center. Overview hides the editing controls and restores the previous edit camera upon exit. Selected objects have corner markers and a contextual return button. The inventory retains separate item-name and drag targets. Button labels and placeholder decoration art are provisional presentation assets for device review.

Review portrait and landscape with a furnished room, an open and collapsed tray, and a selected object. Confirm that taps and drags near both overlays work as intended, the texture is legible at the smallest supported sizes, and gameplay and save state survive rotation and overview transitions.

## POC interface polish

The owner selected Azulejo for the presentation batch. The shared theme uses petrol blue `#23656E` for primary actions, peach `#FFD3AB` for secondary emphasis, cream `#FFFAEE` for reading surfaces and pale blue `#DDEBF5` for the Home backdrop. The static `scenes/home/azulejo.svg` is an original geometric pixel-tile motif based on the approved visual study. The tile covers the surrounding canvas, with the room and a solid inventory surface in front. The style does not change camera fit or placement geometry. Local Lucide 24 × 24 icons and upstream notices live in `assets/ui/icons`.
