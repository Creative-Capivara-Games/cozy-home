# CH-01A — Fullscreen and responsive viewport

Refs [#34](https://github.com/Creative-Capivara-Games/cozy-home/issues/34). The approved baseline is `512f64554297faa9905ae6b4fee60d28662bced9` ([Web CI #94](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48186264190), [stable Firebase Hosting #125](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/48188138530)).

## Interaction

Settings shows **Tela cheia** or **Sair da tela cheia** from the actual display state. Web requests run directly from the Godot button activation through JavaScriptBridge, before any asynchronous operation. The bridge requests fullscreen on the document root so that the same page, safe-area styling and running engine stay in place. It tracks the standard or WebKit fullscreen element and change events. Unsupported or policy-disabled browsers show an unavailable state. Rejection gives localized feedback and keeps Settings usable. On a native display, Settings uses Godot's window mode.

## Viewport and state

The Web export uses the default Godot loader, the existing single-threaded template, and canvas resize policy 0. A small head include updates the viewport meta tag with `viewport-fit=cover` and exposes CSS safe-area insets. The browser bridge intersects the visual viewport with the layout viewport's safe rectangle and uses the resulting CSS coordinates for the canvas. The backing store uses device pixels. Window/visual viewport changes, orientation changes and fullscreen events refresh it. Browsers without VisualViewport use the window rectangle. The pinned template observes the backing size and updates Godot normally, retaining the 360 × 360 `canvas_items` / `expand` setting and the existing Home room transform and normalized placement coordinates.

The bridge signals a transition before updating the canvas. Home discards the transient gesture. ActivityFlow cancels only the active minigame gesture and keeps solved pieces and discovered objects. Native viewport resize handling still applies. Settings is scrollable if its card exceeds the effective height, and an open reset confirmation fits and recenters when the viewport changes. The action that opened Settings retains its focus when the panel closes. Fullscreen and viewport updates leave the active scene and saved session in place.

Element fullscreen depends on the browser, platform, user activation and embedding permissions. Some iOS browsers or embedded contexts may expose no supported method or deny requests. A smaller visual viewport and safe areas are handled in normal windowed play as well. The Android and iOS hardware checks remain part of owner review.

## Validation

The protected tests land first and are gated on the viewport runtime. The runtime is stacked on the test branch with the existing export artifact inventory and verification. After authorized test integration, retarget the runtime draft to main and run Web CI independently before owner-approved preview publication. See the PRs for local and remote results.
