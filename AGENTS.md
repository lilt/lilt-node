# AGENTS.md

`lilt-node` is a generated client (openapi-generator `javascript`, version pinned in `.openapi-generator/VERSION`, currently 4.3.1) for the public LILT API.

## Rules

- Do not hand-edit generated files: `src/api/`, `src/model/`, `src/index.js`, `docs/`, and the endpoint tables in `README.md`. The next regeneration reverts the edit.
- API changes come from the spec. The pipeline `.github/workflows/regenerate.yml` downloads `https://support.lilt.com/api-reference/openapi-bundled.yaml` on weekdays, regenerates, and opens a PR from branch `openapi-bindings`. A human reviews and merges it.
- The public surface (class names, method names, parameter order) is used by customers. Read the regenerated diff of `src/api/` for removals, renames and signature changes.
- Do not upgrade the generator as a side effect. A generator upgrade is its own PR.

## Hand-maintained files (never overwritten)

Listed in `.openapi-generator-ignore`:

- `package.json`, `package-lock.json`: publishing config and scripts. `scripts/regenerate.sh` bumps only `version`.
- `.babelrc`, `.gitignore`, `.travis.yml`, `git_push.sh`, `mocha.opts`, `LICENSE.md`, `_config.yml`.
- `test/`, `unit_tests/`, `contract_tests/`, `workflow_tests/`: tests are hand-written.
- `spec/`, `scripts/`, `templates/`, `.github/`, `openapi-generator-config.yaml`, `AGENTS.md`: pipeline files.

`templates/` holds generator template overrides that carry hand edits into generated files:

- `templates/ApiClient.mustache` keeps the legacy `ApiKeyAuth` entry (an apiKey set on it is sent as HTTP Basic, never as the `key` query parameter; ENG-33546) and the basic-auth fallback to `apiKey`. `unit_tests/testAuth.js` covers it.
- `templates/api.mustache` makes every operation apply `ApiKeyAuth` as well as the spec's `BasicAuth`.
- `templates/README.mustache`, `templates/api_doc.mustache` keep the credentials examples and the `ApiKeyAuth` section.

To change one of these behaviours, edit the template, not the generated file.

## Run locally

```sh
npm ci
scripts/regenerate.sh spec/openapi-bundled.yaml <new-version>   # needs Docker; edits files in place
npm run build
npm test                # unit tests + contract tests (offline)
npm run test:unit
npm run test:contract   # starts a Prism mock server from spec/openapi-bundled.yaml on port 4010 if none is running
npm run test:live       # live staging suites in workflow_tests/ (needs API_HOST and API_KEY in .env)
scripts/next-version.sh <old-spec> <new-spec> <current-version> [auto|patch|minor|major]
```

## Release

1. `regenerate.yml` opens a PR with the bumped `package.json` version. `ci.yml` (build, unit, contract tests) runs on it.
2. A human approves and merges.
3. `publish.yml` runs on the push to `master`. If git tag `v<version>` does not exist, it publishes to npm, then creates the tag and GitHub release. If the tag exists, it does nothing.
4. Nightly `smoke.yml` runs the live staging suites. It is not a gate.
