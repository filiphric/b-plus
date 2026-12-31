<img src="assets/icon.svg" width="64" height="64" alt="">

# b-plus

**The fastest test automation framework in the world.**

Test your web app, drive a browser from the terminal, and give your coding agent a
browser of its own. One install, one command: `b-plus`.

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

The examples below use the standalone command `b-plus`. With a project
installation, use `npx bp` in its place. Both names work in npm scripts.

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
  XPath.
- **Mocked responses.** Answer or block any request with `page.route`.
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

### Drive a browser from the terminal

```bash
b-plus open https://example.com
b-plus snapshot                       # the page as text, with a ref for each element
b-plus click e13
b-plus screenshot --filename=page.png
b-plus close
```

Fill forms, upload files, mock the network, save a login and load it later, or run
several browsers at once. It works with Chrome and Firefox, and if you know
playwright-cli, you already know most of the commands.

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
`cli/snapshot.blood` are partly adapted from
[Playwright](https://github.com/microsoft/playwright), and those parts stay under
[Apache 2.0](third_party/playwright/LICENSE) with its
[notice](third_party/playwright/NOTICE).
