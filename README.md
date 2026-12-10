# dreaming-lamis-mukta

A Claude Code skill that consolidates ("dreams") Claude Code's auto-memory from your past conversations. You choose how much is applied on its own:

- `revisar` (review): every change is only a proposal;
- `intermedio` (intermediate): only new memories based on what you said or decided are applied;
- `automatico` (automatic): everything is applied.

There is always a backup first, verified with a SHA-256 manifest, and one command to undo. Passwords, API keys and tokens in your conversations are masked before Claude reads them. Once a week, a cross-project review looks for preferences repeated across projects, contradictions and duplicates. That review only proposes; nothing is applied.

It is inspired by the memory and dreaming talk that Lamis Mukta (Anthropic) gave at AI Native DevCon. Anthropic's Managed Agents API offers dreaming in the cloud: `POST /v1/dreams` takes a memory store and 1–100 sessions. This skill does the same locally for Claude Code, and it is **incremental**: each night it reads only the sessions that are new or have grown, and only the part of each one that has not been consolidated yet.

## What it does

- **"Revisa el dreaming" / "revisa el sueño"** ("review the dreaming"): one phrase to review everything that is pending. That covers the current project's proposal and the weekly review. Claude asks you point by point and applies only what you approve, after a backup.
- **Manual dreaming:** Sonnet subagents read the new session text and audit the memory against the project files, then produce a proposal with evidence.
- **Nightly dreaming (macOS):** a `launchd` job runs at 03:00, or on wake or login if that time was missed.
  - It runs `claude -p` **read-only** (no Write, Edit or Bash) on each project that has new sessions.
  - It saves the proposal to `~/.claude/dreaming/propuestas/`. Then it applies only what your chosen mode allows, after a backup. Undo with `dreaming-undo.sh`.

## Install

```sh
git clone https://github.com/<you>/dreaming-lamis-mukta ~/.claude/skills/dreaming-lamis-mukta
zsh ~/.claude/skills/dreaming-lamis-mukta/scripts/install.sh --mode intermedio   # nightly at 03:00
~/.claude/dreaming/dreaming-nightly.sh --dry-run                         # see what it would process
```

Requirements: macOS, Claude Code (`claude` on the PATH), Python 3.

The skill and the proposals are written in Spanish.

## References

- **Source talk:** Lamis Mukta (Anthropic), *Learning while you sleep: Beyond memory to dreaming*, AI Native DevCon, June 2026. [YouTube](https://www.youtube.com/watch?v=tTcxVv8HHNw). See [18:11 · The dreaming paradigm](https://www.youtube.com/watch?v=tTcxVv8HHNw&t=1091s) and [21:54 · Designing dreaming workflows](https://www.youtube.com/watch?v=tTcxVv8HHNw&t=1314s).
- **Official docs, Claude Managed Agents dreams (research preview):** [platform.claude.com/docs/en/managed-agents/dreams](https://platform.claude.com/docs/en/managed-agents/dreams) ([Spanish](https://platform.claude.com/docs/es/managed-agents/dreams)).
  - A dream takes a memory store plus 1–100 sessions and creates a **new** memory store; the input store is never modified.
  - It runs asynchronously and needs the `managed-agents-2026-04-01` and `dreaming-2026-04-21` beta headers.
- **Announcements:** [changelog](https://claude.com/changelog/managed-agents-dreaming-preview) · [blog post](https://claude.com/blog/new-in-claude-managed-agents).

The dreams API is for agents built on Claude Managed Agents, not for Claude Code. This skill brings the same idea to Claude Code's local memories.

---


**ES —** Skill de Claude Code que consolida («dreaming») las memorias automáticas a partir de las conversaciones. Tú eliges el modo: revisar, intermedio o automático, siempre con copia de seguridad verificada y opción de deshacer. Oculta los secretos y hace un repaso semanal entre proyectos que solo propone. Se inspira en la charla de Lamis Mukta (Anthropic) en AI Native DevCon ([vídeo](https://www.youtube.com/watch?v=tTcxVv8HHNw)) y en la [documentación oficial de dreams](https://platform.claude.com/docs/es/managed-agents/dreams). Las instrucciones completas están en [SKILL.md](SKILL.md).
