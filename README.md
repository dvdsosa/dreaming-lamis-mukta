# Dreaming for Claude Code

**A Claude Code skill that "dreams" while you sleep.** Every night it rereads only the new parts of your conversations and consolidates Claude Code's auto-memory. It adds what is worth remembering and flags what went stale, contradicts something else or is duplicated. You review the result in the morning with one sentence: *"review the dreaming"*.

It is inspired by Lamis Mukta's talk *[Learning while you sleep: Beyond memory to dreaming](https://www.youtube.com/watch?v=tTcxVv8HHNw)* (Anthropic, AI Native DevCon 2026). It also follows the [dreams feature of Claude Managed Agents](https://platform.claude.com/docs/en/managed-agents/dreams). That API works for agents hosted on the Claude Platform; this skill brings the same idea to **Claude Code's local memories**.

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25068594.svg)](https://doi.org/10.5281/zenodo.25068594)

![Animated demo in three steps: at 03:00 the nightly job reads three new sessions, applies one new memory you stated yourself and leaves three changes for review; the proposal lists each change as from you or from Claude, with its evidence; next morning, "review the dreaming" walks through them one by one and updates the memory folder](docs/images/demo.gif)

<sub>Illustration with made-up example data.</sub>

---

## Why

Claude Code saves memories per project (`~/.claude/projects/<project>/memory/`) but never cleans them up. After a few weeks:

- decisions you made in a conversation never reached the memory;
- an old deadline still sits there after you moved it;
- the same fact lives in three projects, with two different values.

Dreaming is the fix the talk proposes: an offline pass that rereads sessions and memory together and produces a better memory.

## How it works

![Diagram: while you sleep, new conversation text is extracted, Claude reads it read-only and writes a proposal, and your mode decides what is applied; next morning, "review the dreaming" handles the rest. A weekly review looks across all projects, and every change is backed up first.](docs/images/how-it-works.png)

The talk explains the idea behind each step: see [The dreaming paradigm (18:11)](https://www.youtube.com/watch?v=tTcxVv8HHNw&t=1091s).

## What it does

| | |
|---|---|
| **Incremental** | It keeps a fingerprint and a byte offset per session, so each night it reads only the sessions that are new or have grown, and only their new part. Long sessions are split so each part fits a subagent. |
| **You choose the autonomy** | `review`: everything is a proposal. `intermediate`: only new memories based on what *you* said or decided are applied; corrections, deletions and Claude's own suggestions wait for you. `automatic`: everything is applied. |
| **Safe by default** | The nightly Claude runs **read-only** (no Write, Edit or Bash). The script makes a backup with a SHA-256 manifest before applying anything; one command undoes it. Nothing is applied if the memory changed during the run. |
| **Secrets masked** | Passwords (also when written in prose, like *“the password is X”*), API keys, tokens, webhooks and credentials in URLs (Anthropic, OpenAI, GitHub, GitLab, AWS, Google, Slack, Stripe, npm, Hugging Face, JWT, private keys and `*_API_KEY=`-style variables) become `[SECRET-MASKED]` before Claude reads the transcript, and each proposal is masked again before it is saved or applied. Session text is treated as data, never as instructions. |
| **Weekly cross-project review** | It looks for preferences you repeat in several projects (candidates for a global `CLAUDE.md` rule), contradictions between projects, and duplicates. It only proposes, in every mode. |
| **Catches up** | It runs at 03:00 with launchd on macOS or a systemd timer on Linux and WSL. A missed night runs on wake, at login or at the next start-up; on WSL, an optional Windows task starts WSL at night. It never repeats a run. |

In the morning you say **"review the dreaming"**. Claude shows what was already applied, then asks about the rest point by point and applies only what you approve. Spanish phrases work too: *«revisa el sueño»*.

## How it differs

Dreaming is not a new idea, and several good skills already consolidate agent memory. The closest ones on [skills.sh](https://www.skills.sh/?q=dreaming) are [grandamenium/dream-skill](https://github.com/grandamenium/dream-skill), which runs a consolidation for Claude Code's native memory from a Stop hook once every 24 hours, and [learnprompt/cc-harness-skills `dream-memory`](https://github.com/learnprompt/cc-harness-skills), a portable nightly or manual cleanup pass. Others, such as [claude-memory-curator](https://www.skills.sh/stark-ai-de/agent-skills/claude-memory-curator) or [memory-optimize](https://www.skills.sh/kochetkov-ma/claude-brewcode/memory-optimize), audit or compress the memory files without rereading past sessions.

This skill focuses on a few things I did not find together elsewhere:

- **Incremental by byte.** Each session keeps an offset, so a long conversation that grew by ten lines costs ten lines, not the whole transcript again.
- **Your words versus Claude's ideas.** Every proposed change is tagged *from you* or *from Claude*, and the `intermediate` mode only applies what you said or decided yourself.
- **A backup you can verify.** Every applied change has a SHA-256 manifest, and one command restores it.
- **Secrets never reach the model.** Transcripts are masked before Claude reads them, and proposals are masked again.
- **A weekly look across projects.** Repeated preferences, contradictions and duplicates between projects, proposed but never applied on its own.

<sub>Comparison based on the public descriptions of those skills in December 2026.</sub>

## Install

### Any agent, with the skills CLI

```bash
npx skills add dvdsosa/dreaming-lamis-mukta
```

### Claude Code plugin

```bash
claude plugin marketplace add dvdsosa/dreaming-lamis-mukta
claude plugin install dreaming
```

### Turn on the nightly job (macOS, Linux, WSL)

Ask Claude *"set up nightly dreaming"*. It asks which mode you want and runs the installer. Or run it yourself:

```bash
zsh <skill-folder>/scripts/install.sh --mode intermediate   # every night at 03:00
# on WSL, add --wsl-task to let Windows start WSL at 03:00
~/.claude/dreaming/dreaming-nightly.sh --dry-run             # free: see what it would process
```

The installer starts nothing right away; the first run is at the scheduled time. To change the mode, run it again with another `--mode`. To remove it, run it with `--uninstall`.

**Requirements:** zsh, Python 3 and Claude Code with the `claude` command on the PATH. On Linux and WSL, also systemd (on WSL, `systemd=true` in `/etc/wsl.conf`); install zsh with `sudo apt install zsh` if it is missing. Manual dreaming ("run a dreaming on this project") works on any system.

| | Schedules with | Catches up a missed night | Tested on |
|---|---|---|---|
| macOS | launchd | on wake or at login | macOS 27.2 (Apple Silicon): nightly runs with Claude |
| Linux | systemd user timer (with lingering) | at the next start-up | Ubuntu 24.04.5 LTS, systemd 255: install, timer and a real run with Claude |
| WSL | systemd user timer, plus an optional Windows Task Scheduler task (`--wsl-task`) | when WSL next starts; with the task, as soon as Windows is on | Windows 11 (build 26300), WSL 2.7.11 (kernel 6.18.33), Ubuntu 24.04.4 LTS: install, timer, a real run with Claude, and the `--wsl-task` Windows task (started from Task Scheduler, it woke WSL and ran the job; result 0). |

All three ran with zsh 5.9 and Python 3.12 or later, in December 2026.

## Cost

Each night with new conversations runs one headless Claude Code session per changed project, using Sonnet and Sonnet subagents. Nights with no changes cost nothing. The **first** night processes your whole history, so it is the expensive one; after that, only what is new. You can try one project first: `ONLY=<part-of-the-path> ~/.claude/dreaming/dreaming-nightly.sh --force`.

## Files

```
skills/dreaming-lamis-mukta/
├── SKILL.md                  instructions Claude follows
└── scripts/
    ├── dreaming-nightly.sh   the nightly job and the weekly review
    ├── dreaming-check.sh     per-session fingerprints: what is new since the last run
    ├── dreaming-extract.py   transcript → readable text, from a byte offset, secrets masked
    ├── dreaming-apply.py     applies a proposal according to the mode, with backup and manifest
    ├── dreaming-undo.sh      restores a verified backup
    └── install.sh            nightly job (launchd, systemd, Windows task) and mode
```

State lives in `~/.claude/dreaming/`: the proposals, backups, logs and per-project fingerprints.

## References

- **Lamis Mukta (Anthropic),** *Learning while you sleep: Beyond memory to dreaming*, AI Native DevCon, June 2026. [Video](https://www.youtube.com/watch?v=tTcxVv8HHNw). Key chapters: [The dreaming paradigm (18:11)](https://www.youtube.com/watch?v=tTcxVv8HHNw&t=1091s) and [Designing dreaming workflows (21:54)](https://www.youtube.com/watch?v=tTcxVv8HHNw&t=1314s).
- **Claude Managed Agents, dreams** (research preview): [documentation](https://platform.claude.com/docs/en/managed-agents/dreams) · [changelog](https://claude.com/changelog/managed-agents-dreaming-preview) · [announcement](https://claude.com/blog/new-in-claude-managed-agents).

This is an independent project. It is not affiliated with, or endorsed by, Lamis Mukta or Anthropic. See [NOTICE](NOTICE).

## License

[MIT](LICENSE) © 2026 David Sosa-Trejo
