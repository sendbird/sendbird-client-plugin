#!/usr/bin/env bash
# PreToolUse Bash guard: a Sendbird CLI command that opens a Sendbird application to clients without a
# token runs only on a test app the customer approved.
#
# Two settings are closed on a new Sendbird application:
#   - sign-in without a token:   sendbird app auth-policy set --guest-user-policy 0|1
#     (0 allows it, 1 allows it read only, 2 requires a token)
#   - the user list for the SDK: sendbird app sdk-acl set --allow-user-list-from-sdk true
# The plugin's skills never offer to open them: the starters sign in with a test user's token and offer
# test users for a new channel instead (skills/setup makes both with the Sendbird CLI). A customer may
# still ask for it; the agent then runs it only on a test app the customer approves. Opened on a
# production app, the first lets anyone who has the App ID sign in as any user who has no token, and the
# second lets them list every user ID. So:
# - A command without --app-id is always denied: the CLI then changes whichever app is its current one,
#   which may be a production app.
# - Claude Code, interactive: the hook returns "ask", and Claude Code shows the customer the command
#   with the reason (test app only; close it again before production).
# - Codex (its PreToolUse input carries turn_id) and any run with SENDBIRD_NONINTERACTIVE on: "ask" is
#   not a stop there (see hooks/destructive-command-guard.sh). The hook denies and tells the agent to ask
#   the customer; their next prompt confirms with a yes that names the App ID (hooks/session-state.sh
#   prompt writes open-access-confirmed-<session_id>), and then the same command on that App ID runs once.
# - Either command with --body-file is always denied: the values then come from a file or stdin that the
#   hook cannot check, so the agent runs it again with the flags above.
# Closing a setting (--guest-user-policy 2, --allow-user-list-from-sdk false), reading one (get), and a
# --dry-run preview are let through.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib/hook-helpers.sh
source "$HERE/lib/hook-helpers.sh"
read_stdin_json guard

[ "$(jget .tool_name)" = "Bash" ] || exit 0
cmd="$(jget .tool_input.command)"
[ -n "$cmd" ] || exit 0
case "$cmd" in *sendbird*) ;; *) exit 0 ;; esac

# The same normalizing as hooks/destructive-command-guard.sh: quotes, backticks, and command
# substitution become spaces, then each simple command (split on ; && || | and newlines) is read alone.
norm="$(printf '%s\n' "$cmd" | tr "\"'\`()" '     ')"
# value_of <part> <flag> : the flag's value (--flag v or --flag=v); "" when the flag has none
value_of() {
  grep -oE -- "(^|[[:space:]])$2(=|[[:space:]]+)[^[:space:]-][^[:space:]]*" <<<"$1" | head -1 \
    | sed -E "s/^[[:space:]]*$2(=|[[:space:]]+)//"
}
hit=""; what=""; app=""; body=0
while IFS= read -r part; do
  grep -Eq '(^|[[:space:]/])(sendbird|sendbird-cli|@sendbird/cli(@[^[:space:]]*)?)([[:space:]]|$)' <<<"$part" || continue
  grep -Eq '(^|[[:space:]])set([[:space:]]|$)' <<<"$part" || continue
  grep -Eq '(^|[[:space:]])--dry-run([[:space:]=]|$)' <<<"$part" && continue
  if grep -Eq '(^|[[:space:]])(auth-policy|sdk-acl)([[:space:]]|$)' <<<"$part" \
     && grep -Eq -- '(^|[[:space:]])--body-file([[:space:]=]|$)' <<<"$part"; then
    # the values come from a file or stdin, which this hook cannot check
    body=1
    what="sign-in without a token or the application's user list for every SDK client"
  elif grep -Eq '(^|[[:space:]])auth-policy([[:space:]]|$)' <<<"$part" \
     && grep -Eq -- '(^|[[:space:]])--guest-user-policy([[:space:]=]|$)' <<<"$part"; then
    # anything but 2 (a token for every user) opens sign-in without a token
    [ "$(value_of "$part" --guest-user-policy)" = "2" ] && continue
    what="sign-in without a token"
  elif grep -Eq '(^|[[:space:]])sdk-acl([[:space:]]|$)' <<<"$part" \
     && grep -Eq -- '(^|[[:space:]])--allow-user-list-from-sdk([[:space:]=]|$)' <<<"$part"; then
    # a bare flag or any value but false opens the list
    case "$(value_of "$part" --allow-user-list-from-sdk)" in false|False|FALSE|0) continue ;; esac
    what="the application's user list for every SDK client"
  else
    continue
  fi
  hit="$(printf '%s' "$part" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+/ /g; s/ $//' | cut -c1-200)"
  app="$(value_of "$part" --app-id)"
  break
done < <(printf '%s\n' "$norm" | sed -E 's/(&&|\|\||;|\|)/\n/g')
[ -n "$hit" ] || exit 0

if [ "$body" -eq 1 ]; then
  jq -n --arg c "$hit" --arg w "$what" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: ("Open-access check: this Sendbird CLI command reads its values from --body-file, so the plugin cannot check whether it opens " + $w + ": " + $c + "\nIt was NOT run. Do not run it another way (a script, the Sendbird Dashboard through a browser, or another tool). Run it again with the command'"'"'s own flags instead of a body file (for example --guest-user-policy 2 or --allow-user-list-from-sdk false); a command that opens either setting then needs the customer'"'"'s approval on a test app.")
  }
}'
  exit 0
fi

RISK="On a production app it lets anyone who has the App ID sign in as users who have no token or list every user ID."
CLOSE="Before the app goes to production, turn it off again with --guest-user-policy 2 or --allow-user-list-from-sdk false (the agent may run that)."

if [ -z "$app" ]; then
  jq -n --arg c "$hit" --arg w "$what" --arg r "$RISK" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: ("Open-access check: this Sendbird CLI command opens " + $w + " and has no --app-id, so the CLI would change whichever app is its current one, which may be a production app: " + $c + "\nIt was NOT run. " + $r + " Do not run it another way (a script, the Sendbird Dashboard through a browser, or another tool). Ask the customer for the App ID of a Sendbird test app, and run it again with --app-id <test app ID> only after they approve it.")
  }
}'
  exit 0
fi

deny_mode=0
if [ -n "$(jget .turn_id)" ] || is_noninteractive; then deny_mode=1; fi

if [ "$deny_mode" -eq 0 ]; then
  jq -n --arg c "$hit" --arg w "$what" --arg r "$RISK" --arg x "$CLOSE" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "ask",
    permissionDecisionReason: ("This Sendbird CLI command opens " + $w + " on the Sendbird app in --app-id: " + $c + "\nApprove it only if that is a test app, never a production app. " + $r + " " + $x)
  }
}'
  exit 0
fi

confirmed="$(session_state_file open-access-confirmed)"
pending="$(session_state_file open-access-pending)"
# A confirmation from the customer's latest prompt that names this App ID lets the command through once.
if [ -n "$confirmed" ] && [ -s "$confirmed" ] && grep -Fxq -- "target $app" "$confirmed"; then
  rm -f "$confirmed"; exit 0
fi
# Remember what waits for a confirmation, for hooks/session-state.sh prompt.
if [ -n "$pending" ]; then
  mkdir -p "$(dirname "$pending")" 2>/dev/null
  { umask 077; printf 'command %s\ntarget %s\n' "$hit" "$app"; } > "$pending" 2>/dev/null
fi
jq -n --arg c "$hit" --arg w "$what" --arg r "$RISK" --arg x "$CLOSE" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: ("Open-access check: this Sendbird CLI command opens " + $w + " on the Sendbird app in --app-id: " + $c + "\nIt was NOT run, and this session cannot show the customer an approval prompt. " + $r + " Do not run it another way (a script, the Sendbird Dashboard through a browser, or another tool). Stop this turn now: show the customer the command, say it is only for a test app and never a production app, and ask them to confirm in their next message by naming the App ID in --app-id and saying yes. In a non-interactive run, do not run it: end with status needs_input and that question. " + $x)
  }
}'
exit 0
