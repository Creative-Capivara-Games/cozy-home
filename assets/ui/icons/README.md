# Lucide UI icons

The POC interface uses the selected 24 × 24 SVGs from [Lucide 1.94.0](https://github.com/lucide-icons/lucide/tree/1.94.0/icons). Lucide is licensed under ISC, with MIT terms for the Feather-derived work. The upstream notices are in `LICENSE`.

The vendored sources replace the SVG `currentColor` stroke with white so Godot can tint the same imported texture for each button state. Shape and dimensions are unchanged. The icons are normal local Godot resources and require no editor add-on or network access.
