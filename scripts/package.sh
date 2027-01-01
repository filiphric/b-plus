#!/bin/sh
# Lay out an installable b-plus in $1: VERSION, the licenses, bin/ and lib/, which
# holds the framework a test project builds against and the agent skill, and on
# Linux the library the window draws with. Build bin/b-plus (and b-plus-ui) first.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?usage: package.sh DIR}
exe=
if [ -f "$root/bin/b-plus.exe" ]; then exe=.exe; fi
[ -x "$root/bin/b-plus$exe" ] || { echo "build bin/b-plus first: npm run build" >&2; exit 1; }

rm -rf "$out/bin" "$out/lib"
mkdir -p "$out/bin" "$out/lib"
cp "$root/bin/b-plus$exe" "$out/bin/"
if [ -x "$root/bin/b-plus-ui$exe" ]; then
  cp "$root/bin/b-plus-ui$exe" "$out/bin/"
  if [ "$(uname -s)" = Linux ]; then
    mkdir "$out/lib/native"
    cp /usr/local/lib/libwgpu_native.so "$out/lib/native/"
  fi
fi

for package in bplus trace recorder e2e; do
  mkdir "$out/lib/$package"
  for file in "$root/$package"/*.blood; do
    case $file in
      *_tests.blood) ;;
      *) cp "$file" "$out/lib/$package/" ;;
    esac
  done
done

cp -R "$root/skills" "$out/lib/"
cp "$root/LICENSE" "$out/"
cp -R "$root/third_party" "$out/"

sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' "$root/cli/spec.blood" >"$out/VERSION"
