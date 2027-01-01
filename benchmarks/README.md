# Benchmark results and code

The data behind the [README benchmarks](../README.md#benchmarks).

| File | What it holds |
| --- | --- |
| [trello.json](trello.json) | Trello, 18 tests: medians and 95th percentiles for each client, 24 rounds |
| [todo.csv](todo.csv) | Todo app: every full command time, 5 rounds of 10 and 50 tests |
| [projects.json](projects.json) | Existing Playwright suites: passes and summed test time by project |
| [boards.json](boards.json) | Trello boards with 80 cards, 20 rounds. An earlier run, without Selenium |
| [rounds.csv](rounds.csv) | Step time and peak memory for every Trello and 80-card round, with an earlier Firefox run |
| [selenium](selenium) | The Selenium tests, in Java |

The b-plus client in the Trello, 80-card and Firefox runs is the proof-of-concept
build from 29 December 2026. The todo runs used b-plus 0.1.1.

## Run the Selenium todo tests

They have the same steps as the b-plus, Playwright and Cypress tests. Every test gets
its own cookies, storage and tab. Export `CHROME` and `CHROMEDRIVER` with the paths of
the two executables, then run:

```bash
cd benchmarks/selenium
python3 -m http.server 18479 --bind 127.0.0.1 -d site &
mvn -B -Dwebdriver.chrome.driver="$CHROMEDRIVER" -Dtests=10 test
```

Use `-Dtests=50` for the longer run.

`SeleniumAdapter.java` is the Trello client. It runs the same plan as the other
clients, but the harness that starts it is not in this repo.
