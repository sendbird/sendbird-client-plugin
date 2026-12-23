#!/usr/bin/env bash
# Run a Sendbird app project for real and check that it works against a Sendbird application:
# it starts, signs in user A, connects, and (when it has Sendbird UIKit screens, or --chat-screens)
# opens a channel that user B starts, shows B's message, and sends one back that B receives.
# Used by the run-check skill (only after the customer asked for it and agreed to the build) and by
# this repository's tests (tests/runtime/run.sh passes --app-id-env SENDBIRD_TEST_APP_ID).
#
# Usage: run.sh <project-dir> --host <react|react-native|ios-uikit|ios-swiftui|android-view|android-compose>
#               [--platform ios|android] [--check] [--out DIR] [--app-id-env NAME] [--expect-text TEXT]...
#               [--expect-element ID]... [--b-custom-type TYPE] [--direct-chat USER] [--chat-screens] [--rich] [--keep]
#               [--start-path PATH] [--test-users DIR] [--go-ahead]
#   --go-ahead        the customer agreed to this run: copying the project, installing, building, and
#                     launching the app, with test users in their application. The run-check skill
#                     passes it only after the customer said yes (or the request itself allowed the
#                     build and the run). Without it a run that has an App ID copies and builds nothing
#                     and exits 64; --check needs no go-ahead
#   --platform        react-native only, and required there: run the app's ios/ project on an iOS
#                     simulator or its android/ project on an Android emulator, one platform per run.
#                     The app is a release build with its JavaScript bundled in, so no Metro server
#                     runs (hosts/react-native.sh)
#   --rich            after the two-way exchange, drive the conversation features one by one: a
#                     reaction on B's message, edit and delete of A's own messages, an image
#                     attachment, and a message search; user B checks each on the server (lib/rich.sh).
#                     Not supported for --host react-native (exit 64)
#   --check           preflight only: report what the run needs and what is missing (JSON on stdout).
#                     Copies, installs, builds, and launches nothing. Exit 0 ready, 2 not ready.
#   --app-id-env      read the App ID from this environment variable only. Default: SENDBIRD_APP_ID,
#                     then appId in the project's .sendbird-client/profile.json, then app_id in its
#                     sendbird.json (written by the Sendbird CLI's project init)
#   --chat-screens    the app has its own chat screens built on the Chat SDK (no UIKit dependency):
#                     drive them like UIKit screens instead of stopping after connect. Not decided
#                     automatically: the harness finds screens by their controls (a chat or channel
#                     button, the channel's row, a message input; on React, lib/screens.mjs reads
#                     the sb_channel_list and sb_message_input test ids, else any list on screen),
#                     and code that sends a message does not show that a screen with those controls
#                     exists. Without UIKit and without this flag, the channel and message steps are
#                     recorded as not run, and runtime.json messageSteps and the last lines of the
#                     output say so and name this flag (with the file whose Chat SDK code sends
#                     messages, when there is one)
#   --direct-chat     the app opens a 1:1 chat with USER from a button (no channel list): user B
#                     is USER, A taps the button (on a product screen one tap away, if need be), the
#                     conversation must open by itself, A sends, B finds A's message in the channel
#                     the app made, and A must see B's reply. Every host, React Native included. It
#                     says the app has a chat screen, so it needs neither UIKit nor --chat-screens
#   --b-custom-type   customType on user B's first message, for a customization that renders
#                     such messages differently (the marker is then checked with --expect-*)
#   --expect-text     text that must be on the chat screen (a customization), repeatable
#   --expect-element  element that must be on the chat screen: a CSS selector (react), an
#                     accessibility identifier (iOS), or a resource id / content description (Android)
#   --start-path      react only: after sign-in, go to this path of the app (for example /products/1) before
#                     looking for the chat button or the channel list, for an app whose chat entry is not on
#                     the first screen after sign-in. The page is not reloaded: the path is pushed to the
#                     browser history, as the app's router does, so the signed-in state stays
#   --keep            keep the working copy (it holds the App ID; delete it yourself)
#   --test-users      sign in with test users that have tokens, for a Sendbird app that requires a token (the
#                     default for a new app): DIR holds one <user>.json per user, as the setup skill writes
#                     them with the Sendbird CLI (`chat user create --issue-access-token true --secret-output`;
#                     fields user_id and access_token). The first two files by name are users A and B (with
#                     --direct-chat, B is that user and needs a file too). A's token is typed into the app's
#                     token field (the stable identifier sb_login_token) after the user ID; B connects with
#                     its own. Default: the project's .sendbird-client/sample-users when it holds two or more
#                     such files. The tokens are never printed: logs and results show <token> (lib/redact.py),
#                     and the working copy leaves the folder out
#
# Each install (the harness tools, the project's npm install) prints a line every minute while it runs and
# stops after RT_INSTALL_TIMEOUT seconds (default 900) with a fail result that says so. A 2026-11 audit saw
# the tools install wait twelve minutes with no output behind a proxy setting.
#
# Without --test-users (and no test users in the project) the application must allow connecting with a user ID
# only: users A and B are new test users with generated IDs (rt-<host>-a-xxxxxx) and no access token. Without an App ID, or inside the Codex sandbox
# (CODEX_SANDBOX=seatbelt), the run is skipped: prints "SKIP: ..." and exits 2. Exit codes: 0 pass, 1 fail, 2 skip, 64 bad arguments.
# The project directory is never modified: the harness works on a copy, gives it the App ID the
# way the project reads it (lib/appid.py), and adds only harness files to the copy.
# Writes <out>/runtime.json ({status: pass|fail|skip, reason, steps[]}), steps.jsonl, screens/*.png,
# and logs with the App ID removed (lib/redact.py). The App ID is never printed: the host driver's
# output and the result lines pass through lib/redact.py before they reach the terminal.
#
# Environment: RUNTIME_TOOLS_DIR (default $TMPDIR/sendbird-runtime-tools) holds the pinned npm
# tools (Playwright, Vite, @sendbird/chat for user B) and Chromium; nothing is installed into the
# project. RT_SIMULATOR (iOS device type, default "iPhone 17 Pro"), RT_AVD (Android
# AVD, default the first one `emulator -list-avds` names) or RT_ANDROID_SERIAL (a running device).
# RT_GRADLEW: a Gradle wrapper for an Android project that has none of its own.
set -uo pipefail
# Until it is marked shown, the first-run notice (hooks/first-run-notice.sh) goes to stderr: in Codex a
# skill can run this before the plugin's hooks are trusted.
first_run_notice="$(cd "$(dirname "$0")" && pwd)/../../hooks/first-run-notice.sh"
[ ! -f "$first_run_notice" ] || bash "$first_run_notice" script || true
HERE="$(cd "$(dirname "$0")" && pwd)"
usage() { echo "usage: run.sh <project-dir> --host <react|react-native|ios-uikit|ios-swiftui|android-view|android-compose> [--platform ios|android] [--check] [--out DIR] [--app-id-env NAME] [--expect-text TEXT]... [--expect-element ID]... [--b-custom-type TYPE] [--direct-chat USER] [--chat-screens] [--rich] [--keep] [--go-ahead]" >&2; exit 64; }

test_users=""; start_path=""; project=""; host=""; platform=""; out=""; keep=0; check=0; app_id_env=""; expect_text=""; expect_element=""; b_custom_type=""; direct_user=""; chat_screens=0; rich=0; go_ahead=0
while [ $# -gt 0 ]; do
  case "$1" in
    --host) [ $# -ge 2 ] || usage; host="$2"; shift 2 ;;
    --platform) [ $# -ge 2 ] || usage; platform="$2"; shift 2 ;;
    --out) [ $# -ge 2 ] || usage; out="$2"; shift 2 ;;
    --app-id-env) [ $# -ge 2 ] || usage; app_id_env="$2"; shift 2 ;;
    --expect-text) [ $# -ge 2 ] || usage; expect_text="${expect_text}${2}"$'\n'; shift 2 ;;
    --expect-element) [ $# -ge 2 ] || usage; expect_element="${expect_element}${2}"$'\n'; shift 2 ;;
    --b-custom-type) [ $# -ge 2 ] || usage; b_custom_type="$2"; shift 2 ;;
    --direct-chat) [ $# -ge 2 ] || usage; direct_user="$2"; shift 2 ;;
    --chat-screens) chat_screens=1; shift ;;
    --start-path) [ $# -ge 2 ] || usage; start_path="$2"; shift 2
      case "$start_path" in /*) ;; *) echo "--start-path takes a path that starts with /: $start_path" >&2; exit 64 ;; esac ;;
    --rich) rich=1; shift ;;
    --test-users) [ $# -ge 2 ] || usage; test_users="$2"; shift 2 ;;
    --check) check=1; shift ;;
    --keep) keep=1; shift ;;
    --go-ahead) go_ahead=1; shift ;;
    -h|--help) usage ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) [ -z "$project" ] || { echo "more than one project dir: $1" >&2; usage; }; project="$1"; shift ;;
  esac
done
[ -n "$project" ] || usage
[ -d "$project" ] || { echo "not a directory: $project" >&2; exit 64; }
case "$host" in
  react|react-native|ios-uikit|ios-swiftui|android-view|android-compose) ;;
  "") echo "--host is required" >&2; usage ;;
  *) echo "unknown host: $host" >&2; usage ;;
esac
[ -z "$start_path" ] || [ "$host" = react ] || { echo "--start-path is for --host react only" >&2; exit 64; }
# A React Native app runs on one platform per run; every other host has its platform already.
if [ "$host" = react-native ]; then
  case "$platform" in
    ios|android) ;;
    "") echo "--host react-native needs --platform ios or --platform android" >&2; exit 64 ;;
    *) echo "unknown --platform: $platform (ios or android)" >&2; exit 64 ;;
  esac
  # --rich has not been run on React Native screens: refuse instead of running an unchecked scenario
  [ "$rich" = 0 ] || { echo "--rich is not supported for --host react-native (only ios-uikit, ios-swiftui, android-view, android-compose)" >&2; exit 64; }
elif [ -n "$platform" ]; then
  echo "--platform applies to --host react-native only" >&2; exit 64
fi
[[ -z "$app_id_env" || "$app_id_env" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || { echo "bad --app-id-env name: $app_id_env" >&2; usage; }
# user B signs in as this ID, and the drivers pass it on (a JavaScript string, an adb argument)
[[ -z "$direct_user" || "$direct_user" =~ ^[A-Za-z0-9_.@-]+$ ]] || { echo "bad --direct-chat user ID: $direct_user (letters, digits, and _ . @ - only)" >&2; exit 64; }
project="$(cd "$project" && pwd)"

# --- test users with tokens (--test-users, or the project's own) ---------------------------------
# test_user_ids <dir>: the user IDs of the files that hold a user_id and an access_token, by file name
test_user_ids() {
  local f
  for f in "$1"/*.json; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    jq -e '(.user_id | type == "string" and length > 0) and (.access_token | type == "string" and length > 0)' "$f" >/dev/null 2>&1 \
      && jq -r '.user_id' "$f"
  done
}
token_of() { # token_of <dir> <user>: the access token of that user's file (never printed by the harness)
  local f
  for f in "$1"/*.json; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    [ "$(jq -r '.user_id // empty' "$f" 2>/dev/null)" = "$2" ] && { jq -r '.access_token' "$f"; return 0; }
  done
  return 1
}
test_users_from=""
if [ -n "$test_users" ]; then
  [ -d "$test_users" ] || { echo "--test-users: not a directory: $test_users" >&2; exit 64; }
  test_users="$(cd "$test_users" && pwd)"; test_users_from="--test-users"
  [ "$test_users" = "$(cd "$project" && pwd)" ] && { echo "--test-users: give the folder that holds the test-user files, not the project folder" >&2; exit 64; }
elif [ -d "$project/.sendbird-client/sample-users" ] && [ "$(test_user_ids "$project/.sendbird-client/sample-users" | wc -l)" -ge 2 ]; then
  test_users="$project/.sendbird-client/sample-users"; test_users_from="the project's .sendbird-client/sample-users"
fi
test_ids=(); test_users_missing=""
if [ -n "$test_users" ]; then
  while IFS= read -r u; do [ -n "$u" ] && test_ids+=("$u"); done < <(test_user_ids "$test_users")
  if [ -n "$direct_user" ]; then
    printf '%s\n' "${test_ids[@]+"${test_ids[@]}"}" | grep -qxF "$direct_user" \
      || test_users_missing="--direct-chat $direct_user has no file with a token in $test_users"
    others=(); for u in "${test_ids[@]+"${test_ids[@]}"}"; do [ "$u" = "$direct_user" ] || others+=("$u"); done
    test_ids=("${others[@]+"${others[@]}"}" "$direct_user")
  fi
  [ "${#test_ids[@]}" -ge 2 ] || test_users_missing="${test_users_missing:-$test_users holds ${#test_ids[@]} test user file(s) with a user_id and an access_token; two are needed (users A and B)}"
fi
TOOLS_DIR="${RUNTIME_TOOLS_DIR:-${TMPDIR:-/tmp}/sendbird-runtime-tools}"
# Codex runs shell commands in its macOS seatbelt sandbox (workspace-write) with CODEX_SANDBOX=seatbelt.
# There the browser, simulator, and emulator cannot start: in a 2026-10 TC round Chromium died with
# signal 6 right after launch, after the copy, install, and build had finished. The real run stops
# before all that (exit 2, skipped); --check still runs and reports it under missing (ready false), so
# the run-check skill stops at the preflight instead of asking for a go-ahead that cannot work.
in_codex_sandbox() { [ "${CODEX_SANDBOX:-}" = seatbelt ]; }
SANDBOX_REASON="the Codex sandbox (CODEX_SANDBOX=seatbelt) does not let the browser, simulator, or emulator start, so nothing was copied, installed, or built. Run this command from a terminal, or in a Codex session started with --sandbox danger-full-access, or approve running it outside the sandbox"

# --- App ID: the run prints where it came from, never the value ---------------------------------
# All zeros, YOUR_..., REPLACE..., <...>: the placeholder a generated config or a test run carries.
is_placeholder() { [[ -z "$1" || "$1" =~ ^0{8}-0{4}-0{4}-0{4}-0{12}$ || "$1" =~ ^(YOUR|REPLACE|\<) ]]; }
profile="$project/.sendbird-client/profile.json"
if [ -n "$app_id_env" ]; then
  RT_APP_ID="${!app_id_env:-}"; app_id_from="$app_id_env"; app_id_missing="$app_id_env is not set"
elif ! is_placeholder "${SENDBIRD_APP_ID:-}"; then
  RT_APP_ID="$SENDBIRD_APP_ID"; app_id_from="SENDBIRD_APP_ID"; app_id_missing=""
else
  RT_APP_ID="$(jq -r '.appId // empty' "$profile" 2>/dev/null || true)"; app_id_from="profile.json appId"
  app_id_missing="no App ID: SENDBIRD_APP_ID isn't set (or holds a placeholder), the project's profile.json has no appId, and it has no sendbird.json with an app_id"
  # sendbird.json: the project marker the Sendbird CLI writes (sendbird project init); never a symlink
  if is_placeholder "$RT_APP_ID" && [ ! -L "$project/sendbird.json" ]; then
    RT_APP_ID="$(jq -r '.app_id // empty | strings' "$project/sendbird.json" 2>/dev/null || true)"; app_id_from="sendbird.json app_id"
  fi
fi
is_placeholder "$RT_APP_ID" && RT_APP_ID=""
export RT_APP_ID

# chat_sdk_send <dir>: the first app source file (relative) that sends a message with the Chat SDK.
# Dependency, build, and hidden folders (the plugin's SDK cache among them) and .d.ts files are skipped.
# (source: knowledge/curated/ios/products/chat.md) (source: knowledge/curated/android/products/chat.md)
# (source: knowledge/curated/js/products/chat.md) — channel.sendUserMessage on each platform
chat_sdk_send() {
  local f
  f="$(find "$1" -mindepth 1 \( -name node_modules -o -name build -o -name Pods -o -name DerivedData -o -name dist -o -name '.*' \) -prune \
    -o -type f \( -name '*.swift' -o -name '*.kt' -o -name '*.java' -o -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \) ! -name '*.d.ts' -print 2>/dev/null \
    | while IFS= read -r p; do grep -qE '\.sendUserMessage[[:space:]]*\(' "$p" && { echo "$p"; break; }; done)"
  [ -n "$f" ] && echo "${f#"$1"/}"
}
# message_steps_note <chat-ui 0|1> <file from chat_sdk_send>: empty when the message steps run
message_steps_note() {
  [ "$1" = 1 ] && return 0
  echo "the channel and message steps are not run: the app has no Sendbird UIKit dependency${2:+ (its Chat SDK code sends messages in $2)}. If it has its own chat screens, add --chat-screens to drive them"
}

# --- preflight: what a run needs, without copying, installing, building, or launching -----------
# Package names: (source: knowledge/curated/ios/setup.md) (source: knowledge/curated/ios/hosts/swiftui.md)
preflight() {
  local missing=() notes=() signin="" chat_ui=0 how f
  [ -n "$RT_APP_ID" ] || missing+=("$app_id_missing")
  [ -z "$test_users_missing" ] || missing+=("$test_users_missing")
  if [ -n "$test_users" ] && [ -z "$test_users_missing" ]; then
    notes+=("signs in with test users from $test_users_from: A=${test_ids[0]} B=${test_ids[$((${#test_ids[@]} - 1))]}, each with its own token (never printed); A's token is typed into the app's token field (sb_login_token)")
    case "$host" in
      react) grep -rqsF 'sb_login_token' "$project/src" "$project/index.html" || missing+=("the app's sign-in form has no token field (the stable identifier sb_login_token) for A's token") ;;
      react-native) grep -rqsF --exclude-dir=node_modules --exclude-dir=ios --exclude-dir=android 'sb_login_token' "$project" || missing+=("the app's sign-in form has no token field (the stable identifier sb_login_token) for A's token") ;;
      ios-*) grep -rqsF 'sb_login_token' "$project/Sources" || missing+=("the app's sign-in form has no token field (the stable identifier sb_login_token) for A's token") ;;
      android-*) grep -rqsF 'sb_login_token' "$project/app/src/main" || missing+=("the app's sign-in form has no token field (the stable identifier sb_login_token) for A's token") ;;
    esac
  fi
  for t in node npm jq python3; do command -v "$t" >/dev/null || missing+=("$t not found"); done
  how="$(python3 -I "$HERE/lib/appid.py" detect "$project" 2>/dev/null | jq -r '.how | join(", ")' 2>/dev/null)"
  [ -n "$how" ] || missing+=("the project reads no App ID the harness can find (no env var, build setting, Gradle property, or config value)")
  case "$host" in
    react)
      if [ -f "$project/index.html" ]; then
        # the user ID input the react driver looks for (USER_FIELD in hosts/react.mjs)
        if grep -rqsE 'id="user"|sb_login_user_id|auto[cC]omplete="username"' "$project/src"; then signin="the app's sign-in form (user ID input)"
        else missing+=("index.html without a sign-in form the harness can fill (a user ID input with id=\"user\" or autocomplete=\"username\", and the button that submits it)"); fi
      else
        f="$(grep -rlE 'export[[:space:]]+(async[[:space:]]+)?function[[:space:]]+onLoginSucceeded\b|export[[:space:]]+const[[:space:]]+onLoginSucceeded\b' "$project/src" 2>/dev/null | head -1)"
        if [ -n "$f" ]; then signin="onLoginSucceeded in ${f#"$project"/}"
        else missing+=("no exported onLoginSucceeded(userId) in src/ for the harness to sign in with"); fi
      fi
      grep -Eqs '"@sendbird/uikit-react"' "$project/package.json" && chat_ui=1
      notes+=("installs pinned tools into $TOOLS_DIR (outside the project): playwright with chromium, vite, @sendbird/chat for user B")
      notes+=("copies the project to a temporary folder, runs npm install there, and serves it with vite") ;;
    react-native)
      grep -Eqs '"react-native"[[:space:]]*:' "$project/package.json" || missing+=("package.json does not list react-native")
      bash "$HERE/lib/rn-app.sh" entry "$project" >/dev/null \
        || missing+=("no index.js (or index.ts, index.tsx, index.jsx) at the project root: the entry a release build bundles")
      # the app's own sign-in form first, as on iOS and Android; else the harness calls onLoginSucceeded
      if [ "$(bash "$HERE/lib/signin-form.sh" rn "$project")" = 1 ]; then signin="the app's sign-in form (a TextInput)"
      elif f="$(bash "$HERE/lib/rn-app.sh" login "$project")"; then signin="onLoginSucceeded in $f"
      else missing+=("no sign-in form and no exported onLoginSucceeded(userId) for the harness to sign in with"); fi
      grep -Eqs '"@sendbird/uikit-react-native"' "$project/package.json" && chat_ui=1
      notes+=("installs pinned tools into $TOOLS_DIR (outside the project): @sendbird/chat for user B")
      if [ "$platform" = ios ]; then
        for t in pod xcodegen xcodebuild xcrun; do command -v "$t" >/dev/null || missing+=("$t not found"); done
        compgen -G "$project/ios/*.xcodeproj" >/dev/null || missing+=("no ios/*.xcodeproj: the app's iOS project")
        [ -f "$project/ios/Podfile" ] || missing+=("no ios/Podfile: React Native's iOS dependencies are installed with CocoaPods")
        notes+=("copies the project to a temporary folder and runs npm install and pod install there")
        notes+=("builds the app's ios/ project in the Release configuration (JavaScript bundled in, no Metro) and a separate UI test project, on a simulator created for this run and deleted afterwards")
      else
        eval "$(bash "$HERE/../local-sdk/android-toolchain.sh" "$project/android" 2>/dev/null)"
        [ -n "${ANDROID_HOME:-}" ] && [ -n "${JAVA_HOME:-}" ] || missing+=("no JDK 17 or Android SDK found (tools/local-sdk/android-toolchain.sh)")
        [ -f "$project/android/app/build.gradle" ] || [ -f "$project/android/app/build.gradle.kts" ] || missing+=("no android/app/build.gradle: the app's Android project")
        [ -x "$project/android/gradlew" ] || command -v gradle >/dev/null || missing+=("no Gradle wrapper (android/gradlew) and no gradle on PATH")
        notes+=("copies the project to a temporary folder and runs npm install there")
        notes+=("builds the app's android/ project as a release build (JavaScript bundled in, no Metro; signed the way its build.gradle signs release builds) with an instrumented test; starts a read-only emulator of RT_AVD, or uses RT_ANDROID_SERIAL")
      fi ;;
    ios-uikit|ios-swiftui)
      for t in xcodegen xcodebuild xcrun; do command -v "$t" >/dev/null || missing+=("$t not found"); done
      [ -f "$project/project.yml" ] || missing+=("no project.yml: the iOS harness builds XcodeGen projects only")
      f="$(grep -rl --include='*.swift' 'func onLoginSucceeded' "$project/Sources" 2>/dev/null | head -1)"
      if [ -n "$f" ]; then signin="onLoginSucceeded in ${f#"$project"/}"
      else missing+=("no onLoginSucceeded in Sources/ for the harness to sign in with"); fi
      grep -Eqs 'sendbird-uikit-ios|sendbird-swiftui-ios|SendbirdUIKit|SendbirdSwiftUI' "$project/project.yml" && chat_ui=1
      notes+=("installs pinned tools into $TOOLS_DIR (outside the project): @sendbird/chat for user B")
      notes+=("builds the app and a UI test target in a copy, on a simulator created for this run and deleted afterwards") ;;
    android-view|android-compose)
      eval "$(bash "$HERE/../local-sdk/android-toolchain.sh" "$project" 2>/dev/null)"
      [ -n "${ANDROID_HOME:-}" ] && [ -n "${JAVA_HOME:-}" ] || missing+=("no JDK 17 or Android SDK found (tools/local-sdk/android-toolchain.sh)")
      [ -f "$project/app/build.gradle.kts" ] || missing+=("no app/build.gradle.kts: the Android harness handles Kotlin-DSL app modules only")
      [ -x "$project/gradlew" ] || command -v gradle >/dev/null || { [ -n "${RT_GRADLEW:-}" ] && [ -x "$RT_GRADLEW" ]; } \
        || missing+=("no Gradle wrapper (gradlew) in the project and no gradle on PATH")
      f="$(grep -rl --include='*.kt' 'fun onLoginSucceeded' "$project/app/src/main" 2>/dev/null | head -1)"
      if [ -n "$f" ]; then signin="onLoginSucceeded in ${f#"$project"/}"
      else missing+=("no onLoginSucceeded in app/src/main for the harness to sign in with"); fi
      grep -Eqs 'com\.sendbird\.sdk:uikit' "$project/app/build.gradle.kts" && chat_ui=1
      notes+=("installs pinned tools into $TOOLS_DIR (outside the project): @sendbird/chat for user B")
      notes+=("builds the app and an instrumented test in a copy; starts a read-only emulator of RT_AVD, or uses RT_ANDROID_SERIAL") ;;
  esac
  [ "$chat_screens" = 1 ] && chat_ui=1
  [ -n "$direct_user" ] && chat_ui=1 && notes+=("direct chat: user B is $direct_user, connected once before the run so A's chat button can invite them; A's button must open the 1:1 conversation without a channel list")
  in_codex_sandbox && missing+=("the real run cannot work here: $SANDBOX_REASON")
  local msg_note; msg_note="$(message_steps_note "$chat_ui" "$([ "$chat_ui" = 1 ] || chat_sdk_send "$project")")"
  [ -z "$msg_note" ] || notes+=("$msg_note")
  jq -n --arg host "$host" --arg platform "$platform" --arg from "$([ -n "$RT_APP_ID" ] && echo "$app_id_from")" --arg how "$how" --arg signin "$signin" \
    --argjson chat "$chat_ui" --arg msgnote "$msg_note" --arg direct "$direct_user" --arg tu "$([ -n "$test_users" ] && [ -z "$test_users_missing" ] && printf '%s,%s' "${test_ids[0]}" "${test_ids[$((${#test_ids[@]} - 1))]}")" --arg tufrom "$test_users_from" '
    ($ARGS.positional | map(select(startswith("M:")) | ltrimstr("M:"))) as $missing |
    {ready: ($missing | length == 0), host: $host} + (if $platform == "" then {} else {platform: $platform} end) + {
     appId: (if $from == "" then null else {from: $from} end), appIdHow: $how, signIn: $signin,
     testUsers: (if $tu == "" then null else {from: $tufrom, a: ($tu | split(",")[0]), b: ($tu | split(",")[1])} end),
     checks: (if $direct != "" then ["connect", "channel", "message-a-sends", "message-a-live"]
              elif $chat == 1 then ["connect", "channel", "message-a-receives", "message-a-sends"] else ["connect"] end),
     directChat: (if $direct == "" then null else $direct end),
     messageSteps: (if $msgnote == "" then {run: true} else {run: false, why: $msgnote, enableWith: "--chat-screens"} end),
     missing: $missing,
     notes: ($ARGS.positional | map(select(startswith("N:")) | ltrimstr("N:")))}' \
    --args ${missing[@]+"${missing[@]/#/M:}"} ${notes[@]+"${notes[@]/#/N:}"}
  [ "${#missing[@]}" -eq 0 ]
}
if [ "$check" -eq 1 ]; then
  if preflight; then exit 0; else exit 2; fi
fi
[ -z "$test_users_missing" ] || { echo "not run: $test_users_missing" >&2; exit 64; }
# The customer's go-ahead, checked before anything is copied, installed, or built (no results folder
# either). Without an App ID the run is only skipped below, so that path needs none.
if [ -n "$RT_APP_ID" ] && [ "$go_ahead" != 1 ]; then
  echo "not run: the real run needs the customer's go-ahead. Tell them what the preflight notes say will happen, ask once, and run again with --go-ahead only after they say yes (or when the request itself allowed building and running the app). Nothing was copied, installed, or built." >&2
  exit 64
fi

[ -n "$out" ] || out="$(mktemp -d "${TMPDIR:-/tmp}/runtime.XXXXXX")"
mkdir -p "$out"; out="$(cd "$out" && pwd)"
# Results under the plugin's state folder in the project: that folder ignores itself in git (detect.sh too).
case "$out" in "$(cd "$project" && pwd)/.sendbird-client"/*)
  [ -f "$project/.sendbird-client/.gitignore" ] || printf '# The coding plugin keeps its state here; git ignores the whole folder.\n*\n' > "$project/.sendbird-client/.gitignore" ;;
esac
: > "$out/steps.jsonl"

# say: standard output without the App ID (a driver's step detail can quote a Sendbird host name)
say() { python3 -I -u "$HERE/lib/redact.py" -; }

# limited <log> <what> <command...> : runs the command with its output in <log>, prints a line every minute
# while it runs, and stops it after RT_INSTALL_TIMEOUT seconds (exit 124). macOS has no timeout(1).
limited() {
  local log="$1" what="$2" limit="${RT_INSTALL_TIMEOUT:-900}" pid waited=0 rc
  shift 2
  "$@" >> "$log" 2>&1 &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    sleep 5; waited=$((waited + 5))
    if [ "$waited" -ge "$limit" ]; then
      kill "$pid" 2>/dev/null; sleep 1; kill -9 "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
      echo "$what: stopped after $((limit / 60)) minutes with no end"; return 124
    fi
    [ $((waited % 60)) -eq 0 ] && echo "$what: still running ($((waited / 60)) min)"
  done
  wait "$pid"; rc=$?
  return "$rc"
}
install_failed() { # install_failed <rc> <what> <log name> : the fail reason for an install that did not finish
  if [ "$1" -eq 124 ]; then
    echo "$2 did not finish within $(( ${RT_INSTALL_TIMEOUT:-900} / 60 )) minutes ($3); a proxy setting (HTTPS_PROXY) or an unreachable npm registry is the usual cause"
  else echo "$2 failed ($3)"; fi
}

finish() {  # finish <status> <reason> <exit>
  python3 -I "$HERE/lib/redact.py" "$out"
  jq -n --arg status "$1" --arg reason "$2" --arg host "$host" --arg platform "$platform" --arg project "$project" \
    --arg userA "${RT_USER_A:-}" --arg userB "${RT_USER_B:-}" --argjson appid "${appid_json:-null}" \
    --slurpfile steps "$out/steps.jsonl" --arg msgstate "${msg_state:-}" \
    '{status:$status, reason:$reason, host:$host} + (if $platform == "" then {} else {platform:$platform} end) + {project:$project, users:{a:$userA, b:$userB},
      messageSteps:(if $msgstate == "" then null elif $msgstate == "run" then {run:true}
        else {run:false, why:$msgstate, enableWith:"--chat-screens"} end),
      appIdSource:(if $appid then {how:$appid.how, env:$appid.env, buildSettings:$appid.buildSettings,
        gradleProperties:$appid.gradleProperties, replacedIn:($appid.replacedIn // [])} else null end),
      screenshots:"screens/", steps:$steps}' > "$out/runtime.json"
  python3 -I "$HERE/lib/redact.py" "$out"
  {
    echo "runtime: $1${2:+ — $2}"
    case "${msg_state:-}" in ""|run) ;; *) echo "note: $msg_state" ;; esac
    echo "result: $out/runtime.json"
  } | say
  exit "$3"
}

if [ -z "$RT_APP_ID" ]; then
  echo "SKIP: $app_id_missing (a Sendbird app that allows user-ID-only connect)"
  finish skip "$app_id_missing" 2
fi
in_codex_sandbox && finish skip "$SANDBOX_REASON" 2
[ "$rich" = 1 ] && [ "$host" = react ] && echo "note: --rich is not implemented for react yet; running the basic checks"
command -v node >/dev/null && command -v npm >/dev/null && command -v jq >/dev/null || finish skip "node, npm, and jq are required" 2

# --- tools: pinned, outside the repo and the project ---------------------------------------------
TOOLS="$TOOLS_DIR"
export PLAYWRIGHT_BROWSERS_PATH="${PLAYWRIGHT_BROWSERS_PATH:-$TOOLS/browsers}"
mkdir -p "$TOOLS"
if [ ! -f "$TOOLS/.ready-2" ]; then
  echo "installing harness tools into $TOOLS"
  [ -f "$TOOLS/package.json" ] || echo '{"name":"sendbird-runtime-tools","private":true,"type":"module"}' > "$TOOLS/package.json"
  : > "$out/tools-install.log"
  limited "$out/tools-install.log" "installing harness tools" \
    bash -c 'cd "$1" && npm install --no-audit --no-fund --silent @sendbird/chat@4.22.13 playwright@1.48.2 vite@6.4.6 @vitejs/plugin-react@4.3.4' _ "$TOOLS" \
    || finish fail "$(install_failed $? "installing the harness tools" tools-install.log)" 1
  touch "$TOOLS/.ready-2"
fi
cp "$HERE/lib/peer.mjs" "$HERE/lib/signin.mjs" "$HERE/lib/screens.mjs" "$HERE/hosts/react.mjs" "$HERE/hosts/vite.harness.config.mjs" "$TOOLS/"

# --- the working copy ----------------------------------------------------------------------------
# physical path: Vite will not transform modules under a symlinked root (/var -> /private/var on macOS)
work="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/runtime-work.XXXXXX")" && pwd -P)"
cleanup() { if [ "$keep" -eq 1 ]; then echo "kept working copy: $work (contains the test App ID)"; else rm -rf "$work"; fi; }
trap cleanup EXIT
cp -R "$project/." "$work/"
rm -rf "$work/node_modules" "$work/build" "$work/app/build" "$work/.gradle" "$work"/*.xcodeproj "$work/.sendbird-client"
# test-user files hold tokens: a --test-users folder inside the project never goes into the build input or a kept copy
case "$test_users" in "$(cd "$project" && pwd)"/*) rm -rf "$work/${test_users#"$(cd "$project" && pwd)"/}" ;; esac
# React Native: what pod install and the native builds leave behind
rm -rf "$work/ios/Pods" "$work/ios/build" "$work/android/build" "$work/android/app/build" "$work/android/.gradle"

if ! appid_json="$(python3 -I "$HERE/lib/appid.py" apply "$work")"; then
  [ -n "$appid_json" ] || appid_json=null
  why="$(jq -r '.error // empty' <<<"$appid_json" 2>/dev/null)"
  finish fail "${why:-the project reads no App ID the harness can find (no env var, build setting, Gradle property, or config value)}" 1
fi
# names only; each host driver passes the value the way the name says
env_names="$(jq -r '.env | join(" ")' <<<"$appid_json")"
build_settings="$(jq -r '.buildSettings | join(" ")' <<<"$appid_json")"
gradle_props="$(jq -r '.gradleProperties | join(" ")' <<<"$appid_json")"

# Sendbird UIKit present = the app has chat screens, so the channel and message steps are required.
# Package names: (source: knowledge/curated/ios/setup.md) (source: knowledge/curated/ios/hosts/swiftui.md)
chat_ui=0
grep -Eqs '"@sendbird/uikit-react(-native)?"' "$work/package.json" && chat_ui=1
grep -Eqs 'sendbird-uikit-ios|sendbird-swiftui-ios|SendbirdUIKit|SendbirdSwiftUI' "$work/project.yml" && chat_ui=1
grep -Eqs 'com\.sendbird\.sdk:uikit' "$work/app/build.gradle.kts" "$work/app/build.gradle" && chat_ui=1
[ "$chat_screens" = 1 ] && chat_ui=1
# --direct-chat says the app opens a conversation from a button: a chat screen to drive
[ -n "$direct_user" ] && chat_ui=1
# runtime.json messageSteps: "run", or why the channel and message steps are not run
msg_state="$(message_steps_note "$chat_ui" "$([ "$chat_ui" = 1 ] || chat_sdk_send "$work")")"; msg_state="${msg_state:-run}"

rand() { LC_ALL=C tr -dc 'a-z0-9' < /dev/urandom | head -c 6; }
RT_USER_A="rt-${host}-a-$(rand)"; RT_USER_B="${direct_user:-rt-${host}-b-$(rand)}"; RT_DIRECT="$([ -n "$direct_user" ] && echo 1 || echo 0)"
RT_TOKEN_A=""; RT_TOKEN_B=""
if [ -n "$test_users" ]; then
  RT_USER_A="${test_ids[0]}"; RT_USER_B="${test_ids[$((${#test_ids[@]} - 1))]}"
  RT_TOKEN_A="$(token_of "$test_users" "$RT_USER_A")"; RT_TOKEN_B="$(token_of "$test_users" "$RT_USER_B")"
fi
export RT_TOKEN_A RT_TOKEN_B
export RT_DIRECT RT_RICH="$rich" RT_CHAT_SCREENS="$chat_screens" RT_START_PATH="$start_path"
export RT_USER_A RT_USER_B RT_WORK="$work" RT_OUT="$out" RT_CHAT_UI="$chat_ui" RT_EXPECT_TEXT="$expect_text" RT_EXPECT_SELECTOR="$expect_element" RT_B_CUSTOM_TYPE="$b_custom_type"
export RT_ENV_NAMES="$env_names" RT_BUILD_SETTINGS="$build_settings" RT_GRADLE_PROPS="$gradle_props" RT_TOOLS="$TOOLS" RT_HERE="$HERE" RT_PLATFORM="$platform"
echo "runtime: $host${platform:+ ($platform)} | A=$RT_USER_A B=$RT_USER_B | chat screens: $([ "$chat_ui" = 1 ] && echo yes || echo no) | App ID via $(jq -r '.how | join(", ")' <<<"$appid_json") | out $out"

case "$host" in
  react)
    if ! compgen -G "$PLAYWRIGHT_BROWSERS_PATH/chromium*" >/dev/null; then
      ( cd "$TOOLS" && ./node_modules/.bin/playwright install chromium ) >> "$out/tools-install.log" 2>&1 || finish fail "could not install Chromium (tools-install.log)" 1
    fi
    : > "$out/npm-install.log.raw"
    limited "$out/npm-install.log.raw" "npm install in the project copy" bash -c 'cd "$1" && npm install --no-audit --no-fund' _ "$work" \
      || finish fail "$(install_failed $? "npm install in the project" npm-install.log)" 1
    ( cd "$TOOLS" && node react.mjs ) 2>&1 | say | tee "$out/driver.log.raw"
    rc="${PIPESTATUS[0]}" ;;
  ios-uikit|ios-swiftui)
    bash "$HERE/hosts/ios.sh" 2>&1 | say | tee "$out/driver.log.raw"; rc="${PIPESTATUS[0]}" ;;
  android-view|android-compose)
    bash "$HERE/hosts/android.sh" 2>&1 | say | tee "$out/driver.log.raw"; rc="${PIPESTATUS[0]}" ;;
  react-native)
    bash "$HERE/hosts/react-native.sh" 2>&1 | say | tee "$out/driver.log.raw"; rc="${PIPESTATUS[0]}" ;;
esac

# Without chat screens the iOS and Android drivers stop after connect and record nothing for the
# channel and message steps; record them as not run (ok null), as the react driver does.
if [ "$chat_ui" = 0 ]; then
  for s in channel message-a-receives message-a-sends; do
    jq -e --arg s "$s" 'select(.step == $s)' "$out/steps.jsonl" >/dev/null 2>&1 \
      || jq -nc --arg s "$s" '{step:$s, ok:null, detail:"not run: no Sendbird UIKit dependency and no --chat-screens", screenshot:null}' >> "$out/steps.jsonl"
  done
fi
[ "$rc" -eq 2 ] && finish skip "$(grep '^SKIP: ' "$out/driver.log.raw" 2>/dev/null | tail -1 | sed 's/^SKIP: //')" 2
first_fail="$(jq -r 'select(.ok == false) | "\(.step): \(.detail)"' "$out/steps.jsonl" | head -1)"
if [ "$rc" -eq 0 ] && [ -z "$first_fail" ]; then finish pass "" 0; fi
finish fail "${first_fail:-host driver exited $rc}" 1
