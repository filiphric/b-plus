---
name: b-plus
description: Test and automate web pages with b-plus, which is a browser command line, an end-to-end test runner and a test runner window over WebDriver BiDi. Use it to open, inspect or click through a page from the shell, take screenshots, read console and network logs or mock requests; to write, run or debug b-plus tests (e2e/tests/*.blood, b-plus.toml); to show someone what a test did; or to install b-plus.
allowed-tools: Bash(b-plus:*)
---

# b-plus

One program, `b-plus`, for three jobs:

| Job | Commands | Reference |
|---|---|---|
| Look at or drive a page from the shell | `b-plus open`, `snapshot`, `click`, ... | [references/cli.md](references/cli.md) |
| Write and run end-to-end tests | `b-plus init`, `b-plus test` | [references/testing.md](references/testing.md) |
| See how tests went over past runs: pass, failure and flakiness rates | `b-plus results` | [references/testing.md](references/testing.md#results-over-time) |
| Let a person watch tests and step through them | `b-plus test --ui`, `b-plus show-trace` | [references/window.md](references/window.md) |

## Install

Check first: `b-plus --version`. If the command is not found, try
`~/.b-plus/bin/b-plus`. To install it:

```bash
curl -fsSL https://raw.githubusercontent.com/filiphric/b-plus/main/install.sh | sh   # into ~/.b-plus
npm install -g bplus-cli                                                             # or with npm
./install.sh                                                                         # in a checkout of b-plus
```

On Windows, from PowerShell:
`irm https://raw.githubusercontent.com/filiphric/b-plus/main/install.ps1 | iex`

b-plus needs:

- macOS on Apple silicon, Linux (x86-64 or arm64) or Windows (x64, experimental). No
  Intel Macs. On Windows, tests and the window work, but `open` and the commands that
  act on its page do not.
- git and clang, because tests are compiled on this machine. macOS:
  `xcode-select --install`. Debian and Ubuntu: `apt-get install clang git curl unzip`.
  Windows: `winget install LLVM.LLVM Git.Git`, and the MSVC tools and Windows SDK from
  the Visual Studio Build Tools. `b-plus doctor` prints the command for those.
- Blood 0.0.30, the language tests are written in. Both install scripts add it. After
  `npm install`, add it with
  `curl -fsSL https://blood-lang.org/install.sh | BLOOD_VERSION=0.0.30 sh`.

Chrome for Testing is downloaded on the first `open` or `test`, or ahead of time with
`b-plus install-browser`. `b-plus doctor` lists what is installed and says how to
fix what is missing.

## Drive a page

```bash
b-plus open http://localhost:3000     # start a browser and load the page
b-plus snapshot                       # the page as a tree with refs such as e5
b-plus fill e5 "ada@example.com"      # act on a ref from the snapshot
b-plus click "getByRole('button', { name: 'Sign in' })"
b-plus screenshot                     # saved in .b-plus-cli/
b-plus close
```

Each action prints the test code it ran, the page URL and title, and either what
changed on the page or a link to a new snapshot file, when the page is new or mostly
different. `b-plus snapshot` prints the page. In the printed code a ref becomes a CSS
selector and a locator stays as you typed it, so act with locators when you mean to
paste the code into a test.

## Write a test

```bash
b-plus init      # creates e2e/ with b-plus.toml and tests/example.blood
b-plus test      # compiles and runs the tests
```

Tests are written in Blood, not JavaScript or TypeScript:

```blood
namespace tests

pub fn login(mut t: e2e.Suite) needs { e2e.Test } {
    t.test("signs in") { page => try {
        page.goto("/login")?
        page.fill("getByLabel('Email')", "ada@example.com")?
        page.click("getByRole('button', { name: 'Sign in' })")?
        page.expect_url("/dashboard")?
    } }
}
```

Read [references/testing.md](references/testing.md) before writing more than this.
Blood has rules you may not expect, and that file lists every method of `page`.

A working loop:

1. Walk through the flow with `open`, `snapshot` and actions.
2. Put the printed code into a test and add assertions. The command line prints
   actions only.
3. `b-plus test <part of the title>` until it passes, then run everything.
4. `b-plus close`.

A person can also click through the flow in a window while `b-plus codegen <url>` writes
the test, see [references/testing.md](references/testing.md#recording-a-test).

## When something fails

- A failed test prints what was expected and what the page had, and saves a
  screenshot in `e2e/test-results/`. Look at the image.
- `b-plus test <title> --trace` records every step with pictures. You can read the
  recording as files, see [references/testing.md](references/testing.md#debugging).
- `b-plus doctor` checks the installation. `b-plus kill-all` ends stuck browsers.

## Showing the person

`b-plus test --ui` and `b-plus show-trace` open a window on their screen and return
when it is closed. Use them when the person asks to watch tests or
step through a run. To debug on your own, use the screenshot and the recording
files.

`b-plus results` opens a page in their browser that shows how every test went over
the past runs. Use it when they ask how the tests are doing or which ones are flaky,
and `b-plus results --no-open` to only write the page.
