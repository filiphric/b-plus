#!/usr/bin/env bash
# Open the viewer with the demo tests. Starts the workshop app and ChromeDriver
# on free local ports and stops both when the window closes. Arguments go to
# b-plus-ui, for example a trace directory to open.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
bin=${BPLUS_DEMO_BIN:-$root/bin}
cd "${BPLUS_DEMO_HOME:-$root}"
app=.local/app
runs=.b-plus-ui
work=.local/ui
[[ -x "$bin/b-plus-ui" && -x "$bin/demo" && -d $app/node_modules ]] || { echo 'Run npm run demo:setup first' >&2; exit 1; }
grep -q "app.listen(SERVER, 'localhost');" "$app/backend/index.ts"

browser=${BPLUS_CHROME:-}
driver=${BPLUS_CHROMEDRIVER:-}
if [[ -z $browser || -z $driver ]]; then
  # The newest download of `b-plus install-browser`.
  if [[ $(uname -s) == Darwin ]]; then cache=$HOME/Library/Caches/b-plus; else cache=${XDG_CACHE_HOME:-$HOME/.cache}/b-plus; fi
  driver=$(find -H "${BPLUS_CACHE_DIR:-$cache}/browsers" -path '*/[0-9]*/chromedriver-*/chromedriver' -type f 2>/dev/null | sort -V | tail -1 || true)
  browser=$(find "${driver%/chromedriver-*}" -path '*/chrome-*' -type f \( -name 'Google Chrome for Testing' -o -name chrome \) -print -quit 2>/dev/null || true)
fi
[[ -x $browser && -x $driver ]] || { echo 'No browser. Run npm run demo:setup, or set BPLUS_CHROME and BPLUS_CHROMEDRIVER' >&2; exit 1; }

# The tests reset the database of the app, so only one run may use it.
lock=.local/fixture.lock
if ! mkdir "$lock" 2>/dev/null; then
  if kill -0 "$(cat "$lock/pid" 2>/dev/null || echo 0)" 2>/dev/null; then echo 'The workshop app is already in use' >&2; exit 1; fi
fi
echo $$ >"$lock/pid"

fixture=$app/public/__bplus-fixture.html
remote=none
app_pid=
driver_pid=
ui_pid=
stop() {
  if [[ -n $1 ]]; then kill "$1" 2>/dev/null || true; wait "$1" 2>/dev/null || true; fi
}
cleanup() {
  trap '' INT TERM HUP
  if [[ -n $ui_pid ]]; then pkill -P "$ui_pid" 2>/dev/null || true; fi
  stop "$ui_pid"
  # Browsers of runs that were cut short.
  for file in "$runs"/*/session; do
    if [[ -f $file && $(cat "$file") == "$remote"/* ]]; then
      curl -fsS --max-time 10 -X DELETE "$(cat "$file")" >/dev/null 2>&1 || true
      rm -f "$file"
    fi
  done
  if [[ -n $driver_pid ]]; then pkill -P "$driver_pid" 2>/dev/null || true; fi
  stop "$driver_pid"
  stop "$app_pid"
  rm -f "$fixture"
  rm -rf "$lock"
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP
mkdir -p "$work"
echo '<!doctype html><title>b-plus fixture</title>' >"$fixture"

listens() { lsof -nP -iTCP:"$1" -sTCP:LISTEN "${@:2}" >/dev/null 2>&1; }
while :; do
  port=$((17000 + RANDOM % 4000))
  if ! listens $port && ! listens $((port + 1)) && ! listens $((port + 2)); then break; fi
done
base=http://127.0.0.1:$port
remote=http://127.0.0.1:$((port + 2))
(cd "$app" && APP=$port SERVER=$((port + 1)) exec ./node_modules/.bin/vite --host 127.0.0.1 --strictPort) </dev/null >"$work/app.log" 2>&1 &
app_pid=$!
"$driver" --port=$((port + 2)) </dev/null >"$work/driver.log" 2>&1 &
driver_pid=$!
for _ in {1..150}; do
  kill -0 "$app_pid" "$driver_pid" || { cat "$work/app.log" "$work/driver.log" >&2; exit 1; }
  if curl -fsS --max-time 2 "$remote/status" >/dev/null 2>&1 &&
    curl -fsS --max-time 2 -H 'Accept: application/json' "$base/api/boards" 2>/dev/null | jq -e 'type == "array"' >/dev/null; then break; fi
  sleep .1
done
# Never let the tests reset an unrelated local server.
listens $port -a -p "$app_pid" && listens $((port + 1)) -a -p "$app_pid" || { echo 'The workshop app did not start' >&2; exit 1; }

# What b-plus passes to Chrome on Linux: containers have a small /dev/shm, and its
# sandbox refuses root.
extra=()
if [[ $(uname -s) == Linux ]]; then
  extra+=(--disable-dev-shm-usage)
  if [[ $(id -u) == 0 ]]; then extra+=(--no-sandbox); fi
fi
jq -n --arg browser "$browser" --arg extra "${extra[*]-}" '{capabilities: {alwaysMatch: {browserName: "chrome", webSocketUrl: true, "goog:chromeOptions": {
  binary: $browser,
  prefs: {credentials_enable_service: false, "profile.password_manager_enabled": false},
  args: (["--headless", "--window-size=1280,900", "--force-device-scale-factor=2", "--disable-background-networking", "--no-first-run"] + ($extra | split(" ")))}}}}' >"$work/caps.json"
# GNOME draws no title bar on a Wayland window, so there it opens through X11.
case ${XDG_CURRENT_DESKTOP:-} in *GNOME*) if [[ -n ${DISPLAY:-} ]]; then unset WAYLAND_DISPLAY; fi ;; esac
# In the background, so that a signal reaches this script right away.
"$bin/b-plus-ui" --runs "$runs" "$@" -- "$bin/demo" --driver "$remote" --app "$base/" --caps "$work/caps.json" &
ui_pid=$!
wait "$ui_pid"
ui_pid=
