#!/usr/bin/env bash
# Builds the web app into build/web_new with a number of its own. Open tabs
# compare their number with version.json on the server and load the new version
# by themselves, so a release must never be built without this script.
# Run from the root of the repository: bash deploy/cloudflare/build.sh [folder]
set -euo pipefail
out="${1:-build/web_new}"
number="$(date -u +%Y%m%d%H%M%S)"

flutter build web --release --wasm --no-pub \
  --build-number="$number" \
  --dart-define=WEB_BUILD="$number" \
  --dart-define=PUBLIC_WEB_URL=https://deeryvocab.com \
  --dart-define=SOCIAL_PRODUCTION=true \
  -o "$out"

for file in main.dart.js main.dart.mjs main.dart.wasm index.html flutter_bootstrap.js; do
  [ -s "$out/$file" ] || { echo "missing: $file" >&2; exit 1; }
done
grep -q "\"build_number\":\"$number\"" "$out/version.json" ||
  { echo "version.json has another number" >&2; exit 1; }
for file in main.dart.js main.dart.wasm; do
  grep -qa "$number" "$out/$file" ||
    { echo "$file does not know its number" >&2; exit 1; }
done
echo "Built $out, number $number"
