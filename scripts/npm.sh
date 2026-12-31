#!/bin/sh
# Assemble the npm package in dist/npm from every dist/b-plus-<os>-<arch>.tar.gz,
# which `npm run dist` writes on each platform.
#
# npm refuses names that differ from a package only by punctuation, and `bplus`
# is taken, so `b-plus` is too: the package is `bplus-cli` and the command stays
# `b-plus`, or `bp` for short. NPM_NAME picks another name.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/dist/npm
name=${NPM_NAME:-bplus-cli}
version=$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' "$root/cli/spec.blood")

rm -rf "$out"
mkdir -p "$out/bin" "$out/vendor"
for archive in "$root"/dist/b-plus-*.tar.gz; do
  [ -f "$archive" ] || { echo "nothing to package: run npm run dist first" >&2; exit 1; }
  platform=$(basename "$archive" .tar.gz)
  platform=${platform#b-plus-}
  mkdir "$out/vendor/$platform"
  tar -xzf "$archive" -C "$out/vendor/$platform" --strip-components 1
done
cp "$root/scripts/npm-launcher.sh" "$out/bin/b-plus"
cp "$root/scripts/compiler.sh" "$root/scripts/setup.sh" "$root/scripts/ui.sh" "$out/bin/"
chmod +x "$out/bin/b-plus"
cp "$root/README.md" "$root/LICENSE" "$out/"
cp -R "$root/third_party" "$out/"

cat >"$out/package.json" <<EOF
{
  "name": "$name",
  "version": "$version",
  "description": "Browser automation and end-to-end tests over WebDriver BiDi, written in Blood",
  "license": "MIT",
  "bin": { "b-plus": "bin/b-plus", "bp": "bin/b-plus" },
  "files": ["bin", "vendor", "third_party"],
  "os": ["darwin", "linux"],
  "cpu": ["arm64", "x64"],
  "repository": { "type": "git", "url": "git+https://github.com/filiphric/b-plus.git" },
  "publishConfig": { "access": "public" }
}
EOF

echo "$name $version in $out, for: $(ls "$out/vendor" | tr '\n' ' ')"
