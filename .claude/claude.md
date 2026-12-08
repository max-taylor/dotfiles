# Coding Standards

Rule files in `~/.claude/rules/` (symlinked from `dotfiles/.claude/rules/`) load automatically in every project:

- **engineering.md**: process. Search before writing, reuse and mirror siblings, derive once, `/finish` before reporting done.
- **react.md**: controller-view-hook pattern, folder structure, state and data flow.
- **typescript.md**: TypeScript patterns and type conventions.
- **style.md**: code style and naming.
- **documentation.md**: keeping READMEs in sync.

Add a rule by creating a `.md` file there. Scope it to certain files with frontmatter:

```markdown
---
paths: "**/*.tsx"
---
```

## Quality workflow

- `/finish` (skill): checks plus two fresh-context Sonnet reviewers (reuse and simplification; efficiency and altitude) before a change is reported done. The Stop hook (`hooks/require-finish.sh`) blocks finishing a turn once the uncommitted change has grown by more than 250 lines since `/finish` last passed.
- `/triage` (skill): run by `/finish`, or alone. A fresh-context Sonnet agent sorts the change by review risk and writes the result into the `tuicr -w` session.
- In a pasted tuicr review, comments starting `READ:` or `SKIM:` are triage notes for the human reviewer, not change requests. Ignore them and act only on the other comments.
- `/harden` (skill): adds jscpd, knip, ESLint size and complexity limits, a test runner, a `check` script and CI to a repo. Run it once per project.
