# The test runner window

A native window (`b-plus-ui`) that runs tests and goes back to any step of
a run. It opens on the person's screen, and the command returns only when the window is
closed, so run it when they ask for it.

```bash
b-plus test --ui                      # every test; filters work: b-plus test --ui login
b-plus show-trace                     # the recording of the last `test --trace`
b-plus show-trace path/to/trace       # any recording
```

`b-plus doctor` shows whether the window is installed (`test UI`). On Linux it needs a
display and a Vulkan driver (Debian and Ubuntu: `apt-get install mesa-vulkan-drivers`).
Without them, `b-plus test --trace` still records a run to read as files.

## What the person sees

- Left: tests by suite, each with a run button, and a Runs tab with the last ten runs.
- Middle: the page before and after the chosen step, with the element it used marked,
  and the network requests and console messages below.
- Right: the steps of the chosen test. A failed assertion shows Expected and Got.
- Bottom: a bar for every step of the run. A tall one took long, a red one failed.
  Drag along the bars to move through the run, or press play.

A run started in the window compiles the tests first, so it picks up edits. After a
failed run the window is at the step that broke.

## Keys

| Key | Does |
|---|---|
| R | run the same tests again |
| S | stop |
| N | next failure |
| ↓ ↑ | next or previous step |
| ← → | before or after a step |
| space | play or pause |
| / | filter tests |
| H | marks on the page |
| D | network and console |
| F | test list |
| esc | back to the whole test |
| ? | list the keys |

## Keep in mind

- A recording holds pictures of the pages and the text the tests type, passwords
  included. Runs from the window are kept in `e2e/.b-plus/runs`, `--trace` recordings in
  `e2e/test-results/trace`, both ignored by git. Look before sharing one.
- Recording takes pictures around every step, so do not time recorded runs.
