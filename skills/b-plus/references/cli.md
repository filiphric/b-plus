# The command line

`b-plus open` starts a browser that stays up between commands. Every command after
it acts on that browser until `close`. `b-plus --help` lists all commands, and
`b-plus <command> --help` shows one.

## Targets

Commands that take a `<target>` accept:

- a snapshot ref: `e5` (`f1e2` is element e2 inside a frame)
- CSS: `"main .card button"`
- XPath: `"//ul/li[2]"`
- text: `"text=Save changes"`
- a locator: `"getByRole('button', { name: 'Save' })"`, `getByLabel`, `getByText`,
  `getByPlaceholder`, `getByTestId`, `getByAltText`, `getByTitle`, `locator('...')`,
  chained as below

A target must match exactly one element. An action waits until it is actionable.
A ref stays valid while its element is on the page; take a new `snapshot` when one
is reported missing.

Names and texts in locators match any part of the string, ignoring case:
`getByRole('button', { name: 'a' })` matches both "Add" and "Clear all". Add
`exact: true` for the whole string, or pass a regular expression such as
`name: /^add$/i`. `getByTestId` reads `data-testid`.

Locators chain and narrow:

| | |
|---|---|
| `getByRole('listitem').getByRole('button')` | inside the first one |
| `.first()`, `.last()`, `.nth(1)` | one of several |
| `.filter({ hasText: 'milk' })`, `hasNotText` | with or without a text |
| `.filter({ has: getByRole('checkbox', { checked: true }) })`, `hasNot` | with or without an element inside |
| `.filter({ visible: true })` | shown ones only |
| `.and(getByTitle('Save'))`, `.or(getByText('Cancel'))` | both, or either |
| `frameLocator('#payment').getByLabel('Card')`, `locator('#payment').contentFrame()` | inside an iframe |

CSS and locators also find elements in open shadow roots.

The snapshot shows roles and names, not ids or test ids. To see an element's
attributes, when you need a target for something you only check:

```bash
b-plus eval "el => el.outerHTML" e5
```

## Commands

### Browser and page

```bash
b-plus open                                # a browser with a blank page
b-plus open http://localhost:3000 --headed             # show the window
b-plus open http://localhost:3000 --browser=firefox    # default: chrome
b-plus open http://localhost:3000 --viewport=390x844   # default: 1280x720
b-plus open http://localhost:3000 --persistent         # keep cookies and storage between runs
b-plus open http://localhost:3000 --profile=./profile
b-plus open http://localhost:3000 --executable=/path/to/chrome
b-plus goto https://example.com
b-plus go-back
b-plus go-forward
b-plus reload
b-plus resize 390 844
b-plus close
b-plus delete-data                         # delete the session's profile and state
```

### Actions

```bash
b-plus click e3
b-plus click e3 right                      # or middle
b-plus click e3 --modifiers=Shift,Control
b-plus dblclick e7
b-plus hover e4
b-plus fill e5 "some text"                 # replaces the value
b-plus fill e5 "some text" --submit        # then presses Enter
b-plus type "some text"                    # types into the focused element
b-plus type "some text" --slowly
b-plus select e9 "Option label or value"
b-plus check e12
b-plus uncheck e12
b-plus drag e2 e8
b-plus upload ./photo.png                  # into an open file chooser
b-plus upload ./photo.png --target=e14
b-plus dialog-accept                       # also: dialog-accept "prompt text"
b-plus dialog-dismiss
```

A command that opens an alert, confirm or prompt reports it. Answer it with
`dialog-accept` or `dialog-dismiss` before going on.

### Reading the page

```bash
b-plus snapshot
b-plus snapshot e5                         # part of the page
b-plus snapshot --depth=4
b-plus snapshot --boxes                    # add element bounding boxes
b-plus snapshot --filename=page.yml
b-plus find "Total"                        # matching snapshot lines with context
b-plus find "/total: \d+/i" --regex
b-plus eval "() => document.title"
b-plus eval "el => el.value" e5
b-plus screenshot
b-plus screenshot e5 --filename=card.png
b-plus screenshot --full-page
b-plus pdf --filename=page.pdf
```

### Keyboard and mouse

```bash
b-plus press Enter
b-plus press Control+A
b-plus keydown Shift
b-plus keyup Shift
b-plus mousemove 150 300
b-plus mousedown
b-plus mouseup right
b-plus mousewheel 0 600
```

### Tabs

```bash
b-plus tab-list
b-plus tab-new https://example.com
b-plus tab-select 0
b-plus tab-close 1
```

### Console and network

```bash
b-plus console                             # also: console error, console warning
b-plus console --clear
b-plus requests                            # --static adds images, styles and scripts
b-plus requests --filter=/api/
b-plus request 2
b-plus request-headers 2
b-plus request-body 2
b-plus response-headers 2
b-plus response-body 2 --filename=body.json
b-plus route "**/api/users" --status=200 --body='[{"name":"Ada"}]' --content-type=application/json
b-plus route "**/*.png" --abort
b-plus route "**/api/*" --header="X-Debug: 1" --remove-header=Cookie
b-plus route-list
b-plus unroute "**/api/users"
b-plus unroute                             # all routes
b-plus network-state-set offline
b-plus network-state-set online
```

### Cookies and storage

```bash
b-plus state-save auth.json                # cookies and localStorage
b-plus state-load auth.json
b-plus cookie-list --domain=example.com
b-plus cookie-get session
b-plus cookie-set session abc123 --httpOnly --secure --sameSite=Lax
b-plus cookie-delete session
b-plus cookie-clear
b-plus localstorage-list
b-plus localstorage-get theme
b-plus localstorage-set theme dark
b-plus localstorage-delete theme
b-plus localstorage-clear
b-plus sessionstorage-list
b-plus sessionstorage-get theme
b-plus sessionstorage-set theme dark
b-plus sessionstorage-delete theme
b-plus sessionstorage-clear
```

### Setup

```bash
b-plus install --skills                    # add this skill to .claude/skills
b-plus install --skills=agents             # or to .agents/skills
b-plus install-browser                     # download Chrome for Testing and ChromeDriver
b-plus doctor                              # what is installed and what is missing
```

## Sessions

Each session is its own browser. The default session is named `default`.

```bash
b-plus -s=checkout open https://example.com
b-plus -s=checkout click e6
B_PLUS_CLI_SESSION=checkout b-plus snapshot
b-plus list                                # sessions of this workspace
b-plus list --all                          # of every workspace
b-plus -s=checkout close
b-plus close-all
b-plus kill-all                            # end stuck browsers and processes
b-plus -s=checkout delete-data
```

- `open` on a session that is running restarts it.
- A headless session closes after an hour without commands. `open
  --idle-timeout=<seconds>` changes that, 0 turns it off.
- Sessions belong to a workspace: the nearest directory at or above the current one
  that has a `.b-plus` folder, which `b-plus install` makes. Without one, all
  directories share sessions.

## Output

- `--raw` prints only the result: the value of `eval` as JSON, or the tree of
  `snapshot`.
- `--json` prints the response as one JSON object.
- Snapshots, screenshots and downloads are written to `.b-plus-cli/` in the current
  directory. Keep it out of git.

## Environment

| Variable | Sets |
|---|---|
| `B_PLUS_CLI_SESSION` | the session when `-s` is not given |
| `BPLUS_CHROME`, `BPLUS_CHROMEDRIVER`, `BPLUS_FIREFOX` | other browser binaries |
| `BPLUS_CACHE_DIR` | where sessions, profiles and downloaded browsers live |

## Coming from playwright-cli

The command names and snapshots work the same way. Differences:

- Printed code is Blood (`page.click("#save")?`), not JavaScript.
- Not available: `attach`, `detach`, `drop`, `run-code`, `generate-locator`,
  `highlight`, media emulation, tracing and video commands, the dashboard and
  debugger commands, WebMCP and WebKit. Tests can emulate media and record, see
  [testing.md](testing.md).
- With Firefox, request and response bodies cannot be read, HTML5 drag and drop
  does not work and downloads are not announced.
