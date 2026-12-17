# Addon site text

Text for the CurseForge, Wago and WoWInterface project pages. The logo is in `Assets/Branding/`.

## Name

ClickGrid

## Summary (short description)

See what every mouse click casts: an on-screen grid of your click-casting bindings, by mouse button and modifier.

## Description

**What does Shift + middle click do again?** ClickGrid puts the answer on your screen.

It reads your mouse bindings from [Clicked](https://github.com/Snakybo/Clicked), Clique, the game's own click
casting or its Key Bindings and draws them as a grid: mouse buttons down the side, modifiers (Ctrl, Shift, Alt and combinations) across
the top. Change a binding and the grid follows. ClickGrid only displays: it never edits a binding and never casts anything.

### Reading a cell

- **Green:** what the click casts on a friendly unit frame.
- **Purple:** bindings that also work away from unit frames.
- **White:** select target and unit menu.
- **Red:** your enemy cast, while a living enemy is targeted.
- **Yellow:** a cast on any unit frame, friend or enemy.
- **Gray:** your corpse cast on a dead enemy, otherwise your resurrect.

### Make it yours

- Spell names or icons; words or icons for the row and column headers.
- Fonts, colors, backgrounds, cell lines and border, per row, column, cell or kind of cast.
- Five sizing modes, with manual column widths if you want them, and nine anchor points.
- Drag headers to reorder rows and columns, and rename any of them.
- Replace any line with your own label, for macros or anything else you want spelled out.
- Optionally dim casts you cannot use right now (cooldown, resource, range, combat, pet or form).
- Show it always, only in combat or only out of combat, and bind a key to show and hide it.
- Settings shared across characters or kept per character.

### Commands

`/clickgrid` opens the settings (also under Options > AddOns). `/clickgrid toggle` shows or hides the grid,
`/clickgrid edit` reorders it, and `/clickgrid debug` gives a copyable report for bug reports.

### Requirements

- World of Warcraft: Forever.
- Clicked, Clique, the game's click casting or its Key Bindings. HealBot, VuhDo and Cell are not read.

### Feedback

Please include the `/clickgrid debug` report when something in the grid is not what you expected.

[Report an issue](https://github.com/corporategoth/clickgrid/issues) · [Buy me a coffee](https://buymeacoffee.com/corporategoth)
