#!/bin/sh
set -eu
os=$(uname -s | tr '[:upper:]' '[:lower:]')
case $os in mingw* | msys*) os=windows ;; esac
arch=$(uname -m | sed 's/^x86_64$/x64/;s/^aarch64$/arm64/')
exe=
if [ "$os" = windows ]; then exe=.exe; fi
. ./scripts/compiler.sh
"$BLOOD" pkg fetch
mkdir -p bin
build() { "$BLOOD" build "$1.main" -o "bin/$2$exe"; }
window() {
  if [ "$os" = linux ]; then
    cc=$(sh scripts/linux-ui.sh)
    BLOOD_CC=$cc build viewer b-plus-ui
  else
    build viewer b-plus-ui
  fi
}
case $1 in
  test)
    # The window's tests are linked with it.
    if [ "$os" = linux ]; then BLOOD_CC=$(sh scripts/linux-ui.sh); export BLOOD_CC; fi
    "$BLOOD" test ;;
  lint)
    "$BLOOD" check
    "$BLOOD" lint bplus cli trace recorder e2e viewer demo ;;
  viewer) window ;;
  build|demo|dist)
    build bpcli b-plus
    window
    if [ "$1" != build ] && [ "$os" != windows ]; then build demo demo; fi
    if [ "$1" = dist ]; then
      name=b-plus-$os-$arch
      sh scripts/package.sh "dist/$name"
      if [ "$os" = windows ]; then
        # The tar of Windows writes zip files; the one of Git does not.
        "$SYSTEMROOT/System32/tar.exe" -a -cf "dist/$name.zip" -C dist "$name"
      else
        cp bin/demo "dist/$name/bin/"
        tar -czf "dist/$name.tar.gz" -C dist "$name"
      fi
    fi ;;
esac
