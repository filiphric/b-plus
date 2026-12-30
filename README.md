<img src="assets/icon.svg" width="64" height="64" alt="">

# b-plus

Created in [T3 Code](https://t3.codes).

Browser automation and end-to-end tests over WebDriver BiDi, written in Blood. One
install gives you:

- the [command line](#command-line), to drive a browser from the shell,
- the [test runner](#test-your-app),
- the [test runner window](#test-runner-window), to watch and step through tests,
- an [agent skill](#agent-skill) that teaches coding agents to use all three.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/filiphric/b-plus/main/install.sh | sh
```

or `npm install -g bplus-cli`. Either way the command is `b-plus`,
or `bp` for short.

b-plus runs on macOS with Apple silicon and on Linux (x86-64 and arm64). Your tests
are Blood programs, so building them needs clang and git: `xcode-select --install`
on macOS, your package manager on Linux. The install script adds Blood if you don't
have it; after `npm install`, add it with
`curl -fsSL https://blood-lang.org/install.sh | BLOOD_VERSION=0.0.22 sh`.
`b-plus doctor` says what is missing.

## Test your app

```bash
b-plus init    # creates e2e/ with a config and an example test
b-plus test    # builds and runs it, downloading Chrome the first time
```

A function in `e2e/tests/` that takes an `e2e.Suite` declares tests:

```blood
namespace tests

pub fn todos(mut t: e2e.Suite) needs { e2e.Test } {
    t.test("adds a todo") { page => try {
        page.goto("/")?
        add(mut page, "buy milk")?
        page.expect_count("getByRole('listitem')", 1)?
    } }
}

// There are no hooks or fixtures. Shared steps go in a function.
fn add(mut page: e2e.Page, text: str) needs { e2e.Test } fails { bplus.Error } {
    page.fill("getByPlaceholder('What needs doing?')", text)?
    page.click("getByRole('button', { name: 'Add' })")?
}
```

Each test runs in a new tab with its own cookies and storage. Actions wait for their
element, and assertions watch the page until they hold or time out. A target is CSS,
XPath, `text=...` or a locator such as `getByRole(...)`, and must match one element.
`t.only` and `t.skip` work as in Playwright.

| Command | Runs |
|---|---|
| `b-plus test` | everything |
| `b-plus test todos` | tests whose file path or "suite › title" contains `todos` |
| `b-plus test -g "adds a"` | tests whose "suite › title" contains the text |
| `b-plus test --list` | nothing, it lists the tests |
| `b-plus test --headed` | with the browser visible |
| `b-plus test --ui` | from the [test runner window](#test-runner-window) (macOS) |
| `b-plus test --trace` | and records every step, for `b-plus show-trace` |
| `b-plus test --workers=4` | four suite functions at a time |

A failed test leaves a screenshot in `test-results/`.

### Settings

`e2e/b-plus.toml`. All of them are optional.

```toml
base_url = "http://localhost:3000"
workers = 4               # default: half the CPU cores
timeout = 30              # seconds per test
action_timeout = 5        # seconds per action or assertion
viewport = "1280x720"
headed = false

[web_server]              # started before the tests
command = "npm run dev"
url = "http://localhost:3000"
cwd = ".."                # relative to this file
timeout = 60              # seconds to wait for url
```

### The page

| | |
|---|---|
| Navigate | `goto`, `reload`, `go_back`, `go_forward`, `set_content` |
| Act | `click`, `dblclick`, `right_click`, `fill`, `type_text`, `press`, `hover`, `check`, `uncheck`, `select_option`, `upload`, `drag`, `accept_dialog`, `dismiss_dialog` |
| Assert | `expect_visible`, `expect_hidden`, `expect_text`, `expect_contains`, `expect_value`, `expect_count`, `expect_checked`, `expect_enabled`, `expect_url`, `expect_title`, `expect_js` |
| Read | `text`, `value`, `url`, `title`, `eval`, `screenshot` |
| Network and window | `route`, `abort_requests`, `set_viewport` |

`page.bidi` is the client underneath, for everything else.

## Command line

`b-plus` also drives a browser from the shell, much like
[playwright-cli](https://github.com/microsoft/playwright-cli): the same command
names, a page snapshot with element refs, and named sessions. It talks to Chrome or
Firefox.

```bash
b-plus open https://example.com
b-plus snapshot
b-plus click e3
b-plus close
```

`open` starts a session process that keeps the browser, and later commands reach
it over a Unix socket. `b-plus --help` lists every command, and
`b-plus install --skills` adds the [agent skill](#agent-skill).

### Differences from playwright-cli

- The code printed after each action is Blood, not JavaScript.
- After an action, b-plus waits two animation frames, then for any navigation the
  action started and, for up to 2 seconds, the fetches, scripts and styles it
  requested. It does not wait a fixed time.
- Downloads go to `.b-plus-cli/downloads` in the directory you ran `open` from.
- Not implemented: `attach`, `detach`, `drop`, media emulation, `run-code`,
  recording, tracing, video, the dashboard and debugger commands,
  `generate-locator`, `highlight`, WebMCP, and WebKit.
- Firefox (tried with 131) can't read request or response bodies or perform
  HTML5 drag and drop, and does not announce downloads.

## Test runner window

```bash
b-plus test --ui      # run tests from the window; filters work, as in b-plus test
b-plus show-trace     # look at the last `b-plus test --trace`
```

A native window written in Blood, on macOS: tests on the left, the page in the
middle, the steps of the chosen test on the right. The pulse at the bottom has a bar
for every step of the run. A tall one took long, a red one failed.

- Run everything, or point at a test or a suite and press its red button. A run from
  the window compiles the tests first, so it picks up your edits.
- Point at a step to see the page before and after it, with the element it used
  marked. Click to pin it.
- Point along the pulse to skim the run, drag to move through it, or press play.
- After a failed run the window is at the step that broke. A click on the score goes
  to the next failure.
- Requests and console messages of the test are below the page. Click one to read all
  of it.
- `?` lists the keyboard shortcuts.

The last ten runs stay in `e2e/.b-plus/runs`, and the Runs tab opens them again. A
recording holds pictures of the page and the text your tests type, including
passwords, so look before you share one.

Recording takes pictures around each command, so don't time recorded runs. The 18 demo
tests took 4.3 s without a recorder and 12.3 s with one, browser start not included
(median of 3, Chrome 159, pictures at 2x).

## Agent skill

[skills/b-plus](skills/b-plus/SKILL.md) teaches coding agents to install b-plus,
drive pages, and write and debug tests. Add it to a project:

```bash
b-plus install --skills           # into .claude/skills/b-plus
b-plus install --skills=agents    # into .agents/skills/b-plus
```

It is a short `SKILL.md` with references for the command line, tests and the window.

## Working on b-plus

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

### The window with demo tests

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

## License

[MIT](LICENSE). The accessibility scripts in `bplus/aria.blood` and
`cli/snapshot.blood` are partly adapted from
[Playwright](https://github.com/microsoft/playwright), and those parts stay under
[Apache 2.0](third_party/playwright/LICENSE) with its
[notice](third_party/playwright/NOTICE).
