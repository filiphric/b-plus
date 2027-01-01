<img src="assets/icon.svg" width="64" height="64" alt="">

# b-plus

**The fastest test automation framework in the world.**

Test your web app, drive a browser from the terminal, and give your coding agent a
browser of its own with the [B+ CLI](#b-cli).

b-plus beat Playwright and Puppeteer in **60 out of 60 rounds** across two
Trello workloads in Chrome. On the 18-test suite, peak client memory was
**3 MiB** for b-plus and **192 MiB** for Playwright.
[See the benchmarks ↓](#benchmarks)

![The test runner window: tests on the left, the page with the used element marked in the middle, the steps of the test on the right](assets/window.png)

## Quick start

From your project directory, install b-plus and run the example tests.

```bash
npm install -D bplus-cli
npx bp init
npx bp test
```

On Apple Silicon Macs, the same package includes the native test runner.
Open it with **`npx bp test --ui`**. On Linux, use the terminal runner.

The npm launcher installs Blood 0.0.22 if missing when you first run
`init` or `test`. The first test run downloads Chrome and ChromeDriver.
You'll need git and clang. Run `npx bp doctor` to check your setup.

### Try the demo on macOS

```bash
npx bplus-cli demo
```

This npm command opens the runner with the Trello workshop tests. It needs
git, curl, unzip, jq and lsof. The first launch downloads the workshop app
and installs its dependencies in your user cache. Subsequent runs reuse them.

### Standalone installation

```bash
curl -fsSL https://raw.githubusercontent.com/filiphric/b-plus/main/install.sh | sh
```

<img src="assets/install.png" width="616" alt="B+ CLI installer showing the next commands to run">

The examples below use the standalone command `b-plus`. With a project
installation, use `npx bp` in its place. Both names work in npm scripts.

## Benchmarks

### Trello · 18 tests in Chrome

b-plus had the shortest median wall time (**3.79 s**) and lowest peak client
memory (**3 MiB**, excluding Chrome and ChromeDriver). After setup, WebdriverIO
ran the steps slightly faster (3.204 s vs. 3.233 s).

<img src="assets/benchmark-wall.png" width="49%" alt="Median client wall time in seconds. b-plus 3.79, WebdriverIO 4.02, Playwright 5.01, Puppeteer 5.35."> <img src="assets/benchmark-memory.png" width="49%" alt="Median peak client memory in MiB. b-plus 3, WebdriverIO 189.2, Playwright 192.1, Puppeteer 90.7.">

[All rounds](benchmarks/rounds.csv) · [Trello results](benchmarks/trello.json) · [80-card boards](benchmarks/boards.json)

### Full command · todo app

Median time from launch to exit, including browser startup and shutdown.
The 10-test run used defaults. For 50 tests we disabled Cypress’s typing delay.

<img src="assets/benchmark-command.png" width="49%" alt="10 tests with default settings. b-plus 2.241 s, Playwright 2.500 s, Cypress 4.515 s."> <img src="assets/benchmark-long.png" width="49%" alt="50 tests with Cypress typing delay disabled. b-plus 8.641 s, Playwright 8.771 s, Cypress 13.708 s.">

Both benchmarks used headless Chrome for Testing 159.0.8154.112 on an M4 Pro.
[Todo results](benchmarks/todo.csv)

### Existing Playwright suites

The experimental b-plus driver saved **7 min 37 s** in summed test time
across 2,264 tests both drivers passed in Zag, AFFiNE and BlockSuite.
This excludes 97 Playwright-only and 75 b-plus-only passes.
[Results by project](benchmarks/projects.json)

## What you can do

### Test your app

Tests read like the steps a person would take. They are written in
[Blood](https://blood-lang.org).

```blood
namespace tests

pub fn todos(mut t: e2e.Suite) needs { e2e.Test } {
    t.test("adds a todo") { page => try {
        page.goto("/")?
        page.fill("getByPlaceholder('What needs doing?')", "buy milk")?
        page.click("getByRole('button', { name: 'Add' })")?
        page.expect_text("getByRole('listitem')", "buy milk")?
    } }
}
```

- **No manual waits.** Actions wait for their element, and assertions retry until they
  hold.
- **Isolated and parallel.** Every test gets its own tab, cookies and storage, and
  suites run side by side.
- **Familiar locators.** `getByRole`, `getByLabel`, `getByTestId`, plain text, CSS or
  XPath, also inside iframes.
- **Assertions for more than text.** Attributes, classes, styles, accessibility trees and
  screenshots.
- **Control of the network.** Answer, change, delay, hold or block any request, wait for
  a response, or call your API from the test. Be the other end of a WebSocket.
- **Chrome and Firefox, desktop and phone.** Run the same tests as several projects, with
  a device, language, time zone, location or dark mode, and a clock you can move.
- **Ready for CI.** Retries, shards, JUnit reports and recordings of failed tests.
- **Tests from clicks.** `b-plus codegen <url>` opens a browser and writes the test as
  you use it.
- **Your server, started for you.** Put its command in `e2e/b-plus.toml`.
- **A screenshot of every failure**, next to what was expected and what was there.

[Writing and running tests →](skills/b-plus/references/testing.md)

### See what happened

```bash
b-plus test --ui
```

Run tests from a native window and go back to any step: the page before and after it,
the element it used, network requests and console messages. After a failure, the
window is already at the step that broke. macOS only.

![A failed test: the step that broke is open and shows the expected and the actual text](assets/window-failure.png)

Recordings include everything your tests type, passwords too, so look before you share
one.

[The test runner window →](skills/b-plus/references/window.md)

### B+ CLI

Drive Chrome or Firefox from your terminal with `b-plus` (or `bp`).
Run `b-plus --help` to list commands.

![B+ CLI help showing test commands and browser actions](assets/cli.png)

Open a page, find the link’s reference in the snapshot, then click it.

```bash
b-plus open https://example.com
b-plus snapshot                       # the page as text, with a ref for each element
b-plus click e13
b-plus screenshot --filename=page.png
b-plus close
```

Fill forms, upload files, mock the network, save a login and load it later, or run
several browsers at once.

[All commands →](skills/b-plus/references/cli.md)

### Hand it to your coding agent

```bash
b-plus install --skills           # for Claude Code
b-plus install --skills=agents    # for agents that read .agents/skills
```

This adds a skill that teaches your agent to explore pages, write tests and debug
failures. Then ask for what you want:

> Open localhost:3000, try the checkout, and write tests for it with b-plus.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) covers building b-plus and finding your way around
the code. b-plus was created in [T3 Code](https://t3.codes).

## License

[MIT](LICENSE). The accessibility scripts in `bplus/aria.blood` and
`bplus/snapshot.blood` are partly adapted from
[Playwright](https://github.com/microsoft/playwright), and those parts stay under
[Apache 2.0](third_party/playwright/LICENSE) with its
[notice](third_party/playwright/NOTICE).
