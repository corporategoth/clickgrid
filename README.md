# ClickGrid

A World of Warcraft: Forever addon that shows a grid of what your mouse clicks do, read from
[Clicked](https://github.com/Snakybo/Clicked), Clique, the game's own click casting or its Key Bindings. Mouse buttons are rows;
modifiers are columns. Change a binding and the grid follows.

## Requirements

- World of Warcraft: Forever (interface 16001).
- At least one source of bindings: Clicked (written against v1.19.2), Clique (written against v5.1.8) or the
  game's click casting. The Clique and game readers are written from their source code and not yet confirmed in game.

## Install for play-testing

```sh
tools/link.sh "/path/to/World of Warcraft/_forever_/Interface/AddOns"
```

Restart the game the first time (a new addon is not picked up by `/reload`).

## Commands

| Command | Does |
| --- | --- |
| `/clickgrid` | Open the settings |
| `/clickgrid show` / `hide` | Show or hide the grid |
| `/clickgrid toggle` | Switch the grid on or off, as the show/hide key does |
| `/clickgrid lock` / `unlock` | Lock it in place (clicks pass through) or let it be dragged |
| `/clickgrid edit` | Start or end dragging rows and columns into a new order |
| `/clickgrid debug` | A copy box with the target values, what was read from your bindings and where each text is |

A key can show and hide the grid. None is set to start with: choose one on the General tab, or in the game's **Key
Bindings** under ClickGrid.

## Reading a cell

| Line | Shows |
| --- | --- |
| Top, green | Cast on a friendly unit frame |
| Middle, yellow | Cast on any unit frame, friend or enemy, with neither chosen (shown once, not on both lines) |
| Middle, purple | A binding that works away from unit frames too |
| Middle, white | Select target, unit menu |
| Bottom, red | Enemy cast, while a living enemy is targeted |
| Bottom, gray | Enemy corpse cast on a dead enemy; otherwise your friendly resurrect |

## Custom macros

`/cast` and `/use` lines are read; everything else is ignored. `help` and `harm` choose friendly or enemy, and
`dead` chooses the corpse line. If any cast cannot be placed (or the macro uses `/castsequence` and the like), the
cell shows the macro's name. The game casts one spell per click, so when a cast always runs (no condition other
than the target) and you have learned it, the casts after it on that line are not shown. "My labels" in the settings
replaces any line with your own text.

## Settings

Open them with `/clickgrid`, the gear at the grid's top left, or, if you turn it on, by right-clicking the grid. They
are also under the game's **Options > AddOns**. The gear can be turned off. Right-click is off to start with and can
work while unlocked or always. With **Always**, a locked grid no longer lets mouse clicks through.

| Tab | Holds |
| --- | --- |
| General | Show, lock, gear, right-click, unlearned spells, dimming what you cannot cast (off by default), sharing |
| Layout | Cell sizing (five modes), spacing, alignment, headers, name or icon casts, row and column order |
| Appearance | Fonts and colors, header icon colors, backgrounds, lines between cells, border |
| Names & labels | Names for rows and columns, and your own text for any line of any cell |

Settings are shared or per character, and can be copied from another character. A typed label is saved for this
character or for all characters (yours wins where both label the same line), and can be edited or deleted. A line can be set to **Show**, **Always show** (whatever you target) or **Always hide**, and a label to
**Ignore dimming**; otherwise a label that replaces a cast dims when that cast would.

## Reordering

Check **Edit order on the grid** on the Layout tab, or type `/clickgrid edit`. Drag a row or column header to where
you want it; hovering shows what you will move. Without headers on one side, drag a cell instead; without any, the
direction you drag chooses the row or the column. Uncheck the box, or repeat the command, to finish. Combat ends it.
The Order buttons on the same tab move one step at a time.

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md). In short:

```sh
python3 tools/setup_lint.py   # once
python3 tools/check
```

[docs/behavior.md](docs/behavior.md) says what the addon does in detail, and [docs/dev/](docs/dev/) how it is built.
`tests/wow.lua` is a small fake of the game API; it cannot prove behavior in the real game.

## Licenses

ClickGrid is under the MIT + Attribution license in `LICENSE`, copyright Preston A. Elder. `Core/Castable.lua`, `UI/Game.lua` and `UI/Castable.lua` adapt
Rotation Master code (MIT + Attribution). `Libs/` holds Ace3 (see `Libs/Ace3-LICENSE.txt`) and LibSharedMedia-3.0
(LGPL 2.1, whose text is beside it).
