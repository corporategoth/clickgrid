# Architecture

## Flow

```
Clicked  ->  Sources/Clicked  ->  Core/ClickedMap  ->  Core/Model  ->  Core/Layout  ->  UI/Grid
             (reads bindings)     (entries)            (cells)         (pixels)         (frames)
```

A source produces entries `{ button, mods, line, text, icon, ref, when, unknown }` and says when they changed.
Nothing after the source knows about Clicked. `ns.Refresh()` coalesces changes into one rebuild per frame.

A target change only shows and hides lines (`Grid.setTargetLine`); dimming only changes opacity
(`Grid.setRunDim`). Neither measures or moves anything.

## Files, in load order (`ClickGrid.toc`)

| File | Holds | Game calls |
| --- | --- | --- |
| `Bindings.xml` (loaded by the game itself, not listed in the TOC) | The show/hide key | no |
| `Core/Keys.lua` | Key names, row and column order, names | no |
| `Core/Macro.lua` | `/cast` and `/use` parsing | no |
| `Core/ClickedMap.lua` | Clicked's rules: which lines a binding fills | no |
| `Core/Records.lua` | Other sources' casts, put in the shape ClickedMap reads | no |
| `Core/CliqueMap.lua` | Clique's rules: which of its bindings a click runs | no |
| `Core/BlizzardMap.lua` | The game's click casting, and what it replaces | no |
| `Core/Model.lua` | Entries and typed labels to cells | no |
| `Core/TargetLine.lua` | Which target line shows | no |
| `Core/Layout.lua` | Sizing modes and positions | no |
| `Core/Style.lua` | Which font and color apply | no |
| `Core/Config.lua` | Defaults, migrations, shared and per-character settings | no |
| `Core/Castable.lua` | Whether a cast should dim, from facts | no |
| `UI/Icons.lua` | What a header or cast is drawn from | no |
| `UI/Game.lua` | Guarded game reads; secrets become nil | yes |
| `Sources/Clicked.lua` | Reads Clicked; the spell and item lookups every source shares | yes |
| `Sources/Clique.lua` | Reads Clique | yes |
| `Sources/Blizzard.lua` | Reads the game's click casting | yes |
| `UI/Grid.lua` | Draws the grid, gear and width handles | yes |
| `UI/Castable.lua` | Gathers castability facts and dims | yes |
| `UI/EditMode.lua` | Drag-to-reorder | yes |
| `Options/Options.lua` | The settings table (AceConfig) | yes |
| `Options/Window.lua` | ClickGrid's own settings window | yes |
| `ClickGrid.lua` | Events, rebuild, slash command, debug box | yes |

## Saved variables

`ClickGridDB` holds `shared` settings, `chars[<name-realm>]` (`useShared`, `own`, `overrides`) and `version`.
`Core/Config.lua` fills missing keys with defaults without replacing stored values (false included). A stored
meaning that changes gets a migration keyed on `version`.

## Tests

Three layers, all in `python3 tools/check`:

1. **Unit tests:** `tests/run.lua` runs every `tests/test_*.lua`. Core files are loaded alone; everything else runs
   against `tests/wow.lua`, a small fake. Several tests load the real Ace3 from `Libs/` into it.
2. **Game specs:** `luajit tests/wow-addon-tester/cli.lua tests/spec` loads the add-on from its TOC on the Forever API
   surface with [WoW Addon Tester](../../tests/wow-addon-tester) (a vendored copy; never edit it). New behavior tests go here.
3. **UI drawing:** `python3 tools/ui_test.py` draws the grid and settings in Addon Mockery Forever, with demo bindings
   from `tests/ui/`, and fails on any problem it reports. It is skipped when node or the simulator is missing, as in CI.

None of them shows real text metrics, UI scale or taint: confirm those in game.

## Adding a binding source

Add `Sources/<Name>.lua` with `available()` (whether it has anything to read), `read()` returning entries (or nil
and a reason), and `onChange(fn)`; add it to `ns.sources` and the TOC. Translate its bindings with `Core/Records.lua`
rather than building entries by hand. A source whose bindings replace the others' returns the taken slots as a third
value.
