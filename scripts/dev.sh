#!/bin/sh
set -eu
os=$(uname -s | tr '[:upper:]' '[:lower:]')
arch=$(uname -m | sed 's/^x86_64$/x64/;s/^aarch64$/arm64/')
case $1 in
  demo|viewer) [ "$os" = darwin ] || { echo "The runner window requires macOS" >&2; exit 1; } ;;
esac
. ./scripts/compiler.sh
"$BLOOD" pkg fetch
mkdir -p bin
build() { "$BLOOD" build "$1.main" -o "bin/$2"; }
case $1 in
  test) "$BLOOD" test ;;
  lint)
    "$BLOOD" check
    "$BLOOD" lint bplus cli trace recorder e2e viewer demo ;;
  viewer) build viewer b-plus-ui ;;
  build|demo|dist)
    build bpcli b-plus
    if [ "$os" = darwin ]; then
      build viewer b-plus-ui
      if [ "$1" != build ]; then build demo demo; fi
    fi
    if [ "$1" = dist ]; then
      name=b-plus-$os-$arch
      sh scripts/package.sh "dist/$name"
      if [ "$os" = darwin ]; then cp bin/demo "dist/$name/bin/"; fi
      tar -czf "dist/$name.tar.gz" -C dist "$name"
    fi ;;
esac
