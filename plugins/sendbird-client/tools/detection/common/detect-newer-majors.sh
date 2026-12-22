#!/usr/bin/env bash
# Detect Sendbird SDKs on a newer major version than the plugin's curated knowledge covers.
# Prints one "<product> <installed major> <covered major>" line per finding, sorted; prints
# nothing when every SDK with a known version is on a major the knowledge covers.
#
# The installed version comes from detect-sdk-versions.sh (exact versions only). The covered
# major is read from the `last-verified-against` stamp on the first line of
# knowledge/curated/<platform>/products/<product>.md: the highest major among the versions
# that stamp names (for example "@sendbird/uikit-react 3.20.1 / @sendbird/uikit-react-native
# 3.12.11" covers major 3). A product without that file, or without a version in its stamp,
# is not reported: there is nothing to compare with.
#
# A finding means the curated product docs and templates describe an older major, so their
# names may not exist in the installed SDK (docs/AGENT_CONTRACT.md section 2, "SDK on a newer
# major than the curated knowledge"). Read-only.
set -euo pipefail
dir="${1:?usage: detect-newer-majors.sh <project-dir> [platform]}"
HERE="$(cd "$(dirname "$0")" && pwd)"
platform="${2:-$(bash "$HERE/detect-platform.sh" "$dir")}"
CURATED="$(cd "$HERE/../../.." && pwd)/knowledge/curated"

case "$platform" in ios|android|js) ;; *) exit 0 ;; esac

# covered_major <product> : the highest major named in the product's stamp, or nothing
covered_major() {
  local f="$CURATED/$platform/products/$1.md"
  [ -f "$f" ] || return 0
  grep -m1 'last-verified-against' "$f" \
    | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' \
    | cut -d. -f1 | sort -n | tail -1
}

bash "$HERE/detect-sdk-versions.sh" "$dir" | while read -r product version; do
  installed="${version%%.*}"
  case "$installed" in (''|*[!0-9]*) continue ;; esac
  covered="$(covered_major "$product")"
  case "$covered" in (''|*[!0-9]*) continue ;; esac
  if [ "$installed" -gt "$covered" ]; then echo "$product $installed $covered"; fi
done | sort -u
