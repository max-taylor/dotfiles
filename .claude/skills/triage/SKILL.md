---
description: Sorts the uncommitted change by review risk and writes the result into tuicr, so `tuicr -w` shows what needs human eyes. Investigates each risk and leaves a comment saying what changed, why it matters and whether it's fine, a bug or unsettled. Low-risk files get marked reviewed. Run by /finish, or alone.
allowed-tools: Read, Glob, Grep, Bash, Agent
---

Work silently. The only output is the report in step 3.

## 1. Classify

Note the purpose of the change, and the changed files from `git status --porcelain`.

Spawn one `general-purpose` subagent with `model: "sonnet"`. It starts with fresh context, so the agent that wrote the code isn't grading its own work. Give it this, filled in:

> Triage an uncommitted change in `<repo path>` for human review. Read-only: do not edit anything. Do not review for style or quality.
> Purpose of the change: `<one line>`. Changed files: `<list>`. See the diff with `git diff HEAD` and read the untracked files directly.
>
> **Sort each hunk into a tier:**
>
> - **read:** data flow, state, schemas and migrations, auth, money, public APIs and contracts, concurrency, changed or deleted test expectations.
> - **skim:** isolated logic covered by tests.
> - **skip:** styling, formatting, renames, copy, generated files, lockfiles, new spec files and added test cases.
>
> Spec files are skip whatever they cover, including new specs for read-tier logic. Only a hunk that changes or deletes an existing expectation is read. Judge what the hunk does, not where it lives: a change to a CSS file that hides a security notice is read. If you are unsure, use read.
>
> **Investigate every read and skim risk before writing it down.** Follow the code: callers, the other side of a contract, the tests that cover it. Then give one verdict:
>
> - `ok`: you checked, and the risk doesn't happen. Say why, citing `file:line`.
> - `check`: you couldn't settle it. Say the exact question and where to look.
> - `bug`: it's broken. Say what breaks and how you know, citing `file:line`.
>
> **Group related hunks.** When several hunks share one risk (e.g. two places that must compute the same value), write the full note once, on the hunk where the logic lives. List the other sites in `why`. Each other hunk gets a short note with `see` set to that main note's `file:line`, and no `why` or verdict.
>
> **Write for a reviewer who hasn't seen this code.** Plain words, no shorthand. Define a domain term the first time you use it, e.g. "empty joins (entries with no picks)". Each field is one or two sentences; a whole note stays under 60 words.
>
> Return only this JSON:
>
> ```json
> {
>   "skip": ["<path>"],
>   "notes": [{
>     "path": "<path>", "line": 1, "end_line": 2, "side": "new", "tier": "read",
>     "change": "<what the hunk changes>",
>     "why": "<what goes wrong if it's wrong, with file:line of related code>",
>     "verdict": "ok", "detail": "<why it's fine, what breaks, or the exact question and where to look>",
>     "see": "<file:line of the main note, for grouped hunks only>"
>   }]
> }
> ```
>
> `skip` lists files whose every hunk is skip. `notes` has one entry per read or skim hunk, and lines that are close together share an entry. Line numbers come from the new file, except for pure deletions, which use `"side": "old"` and old-file numbers. Every changed file appears in `skip` or `notes`.

## 2. Apply

Pass the JSON to the script from the repo root:

```bash
~/dotfiles/.claude/skills/triage/apply.sh <<'JSON'
<the JSON>
JSON
```

## 3. Report

One line: the script's counts, then `Open with tuicr -w.` Then one line per `bug` note, with its `file:line`.

If the script fails, report its error instead. Triage failing never blocks anything else.
