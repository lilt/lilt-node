#!/usr/bin/env bash
# Pre-process a spec copy so openapi-generator 4.3.1 (javascript) can generate it.
#
#   scripts/prepare-spec.sh <spec-file>      (edits the file in place; scripts/regenerate.sh
#                                             calls it on a temporary copy)
#
# Problem: 4.3.1 turns an inline oneOf (no $ref) into an import of a model file it
# never writes (e.g. `import OneOfintegerarray from './OneOfintegerarray'`), so
# src/index.js fails to load. Fix: drop such inline oneOf keywords; the property then
# has no type and is generated as a free-form Object, keeping its description/example.
# oneOf made of $refs is left alone (the generator handles those).
set -euo pipefail

SPEC="${1:?usage: $0 <spec-file>}"
if ! command -v yq > /dev/null; then
  echo "yq (mikefarah, v4) is required by scripts/prepare-spec.sh" >&2
  exit 1
fi

BEFORE="$(yq '[.. | select(tag == "!!map" and has("oneOf"))] | length' "$SPEC")"
yq -i '(.. | select(tag == "!!map" and has("oneOf") and ([.oneOf[] | has("$ref")] | any | not))) |= del(.oneOf)' "$SPEC"
AFTER="$(yq '[.. | select(tag == "!!map" and has("oneOf"))] | length' "$SPEC")"
echo "prepare-spec: removed $((BEFORE - AFTER)) inline oneOf ($AFTER remaining)" >&2
