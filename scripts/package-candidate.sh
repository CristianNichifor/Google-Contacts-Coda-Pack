#!/usr/bin/env bash
# Package the validated commit without publishing it.
set -euo pipefail

[[ ${GITHUB_REPOSITORY:-} == CristianNichifor/Google-Contacts-Coda-Pack ]]
[[ ${GITHUB_REF:-} == refs/heads/dev ]]
[[ ${GITHUB_SHA:-} =~ ^[0-9a-f]{40}$ && $GITHUB_SHA == "$(git rev-parse HEAD)" ]]
[[ ${GITHUB_RUN_ID:-} =~ ^[1-9][0-9]*$ && ${GITHUB_RUN_ATTEMPT:-} =~ ^[1-9][0-9]*$ ]]
git diff --exit-code HEAD --quiet

output="${RUNNER_TEMP:?}/candidate"
mkdir "$output"
bundle=$(mktemp -d "$RUNNER_TEMP/pack.XXXXXXXX")
npm run build -- --outputDir "$bundle"
for file in bundle.js metadata.json; do
  [[ -f $bundle/$file && -s $bundle/$file && ! -L $bundle/$file ]]
done
node --check "$bundle/bundle.js"
jq -e '(.formulas | length) > 0 and (.syncTables | length) > 0' "$bundle/metadata.json" >/dev/null
git diff --exit-code HEAD --quiet

tar --mtime=@0 --owner=0 --group=0 --numeric-owner --mode=0644 \
  -cf - -C "$bundle" bundle.js metadata.json | gzip -n > "$output/candidate.tar.gz"
digest=$(sha256sum "$output/candidate.tar.gz")
jq -n --arg digest "${digest%% *}" '{
  schema: 1, repository: env.GITHUB_REPOSITORY, source_ref: env.GITHUB_REF,
  commit: env.GITHUB_SHA, artifact_sha256: $digest, gate: "validation",
  run_id: env.GITHUB_RUN_ID, run_attempt: env.GITHUB_RUN_ATTEMPT
}' > "$output/candidate.json"
