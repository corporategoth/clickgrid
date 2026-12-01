# ClickGrid: instructions for Claude Code

World of Warcraft: Forever addon (Lua 5.1, interface 16001) that shows a grid of what each mouse click does, read from
the Clicked addon. Display only. Start with `README.md`, `CONTRIBUTING.md`, `docs/behavior.md` and
`docs/dev/architecture.md`; the details behind the rules below are in `.claude/learnings/`.

## Directives (read these before touching anything)

1. **Never run a command that discards changes**: no `git reset`, `checkout --`, `restore`, `clean`, `stash`,
   `switch -f`, `merge/rebase --abort`, `worktree remove -f`. Revert by reading the file and editing it. Commit explicit
   paths (`git add <file>`), never `-A`, `.` or `commit -a`. Work on your own branch (`claude/<topic>`).
2. **The project folder is usually the live install.** The maintainer's game loads it through a link
   (`tools/link.sh`), so a half-made change on the checked-out branch is what the game sees. `learnings/live-install.md`.
3. **Every check is green**: `python3 tools/check`. A failing test comes first for every change in behavior.
4. **The fake game cannot prove the game.** `tests/wow.lua` stands in for the client. Say what was not checked in game.
   When the fake accepts something the client would not, fix the fake first and watch the test fail.
5. **Never compare, calculate with or index by a value the client may hide** (`issecretvalue`). Read through
   `ns.Game`; an unreadable answer never dims and never guesses. `learnings/game-api.md`.
6. **The grid is plain, non-secure frames** and never casts. It must not resize or move when the target changes.
7. **Saved settings outlive releases.** New settings get a default in `Core/Config.lua`; a changed meaning needs a
   migration there with a test. Never discard what you do not understand.
8. **User-facing text is American English** (color, behavior, gray).
9. **Docs describe how things are. Planning documents are never stored in the repository** (no plans, roadmaps,
   to-do lists, proposals, specs of work to come). Update `docs/behavior.md` with the code.
10. **Generated and vendored files are never hand-edited**: `Media/Headers/*.tga` (run `Media/Headers/make.py`),
    `Libs/` (pinned by `Libs/UPSTREAM.json`; `tools/libs.py --write` only after a deliberate update),
    `tools/vendor/`.
11. **Releases hold only what the game loads**; `python3 tools/package_release.py --check` proves it. Never put a
    credential in a file. `learnings/releases.md`.
12. **Every original source file starts with the copyright notice line**; `python3 tools/copyright.py --write` adds it.
13. **In-game probes need a copy box.** Anything a tester must paste back goes into a selectable window
    (`/clickgrid debug`), not only chat.

## Where things are

| Need | Look at |
| --- | --- |
| What the addon does, in detail | `docs/behavior.md` |
| Layout, load order, data flow | `docs/dev/architecture.md` |
| Commands: checks, hooks, packaging | `docs/dev/running-things.md` |
| Release procedure | `docs/release/RELEASING.md`, `docs/release/BETA.md` |
| Review personas | `.claude/agents/` (`backend-developer`, `frontend-developer`, `security-analyst`, `test-fanatic`) |

## Quick commands

```sh
python3 tools/check --static          # seconds: syntax, hygiene, notices, libraries, art, static analysis
python3 tools/check                   # everything: adds both Lua versions, tool tests, the package
luajit tests/run.lua                  # the addon's tests alone
python3 tools/package_release.py --parity   # the offline packager equals the vendored one
```

## When reviewing

Use the four personas in `.claude/agents/`. Each ends with the same rule: do not raise work to prove you did
something; if the findings are minor or only fix your own mistakes, say nothing needs to change.
