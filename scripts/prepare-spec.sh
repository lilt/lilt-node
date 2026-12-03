#!/usr/bin/env bash
# Pre-process a spec copy so openapi-generator 4.3.1 (javascript) can generate it.
#
#   scripts/prepare-spec.sh <spec-file>      (edits the file in place; scripts/regenerate.sh
#                                             calls it on a temporary copy)
#
# Problem: 4.3.1 turns an inline oneOf (no $ref) into an import of a model file it
# never writes (e.g. `import OneOfintegerarray from './OneOfintegerarray'`), so
# src/index.js fails to load (an untyped schema fails the same way, as `AnyType`).
# Fix: replace such an inline oneOf with `type: object`, which the JavaScript client
# generates as a plain Object that passes any JSON value through unchanged. The
# property keeps its description and example.
# Same for an inline anyOf (PUT /v2/webhooks/{id}: three alternative partial
# objects): it is replaced by one object holding the union of the branches'
# properties; the per-branch `required` lists are dropped, the server still validates.
# oneOf/anyOf made of $refs is left alone (the generator handles those).
set -euo pipefail

SPEC="${1:?usage: $0 <spec-file>}"
if ! command -v yq > /dev/null; then
  echo "yq (mikefarah, v4) is required by scripts/prepare-spec.sh" >&2
  exit 1
fi

BEFORE="$(yq '[.. | select(tag == "!!map" and has("oneOf"))] | length' "$SPEC")"
yq -i '(.. | select(tag == "!!map" and has("oneOf") and ([.oneOf[] | has("$ref")] | any | not))) |= (del(.oneOf) | .type = "object")' "$SPEC"
AFTER="$(yq '[.. | select(tag == "!!map" and has("oneOf"))] | length' "$SPEC")"
ANY_BEFORE="$(yq '[.. | select(tag == "!!map" and has("anyOf"))] | length' "$SPEC")"
yq -i '(.. | select(tag == "!!map" and has("anyOf") and ([.anyOf[] | has("$ref")] | any | not))) |= (.type = "object" | .properties = ([.anyOf[].properties] | .[] as $p ireduce ({}; . * $p)) | del(.anyOf))' "$SPEC"
ANY_AFTER="$(yq '[.. | select(tag == "!!map" and has("anyOf"))] | length' "$SPEC")"
echo "prepare-spec: replaced $((BEFORE - AFTER)) inline oneOf and $((ANY_BEFORE - ANY_AFTER)) inline anyOf ($AFTER and $ANY_AFTER remaining)" >&2
