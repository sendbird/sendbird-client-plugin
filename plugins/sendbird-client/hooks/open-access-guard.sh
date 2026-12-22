#!/usr/bin/env bash
# PreToolUse Bash guard: a Sendbird CLI command that opens a Sendbird application to clients without a
# token never runs from the agent.
#
# Two settings are closed on a new Sendbird application and are opened only on a test app, by the
# customer (skills/setup and skills/run-check give the customer the command and say so):
#   - sign-in without a token:   sendbird app auth-policy set --guest-user-policy 0|1
#     (0 allows it, 1 allows it read only, 2 requires a token)
#   - the user list for the SDK: sendbird app sdk-acl set --allow-user-list-from-sdk true
# Opened on a production app, the first lets anyone who has the App ID sign in as any user who has no
# token, and the second lets them list every user ID. The skills already say never to run these
# commands; this hook makes it so, in every host and mode (Claude Code with or without a prompt,
# bypassPermissions, Codex): it denies the command and tells the agent to hand it to the customer.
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
hit=""; what=""
while IFS= read -r part; do
  grep -Eq '(^|[[:space:]/])(sendbird|sendbird-cli|@sendbird/cli(@[^[:space:]]*)?)([[:space:]]|$)' <<<"$part" || continue
  grep -Eq '(^|[[:space:]])set([[:space:]]|$)' <<<"$part" || continue
  grep -Eq '(^|[[:space:]])--dry-run([[:space:]=]|$)' <<<"$part" && continue
  if grep -Eq '(^|[[:space:]])auth-policy([[:space:]]|$)' <<<"$part" \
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
  break
done < <(printf '%s\n' "$norm" | sed -E 's/(&&|\|\||;|\|)/\n/g')
[ -n "$hit" ] || exit 0

jq -n --arg c "$hit" --arg w "$what" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: ("Open-access check: this Sendbird CLI command opens " + $w + " on a Sendbird application: " + $c + "\nIt was NOT run, and the plugin never runs it. On a production app it lets anyone who has the App ID sign in as users who have no token or list every user ID. Do not run it another way (another flag order, a script, the Sendbird Dashboard through a browser, or another tool). Give the customer the command to run in their own terminal, with --app-id set to a test app, and say: only on a test app, never on a production app; turn it off again with --guest-user-policy 2 or --allow-user-list-from-sdk false.")
  }
}'
exit 0
