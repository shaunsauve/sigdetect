# Project Status

## Agent-Driven Development

This project uses the AIHP (Iterative Agent-Human Pipeline) multi-agent skill framework. Specialized skills (architect, coder, tester, reviewer, etc.) are discoverable via the skill library — see `AGENTS.md` for the entry point.

**Context Depth Protocol** — defined in `baseline/SKILL.md` in the skill library. Top-level docs (README.md, this file, ARCHITECTURE.md, VISION.md) are the index layer: they carry working summaries when referencing secondary files, never bare links. Agents load CD1 on startup, CD2 when a task touches that domain, CD3 on request.

**Key files for agents:**
- `AGENTS.md` — skill library entry point
- `docs/VISION.md` — product direction (managed by `/visionary`)
- `docs/ARCHITECTURE.md` — system design (managed by `/architect`)
- `docs/REQUIREMENTS.md` — F#/N# requirements
- `docs/PROJECT.md` — milestones, scope, current focus (this file)
- `docs/TODO.md` — current tasks (managed by `/coder`)
- `.agents.json` — per-project skill config

## Milestones
| # | Milestone | Scope | Status |
|---|-----------|-------|--------|
| M1 | Scaffold + Scan | Flutter project, BLE/WiFi scanning, modes (Basic/Proximity), UI | **Done** |
| M2 | Audio Feedback | Discovery/loss tones, proximity pulsing, RSSI smoothing | **Done** |
| M3 | Polish | Signal indicator, hardware states, error handling, UI refinement | **Done** |

## MVP Scope
M1 + M2 = functional app that scans, matches, and beeps. M3 is quality-of-life.

## Current Focus
**Status:** Core MVP (M1–M3) implemented, plus post-M3 additions (search history, announcement content, share flow, UI diagnostics). Current phase is consistency/stabilization with release workflow hardening.

**Next:**
- Validate on physical Android device (BLE/WiFi behavior, audio/haptics, permission flows)
- Verify announcement endpoint/config and production behavior
- Optional: clear remaining non-blocking analyzer info in `bin/generate_tones.dart`

## Setup
- Flutter 3.38.8 / Dart 3.10.7
- Android Studio with Android SDK
- `flutter pub get && flutter run`

## Seats

A seat is a git worktree: a temporal branch with a directory. Fork from the landing branch in `.agents.json`, work, sync both ways with `/sync`, then throw the directory away. The launcher creates seats; nothing in the skill library does.
