# Codex Entry Point

Read **AGENTS.md** first. Treat AGENTS.md and the skill `SKILL.md` files as the authority for this repository's workflow.

## Codex Adapter Rule

This library is Claude-centric in its examples and runtime details. Do not replace that workflow with Codex conventions. Emulate the Claude skill flow as closely as Codex allows:

- Load `baseline` when AGENTS.md says to load it, then load the requested or clearly applicable skill.
- Skills live in this library (`~/.claude/skills/`, or the project's `iahp/` submodule) — that is the only skill source of truth. Do not create a parallel Codex skill tree or a per-project skill copy.
- IAHP examples use `/skill-name` as the model-agnostic invocation form. Codex only natively recognizes skills installed in its own skill/plugin system (`codex plugin`), so these may not autocomplete or resolve as native skill mentions. Treat `/coder`, `use coder`, or `run coder` alike as an IAHP skill request when the matching skill directory exists; do not require IAHP to be reorganized into a Codex-native skill location, and do not install an IAHP skill as a Codex plugin.
- Per-project skill state lives in `.agents.json`, keyed by skill name (AGENTS.md § Per-Project Configuration). Codex has its own memory store (under `$CODEX_HOME`, default `~/.codex/`) — do not route IAHP skill state through it; that is a user-level path, and AGENTS.md § Per-Project Configuration already forbids one for anything that names a project.
- Codex has its own session model, not Claude's Task tool: `codex --worktree` isolates a session in a managed git worktree, `codex resume`/`codex fork` continue or branch a prior session, `codex queue` messages a session that is still running, `codex agents` lists sessions on the shared local daemon. Treat these as the accelerated path the way AGENTS.md treats Claude subagents — not a drop-in, and not verified to round-trip a result the way a Claude subagent returns one. **Confirm against the installed `codex --help` before relying on a flag** — CLI flags here have already changed once (`--full-auto` was removed; its replacement is `--ask-for-approval never --sandbox workspace-write`). For anything that must arrive reliably regardless of session-model details, still prefer a file either side reads over a queued message, and `/claim` (the atomic store under the git common dir) for task dedup across concurrent sessions — see `baseline/references/delegation.md § When the Runtime Has None of This` for the full fallback table.
- `model_tier` (AGENTS.md § Model Tiers) is abstract; map it through AGENTS.md's Platform Model Mapping table's **OpenAI** column. Codex does not auto-route by tier — if a task calls for a different tier than the session is currently running, that is the user or session reconfiguring which model Codex uses, not something a skill switches on its own.
- Follow the repository's skill-selection and context-loading rules. Do not preload every skill, and do not invent a separate Codex skill routing system.
- After Codex trims, summarizes, or resumes prior context, treat it as cold-start per AGENTS.md § Post-Compaction/Resume: confirm the previously-active skill before anything else, or ask which skill to use if none is evident, and load `baseline` before responding.
- Wrap a session with `/park` before ending it, whatever the exit mechanism.
- Keep ongoing skill and runtime adaptation in this file. The only Codex-specific content that belongs in AGENTS.md is the one-time bootstrap trigger that tells a fresh Codex session to create this file when it is missing. Project context belongs in README.md, docs/PROJECT.md, or `docs/<SKILL_NAME>.md`.

## Missing Adapter Repair

If Codex starts in a project that uses this skill library but is missing `CODEX.md`, add the adapter before doing project work. Copy it exactly from this skill library's `CODEX.md` (`iahp/CODEX.md` for a submodule install, or `~/.claude/skills/CODEX.md` for a global install). Do not create a different Codex workflow.

Be terse until a skill is loaded. Ask which skill to use when AGENTS.md requires that and the current task does not clearly imply one.
