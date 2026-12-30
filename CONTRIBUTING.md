# Working on b-plus

| Directory | Holds |
|---|---|
| `bplus/` | the WebDriver BiDi client and locators |
| `cli/` | the `b-plus` program: browser commands, test runner, installer |
| `e2e/` | the test API, `e2e.Suite` and `e2e.Page` |
| `trace/`, `recorder/` | the recording format, and recording a run |
| `viewer/` | the test runner window, `b-plus-ui` |
| `skills/` | the agent skill, shipped with every install |
| `demo/` | tests of a workshop app, for working on the window |
| `scripts/`, `install.sh` | packaging and installation |

`cli/skill_tests.blood` fails when a command or a `page` method is missing from the
skill, or when the skill shows a command that does not parse.

```bash
make            # builds bin/b-plus, needs Blood 0.0.22
make test lint
make install    # into ~/.local
make dist       # a release archive in dist/
./install.sh    # installs this checkout the way the curl line does
```

Pushing a `v*` tag runs `.github/workflows/release.yml`, which builds the archives,
makes a GitHub release and, when the repository has an `NPM_TOKEN` secret, publishes
the npm package. Until there is a release, the curl line builds from the main branch.

## The window with demo tests

```bash
make ui-setup    # once: builds, then gets Chrome, ChromeDriver and a demo app
make ui          # opens the window with the demo tests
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
- Recording takes pictures around each command, so don't time recorded runs. The 18
  demo tests took 4.3 s without a recorder and 12.3 s with one, browser start not
  included (median of 3, Chrome 159, pictures at 2x).
