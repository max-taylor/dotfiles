# Why the terse output style looks the way it does

`output-styles/terse.md` sets how Claude writes to me. This doc records why. It isn't loaded into Claude's context; it's for me and anyone changing the style.

## The problem

Claude's default replies are too long. When I'm tired I can't keep up with the volume of text I'm meant to read, and I end up annoyed at how it writes rather than reading what it says.

I first assumed this was drift: replies getting longer as a session fills, with the instructions buried further back. I built nag (`~/Code/nag`) to re-inject a summary of my rules on every prompt. Its eval found no drift to fix. Opus 5.5 kept every style and format rule after 150k tokens of history that broke them, with or without reminders. The one rule it missed, a 120-word cap, it missed from the first turn (127 and 130 words). So length is a default, not something that creeps in, and the fix is a better default.

## Where the rules live

- **Output style, not CLAUDE.md.** An output style is part of the system prompt. CLAUDE.md arrives as a message at the start of the conversation. The system prompt is the stronger position, and Claude Code adds its own per-turn reminder that the style is active.
- **One copy.** There used to be a hook that echoed a summary of the style on every prompt, and the nag summary carried another. The copies had already disagreed (5 lines in one, 5 or 15 in another). The eval showed the reminder wasn't needed, so the hook was removed. If long replies come back in long sessions, add a one-line hook about length only.
- **Set in `settings.json`.** It was set in `~/.claude/settings.local.json`, which Claude Code doesn't read at user level, so the style never loaded. `~/.claude/settings.json` now links to `dotfiles/.claude/settings.json`.

## The rules and the reasoning behind them

**Answer first.** Eye-tracking studies (Nielsen Norman Group) show people scan rather than read, and look mostly at the first lines and the start of each line. Military and government writing guides call this "bottom line up front". If the answer is at the top, a skim gets it.

**Hard caps in words, not lines.** A line can be any length, so a line cap is easy to meet while still writing a lot. Word counts can't be gamed that way. The nag eval showed Opus lands within a few words of a stated word cap, so a number in the style works. 60 and 150 are judgement calls, not research figures; tune them.

**No preamble, postamble, recaps or unsolicited alternatives.** Cognitive load theory separates the effort a task needs from effort spent on things that don't help (extraneous load). Restating the question, closing summaries and options I didn't ask for are all reading I have to do and then throw away.

**Short sentences, common words, one idea per sentence, active voice.** Plain-language research (e.g. US federal plain language guidelines and readability studies behind them) finds these improve comprehension and reading speed, and the gain is largest for readers under stress or fatigue. That's the case this style is for. The caps limit how much Claude writes; these rules limit how hard it is to read.

**First sentence of a paragraph says what it's about.** Scanners read the start of paragraphs. A topic sentence lets them decide whether to read the rest.

**Prose by default, structure only for list-like content.** Working memory holds about four chunks at once (Cowan, 2001). Lists help with parallel items, such as options, steps or files, because each item is one chunk. But bulleting an explanation breaks the links between ideas and makes the reader rebuild them. So lists for lists, prose for reasoning.

**`DONE.` plus SURPRISES / CALLS / CHECKS.** After a task, what I need is what I didn't expect: deviations, judgement calls and failed or skipped checks. A recap of what I asked for adds nothing. Fixed labels make the report fast to scan.

**Length signals (`short:`, `why:`, `just do it`).** A cheap way to override the default for one prompt without changing the style.

## How strong the evidence is

The scanning, working-memory and plain-language findings are well established. Applying them to chat replies from a coding assistant is my inference, not something those studies tested. The specific numbers (60 and 150 words, 15-word sentences) are reasonable defaults, not measured optima. The test is whether I stop getting annoyed.

## Changing the style

Edit `output-styles/terse.md` and update this doc if the reasoning changes. Don't add a second copy of the rules anywhere else.
