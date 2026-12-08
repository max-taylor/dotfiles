# Claude Code config

Global Claude Code setup, shared by every project. `setup.sh` links it into `~/.claude`.

| Path                  | Linked to                     | Purpose                                                         |
| --------------------- | ----------------------------- | --------------------------------------------------------------- |
| `claude.md`           | `~/.claude/CLAUDE.md`         | Global instructions: index of the rules and quality workflow    |
| `rules/`              | `~/.claude/rules`             | Rule files, auto-loaded in every session                        |
| `output-styles/`      | `~/.claude/output-styles`     | `terse`, the default style (rationale in `docs/terse-style.md`) |
| `settings.json` | `~/.claude/settings.json` | Output style, permissions, hooks                              |
| `skills/<name>/`      | `~/.claude/skills/<name>`     | Slash-command skills, one link each                             |
| `hooks/`              | (used in place)               | Hook scripts, referenced as `$HOME/dotfiles/.claude/hooks/...` |

## Rules

- `engineering.md`: process. Search before writing, reuse, mirror the closest sibling feature, derive state once, build only what was asked, migrate every site when introducing a pattern, `/finish` before done.
- `react.md`: controller-view-hook pattern and folder structure.
- `typescript.md`: type conventions, no `any`.
- `style.md`: naming and simplicity.
- `documentation.md`: keep READMEs in sync with code.

Rules load at session start, then get buried as the context grows. The key lines are re-sent on every prompt by the `UserPromptSubmit` hook (below).

## Quality workflow

Goal: stop tech debt building up from changes that re-implement existing code, derive the same state in several places, or add unrequested scope. There are three layers, each catching what the previous one misses.

**1. Prevent: rules.** `rules/engineering.md` holds the full process and loads in every session.

**2. Detect: `/harden`, once per repo.** It adds mechanical checks that apply to every change, whoever wrote it:

- `jscpd` (duplication) and `knip` (dead code)
- ESLint `complexity` and `max-lines` warnings
- `vitest` for pure modules
- one `check` script, run in CI

It proposes the changes first and applies them only after approval. Existing violations are baselined, so only new code is held to the limits.

**3. Review: `/finish`, before a large change is reported done.** It runs:

- the project's checks
- two fresh-context reviewer subagents on Sonnet, in parallel:
  - reuse and simplification: re-implemented code, repeated derivations, dead code, unrequested scope, drift from the closest sibling feature
  - efficiency and altitude: wasted work (renders, queries, gas) and fixes made at the wrong depth

They replace the built-in `/simplify`, which runs four agents on the session model (Opus) and costs about three times as much.

It fixes what they find, proposes lint or rule additions for recurring issues, then stamps the diff.

### Enforcement: the Stop hook

`hooks/require-finish.sh` runs twice per turn:

- `start` (`UserPromptSubmit`): records a hash of the uncommitted work (`hooks/diff-hash.sh`).
- `stop` (`Stop`): blocks the end of the turn when all of these are true:
  - the turn changed code (the hash moved), and
  - the change has grown by more than 250 lines since `/finish` last passed (or since HEAD, if it hasn't passed or there's been a commit since). Lines are counted by `hooks/diff-lines.sh`, which skips lockfiles, generated code, Markdown, JSON and snapshots.

Blocking makes Claude carry on and run `/finish`, which stamps the diff hash, line count and HEAD (`hooks/stamp-finish.sh`). Small edits after a pass don't trigger another one.

The state files live in the repo's git dir, so nothing needs gitignoring: `finish-stamp`, plus one `finish-turn-start-<session>` per session, so concurrent sessions don't clash. The hook allows the stop rather than guessing when it can't tell: outside git, with no turn-start record, or when the turn was already blocked once (no loops).

Requires `jq` and `shasum` (both ship with macOS).

### What to review: `/triage`

Full design and rationale: `docs/triage.md`.

`/finish` ends by running `/triage`, which also works alone. A fresh-context Sonnet agent sorts each hunk into a tier:

- **read:** data flow, state, schemas, auth, money, public APIs, changed or deleted test expectations
- **skim:** isolated logic covered by tests
- **skip:** styling, formatting, renames, copy, generated files, new spec files and added test cases

The agent investigates each read and skim risk. Each note says what changed, why it matters and a verdict: `OK:` (checked, fine), `BUG:` (broken, with evidence) or `CHECK:` (the question and where to look).

`skills/triage/apply.sh` writes the result into the tuicr session. Read and skim hunks get a `READ:` or `SKIM:` comment, and files that are entirely skip get marked reviewed. Anything the plan misses stays unreviewed. Open it with `tuicr -w`, and use `:set noreviewed` to hide the skipped files.

Three limits:

- Close tuicr before triaging: the script refuses to run while tuicr is open on the repo.
- Marks are written into tuicr's undocumented session JSON, so a tuicr update can break them. Editing a file clears its mark, which is what you want.
- Exports include triage comments, so `claude.md` tells Claude to ignore them.

Requires `tuicr`, `tmux` and `jq`.

## Other skills

- `/check`: run the repo's CI checks locally.
- `/pr`: write the PR description and create or update the PR.
- `/create-prd`, `/prd-to-tasks`, `/next-task`: PRD → task list → implement one task at a time.
- `/testing-plan`: unit testing plan for a file.

## Adding things

- **Rule:** add a `.md` to `rules/` (scope it with `paths:` frontmatter if needed), and list it in `claude.md` and above.
- **Skill:** add `skills/<name>/SKILL.md`, then rerun `setup.sh` (or `ln -s` it into `~/.claude/skills`).
- **Hook:** add the script to `hooks/` and register it in `settings.json` by its `$HOME/dotfiles/.claude/hooks/...` path.
