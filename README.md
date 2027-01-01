<img src="assets/icon.svg" width="64" height="64" alt="">

# b-plus

**The fastest test automation framework in the world. Built for your agents.**

[See the benchmarks ↓](#benchmarks)

![The test runner window: tests on the left, the page with the used element marked in the middle, the steps of the test on the right](assets/window.png)

## Quick start

From your project directory, install b-plus and run the example tests.

```bash
npm install -D bplus-cli
npx bp init
npx bp test
```

The same package includes the native test runner window, for Apple silicon
Macs and Linux. Open it with **`npx bp test --ui`**. For Windows, see
[Standalone installation](#standalone-installation).

The npm launcher installs Blood 0.0.30 if missing when you first run
`init` or `test`. The first test run downloads Chrome and ChromeDriver.
You'll need git and clang. Run `npx bp doctor` to check your setup.

### Try the demo on macOS or Linux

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

On Windows (x64, experimental), from PowerShell:

```powershell
irm https://raw.githubusercontent.com/filiphric/b-plus/main/install.ps1 | iex
```

Tests on Windows need LLVM, git, and the MSVC tools and Windows SDK from the Visual
Studio Build Tools (about 5 GB). The installer says what is missing. To add them:

```powershell
winget install LLVM.LLVM Git.Git
winget install --exact --id Microsoft.VisualStudio.2022.BuildTools --source winget --override "--wait --passive --norestart --nocache --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 --add Microsoft.VisualStudio.Component.Windows11SDK.26100"
```

`test`, `test --ui` and `show-trace` work there. Browser sessions (`b-plus open` and the
commands that act on its page) need macOS or Linux.

<img src="assets/install.png" width="616" alt="B+ CLI installer showing the next commands to run">

The examples below use the standalone command `b-plus`. With a project
installation, use `npx bp` in its place. Both names work in npm scripts.

## Benchmarks

### Trello · 18 tests in Chrome

b-plus had the shortest median wall time (**3.90 s**) and lowest peak client
memory (**3 MiB**, excluding Chrome and ChromeDriver). After setup, WebdriverIO
ran the steps slightly faster (3.222 s vs. 3.292 s). Selenium and WebdriverIO
checked the page every 10 ms while waiting. Selenium’s default is 500 ms.

<img src="assets/benchmark-wall.png" width="49%" alt="Median client wall time in seconds. b-plus 3.90, WebdriverIO 4.08, Selenium 4.92, Playwright 5.17, Puppeteer 5.59."> <img src="assets/benchmark-memory.png" width="49%" alt="Median peak client memory in MiB. b-plus 3, WebdriverIO 190, Selenium 126.4, Playwright 198.4, Puppeteer 90.9.">

### Full command · todo app

Median time from launch to exit, including browser startup and shutdown.
For 50 tests we disabled Cypress’s typing delay. Selenium ran with `mvn test` and
gave every test its own cookies and storage, as b-plus and Playwright do.

<img src="assets/benchmark-command.png" width="49%" alt="10 tests. b-plus 2.481 s, Playwright 2.688 s, Selenium 4.815 s, Cypress 5.020 s."> <img src="assets/benchmark-long.png" width="49%" alt="50 tests with Cypress typing delay disabled. b-plus 8.935 s, Playwright 9.332 s, Selenium 13.653 s, Cypress 13.731 s.">

Both benchmarks used headless Chrome for Testing 159.0.8154.112 on an M4 Pro,
with Selenium 4.55.0 on Java 17.

### Existing Playwright suites

The experimental b-plus driver saved **7 min 37 s** in summed test time
across 2,264 tests both drivers passed in Zag, AFFiNE and BlockSuite.
This excludes 97 Playwright-only and 75 b-plus-only passes.

[All benchmark results and code →](benchmarks/README.md)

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

### Debug a test from the terminal

Run `b-plus test --debug` to record text snapshots and events without automatic
screenshots. Use `b-plus trace failures` to find a step ID, then inspect it with
`b-plus trace step 3`, `b-plus trace snapshot 3` or `b-plus trace diff 3`.
[See the debugging guide](skills/b-plus/references/testing.md#inspect-a-failure-offline)
for capture limits and how to save a recording.

### See what happened

```bash
b-plus test --ui
```

Run tests from a native window and go back to any step: the page before and after it,
the element it used, network requests and console messages. After a failure, the
window is already at the step that broke. On Linux it needs a Vulkan driver, such as
`mesa-vulkan-drivers`.

![A failed test: the step that broke is open and shows the expected and the actual text](assets/window-failure.png)

Recordings include everything your tests type, passwords too, so look before you share
one.

[The test runner window →](skills/b-plus/references/window.md)

### Follow your tests over time

```bash
b-plus test --retries=1   # a test that passes on the retry counts as flaky
b-plus results
```

Every run is kept, and `results` opens them as one page: a square for each test in
each run, then the pass, failure and flakiness rates and the tests that need attention.
It works on macOS and Linux and is a single file, so CI can keep it as an artifact.

[Results over time →](skills/b-plus/references/testing.md#results-over-time)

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
