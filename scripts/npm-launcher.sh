#!/bin/sh
# The `b-plus` command of the npm package: run the build for this machine.
set -eu

# npm links the command into its bin directory, so follow the link home.
self=$0
while [ -h "$self" ]; do
  link=$(readlink "$self")
  case $link in
    /*) self=$link ;;
    *) self=$(dirname "$self")/$link ;;
  esac
done
here=$(cd "$(dirname "$self")/.." && pwd -P)

os=$(uname -s | tr '[:upper:]' '[:lower:]')
case $(uname -m) in
  arm64 | aarch64) arch=arm64 ;;
  x86_64 | amd64) arch=x64 ;;
  *) arch=$(uname -m) ;;
esac
binary=$here/vendor/$os-$arch/bin/b-plus
[ -x "$binary" ] || { echo "this b-plus package has no build for $os-$arch" >&2; exit 1; }
case ${1:-} in
  init|test) . "$here/bin/compiler.sh" ;;
  demo)
    if [ "${2:-}" = --help ]; then echo "Usage: bp demo [trace-directory]"; exit 0; fi
    shift
    export BPLUS_DEMO_BIN="${binary%/*}"
    if [ "$os" = darwin ]; then cache=$HOME/Library/Caches/b-plus; else cache=${XDG_CACHE_HOME:-$HOME/.cache}/b-plus; fi
    export BPLUS_DEMO_HOME="${BPLUS_CACHE_DIR:-$cache}/demo"
    mkdir -p "$BPLUS_DEMO_HOME"
    bash "$here/bin/setup.sh"
    exec bash "$here/bin/ui.sh" "$@" ;;
esac
exec "$binary" "$@"
