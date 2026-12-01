# Contributing

## Setup

You need `python3`, Lua 5.1 (`lua5.1` and `luac5.1`) and LuaJIT.

```sh
python3 tools/setup_lint.py
```

downloads the pinned WoW static checker and verifies its checksum. Then install the commit guard:

```sh
python3 tools/install_hooks.py --install
```

It runs `tools/check --commit` (the static checks and the tests) before each commit and keeps whatever hook was there. `.pre-commit-config.yaml`
describes the same gates for `pre-commit run`.

## Working

- Branch from `master`; one topic per branch.
- Write the failing test first. `python3 tools/check` must be green.
- Update `docs/behavior.md` when behavior changes. Planning documents are not committed.
- New source files need the copyright line: `python3 tools/copyright.py --write`.
- Commit subjects use `feat:`, `fix:`, `docs:`, `test:`, `chore:` and the like; beta release notes are built from them.
- To try a change in game, link the folder with `tools/link.sh` and say in your pull request what you checked there.

## License

Contributions are accepted under the terms in `LICENSE`. Libraries in `Libs/` keep their own licenses.
