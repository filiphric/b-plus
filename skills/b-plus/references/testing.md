# Tests

`b-plus test` compiles the tests into one program, starts the web server and the
browser, runs suites in parallel and prints the results.

- [The project](#the-project) and its [settings](#settings)
- [Writing tests](#writing-tests): hooks, and the Blood rules that surprise people
- [Recording a test](#recording-a-test) with the mouse and keyboard
- [Methods of page](#methods-of-page): actions, assertions, network, tabs, emulation
- [Running](#running), [several browsers](#browsers-and-devices) and [debugging](#debugging)
- [What browsers cannot do](#what-browsers-cannot-do)

## The project

`b-plus init` creates `e2e/` (`b-plus init <dir>` picks another directory):

| Path | Holds |
|---|---|
| `b-plus.toml` | settings |
| `tests/*.blood` | the tests, subfolders included |
| `tests/example.blood` | an example, delete it once you have tests of your own |
| `workspace.blood`, `tests/package.blood` | Blood's project files, leave them as they are |
| `package.lock` | the versions of Blood's packages, commit it |
| `.b-plus/`, `.blood/` | the framework, the build and Blood's cache, ignored by git |
| `snapshots/` | pictures for `expect_screenshot`, commit them |
| `test-results/` | screenshots, recordings and downloads of the last run, and the results page, ignored by git |

`b-plus test` finds the project from anywhere inside it, or from the folder that
holds `e2e/`.

## Settings

`e2e/b-plus.toml`. Everything is optional.

```toml
base_url = "http://localhost:3000"   # page.goto("/login") opens /login here; default: web_server.url
workers = 4                          # most suites at once, default: half the CPU cores
timeout = 30                         # seconds per test
action_timeout = 5                   # seconds per action or assertion
retries = 0                          # run a failed test again; passing then counts as flaky
viewport = "1280x720"
headed = false
retries = 1                          # run a failed test again, default: 0
junit = "test-results/junit.xml"     # also write the results as JUnit XML
grep_invert = ["@slow"]              # leave these out, as --grep-invert does; also grep

browser = "chrome"                   # or "firefox"
device = "iPhone 15"                 # screen, touch and user agent, see below
locale = "sk-SK"
timezone = "Europe/Bratislava"
color_scheme = "dark"
geolocation = "48.15, 17.11"
permissions = ["notifications"]
user_agent = "my-tests"              # also touch, offline and javascript: true or false
storage_state = "login.json"         # cookies and localStorage each test starts with
trace = "on-first-retry"             # record tests: on, retain-on-failure or on-first-retry
video = "retain-on-failure"          # film tests: on or retain-on-failure, Firefox only

[headers]                            # sent with every request
x-team = "blue"

[web_server]                         # started before the tests
command = "npm run dev"
url = "http://localhost:3000"        # a server that already answers is used as is
cwd = ".."                           # relative to this file
timeout = 60                         # seconds to wait for url
```

Paths in this file start at the folder it is in.

### Browsers and devices

With projects the tests run once for each of them, one project after the other. A
project takes every setting above from `retries` down to `[headers]` except `junit`,
and `base_url`, `viewport` and `headed`.

```toml
[[project]]
name = "desktop"

[[project]]
name = "phone"
device = "Pixel 8"
grep_invert = ["@desktop"]

[[project]]
name = "firefox"
browser = "firefox"
```

`b-plus test --project=phone` runs one. Results of a project go to
`test-results/<project>/`, and the output puts `[phone]` before its tests. Devices:
iPhone SE, iPhone 15, iPhone 15 Pro Max, iPad Mini, iPad Pro 11, Pixel 8, Galaxy S24.
The page is still drawn by the browser the test runs in, so an iPhone in Chrome is not
Safari.

Firefox has to be installed, b-plus does not download it. Every suite that runs at
the same time gets a Firefox of its own.

## Writing tests

Every top-level function that takes `mut t: e2e.Suite` is a suite, named after the
function:

```blood
namespace tests

pub fn todos(mut t: e2e.Suite) needs { e2e.Test } {
    t.test("adds a todo") { page => try {
        page.goto("/")?
        add(mut page, "buy milk")?
        page.expect_count("getByRole('listitem')", 1)?
        page.expect_text("getByTestId('left')", "1 left")?
    } }
}

fn add(mut page: e2e.Page, text: str) needs { e2e.Test } fails { bplus.Error } {
    page.fill("getByPlaceholder('What needs doing?')", text)?
    page.click("getByRole('button', { name: 'Add' })")?
}
```

Each test runs in a new tab with its own cookies and storage. `t.only` and `t.skip`
take the same arguments as `t.test`. There are no tags as such: write `@slow` into a
title and choose with `--grep=@slow` or `--grep-invert=@slow`.

### Hooks

```blood
pub fn cart(mut t: e2e.Suite) needs { e2e.Test } {
    t.before_all() { page => try {
        page.goto("/login")?
        page.fill("getByLabel('Password')", "secret")?
        page.press("Enter")?
        page.expect_url("/")?
        page.save_state("login.json")?
    } }
    t.before_each() { page => try {
        page.load_state("login.json")?
        page.goto("/cart")?
    } }
    t.after_each() { page => try { page.expect_no_errors()? } }

    t.test("is empty") { page => try { page.expect_text("h1", "Your cart is empty")? } }
}
```

- `before_each` and `after_each` get the page of the test. `after_each` also runs after
  a failed test.
- `before_all` and `after_all` get a page of their own, which closes afterwards. Pass
  on what they set up through a file, as above, or through the server.
- A hook that fails makes its tests fail.
- Hooks count for the whole function, wherever in it they are. b-plus calls the function
  several times to run them, so keep everything that does something inside tests and
  hooks.
- `t.browser()` and `page.browser()` are `"chrome"` or `"firefox"`, and
  `page.project()` is the project's name, to skip or adapt a test.

### Blood, not JavaScript

- Every call that can fail ends in `?`. In a test body the calls go inside `try { }`.
  A helper function declares `fails { bplus.Error }` instead, and its `?` passes the
  failure on to the test.
- `needs { e2e.Test }` says what the code may use (the browser, files, the clock).
  Copy it as it is.
- There are no named arguments. Pass optional ones by position:
  `page.expect_checked("#terms", false)`, `page.route("**/api/todos", "[]", 500)`.
- In a string, `$name` and `${a + 1}` are filled in. Write `$$` for a dollar sign.
  Raw strings, `r#"{"id": 1}"#`, take everything as it is and help with JSON.
- There are no fixtures. Put shared steps in a function like `add` above and call it as
  `add(mut page, "milk")?`, or in a hook.
- Options that belong together come as a struct. Name the fields you need:
  `page.click_with("#map", e2e.Click { at: .Some((10, 5)), modifiers: ["Shift"] })?`.
- Some methods take the steps to do meanwhile. Their block has the page as `p`, and the
  `?` comes after it: `page.wait_for_popup { p => try p.click("text=Open") }?`.
- Tests can be made in a loop:

  ```blood
  for password in ["guess", "letmein"] {
      t.test("rejects the password '$password'") { page => try {
          page.goto("/login")?
          page.fill("getByLabel('Password')", password)?
          page.press("Enter")?
          page.expect_visible("getByRole('alert')")?
      } }
  }
  ```

- For a check that has no assertion, read the value and compare it. These two do not
  wait:

  ```blood
  e2e.equal(page.attribute("#logo", "alt")?, "Shop")?
  e2e.check(page.cookies()?.len() == 1, "one cookie is set")?
  ```

A compile error names the file and line. Fix the first one and run again.

### Recording a test

`b-plus codegen` opens a browser window and writes down what a person does in it:

```bash
b-plus codegen http://localhost:3000                       # prints the test
b-plus codegen /login --output=e2e/tests/login.blood       # a path below base_url, into a new file
b-plus codegen --browser=firefox --viewport=390x844
```

Clicks, typing, choices, uploads, dialogs, popups, downloads and work inside iframes all
become calls. Alt+click an element to check it: its text, its value, or whether it is
ticked. Close the browser to finish. Targets are picked in the order you would: a test
id, then role and name, label, placeholder and text, then CSS. Read the test through
before you keep it. It has everything that was typed, passwords too, and an upload has
only the name of the file.

It needs a person at the screen. An agent does better with `open` and `snapshot`.

### Methods of page

A target is CSS, XPath, `text=...` or a locator such as `getByRole(...)`, as on the
[command line](cli.md#targets) but without refs. It must match one element: names and
texts match any part of the string, ignoring case, so add `exact: true` or narrow with
`.first()`, `.nth(1)` or `.filter({ hasText: 'milk' })`. Actions wait until the target
is actionable; assertions retry until they hold or `action_timeout` passes.

A target can be inside an iframe:
`frameLocator('#payment').getByLabel('Card number')`.

| Actions | |
|---|---|
| `goto(url)` | a full URL, or a path below `base_url` |
| `reload()`, `go_back()`, `go_forward()` | |
| `set_content(html)` | a page without a server |
| `click(target)`, `dblclick(target)`, `right_click(target)`, `hover(target)` | |
| `click_with(target, e2e.Click { ... })` | `at: .Some((10, 5))` from the top left corner, `modifiers: ["Shift"]` (`ControlOrMeta` is the system's shortcut key), `button: "middle"`, `count: 2`, `hold_ms: 500` |
| `tap(target)` | with a finger |
| `fill(target, text)` | replaces the value of an input or editable element |
| `type_text(text)`, `press(key)` | into the focused element; `"Enter"`, `"Control+A"` |
| `check(target)`, `uncheck(target)` | |
| `select_option(target, value_or_label)` | |
| `upload(target, path)` | a file input |
| `drag(from, to)` | |
| `scroll_to(target)` | until it is in view; the other actions do this themselves |
| `accept_dialog()`, `accept_dialog("answer")`, `dismiss_dialog()` | call after the action that opens the dialog |
| `set_viewport(width, height)` | |
| `set_action_timeout(ms)` | for the rest of this test |

| Assertions | passes when |
|---|---|
| `expect_visible(target)`, `expect_hidden(target)` | the element is shown, or is gone or hidden |
| `expect_attached(target)`, `expect_attached(target, false)` | it is in the document, or not |
| `expect_in_viewport(target)`, `expect_in_viewport(target, false)` | some of it is in view, or none |
| `expect_text(target, text)`, `expect_not_text(target, text)` | its whole text is `text`, white space collapsed, or is not |
| `expect_contains(target, text)`, `expect_not_contains(target, text)` | its text contains `text`, or does not |
| `expect_matches(target, r"^\d+ items$")` | its text matches a JavaScript regular expression |
| `expect_texts(target, ["milk", "eggs"])` | the matches have these texts, in this order |
| `expect_value(target, value)`, `expect_not_value(target, value)` | an input, textarea or select has `value`, or not |
| `expect_empty(target)`, `expect_empty(target, false)` | it has no text or value, or has some |
| `expect_attribute(target, name, value)`, `expect_not_attribute(target, name, value)` | the attribute is exactly `value`, or is not |
| `expect_no_attribute(target, name)` | the attribute is not there |
| `expect_class(target, "item done")`, `expect_not_class(target, "done")` | it has these classes, or not |
| `expect_css(target, "color", "rgb(255, 0, 0)")` | a computed style, as the browser writes it |
| `expect_count(target, n)` | `n` elements match |
| `expect_checked(target)`, `expect_checked(target, false)` | checked, or not |
| `expect_enabled(target)`, `expect_enabled(target, false)` | enabled, or disabled |
| `expect_editable(target)`, `expect_editable(target, false)` | it takes text, or not |
| `expect_focused(target)`, `expect_focused(target, false)` | it has the focus, or not |
| `expect_role(target, role)`, `expect_accessible_name(target, name)` | what a screen reader announces |
| `expect_url(url)`, `expect_not_url(url)` | the URL is `url`, a path below `base_url` or a glob, or is not |
| `expect_title(title)` | the title is `title` |
| `expect_js(expression, want)` | the JavaScript result is `want`, written as `eval` returns it |
| `expect_snapshot(target, lines)` | the accessibility tree has these lines, see below |
| `expect_screenshot(name)` | it looks like the picture in `snapshots/`, see below |
| `expect_requests(pattern, n)`, `expect_no_errors()` | see [Network](#network) |

`page.soft { p => try p.expect_text("h1", "Todos") }` checks without ending the test: it
goes on, and fails at its end with everything that did not hold.

| Reading | returns |
|---|---|
| `text(target)`, `value(target)`, `attribute(target, name)`, `url()`, `title()` | a `str` |
| `texts(target)`, `count(target)` | of every match, without waiting: a `Vec<str>`, a number |
| `eval(javascript)` | a `str`: a string as it is, anything else as JSON |
| `eval_on(target, "el => el.offsetWidth")` | the same, with the element |
| `snapshot()`, `snapshot(target)` | the accessibility tree, as `expect_snapshot` takes it |
| `screenshot(path)`, `screenshot(path, true)` | saves a PNG, the second one of the full page |
| `screenshot_of(target, path)`, `pdf(path)` | saves a PNG of an element, a PDF of the page |
| `browser()`, `project()` | `"chrome"` or `"firefox"`, and the name of the project or `""` |

`page.bidi` is the WebDriver BiDi client underneath, for anything missing here.
Relative file paths, in `screenshot`, `upload` or `save_state`, start at the directory
`b-plus test` runs in.

#### Snapshots

`expect_snapshot` compares roles, names and texts. Lines you leave out may be there, and
a `/regular expression/` can stand for a name or a text. Print what there is with
`page.snapshot("main")?`, or `b-plus snapshot` on the command line.

```blood
page.expect_snapshot("main", """
    - heading "Todos" [level=1]
    - listitem: /buy .*/
    """)?
```

`expect_screenshot` compares pixels. The first run writes the picture to
`snapshots/<suite>/` and fails: look at it, commit it and run again. Each browser or
project and each system has its own pictures. After a change on purpose, write them
again with `--update-snapshots`. When a test fails, `test-results/` has the picture it
got and one that marks the differences in red.

```blood
page.expect_screenshot("home")?
page.expect_screenshot("card", e2e.Shot { target: ".card", mask: [".date"], max_diff_pixels: 20 })?
```

#### Network

Patterns are globs for the whole URL: `"**/api/todos"`, `"**/*.png"`.

| | |
|---|---|
| `route(pattern, body, status = 200, content_type = "application/json")` | answer in place of the server |
| `route_with(pattern, e2e.Mock { ... })` | the same with a `method`, `status`, `body`, `content_type`, `headers`, `delay_ms`, or only the first `times` |
| `abort_requests(pattern)` | fail them |
| `change_requests(pattern, bplus.Change { ... })` | send them on with another `url`, `method` or `body`, more `headers`, or without `remove_headers` |
| `unroute(pattern)`, `unroute()` | stop doing any of that |
| `wait_for_response(pattern) { p => try p.click("text=Save") }` | do something and get the response: `status`, `body`, `header("content-type")`, `request_body` |
| `wait_for_request(pattern) { p => try ... }` | the same for the request, answered or not |
| `hold_requests(pattern)`, `held_request(pattern)`, `ask_server(held)`, `reply(held, reply)` | decide request by request, see below |
| `track_requests()`, then `requests(pattern)` or `expect_requests(pattern, n)` | what the page has sent since |
| `save_har(path, pattern)`, `route_from_har(path, pattern)` | keep what the server answers, and answer with it later, see below |
| `console()`, `expect_no_errors()` | what the page has logged so far, and that none of it is an error. They do not wait. |
| `request(method, url, body = "", headers = [])` | send a request from the test, with its cookies |

To answer with what the server once said, save it to a HAR file. Record once, commit the
file, then let the tests run without the server:

```blood
page.track_requests()?                               // record
page.goto("/")?
page.save_har("api.har", "**/api/**")?

page.route_from_har("api.har", "**/api/**")?         // play back, before the page opens
page.goto("/")?
```

Requests with the same method and URL get their recorded answers in order. Others that
match the pattern fail; add `true` as the third argument to let them reach the server.
HAR files from Playwright and from a browser's developer tools work too. They hold
cookies and tokens, so look before you commit one.

To decide request by request, hold them. The page waits until you reply:

```blood
page.hold_requests("**/api/todos")?
page.click("text=Save")?
page.expect_visible(".spinner")?
let held = page.held_request("**/api/todos")?        // held.request has method, body and headers
let answer = page.ask_server(held)?                  // what the server says to it
answer.body = answer.body.replace("milk", "cake")
page.reply(held, .Fulfill(answer))?                  // or .Continue(bplus.Change {}), or .Abort
```

`request` sets up data without clicking through the page, and logs in:

```blood
let made = page.request("POST", "/api/todos", r#"{"text": "milk"}"#)?
e2e.check(made.status == 201, "the todo is saved, not ${made.status}: ${made.body}")?
```

#### WebSockets

`route_websocket` stands in for the server of matching WebSockets. Call it before
`goto`. The page connects at once, and your test is the other end:

```blood
page.route_websocket("**/chat")?
page.goto("/")?
page.click("text=Send")?
e2e.equal(page.websocket_message("**/chat")?.text, "hello")?
page.send_websocket("**/chat", "welcome")?
page.expect_visible("text=welcome")?
page.close_websocket("**/chat", 1006)?               // does it connect again?
```

| | |
|---|---|
| `route_websocket(pattern)` | take the place of the server |
| `route_websocket_with(pattern, e2e.SocketMock { ... })` | the same with a `greeting`, standing `replies`, the real `server` behind it, or `refuse` to connect |
| `websocket_message(pattern)` | the next message the page sent: `text`, or `bytes` if `binary`. Waits for it. |
| `expect_websocket_sent(pattern, text)` | the page sends this text, among anything else. `*` stands for any text. |
| `send_websocket(pattern, text)`, `send_websocket_bytes(pattern, bytes)` | send to the page |
| `close_websocket(pattern, code = 1000, reason = "")` | close it. Code 1006 breaks the connection, with an error. |

`replies` answers in the page, so a test does not have to take part:

```blood
page.route_websocket_with("**/chat", e2e.SocketMock {
    greeting: [r#"{"type": "ready"}"#],
    replies: [("*ping*", "pong")],
    server: true,                                    // the rest goes to the real server
})?
let price = page.websocket_message("**/chat", true)? // true: what the server sent
```

WebSockets that no pattern matches stay real. So do those of web workers.

#### Tabs, downloads, cookies

| | |
|---|---|
| `wait_for_popup { p => try p.click("text=Open") }` | do something that opens a tab, and act on that tab from then on |
| `new_tab()`, `new_tab(url)` | open another tab with the same cookies |
| `select_tab(0)`, `close_tab()`, `tab_count()` | |
| `wait_for_download { p => try p.click("text=Export") }` | do something and get the file: `name`, `path`, `url` |
| `cookies()`, `set_cookie(name, value)`, `clear_cookies()`, `clear_cookies(name)` | |
| `save_state(path)`, `load_state(path)` | cookies and localStorage, for a login that later tests use. The file also works in Playwright. |
| `origin()` | such as `"http://localhost:3000"` |

#### Emulation

These last until the test ends. `b-plus.toml` sets most of them for every test.

| | |
|---|---|
| `emulate("iPhone 15")` | screen, touch and user agent of a [device](#browsers-and-devices) |
| `set_locale("sk-SK")`, `set_timezone("Europe/Bratislava")` | |
| `set_geolocation(48.15, 17.11)` | and allow the page to ask for it |
| `grant_permission(name)`, `deny_permission(name)` | `"geolocation"`, `"notifications"`, `"camera"`... Browsers know different names. |
| `set_color_scheme("dark")`, `set_media("prefers-reduced-motion", "reduce")` | |
| `set_user_agent(text)`, `set_extra_headers([("x-team", "blue")])` | |
| `set_offline()`, `set_offline(false)` | |
| `set_touch()`, `set_javascript(false)` | |
| `set_fixed_time("2027-01-31T10:00:00Z")` | `Date` always says this, timers run on |
| `install_clock("2027-01-31T10:00:00Z")`, then `advance_clock(60000)` | the page's dates and timers stand still, and move when you say so. Call it before `goto`. |

## Running

| Command | Runs |
|---|---|
| `b-plus test` | everything |
| `b-plus test todos` | tests whose file path or "suite › title" contains `todos` |
| `b-plus test -g "adds a"` | tests whose "suite › title" contains the text |
| `b-plus test --list` | nothing, it lists the tests |
| `b-plus test --headed` | with the browser visible |
| `b-plus test --trace` | and records every step of the run |
| `b-plus test --workers=1` | one suite function at a time |
| `b-plus test --retries=2` | and runs a failed test up to two more times |
| `b-plus test --base-url=http://localhost:4000` | against another server |
| `b-plus test --browser=firefox` | in Firefox |
| `b-plus test --device="iPhone 15"` | as on a phone |
| `b-plus test --project=phone` | one project of `b-plus.toml` |
| `b-plus test --grep-invert=@slow` | without the tests that have `@slow` in the title |
| `b-plus test --retries=2` | failed tests again, up to twice |
| `b-plus test --shard=1/4` | the first quarter of the suites, for four machines |
| `b-plus test --junit=junit.xml` | and writes the results for a CI server |
| `b-plus test --update-snapshots` | and writes the pictures of `expect_screenshot` again |

Several filters choose the tests that match any of them: `b-plus test todos login`. With
several `-g`, a test has to match all.

Every worker has a browser of its own and takes the next suite when it is free. More
browsers start only while suites wait, so a short run may use fewer than `workers`. If
a browser crashes, the suite it was running fails and the others go on.

The exit code is 0 when everything passed, 1 otherwise. A test that fails and then
passes on a retry is reported as flaky and counts as passed. Each retry starts with a
new page, and `before_all` is not run again unless it was what failed. Shards split the
suite functions, not the tests in them. One recording of the whole run
(`--trace`, `--debug`, `--ui`) runs each test once, without retries. `b-plus test --help`
lists the other options.

## Results over time

Every `b-plus test` run is kept in `e2e/.b-plus/history/`, the newest 200 of them.
Runs from the test runner window are not, so debugging there does not skew the rates.

```bash
b-plus results                          # write test-results/report.html and open it
b-plus results --runs=100               # more than the newest 50 runs
b-plus results --no-open                # only write it, as CI does
b-plus results --filename=report.html   # somewhere else
```

The page has a square for every test in every run, then the pass, failure and
flakiness rates, and the tests that need attention, worst first. It is one file without
scripts, so it can be sent to someone as it is. It holds the error messages of failed
tests, which can quote what was on the page, so look before you share it.

In CI, keep `e2e/.b-plus/history/` between jobs (cache it), or every page shows only
one run, and upload `e2e/test-results/report.html`.

## Debugging

A failure names the step, what was expected and what was there:

```
  ✘  todos › adds a todo (2.1s)
     expect_text getByTestId('left'): timeout: text expected '1 left', got '0 left'
     screenshot: e2e/test-results/todos-adds-a-todo.png
```

- Look at the screenshot.
- `N elements match` means the target is not specific enough. Narrow it, for example
  with `.first()` or `getByTestId`.
- Try the target on the live page: `b-plus open <url>`, then `b-plus snapshot`.
- Run with `--trace` for the history of the test. `e2e/test-results/trace/trace.jsonl`
  has one JSON event per line. `StepStart` names the step, `StepEnd` has its `error`
  and the pictures `before` and `after` it, as files next to the log. `Request` and
  `Console` events show what the page did meanwhile. A recorded run saves its pictures
  there, not in `test-results/`.
- `--trace` makes one recording of the whole run, one test at a time. `--trace=on`,
  `--trace=retain-on-failure` and `--trace=on-first-retry` keep tests parallel and make
  one recording per test, in `e2e/test-results/traces/<suite>-<title>/`. Open one with
  `b-plus show-trace <folder>`. On CI, `--retries=1 --trace=on-first-retry` records
  only what failed once.
- `--browser=firefox --video=retain-on-failure` keeps a `.webm` of each failed test.


### Inspect a failure offline

Rerun the failing test with a filter. Debug runs use one worker, no retries and
no automatic screenshots. Inspect the recording before the next test run replaces it.

```bash
b-plus test --debug --grep "adds a todo"
b-plus trace failures
b-plus trace step 3
b-plus trace snapshot 3 before
b-plus trace snapshot 3
b-plus trace diff 3
b-plus trace diff 2 3
```

Use the step ID from failures. The step includes the recorded events and error.
Snapshots show the main document's accessibility tree and up to three matching
target tags with selected attributes. The default side is after. One ID compares
before and after that step, two compare the two after states. Changes between
captures can be missed. A navigation or closed tab can leave a snapshot unavailable.
Use `--dir PATH` on trace queries for a saved copy of the trace directory.
Treat recordings as sensitive because text, form values, URLs, logs and action
arguments can contain private data. Verify fixes with a normal test run.

## What browsers cannot do

b-plus speaks WebDriver BiDi and nothing else, so it can do what the browser's BiDi
can. A call that the browser does not know fails and says so.

| | Chrome | Firefox |
|---|---|---|
| video | no | yes |
| touch, `tap`, devices with touch | yes | no, a device keeps its size and user agent |
| `set_javascript` | yes | no |
| `set_media` | any feature | `prefers-color-scheme` |
| another URL in `change_requests`, `.Continue` | yes | no, answer with `.Fulfill(page.ask_server(held)?)` |
| `set_locale` with a popup open | no | yes |

- Safari cannot run tests. Its BiDi has no isolated tabs and no input.
- Neither browser can switch to print styles or lay a page out by its mobile viewport
  meta tag.
- BiDi does not reach WebSockets. `route_websocket` replaces the `WebSocket` of the page
  instead, as MSW and Playwright do.
- Older versions of Firefox lack more: 131 does not work, 140 runs tests but without
  locale, user agent, color scheme, downloads and response bodies, and 153 lacks only
  `set_color_scheme`. Tests of b-plus pass in Firefox 162.
