#!/usr/bin/env bash
# Builds Bramble's extension for Apple's web engine from a pinned version of its source code,
# into Probe/Extensions/Bramble, with the change in Probe/patches: it asks the app for Touch ID.
# Needs Node 22, Rust (rustup) and wasm-pack 0.13.1.
# Bramble: https://github.com/bramble-sh/bramble (GPL-3.0)
set -euo pipefail

commit=749e5f44c6f0c4fe9f42e049a30fafda294a5aa5
probe=$(cd "$(dirname "$0")/.." && pwd)
out="$probe/Extensions/Bramble"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

git -C "$work" init -q
git -C "$work" fetch -q --depth 1 https://github.com/bramble-sh/bramble "$commit"
git -C "$work" checkout -q FETCH_HEAD
cd "$work"
git apply "$probe/patches/bramble-touch-id.patch"

npx -y pnpm@12.29.0 install --frozen-lockfile --filter '@vault/platform-extension...'
# One after the other: on a fresh machine, two wasm-pack builds clash over a shared cache.
(cd packages/core-rust && wasm-pack build --target web --out-dir ../../clients/extension/public/wasm -- --locked)
(cd packages/core-rust && wasm-pack build --target web --out-dir ../../clients/extension/public/wasm-scrub --out-name file_scrub -- --locked --no-default-features --features scrub-wasm)
(cd clients/extension && npx vitest run src/background/confirm-owner.test.ts src/content/content.dom.test.ts)
(cd clients/extension && TARGET=safari npx vite build)

rm -rf "$out"
mkdir -p "$out"
cp -R clients/extension/dist-safari/. "$out/"
cp LICENSE "$out/LICENSE"

for file in manifest.json background.js options.html popup.html webauthn-inpage.js webauthn-bridge.js; do
  [ -f "$out/$file" ] || { echo "Bramble's build is missing $file" >&2; exit 1; }
done
echo "Bramble is in $out"
