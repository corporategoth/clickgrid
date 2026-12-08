# Running things

| Command | Does |
| --- | --- |
| `python3 tools/check --static` | Syntax, hygiene guards, copyright notices, library pins, header art, static analysis |
| `python3 tools/check --commit` | The static checks and the LuaJIT tests: what the commit hook runs |
| `python3 tools/check` | The static checks, tests on Lua 5.1 and LuaJIT, tool tests, package check |
| `luajit tests/run.lua` | The addon's unit tests |
| `luajit tests/wow-addon-tester/cli.lua tests/spec` | Specs of the add-on loaded as the game loads it |
| `python3 tools/test_devtools.py` | Tests for the packager, release plan and guards |
| `python3 tools/setup_lint.py` | Download the pinned static checker (once) |
| `python3 tools/lint.py --report-all` | Every diagnostic; new ones against `tools/lint-baseline.json` fail |
| `python3 tools/copyright.py --write` | Add or update the copyright line |
| `python3 tools/libs.py --check` | Vendored libraries match `Libs/UPSTREAM.json` |
| `python3 Media/Headers/make.py` | Redraw the header icons and the gear |
| `python3 tools/package_release.py --check` | Build the release zip offline and verify it |
| `python3 tools/package_release.py --parity` | Compare with the vendored BigWigs packager (committed files) |
| `python3 tools/release_notes.py --tag 1.0.0 --target gitea` | Preview release notes |
| `python3 tools/release_plan.py --tag 1.0.0 --dry-run` | Preview which sites a tag would reach |
| `python3 tools/lint_workflows.py` | Check the CI workflow files |
| `python3 tools/ui_test.py` | Draw the grid and settings in Addon Mockery Forever |
| `tools/link.sh <AddOns folder>` | Link this folder into the game |

In game: `/clickgrid` (settings), `/clickgrid show|hide|toggle|lock|unlock|edit|debug`.
