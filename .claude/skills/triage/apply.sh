#!/usr/bin/env bash
# Applies a /triage plan (JSON on stdin) to the tuicr session for the uncommitted change, as seen by `tuicr -w`.
#
#   { "skip": ["path"], "notes": [{ "path", "line", "end_line", "side", "tier": "read|skim",
#                                  "change", "why", "verdict": "ok|bug|check", "detail", "see" }] }
#
# Notes become line comments, and skip files get marked reviewed. Files in neither stay unreviewed, so a gap in the plan
# fails towards review. A rerun replaces earlier triage comments and leaves the user's own comments alone.
#
# Hack: tuicr has no command to create a session or mark a file reviewed. It creates sessions on open, so this opens it
# in a hidden tmux server and sends `:w` to refresh the file hashes, because tuicr drops a mark whose hash is stale. It
# then kills the server, because a clean quit discards an empty session. Marks are written straight into the session
# JSON, whose format is undocumented (written against tuicr 0.27.0). If marks stop sticking, look here first.
set -euo pipefail

AUTHOR="Claude triage"
SOCKET="tuicr-triage-$$"
STARTUP_POLLS=40
POLL_SECONDS=0.25
SAVE_SECONDS=1

# A grouped hunk only points at its main note; a main note gets why and verdict on their own lines.
FORMAT_NOTE='
  "\(.tier | ascii_upcase): \(.change)"
  + if .see then " See the note at \(.see)."
    else "\nWhy: \(.why)" + (if .verdict then "\n\(.verdict | ascii_upcase): \(.detail)" else "" end) end'

plan=$(cat)
active_session() { tuicr review list --repo . | jq -c 'first(.[] | select(.kind == "local" and .active)) // empty'; }

[ -n "$(git status --porcelain)" ] || { echo "No uncommitted changes to triage." >&2; exit 1; }
[ -z "$(active_session)" ] || { echo "tuicr is open on this repo. Close it and rerun /triage." >&2; exit 1; }

trap 'tmux -L "$SOCKET" kill-server 2>/dev/null || true' EXIT
tmux -L "$SOCKET" new-session -d -c "$PWD" -x 200 -y 50 "$(command -v tuicr)" -w --no-update-check

session=""
for _ in $(seq "$STARTUP_POLLS"); do
  session=$(active_session)
  [ -n "$session" ] && break
  sleep "$POLL_SECONDS"
done
[ -n "$session" ] || { echo "tuicr did not start a session." >&2; exit 1; }

sleep "$SAVE_SECONDS"
tmux -L "$SOCKET" send-keys ":w" Enter
sleep "$SAVE_SECONDS"
tmux -L "$SOCKET" kill-server

slug=$(jq -r '.slug' <<<"$session")
path=$(jq -r '.path' <<<"$session")

tuicr review comments --session "$slug" |
  jq -r --arg author "$AUTHOR" '.[] | select(.author == $author) | .id' |
  while read -r id; do
    tuicr review delete --session "$slug" --comment-id "$id" >/dev/null
  done

jq -c '.notes[]' <<<"$plan" | while read -r note; do
  tuicr review add --session "$slug" --username "$AUTHOR" \
    --target-file "$(jq -r '.path' <<<"$note")" \
    --line "$(jq -r '.line' <<<"$note")" \
    --end-line "$(jq -r '.end_line // .line' <<<"$note")" \
    --side "$(jq -r '.side // "new"' <<<"$note")" \
    "$(jq -r "$FORMAT_NOTE" <<<"$note")" >/dev/null
done

# A file with a note is never skipped, even if the plan lists it in both.
marked=$(mktemp "$path.XXXXXX")
jq --argjson plan "$plan" '
  ($plan.skip - [$plan.notes[].path]) as $skip
  | .files |= with_entries(if .key | IN($skip[]) then .value.reviewed = true else . end)
' "$path" >"$marked"
mv "$marked" "$path"

jq -r --argjson plan "$plan" '
  ($plan.notes | map(select(.tier == "read")) | length) as $read
  | ($plan.notes | map(select(.tier == "skim")) | length) as $skim
  | "\($read) read, \($skim) skim, \(.files | map(select(.reviewed)) | length)/\(.files | length) files marked reviewed."
' "$path"
