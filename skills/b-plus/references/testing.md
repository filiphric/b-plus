# Tests

`b-plus test` compiles the tests into one program, starts the web server and
ChromeDriver, runs suites in parallel and prints the results.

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
| `test-results/` | screenshots and the recording of the last run, ignored by git |

`b-plus test` finds the project from anywhere inside it, or from the folder that
holds `e2e/`.

## Settings

`e2e/b-plus.toml`. Everything is optional.

```toml
base_url = "http://localhost:3000"   # page.goto("/login") opens /login here; default: web_server.url
workers = 4                          # suites at once, default: half the CPU cores
timeout = 30                         # seconds per test
action_timeout = 5                   # seconds per action or assertion
viewport = "1280x720"
headed = false

[web_server]                         # started before the tests
command = "npm run dev"
url = "http://localhost:3000"        # a server that already answers is used as is
cwd = ".."                           # relative to this file
timeout = 60                         # seconds to wait for url
```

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
take the same arguments as `t.test`.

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
- There are no hooks or fixtures. Put shared steps in a function like `add` above and
  call it as `add(mut page, "milk")?`.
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

- For a check that has no assertion, read the value and fail:

  ```blood
  let count = page.eval("document.querySelectorAll('li').length")?
  if count != "2" { fail bplus.Error { message: "expected 2 items, got $count" } }
  ```

A compile error names the file and line. Fix the first one and run again.

### Methods of page

A target is CSS, XPath, `text=...` or a locator such as `getByRole(...)`, as on the
[command line](cli.md#targets) but without refs. It must match one element: names and
texts match any part of the string, ignoring case, so add `exact: true` or narrow with
`.first()`, `.nth(1)` or `.filter({ hasText: 'milk' })`. Actions wait until the target
is actionable; assertions retry until they hold or `action_timeout` passes.

| Actions | |
|---|---|
| `goto(url)` | a full URL, or a path below `base_url` |
| `reload()`, `go_back()`, `go_forward()` | |
| `set_content(html)` | a page without a server |
| `click(target)`, `dblclick(target)`, `right_click(target)`, `hover(target)` | |
| `fill(target, text)` | replaces the value of an input or editable element |
| `type_text(text)`, `press(key)` | into the focused element; `"Enter"`, `"Control+A"` |
| `check(target)`, `uncheck(target)` | |
| `select_option(target, value_or_label)` | |
| `upload(target, path)` | a file input |
| `drag(from, to)` | |
| `accept_dialog()`, `accept_dialog("answer")`, `dismiss_dialog()` | call after the action that opens the dialog |
| `route(pattern, body, status = 200, content_type = "application/json")` | answer requests matching a URL glob such as `"**/api/todos"` |
| `abort_requests(pattern)` | fail them |
| `set_viewport(width, height)` | |

| Assertions | passes when |
|---|---|
| `expect_visible(target)`, `expect_hidden(target)` | the element is shown, or is gone or hidden |
| `expect_text(target, text)` | its whole text is `text`, white space collapsed |
| `expect_contains(target, text)` | its text contains `text` |
| `expect_value(target, value)` | an input, textarea or select has `value` |
| `expect_count(target, n)` | `n` elements match |
| `expect_checked(target)`, `expect_checked(target, false)` | checked, or not |
| `expect_enabled(target)`, `expect_enabled(target, false)` | enabled, or disabled |
| `expect_url(url)` | the URL is `url`, a path below `base_url` or a glob |
| `expect_title(title)` | the title is `title` |
| `expect_js(expression, want)` | the JavaScript result is `want`, written as `eval` returns it |

| Reading | returns |
|---|---|
| `text(target)`, `value(target)`, `url()`, `title()` | a `str` |
| `eval(javascript)` | a `str`: a string as it is, anything else as JSON |
| `screenshot(path)`, `screenshot(path, true)` | saves a PNG, the second one of the full page |

`page.bidi` is the WebDriver BiDi client underneath, for anything missing here.
Relative file paths, in `screenshot` and `upload`, start at the directory `b-plus
test` runs in.

## Running

| Command | Runs |
|---|---|
| `b-plus test` | everything |
| `b-plus test todos` | tests whose file path or "suite › title" contains `todos` |
| `b-plus test -g "adds a"` | tests whose "suite › title" contains the text |
| `b-plus test --list` | nothing, it lists the tests |
| `b-plus test --headed` | with the browser visible |
| `b-plus test --trace` | and records every step |
| `b-plus test --workers=1` | one suite function at a time |
| `b-plus test --base-url=http://localhost:4000` | against another server |

The exit code is 0 when everything passed, 1 otherwise. `b-plus test --help` lists the
other options.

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
