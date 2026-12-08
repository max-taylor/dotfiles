# How `/triage` works and why

`/triage` sorts an uncommitted change by review risk and writes the result into tuicr. This doc records how it works and why. It isn't loaded into Claude's context; it's for me and anyone changing the skill.

## The problem

`/finish` improved code quality, but it doesn't tell me where to spend my own attention. Styling changes don't need my review. Changes to core data flow do. Without triage, both look the same in a diff.

## How it works

1. `/finish` runs `/triage` after its fixes, or I run `/triage` alone.
2. A fresh-context Sonnet agent reads the diff and returns a JSON plan. Each hunk is read, skim or skip. It investigates each read and skim risk and gives a verdict: `ok` (checked, it's fine), `bug` (it's broken, here's the evidence) or `check` (couldn't settle it, here's where to look).
3. `skills/triage/apply.sh` opens a hidden tuicr to get the session and refresh its file hashes.
4. The script replaces earlier triage comments with the plan's notes, then marks fully skipped files as reviewed.
5. I open `tuicr -w`. Skipped files are ticked, and risky hunks carry a comment naming the risk. `:set noreviewed` hides the ticked files.

## Why it works this way

**A fresh agent classifies.** The agent that wrote the code shouldn't decide which parts of it I can ignore. This is the same reasoning as the `/finish` reviewers.

**It judges the hunk, not the path.** Path rules are cheap, but they miss the case that matters: a change in a "safe" file that alters behaviour.

**Every gap fails towards review.** Uncertain hunks are read. A file with any note stays unreviewed, even if the plan also lists it as skip. A file the plan misses stays unreviewed too. A wrong skip is the expensive mistake, because I'd never look at that code.

**Skip is per file, not per hunk.** Session files have a `reviewed_hunks` field, but I never tested writing to it. A mixed file stays visible, and its comments show where to look.

**It runs after the `/finish` fixes.** Line numbers have to be final, or comments land on the wrong lines.

**Notes carry their own context.** Each note says what changed, why it matters (with `file:line` of related code) and the verdict. The first version capped notes at 15 words. They assumed context I didn't have ("must match what the app projects") and gave no pointers. Open-ended risks with no verdict left me asking Claude, who usually said they were fine.

**The agent investigates before it flags.** A risk it can rule out is marked `ok` with the reason. A real bug is flagged `bug` with evidence, not fixed: deciding what to do about it is mine, and fixing is out of scope for a review aid. Only questions it can't settle reach me as `check`.

**Related hunks are grouped.** One risk spread across several files (e.g. the app and a worker computing the same payout) gets one full note where the logic lives. The other hunks point to it with `See the note at file:line`, so I don't read the same concern five times.

**New tests are skip, even for read-tier logic.** Tests are the exception in review, not the norm. My attention belongs on the logic. A changed or deleted expectation is still read, because it can hide a regression.

**Failure doesn't block `/finish`.** Triage helps me review. It says nothing about whether the code is right.

## The tuicr hacks

Tuicr 0.27.0 has a CLI for comments, but none for creating a session or marking a file reviewed. I tested each workaround against a throwaway repo:

- **Hidden tmux server.** Sessions only exist once the TUI opens, so the script opens it in a tmux server on its own socket.
- **`:w` before closing.** Tuicr drops a reviewed mark when the file's stored hash is stale. Rerunning without a save left stale hashes and lost the marks.
- **Kill, not `:q`.** A clean quit discarded the empty session.
- **Direct JSON edit.** The script sets `reviewed` in the session file. The format is undocumented, so a tuicr update could break it. If marks stop sticking, look here first.
- **Refuse while tuicr is open.** Comments added during an open session didn't appear until a reload, and the open TUI could overwrite direct JSON edits.

## Known limits

- **Exports include triage comments.** They appear in the export as if I wrote them. The `READ:` and `SKIM:` prefixes and a line in `claude.md` tell Claude to ignore them.
- **Use `tuicr -w`.** Sessions are keyed by diff source, so a session for another source, like `unstaged`, won't have the triage.
- **Small changes aren't triaged automatically.** `/finish` only triggers past 250 lines. Small diffs are quick to read, and `/triage` can run on them by hand.
