# Cozy Home — mobile-first decoration POC

Status: planning; no playable build yet. Working name only.

## Overview
A cozy 2D decorating and collecting game inspired by EarthBound's visual language (original assets only) and the approachable decoration loops of Unpacking, Roombox Design and My Sticker Room. The home is the main screen; short everyday encounters earn meaningful objects. Loop: decorate → select activity → play → collect → decorate.

## One-week scope
- One frontal room, four starter furnishings (sofa, shelf, plant, lamp), two earned keepsakes (framed puzzle, vintage ornament).
- Two NPC encounters: assemble a puzzle with a child (drag/snap); find lost objects with a shopkeeper (tap/search).
- Static activity menu/map, inventory, placement in valid regions, local save, responsive touch/mouse UI, web export.
- One original ambient loop and 5–8 SFX; visually coherent pixel art.
- No walking avatar, physics simulation, rotation, currencies, backend, ads or multiplayer.

## Requirements / running
Use Godot 4.x stable with Compatibility renderer and matching web export templates. Pin the exact tested version in this README when bootstrapping. Python 3 for offline asset tooling. Once implemented, import the root project.godot, run the main scene, export Web and serve via local HTTP; test on a real phone and desktop. This initial planning baseline does not contain a Godot project or executable yet.

## Success criteria
Complete both activities, earn unique rewards, place/rearrange all six objects and restore the layout after refresh. Touch-only operation; no blocking defects. Art passes human review at game resolution. A third activity using an existing template can be configured without modifying core code; record time and changes. Evaluate whether decorating is rewarding and the activities improve motivation, not merely whether the code runs.

## Documents
- [Game design](docs/GAME_DESIGN.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Art/audio bible](docs/ART_AUDIO_BIBLE.md)
- [Week-one backlog](docs/BACKLOG.md)
- [Codex instructions](AGENTS.md)

Target: 50 team-hours as a provisional budget (not confirmed availability); one week for POC, a month for a possible publishable build only if validated. Web-first distribution, mobile-first design; native Android/iOS later. No guarantee of store/portal approval or revenue.
