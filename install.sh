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

BLOOD_RELEASE=0.0.25
REPO=${B_PLUS_REPO:-filiphric/b-plus}
GITHUB=${B_PLUS_GITHUB:-https://github.com}

say() { printf '%s\n' "$*"; }
has() { command -v "$1" >/dev/null 2>&1; }

# How the install looks. On a terminal: a logo, and one line that shows progress
# and is replaced by the step it finished. Anywhere else, such as a CI log: plain
# lines. The output of the tools underneath goes to $log, shown when one fails.
# As in the test runner window, + is done, - is not, and red is the only color.
setup_output() {
  fancy= red= redbg= dim= bold= off= bar_width=24 cols=80
  [ -t 1 ] && [ "${TERM:-dumb}" != dumb ] || return 0
  fancy=1
  cols=$({ stty size </dev/tty | cut -d ' ' -f 2; } 2>/dev/null) || cols=80
  case $cols in '' | 0 | *[!0-9]*) cols=80 ;; esac
  # Room for the label and the numbers, so that the line never wraps.
  [ "$cols" -ge 76 ] || bar_width=$((cols - 52))
  [ "$bar_width" -ge 0 ] || bar_width=0
  [ -z "${NO_COLOR:-}" ] || return 0
  esc=$(printf '\033')
  bold="$esc[1m" dim="$esc[2m" off="$esc[0m"
  case ${COLORTERM:-}:$TERM in
    truecolor:* | 24bit:*) red="$esc[38;2;229;19;43m" redbg="$esc[48;2;229;19;43m" ;;
    *256color*) red="$esc[38;5;160m" redbg="$esc[48;5;160m" ;;
    *) red="$esc[31m" redbg="$esc[41m" ;;
  esac
}

# assets/icon.svg in half blocks. The braces matter: outside a UTF-8 locale the sh
# of macOS takes the bytes of a block for more of the variable's name.
logo() {
  if [ -z "$fancy" ]; then
    say "Installing b-plus"
    return
  fi
  say ""
  say "     ███████▄"
  if [ -n "$redbg" ]; then say "     ${redbg}▀▀${off}    ▀██"; else say "     ██    ▀██"; fi
  say "     ${red}██${off}    ▄██    ${bold}b-plus${off}"
  say "  ${red}████████${off}███     ${dim}browser automation${off}"
  say "     ${red}██${off}    ▀██    ${dim}and end-to-end tests${off}"
  if [ -n "$redbg" ]; then say "     ${redbg}▄▄${off}    ▄██"; else say "     ██    ▄██"; fi
  say "     ███████▀"
  say ""
}

clear_line() { [ -z "$fancy" ] || printf '\r\033[K'; }
done_step() { clear_line; say "  $red+$off $1${2:+  $dim$2$off}"; }
missing() { say "  $red-$off $*"; }
die() {
  clear_line
  printf '  %s-%s %s\n' "$red" "$off" "$*" >&2
  exit 1
}
# die, after what the failed tool printed.
die_with_log() {
  clear_line
  printf '  %s-%s %s\n' "$red" "$off" "$*" >&2
  if [ -s "$log" ]; then
    printf '\n' >&2
    tail -n 20 "$log" | sed 's/^/    /' >&2
  fi
  exit 1
}

repeat() {
  repeated= n=$2
  while [ "$n" -gt 0 ]; do repeated=$repeated$1 n=$((n - 1)); done
}

megabytes() { printf '%s.%s' $(($1 / 1000000)) $(($1 % 1000000 / 100000)); }

# draw LABEL HAVE TOTAL FRAME: a bar, or a block that wanders while TOTAL is 0.
draw() {
  if [ "$3" -gt 0 ]; then
    have=$2
    [ "$have" -le "$3" ] || have=$3
    before=0 filled=$((have * bar_width / $3))
    numbers="$((have * 100 / $3))%  $(megabytes "$have") of $(megabytes "$3") MB"
  else
    filled=$((bar_width / 4)) span=$((bar_width - bar_width / 4)) numbers=
    before=0
    if [ "$span" -gt 0 ]; then
      before=$(($4 % (span * 2)))
      [ "$before" -le "$span" ] || before=$((span * 2 - before))
    fi
  fi
  repeat ─ "$before"; head=$repeated
  repeat ━ "$filled"; body=$repeated
  repeat ─ $((bar_width - before - filled)); rest=$repeated
  printf '\r\033[K  %-24s %s%s%s%s%s%s%s%s  %s' "$1" \
    "$dim" "$head" "$off" "$red" "$body" "$off" "$dim" "$rest$off" "$numbers"
}

# follow LABEL [FILE HEADERS]: show progress until the job $job ends, and return
# its status. With a file it is a download, whose size curl notes in HEADERS.
follow() {
  if [ -z "$fancy" ]; then
    say "  $1..."
  else
    printf '\033[?25l'
    frame=0 size=0 total=0
    while kill -0 "$job" 2>/dev/null; do
      if [ -n "${2:-}" ]; then
        if [ "$total" = 0 ] && [ -f "$3" ]; then
          total=$(tr -d '\r' <"$3" | awk 'tolower($1) == "content-length:" { n = $2 } END { printf "%d", n }')
        fi
        if [ -f "$2" ]; then size=$(($(wc -c <"$2"))); fi
      fi
      draw "$1" "$size" "$total" "$frame"
      frame=$((frame + 1))
      sleep 0.1 2>/dev/null || sleep 1
    done
  fi
  status=0
  wait "$job" || status=$?
  job=
  if [ -n "$fancy" ]; then printf '\r\033[K\033[?25h'; fi
  return "$status"
}

# run LABEL COMMAND...: with progress, and its output kept in $log.
run() {
  label=$1
  shift
  "$@" </dev/null >"$log" 2>&1 &
  job=$!
  follow "$label"
}

# download LABEL URL FILE
download() {
  rm -f "$3" "$tmp/headers"
  curl -fsSL --retry 2 -D "$tmp/headers" -o "$3" "$2" </dev/null >"$log" 2>&1 &
  job=$!
  follow "$1" "$3" "$tmp/headers"
}

kill_tree() {
  for child in $(pgrep -P "$1" 2>/dev/null); do kill_tree "$child"; done
  kill "$1" 2>/dev/null || true
}

# Background jobs ignore Ctrl+C, so stop the one that runs.
cleanup() {
  [ -z "$job" ] || kill_tree "$job"
  if [ -n "$fancy" ]; then printf '\033[?25h'; fi
  rm -rf "$tmp"
}

detect_platform() {
  case "$(uname -s)" in
    Darwin) os=darwin ;;
    Linux) os=linux ;;
    MINGW* | MSYS* | CYGWIN*) die "On Windows, install b-plus from PowerShell: irm https://raw.githubusercontent.com/$REPO/main/install.ps1 | iex" ;;
    *) die "b-plus runs on macOS, Linux and Windows" ;;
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
  if [ -n "$blood" ]; then
    done_step "Blood compiler" "already installed"
    return
  fi
  curl -fsSL --retry 2 -o "$tmp/blood.sh" https://blood-lang.org/install.sh 2>"$log" ||
    die_with_log "cannot download the Blood installer"
  # Its installer downloads without showing progress, so hand it the archive. It
  # verifies the checksum, and downloads by itself if this did not work.
  case $os-$arch in
    darwin-arm64) host=macos-arm64 ;;
    linux-x64) host=linux-x86_64 ;;
    *) host=linux-arm64 ;;
  esac
  release=https://github.com/anomalyco/blood/releases/download/v$BLOOD_RELEASE
  package=$tmp/blood-$BLOOD_RELEASE-$host.tar.gz
  sums=$tmp/blood-sums.txt
  set -- --version "$BLOOD_RELEASE"
  if curl -fsSL --retry 2 -o "$sums" "$release/SHA256SUMS.txt" 2>/dev/null &&
    download "Downloading Blood" "$release/${package##*/}" "$package"; then
    set -- "$@" --archive "$package" --checksums "$sums"
  fi
  run "Installing Blood" sh "$tmp/blood.sh" "$@" || die_with_log "Blood, which compiles your tests, did not install"
  rm -f "$package"
  blood=$(find_blood)
  [ -n "$blood" ] || die_with_log "the Blood installer did not leave a compiler in $HOME/.blood/bin"
  done_step "Blood compiler" "$BLOOD_RELEASE"
}

# Tests are compiled with clang, and Blood fetches their packages with git.
check_tools() {
  if [ "$os" = darwin ]; then
    xcode-select -p >/dev/null 2>&1 || missing "Tests need the Xcode command line tools: xcode-select --install"
  else
    has clang || missing "Tests need clang 16 or newer: install it with your package manager"
    has git || missing "Tests need git: install it with your package manager"
    has unzip || missing "Downloading Chrome needs unzip: install it with your package manager"
    # What the test runner window draws with. Servers and CI go without.
    if [ -x "$dest/bin/b-plus-ui" ]; then
      "$dest/bin/b-plus-ui" --help >"$log" 2>&1 || true
      library=$(sed -n 's/.*loading shared libraries: \([^:]*\):.*/\1/p' "$log")
      if [ -z "$library" ] && has ldconfig && ! ldconfig -p | grep -q 'libvulkan\.so\.1'; then library=libvulkan.so.1; fi
      if [ -n "$library" ]; then
        missing "b-plus test --ui needs $library. Debian and Ubuntu: sudo apt install libvulkan1 mesa-vulkan-drivers libwayland-client0 libxkbcommon0 libxcb-randr0 libharfbuzz0b libfontconfig1"
      fi
    fi
  fi
}

compile() { (cd "$1" && "$blood" pkg fetch && "$blood" build "$2" -o "$3"); }

# Lay out an installable tree in $2 from the source in $1.
build_from() {
  has git || die "git is needed to build b-plus from source"
  run "Building b-plus" compile "$1" bpcli.main bin/b-plus || die_with_log "b-plus did not build"
  window=1
  if [ "$os" = linux ]; then
    # It needs more than b-plus does, which this names when it is not there.
    if BLOOD_CC=$(sh "$1/scripts/linux-ui.sh" 2>"$log"); then
      export BLOOD_CC
    else
      window=
      missing "No test runner window (b-plus test --ui), because it cannot be built here:"
      sed 's/^/    /' "$log"
    fi
  fi
  if [ -n "$window" ]; then
    run "Building the test window" compile "$1" viewer.main bin/b-plus-ui ||
      missing "The test runner window did not build, so b-plus test --ui will not work"
  fi
  sh "$1/scripts/package.sh" "$2" >"$log" 2>&1 || die_with_log "b-plus could not be packaged"
}

unpack() {
  mkdir -p "$2"
  tar -xzf "$1" -C "$2" --strip-components 1 2>"$log" || die_with_log "cannot unpack $3"
  [ -x "$2/bin/b-plus" ] && [ -f "$2/VERSION" ] || die "$3 is not a b-plus release"
}

# Put VERSION, bin/ and lib/ in $stage.
stage_files() {
  archive=$tmp/b-plus.tar.gz
  if [ -n "${B_PLUS_ARCHIVE:-}" ]; then
    case $B_PLUS_ARCHIVE in
      http://* | https://*)
        download "Downloading b-plus" "$B_PLUS_ARCHIVE" "$archive" || die_with_log "cannot download $B_PLUS_ARCHIVE"
        ;;
      *) cp "$B_PLUS_ARCHIVE" "$archive" 2>"$log" || die_with_log "cannot read $B_PLUS_ARCHIVE" ;;
    esac
    unpack "$archive" "$stage" "$B_PLUS_ARCHIVE"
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
  if download "Downloading b-plus" "$url" "$archive"; then
    unpack "$archive" "$stage" "$url"
    return
  fi
  # 22 is an HTTP error, which some versions of curl call 56 over HTTP/2. After any
  # other, the source would not download either.
  case $status in 22 | 56) ;; *) die_with_log "cannot download b-plus" ;; esac
  [ -z "${B_PLUS_VERSION:-}" ] || die "there is no b-plus $B_PLUS_VERSION for $os-$arch"
  # There is no release for this platform yet, so build it.
  download "Downloading the source" "$GITHUB/$REPO/archive/refs/heads/main.tar.gz" "$tmp/source.tar.gz" ||
    die_with_log "cannot download the source of $REPO"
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
  # The short name, unless another program has it already.
  other=$(command -v bp || true)
  short=
  if [ -z "$other" ] || [ "$other" = "$home/bin/bp" ]; then
    ln -sf "$dest/bin/b-plus" "$home/bin/bp"
    short=1
  else
    rm -f "$home/bin/bp"
  fi
  for old in "$home"/versions/*; do
    [ "$old" = "$dest" ] || rm -rf "$old"
  done
}

add_to_path() {
  bin=$home/bin start=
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
    start="Add it to your PATH:"
    return
  fi
  start="Open a new terminal, or run:"
  if ! grep -qsF "$shown" "$rc"; then
    mkdir -p "$(dirname "$rc")"
    printf '\n# b-plus\n%s\n' "$line" >>"$rc"
    case $rc in "$HOME"/*) rc="~/${rc#"$HOME"/}" ;; esac
    done_step "Added to your PATH" "$rc"
  fi
}

hint() { printf '    %s%-25s%s %s%s%s\n' "$bold" "$1" "$off" "$dim" "$2" "$off"; }

# Everything happens in main, so a download cut short runs nothing.
main() {
  setup_output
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
  job=
  tmp=$(mktemp -d)
  log=$tmp/log
  stage=$tmp/stage
  trap cleanup EXIT
  trap 'say ""; exit 130' INT
  trap 'exit 143' TERM
  logo
  install_blood
  stage_files
  activate
  done_step "b-plus" "$version"
  add_to_path
  check_tools
  say ""
  if [ -n "$start" ]; then
    say "  $start"
    say ""
    say "    $line"
    say ""
    say "  Then, in your project:"
  else
    say "  In your project:"
  fi
  say ""
  hint "b-plus init" "set up end-to-end tests"
  hint "b-plus test" "run them (downloads Chrome the first time)"
  hint "b-plus open <url>" "drive a browser from the shell"
  hint "b-plus install --skills" "teach your coding agent b-plus"
  say ""
  if [ -n "$short" ]; then
    say "  ${bold}bp$off is short for b-plus."
  else
    say "  The short name bp is taken by $other, so only b-plus was added."
  fi
  say ""
}

main "$@"
