#!/usr/bin/env bash
# Regenerate the client in place from an OpenAPI spec.
#
#   scripts/regenerate.sh <spec-file> <new-version>
#
# Uses the generator version pinned in .openapi-generator/VERSION, run through the
# matching Docker image. Options live in openapi-generator-config.yaml; hand-edited
# files are protected by .openapi-generator-ignore and templates/.
set -euo pipefail

if [ $# -ne 2 ]; then
  echo "usage: $0 <spec-file> <new-version>" >&2
  exit 2
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SPEC="$1"
VERSION="$2"
if [ ! -f "$SPEC" ]; then
  echo "spec file not found: $SPEC" >&2
  exit 2
fi
if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "version must look like 1.2.3, got: $VERSION" >&2
  exit 2
fi

GEN_VERSION="$(tr -d '[:space:]' < .openapi-generator/VERSION)"
IMAGE="openapitools/openapi-generator-cli:v${GEN_VERSION}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# The spec is copied (and pre-processed if scripts/prepare-spec.py exists) into the
# work dir so the original is never touched.
cp "$SPEC" "$WORK/spec.yaml"
if [ -f scripts/prepare-spec.py ]; then
  python3 scripts/prepare-spec.py "$WORK/spec.yaml"
fi

# Config = checked-in options plus the version, which changes on every run.
cp openapi-generator-config.yaml "$WORK/config.yaml"
printf '  projectVersion: "%s"\n' "$VERSION" >> "$WORK/config.yaml"


docker run --rm --platform linux/amd64 \
  -u "$(id -u):$(id -g)" \
  -v "$ROOT":/local \
  -v "$WORK":/work \
  "$IMAGE" generate \
  -i /work/spec.yaml \
  -g javascript \
  -c /work/config.yaml \
  -t /local/templates \
  -o /local

# The generator rewrites .openapi-generator/VERSION and FILES; keep the pinned version.
printf '%s' "$GEN_VERSION" > .openapi-generator/VERSION

# package.json is hand-maintained (see .openapi-generator-ignore): bump its version here.
node -e '
  const fs = require("fs");
  const p = JSON.parse(fs.readFileSync("package.json", "utf8"));
  p.version = process.argv[1];
  fs.writeFileSync("package.json", JSON.stringify(p, null, 2) + "\n");
' "$VERSION"

echo "Regenerated with openapi-generator ${GEN_VERSION}, package version ${VERSION}."
