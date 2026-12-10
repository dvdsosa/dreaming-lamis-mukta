# dreaming-lamis-mukta

A Claude Code skill that consolidates ("dreams") Claude Code's auto-memory from your past conversations. Every change is proposed first and applied only after you approve it.

It is inspired by the memory and dreaming talk that Lamis Mukta (Anthropic) gave at AI Native DevCon. Anthropic's Managed Agents API offers dreaming in the cloud: `POST /v1/dreams` takes a memory store and 1–100 sessions. This skill does the same locally for Claude Code, and it is **incremental**: each night it reads only the sessions that are new or have grown, and only the part of each one that has not been consolidated yet.

## What it does

- **Review a proposal:** reads the nightly proposal and applies only the changes you approve, after backing up `memory/`.
- **Manual dreaming:** Sonnet subagents read the new session text and audit the memory against the project files, then produce a proposal with evidence.
- **Nightly dreaming (macOS):** a `launchd` job runs at 03:00, or on wake or login if that time was missed.
  - It runs `claude -p` **read-only** (no Write, Edit or Bash) on each project that has new sessions.
  - It saves the proposal to `~/.claude/dreaming/propuestas/` and never touches your memories.

## Install

```sh
git clone https://github.com/<you>/dreaming-lamis-mukta ~/.claude/skills/dreaming-lamis-mukta
zsh ~/.claude/skills/dreaming-lamis-mukta/scripts/install.sh            # nightly at 03:00
~/.claude/dreaming/dreaming-nightly.sh --dry-run                         # see what it would process
```

Requirements: macOS, Claude Code (`claude` on the PATH), Python 3.

The skill and the proposals are written in Spanish.

---

**ES —** Skill de Claude Code que consolida («dreaming») las memorias automáticas a partir de las conversaciones, con propuestas que se aplican solo tras tu aprobación. Se inspira en la charla de Lamis Mukta (Anthropic) en AI Native DevCon. Las instrucciones completas están en [SKILL.md](SKILL.md).
