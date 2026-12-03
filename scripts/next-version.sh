#!/usr/bin/env bash
# Print the next package version.
#
#   scripts/next-version.sh <old-spec> <new-spec> <current-version> [auto|patch|minor|major]
#
# auto: breaking changes (oasdiff breaking, error level) -> major; any other API
# change (oasdiff changelog) -> minor; otherwise patch. The reason goes to stderr,
# the version alone to stdout.
set -euo pipefail

if [ $# -lt 3 ] || [ $# -gt 4 ]; then
  echo "usage: $0 <old-spec> <new-spec> <current-version> [auto|patch|minor|major]" >&2
  exit 2
fi

OLD="$1"
NEW="$2"
CURRENT="$3"
BUMP="${4:-auto}"
OASDIFF_IMAGE="tufin/oasdiff:v1.41.0"

PREFIX=""
if [[ "$CURRENT" == v* ]]; then PREFIX="v"; fi
BARE="${CURRENT#v}"
if ! [[ "$BARE" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "current version must look like 1.2.3 (optionally with a v prefix), got: $CURRENT" >&2
  exit 2
fi
MAJOR="${BASH_REMATCH[1]}"; MINOR="${BASH_REMATCH[2]}"; PATCH="${BASH_REMATCH[3]}"

oasdiff() {
  local dir_old dir_new
  dir_old="$(cd "$(dirname "$OLD")" && pwd)"
  dir_new="$(cd "$(dirname "$NEW")" && pwd)"
  docker run --rm -v "$dir_old":/old:ro -v "$dir_new":/new:ro "$OASDIFF_IMAGE" \
    "$1" "/old/$(basename "$OLD")" "/new/$(basename "$NEW")" "${@:2}"
}

case "$BUMP" in
  auto)
    BREAKING="$(oasdiff breaking -f json | jq '[.[] | select(.level == 3)] | length')"
    CHANGES="$(oasdiff changelog -f json | jq 'length')"
    if [ "$BREAKING" -gt 0 ]; then
      LEVEL=major
      echo "auto: $BREAKING breaking change(s) per oasdiff -> major" >&2
    elif [ "$CHANGES" -gt 0 ]; then
      LEVEL=minor
      echo "auto: $CHANGES non-breaking API change(s) per oasdiff -> minor" >&2
    else
      LEVEL=patch
      echo "auto: no API changes per oasdiff (docs or text only) -> patch" >&2
    fi
    ;;
  patch|minor|major)
    LEVEL="$BUMP"
    echo "bump forced to $LEVEL" >&2
    ;;
  *)
    echo "bump must be auto, patch, minor or major, got: $BUMP" >&2
    exit 2
    ;;
esac

case "$LEVEL" in
  major) echo "${PREFIX}$((MAJOR + 1)).0.0" ;;
  minor) echo "${PREFIX}${MAJOR}.$((MINOR + 1)).0" ;;
  patch) echo "${PREFIX}${MAJOR}.${MINOR}.$((PATCH + 1))" ;;
esac
