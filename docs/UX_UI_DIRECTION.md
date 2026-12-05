# UX/UI and game feel — Phase A.7

Status: V2 retro interface direction proposed after two static Python mockup iterations; not a functional Godot UI or final asset approval. The original mockup renderer is versioned and six static screens are reproducible; use the proposed V2 style, not an assumption that the archived renderer reproduces every V2 detail. No extra gameplay scope.

## Screens and interaction
Two primary destinations: Home and Neighborhood. Inventory integrated with Home; static activity menu with two encounters; short dialogue, puzzle, hidden objects and reward screens. No separate quest, character, collection or progression system required. Start/continue and settings remain minimal. Keep navigation shallow, readable and touch-first; no hover-only actions. Candidate portrait logical viewport 360x640, room region 180x180 native pixels displayed at 2x; validate responsive layout on actual phones before freezing. Desktop adapts without changing interaction rules.

## Visual direction
Cozy Retro Hybrid (V2): warm cream panels, dark colored pixel-style borders, restrained gold accents and beveled buttons. Conventional legible body type, retro titles if readable. Candidate colors: #3C2530, #F9E1BA, #FFF1D2, #527638, #C35C31. Reuse Godot Theme, StyleBoxTexture/nine-patch, StyleBoxFlat and Containers; avoid bespoke AI images per control. Pixel sprites use nearest filtering. Pagination is an optional presentation detail, not a new inventory requirement.

## Feedback and accessibility
Use short tweens (candidate 100–250 ms), selection highlight, drag pickup/scale, smooth placement and gentle invalid return; no punitive feedback. Reuse seven proposed sound cues in AUDIO_DIRECTION.md. Target at least 44x44 logical touch targets where practical and test actual CSS/physical size on phones. Avoid color-only state communication, maintain contrast, separate music/SFX controls, allow player-paced dialogue, handle cancellation and resize. No time pressure. Preserve earned rewards on interruption. Check first-time usability, actual legibility, touch accuracy and audio in the browser/Godot integration. No claim that static previews prove usability.
