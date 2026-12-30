#!/bin/sh
# Install b-plus: browser automation and end-to-end tests over WebDriver BiDi.
#
#   curl -fsSL https://raw.githubusercontent.com/filiphric/b-plus/main/install.sh | sh
#
# In a checkout, ./install.sh builds and installs that source.
#
#   B_PLUS_HOME            where to install (default: ~/.b-plus)
#   B_PLUS_VERSION         a release such as 0.1.0 (default: the latest)
#   B_PLUS_ARCHIVE         a release archive to install, a file or a URL
#   B_PLUS_NO_MODIFY_PATH  set to 1 to leave shell startup files alone
set -eu

BLOOD_RELEASE=0.0.22
REPO=${B_PLUS_REPO:-filiphric/b-plus}
GITHUB=${B_PLUS_GITHUB:-https://github.com}

say() { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }
has() { command -v "$1" >/dev/null 2>&1; }
fetch() { curl -fsSL --retry 2 -o "$2" "$1"; }

detect_platform() {
  case "$(uname -s)" in
    Darwin) os=darwin ;;
    Linux) os=linux ;;
    *) die "b-plus runs on macOS and Linux" ;;
  esac
  case "$(uname -m)" in
    arm64 | aarch64) arch=arm64 ;;
    x86_64 | amd64) arch=x64 ;;
    *) die "b-plus has no build for $(uname -m)" ;;
  esac
  [ "$os-$arch" != darwin-x64 ] || die "Blood, the language b-plus is built in, has no Intel Mac compiler yet"
}

find_blood() {
  if has blood; then
    command -v blood
  elif [ -x "$HOME/.blood/bin/blood" ]; then
    printf '%s\n' "$HOME/.blood/bin/blood"
  fi
}

# Tests are Blood programs, so b-plus needs its compiler.
install_blood() {
  blood=$(find_blood)
  [ -z "$blood" ] || return 0
  say "Installing Blood $BLOOD_RELEASE, which compiles your tests (https://blood-lang.org)..."
  curl -fsSL https://blood-lang.org/install.sh | BLOOD_VERSION=$BLOOD_RELEASE sh
  blood=$(find_blood)
  [ -n "$blood" ] || die "the Blood installer did not leave a compiler in $HOME/.blood/bin"
}

# Tests are compiled with clang, and Blood fetches their packages with git.
check_tools() {
  if [ "$os" = darwin ]; then
    xcode-select -p >/dev/null 2>&1 || warn "tests need the Xcode command line tools: xcode-select --install"
  else
    has clang || warn "tests need clang 16 or newer: install it with your package manager"
    has git || warn "tests need git: install it with your package manager"
    has unzip || warn "downloading Chrome needs unzip: install it with your package manager"
  fi
}

# Lay out an installable tree in $2 from the source in $1.
build_from() {
  say "Building b-plus from $1..."
  has git || die "git is needed to build b-plus from source"
  (cd "$1" && "$blood" pkg fetch && "$blood" build bpcli.main -o bin/b-plus)
  if [ "$os" = darwin ]; then
    (cd "$1" && "$blood" build viewer.main -o bin/b-plus-ui) ||
      warn "the test runner window did not build, so b-plus test --ui will not work"
  fi
  sh "$1/scripts/package.sh" "$2"
}

unpack() {
  mkdir -p "$2"
  tar -xzf "$1" -C "$2" --strip-components 1
  [ -x "$2/bin/b-plus" ] && [ -f "$2/VERSION" ] || die "$1 is not a b-plus release"
}

# Put VERSION, bin/ and lib/ in $stage.
stage_files() {
  archive=$tmp/b-plus.tar.gz
  if [ -n "${B_PLUS_ARCHIVE:-}" ]; then
    case $B_PLUS_ARCHIVE in
      http://* | https://*) fetch "$B_PLUS_ARCHIVE" "$archive" || die "cannot download $B_PLUS_ARCHIVE" ;;
      *) cp "$B_PLUS_ARCHIVE" "$archive" ;;
    esac
    unpack "$archive" "$stage"
    return
  fi
  if [ -n "$checkout" ]; then
    build_from "$checkout" "$stage"
    return
  fi
  releases=$GITHUB/$REPO/releases
  if [ -n "${B_PLUS_VERSION:-}" ]; then
    url=$releases/download/v$B_PLUS_VERSION/b-plus-$os-$arch.tar.gz
  else
    url=$releases/latest/download/b-plus-$os-$arch.tar.gz
  fi
  if fetch "$url" "$archive" 2>/dev/null; then
    say "Downloaded $url"
    unpack "$archive" "$stage"
    return
  fi
  [ -z "${B_PLUS_VERSION:-}" ] || die "there is no b-plus $B_PLUS_VERSION for $os-$arch"
  say "There is no release for $os-$arch yet, so building from source."
  fetch "$GITHUB/$REPO/archive/refs/heads/main.tar.gz" "$tmp/source.tar.gz" ||
    die "cannot download the source of $REPO"
  mkdir "$tmp/source"
  tar -xzf "$tmp/source.tar.gz" -C "$tmp/source" --strip-components 1
  build_from "$tmp/source" "$stage"
}

# Move the new version into place and point bin/ at it.
activate() {
  version=$(cat "$stage/VERSION")
  [ -n "$version" ] || die "the release names no version"
  dest=$home/versions/$version
  mkdir -p "$home/versions" "$home/bin"
  rm -rf "$dest"
  mv "$stage" "$dest"
  ln -sf "$dest/bin/b-plus" "$home/bin/b-plus"
  rm -f "$home/bin/b-plus-ui"
  if [ -x "$dest/bin/b-plus-ui" ]; then ln -s "$dest/bin/b-plus-ui" "$home/bin/b-plus-ui"; fi
  for old in "$home"/versions/*; do
    [ "$old" = "$dest" ] || rm -rf "$old"
  done
}

add_to_path() {
  bin=$home/bin
  case ":$PATH:" in *":$bin:"*) return 0 ;; esac
  case $bin in
    "$HOME"/*) shown="\$HOME/${bin#"$HOME"/}" ;;
    *) shown=$bin ;;
  esac
  line="export PATH=\"$shown:\$PATH\""
  case $(basename "${SHELL:-sh}") in
    zsh) rc=${ZDOTDIR:-$HOME}/.zshrc ;;
    bash) if [ "$os" = darwin ]; then rc=$HOME/.bash_profile; else rc=$HOME/.bashrc; fi ;;
    fish)
      rc=$HOME/.config/fish/config.fish
      line="fish_add_path \"$shown\""
      ;;
    *) rc=$HOME/.profile ;;
  esac
  if [ "${B_PLUS_NO_MODIFY_PATH:-}" = 1 ]; then
    say "Add b-plus to your PATH:  $line"
  elif grep -qsF "$shown" "$rc"; then
    say "Open a new terminal to get b-plus on your PATH."
  else
    mkdir -p "$(dirname "$rc")"
    printf '\n# b-plus\n%s\n' "$line" >>"$rc"
    say "Added b-plus to your PATH in $rc. Open a new terminal, or run:  $line"
  fi
}

# Everything happens in main, so a download cut short runs nothing.
main() {
  detect_platform
  has curl || die "curl is needed"
  home=${B_PLUS_HOME:-$HOME/.b-plus}
  case $home in /*) ;; *) home=$PWD/$home ;; esac
  [ "$home" != / ] || die "B_PLUS_HOME cannot be /"
  checkout=
  case $0 in
    *install.sh)
      dir=$(cd "$(dirname "$0")" && pwd)
      if [ -f "$dir/cli/main.blood" ]; then checkout=$dir; fi
      ;;
  esac
  check_tools
  install_blood
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  stage=$tmp/stage
  stage_files
  activate
  say ""
  say "b-plus $version is installed in $home"
  say ""
  say "  b-plus init               set up end-to-end tests in ./e2e"
  say "  b-plus test               run them (downloads Chrome the first time)"
  say "  b-plus open <url>         drive a browser from the shell"
  say "  b-plus install --skills   add the agent skill to a project"
  say ""
  add_to_path
}

main "$@"
