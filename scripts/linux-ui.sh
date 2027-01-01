#!/bin/sh
# What the runner window needs to build on Linux. Prints a compiler for BLOOD_CC.
#
#   sudo sh scripts/linux-ui.sh install   put wgpu-native in /usr/local
#   sh scripts/linux-ui.sh                check everything, and write the compiler
#
# Blood's ui library draws with wgpu-native, and Blood lets a package read headers
# only from itself and the system's directories, so it cannot stay in the checkout.
set -eu

version=29.0.1.1
prefix=/usr/local
if [ "${1:-}" = install ]; then
  case $(uname -m) in
    aarch64 | arm64) arch=aarch64 sum=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a ;;
    x86_64 | amd64) arch=x86_64 sum=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a ;;
    *) echo "wgpu-native has no build for $(uname -m)" >&2; exit 1 ;;
  esac
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL --retry 2 -o "$tmp/wgpu.zip" \
    "https://github.com/gfx-rs/wgpu-native/releases/download/v$version/wgpu-linux-$arch-release.zip"
  echo "$sum  $tmp/wgpu.zip" | sha256sum -c - >/dev/null || { echo "wgpu-native does not match its checksum" >&2; exit 1; }
  unzip -q "$tmp/wgpu.zip" -d "$tmp"
  mkdir -p "$prefix/include/webgpu" "$prefix/lib"
  install -m 644 "$tmp"/include/webgpu/*.h "$prefix/include/webgpu/"
  install -m 755 "$tmp/lib/libwgpu_native.so" "$prefix/lib/"
  echo "wgpu-native $version in $prefix"
  exit 0
fi

# The ui library needs Clang 19 for C23's #embed.
clang=${BLOOD_CC:-}
if [ -z "$clang" ]; then
  for candidate in clang clang-23 clang-22 clang-21 clang-20 clang-19; do
    command -v "$candidate" >/dev/null 2>&1 || continue
    major=$("$candidate" -dumpversion | cut -d . -f 1)
    if [ "$major" -ge 19 ]; then clang=$(command -v "$candidate"); break; fi
  done
fi
[ -n "$clang" ] || { echo "The runner window needs clang 19 or newer" >&2; exit 1; }

# Blood leaves out what it has no headers for, and such a window cannot open.
missing=
for header in wayland-client.h xkbcommon/xkbcommon.h xcb/xcb.h xcb/randr.h harfbuzz/hb.h fontconfig/fontconfig.h freetype2/ft2build.h; do
  printf '#include <%s>\n' "$header" | "$clang" -fsyntax-only -I/usr/include/freetype2 -I/usr/include/harfbuzz -x c - 2>/dev/null ||
    missing="$missing $header"
done
if [ -n "$missing" ]; then
  echo "The runner window needs these headers:$missing" >&2
  echo "Debian and Ubuntu: apt-get install libwayland-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev libharfbuzz-dev libfontconfig-dev libfreetype-dev" >&2
  exit 1
fi

if [ ! -f "$prefix/include/webgpu/wgpu.h" ] || [ ! -f "$prefix/lib/libwgpu_native.so" ]; then
  echo "The runner window needs wgpu-native $version: sudo sh scripts/linux-ui.sh install" >&2
  exit 1
fi

# An installed window finds the library in lib/native, where package.sh puts it.
root=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$root/.local"
cat >"$root/.local/linux-cc" <<EOF
#!/bin/sh
exec "$clang" -Wno-unused-command-line-argument -DUI_LINUX_HAS_WGPU=1 '-Wl,-rpath,\$ORIGIN/../lib/native' "\$@"
EOF
chmod +x "$root/.local/linux-cc"
echo "$root/.local/linux-cc"
