#!/usr/bin/env bash
# Get what `make ui` needs once: Chrome for Testing with its driver, and the
# Trello workshop app that the demo tests run against.
set -euo pipefail
cd "$(dirname "$0")/.."
app=.local/app
rev=40ef2daa837fafca5baeb46b57698480b9b0e329
for cmd in git node npm curl unzip jq lsof; do
  command -v "$cmd" >/dev/null || { echo "Missing $cmd" >&2; exit 1; }
done
if [[ -z ${BPLUS_CHROME:-} || -z ${BPLUS_CHROMEDRIVER:-} ]]; then bin/b-plus install-browser; fi
mkdir -p .local
if [[ ! -d $app/.git ]]; then
  [[ ! -e $app ]] || { echo "Expected nothing at $app" >&2; exit 1; }
  git init -q "$app"
fi
if ! git -C "$app" rev-parse --verify HEAD >/dev/null 2>&1; then
  git -C "$app" fetch -q --depth 1 https://github.com/filiphric/trelloapp-workshop-app "$rev"
  git -C "$app" checkout -q --detach FETCH_HEAD
fi
cd "$app"
[[ $(git rev-parse HEAD) == "$rev" ]] || { echo "Unexpected workshop revision in $app" >&2; exit 1; }
# The upstream JSON server listens on every interface. Keep this copy local.
sed "s/app.listen(SERVER);/app.listen(SERVER, 'localhost');/" backend/index.ts >backend/index.ts.tmp
grep -q "app.listen(SERVER, 'localhost');" backend/index.ts.tmp
mv backend/index.ts.tmp backend/index.ts
npm ci --no-audit --no-fund
