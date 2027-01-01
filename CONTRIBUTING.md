# Working on b-plus

| Directory | Holds |
|---|---|
| `bplus/` | the WebDriver BiDi client and locators |
| `cli/` | the `b-plus` program: browser commands, test runner, results page, installer |
| `e2e/` | the test API, `e2e.Suite` and `e2e.Page` |
| `trace/`, `recorder/` | the recording format, and recording a run |
| `viewer/` | the test runner window, `b-plus-ui` |
| `skills/` | the agent skill, shipped with every install |
| `acceptance/` | tests of b-plus written with b-plus, run in real browsers |
| `demo/` | tests of a workshop app, for working on the window |
| `scripts/`, `install.sh`, `install.ps1` | packaging and installation |

`cli/skill_tests.blood` fails when a command or a `page` method is missing from the
skill, or when the skill shows a command that does not parse.

```bash
npm run build          # CLI and the runner window
npm run build:ui       # just the window
npm test
npm run lint
npm run install:local  # install this checkout via install.sh
npm run dist           # release archive for this machine
npm run package        # assemble dist/npm from the archives in dist/
```

The root package is private. Build commands use $BLOOD or an installed
compiler and fetch Blood 0.0.30 if missing. To test the distributable,
run `npm pack ./dist/npm` after packaging and install the tarball in a
separate project.

On Linux, the window needs Clang 19 or newer, some headers and wgpu-native.
`sh scripts/linux-ui.sh` says what is missing, and `sudo sh scripts/linux-ui.sh install`
puts wgpu-native in `/usr/local`. A machine without a display can show it with `xvfb-run`.

On Windows, run the same scripts from Git Bash, such as `sh scripts/dev.sh build`, with
Blood 0.0.30, LLVM and the Visual Studio Build Tools installed. The
[README](README.md#standalone-installation) has the commands. Blood does not fetch the
release a workspace asks for there.

Pushing a `v*` tag runs `.github/workflows/release.yml`, which builds the archives,
makes a GitHub release and, when the repository has an `NPM_TOKEN` secret, publishes
the npm package. Until there is a release, the curl line builds from the main branch.

## Tests in real browsers

`npm test` runs without a browser. `acceptance/` is a b-plus project that uses every
locator, action, assertion, network and emulation method on a small site:

```bash
npm run build
cd acceptance
../bin/b-plus test
../bin/b-plus test --browser=firefox                            # the installed Firefox
BPLUS_FIREFOX=/path/to/firefox ../bin/b-plus test --browser=firefox
```

Run both after a change to `bplus/` or `e2e/`, and add a test there for a new method. A
test that one browser cannot do says so with `page.browser()`. The site is served by
Python on port 4179.

## The window with demo tests

```bash
npm run demo        # builds, prepares the workshop app and opens the window
npm run demo:setup  # prepare without opening the window
```

The demo drives the window without the test framework. Its program passes the tests to
`recorder.Job.run` and wraps every command, and `scripts/ui.sh` starts the app,
ChromeDriver and `bin/b-plus-ui -- bin/demo ...`. [demo/main.blood](demo/main.blood)
is the example:

```blood
rec.step(mut page, recorder.Step { name: "click", message: "save", target: "#save", pointer: true }) {
    mut p => try p.click("#save")
}?
```

The window shows the name and the message, and marks what `target` finds. A step of
kind `.Assert` shows only its message, where `**` marks names and values:
`**save** is gone`.

## Behavior worth knowing

- `b-plus open` starts a session process that keeps the browser. Later commands reach
  it over a Unix socket.
- After an action, b-plus waits two animation frames, then for any navigation the
  action started and, for up to 2 seconds, the fetches, scripts and styles it
  requested. It does not wait a fixed time.
- Downloads go to `.b-plus-cli/downloads` in the directory you ran `open` from.
- `b-plus test` starts two browsers at a time, and more only while suites wait. Workers
  take suites from a directory in `.b-plus/`, where making `suite-3` claims the third.
- Chrome leaves its profile and a socket in the temporary folder. `b-plus test` gives
  each run a `/tmp/b-plus-*` folder for them and removes it at the end.
- Recording takes pictures around each command, so don't time recorded runs. The 18
  demo tests took 4.3 s without a recorder and 12.3 s with one, browser start not
  included (median of 3, Chrome 159, pictures at 2x).
