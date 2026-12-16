#!/usr/bin/env bash
# Exercise the tarball by package name, outside the package's self-reference.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
npm pack --pack-destination "$tmp"
mkdir "$tmp/consumer"
cp tests/node_core.js tests/types/{consumer.ts,esm.mts,tsconfig.json} "$tmp/consumer/"
(
  cd "$tmp/consumer"
  echo '{"private":true}' > package.json
  npm install --offline --ignore-scripts --no-save --no-audit --no-fund "$tmp"/*.tgz
  node node_core.js tensor-node
  node --input-type=module -e '
    import assert from "node:assert/strict";
    import { parseSexp } from "tensor-node";
    assert.match(parseSexp("rust", "fn kept() {}"), /function_item/);
  '
  npx --yes --package typescript@7.0.2 tsc --strict --noEmit -p .
)
installed="$tmp/consumer/node_modules/tensor-node"
for file in LICENSE NOTICE.md THIRD-PARTY-GRAMMARS.md; do
  cmp "../../$file" "$installed/licenses/$file"
done
iterator=crates/tensor-syntax/src/streaming_iterator.LICENSE
if [[ -f "../../$iterator" ]]; then
  cmp "../../$iterator" "$installed/licenses/$iterator"
fi
