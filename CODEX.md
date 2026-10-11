# Codex Entry Point

Read **AGENTS.md** first. Treat AGENTS.md and the skill `SKILL.md` files as the authority for this repository's workflow.

## Codex Adapter Rule

This library is Claude-centric in its examples and runtime details. Do not replace that workflow with Codex conventions. Emulate the Claude skill flow as closely as Codex allows:

- Load `baseline` when AGENTS.md says to load it, then load the requested or clearly applicable skill.
- Skills live in this library (`~/.claude/skills/`, or the project's `iahp/` submodule) — that is the only skill source of truth. Do not create a parallel Codex skill tree or a per-project skill copy.
- IAHP examples use `/skill-name` as the model-agnostic invocation form. Codex only natively recognizes skills installed in its own skill/plugin system, so these may not autocomplete or resolve as native skill mentions. Treat `/coder`, `use coder`, or `run coder` alike as an IAHP skill request when the matching skill directory exists; do not require IAHP to be reorganized into a Codex-native skill location. If Codex also has its own custom prompts (e.g. files under `~/.codex/prompts/`), an IAHP skill of the same name outranks one — do not add a duplicate custom-prompt file for a skill that already exists here.
- Per-project skill state lives in `.agents.json`, keyed by skill name (AGENTS.md § Per-Project Configuration). Do not introduce Codex-specific memory files, project config directories, or alternate state stores.
- Codex has no native equivalent of Claude's Task tool, subagents, teammates, or hooks, and no built-in per-session worktree flag. Do not emulate any of these with a promise to behave — say the limitation and fall back:
  - Delegation/parallel work → ordinary `git worktree add` by hand, one checkout per concurrent session (Codex or otherwise), coordinating through `/claim` (the atomic store under the git common dir — the one thing every checkout shares).
  - Messaging between sessions → a file either side reads, not a live send. See `baseline/references/delegation.md § When the Runtime Has None of This` for the full fallback table (claim, files, git hooks, status files, heartbeats, checkpoints) and use it rather than improvising.
- `model_tier` (AGENTS.md § Model Tiers) is abstract; map it through AGENTS.md's Platform Model Mapping table's **OpenAI** column. Codex does not auto-route by tier — if a task calls for a different tier than the session is currently running, that is the user or session reconfiguring which model Codex uses, not something a skill switches on its own.
- Follow the repository's skill-selection and context-loading rules. Do not preload every skill, and do not invent a separate Codex skill routing system.
- After Codex trims, summarizes, or resumes prior context, treat it as cold-start per AGENTS.md § Post-Compaction/Resume: confirm the previously-active skill before anything else, or ask which skill to use if none is evident, and load `baseline` before responding.
- Wrap a session with `/park` before ending it, whatever the exit mechanism.
- Keep ongoing skill and runtime adaptation in this file. The only Codex-specific content that belongs in AGENTS.md is the one-time bootstrap trigger that tells a fresh Codex session to create this file when it is missing. Project context belongs in README.md, docs/PROJECT.md, or `docs/<SKILL_NAME>.md`.

## Missing Adapter Repair

If Codex starts in a project that uses this skill library but is missing `CODEX.md`, add the adapter before doing project work. Copy it exactly from this skill library's `CODEX.md` (`iahp/CODEX.md` for a submodule install, or `~/.claude/skills/CODEX.md` for a global install). Do not create a different Codex workflow.

Be terse until a skill is loaded. Ask which skill to use when AGENTS.md requires that and the current task does not clearly imply one.
