# How ClickGrid behaves

ClickGrid is a World of Warcraft: Forever addon that reads your Clicked bindings and draws a grid saying what each
click does. When a binding changes, is added or is removed, the grid follows without further work. It only
displays: it edits no bindings and casts nothing. Two things it must never do: resize or shift when the target
changes, or confidently show the wrong spell (showing a macro's name is better than guessing).

## Constraints

- World of Warcraft: Forever, TOC interface 16001. Lua 5.1. Only Forever is supported.
- ClickGrid is written against Clicked v1.19.2.
- Forever can hide some values from addons. Never compare or compute with a value that is secret
  (`issecretvalue`). Rotation Master's notes list `UnitCanAttack`, `UnitIsDead`, `UnitIsDeadOrGhost` and
  `UnitIsFriend` as not restricted.
- The grid uses only its own non-secure frames, so it may change text during combat.
- Clicked does not reload bindings during combat; the grid does not need to either.

## Unlearned spells

Clicked can list a binding as active although the character has not learned the spell. A setting chooses
what happens: **hide** (the default) or **show dimmed**. It is part of the settings, so it is shared
or per character.

- Hidden: the cast reserves no space, so a row or column with nothing else is dropped until it is learned.
- Dimmed: the cast takes space like any other and keeps its own color, faded, so it cannot be mistaken
  for the gray dead casts. How strong the fade is can be set; the default is 40%. On a line
  that joins learned and unlearned casts, only the unlearned names are faded, by darkening their color
 .
- The grid rebuilds when the known spells change. The same applies to each cast inside a macro
 . An unlearned macro cast never pushes a learned spell off a line.
- A macro casts one spell per click. Once a learned cast that always runs is on a line (no condition but the target:
  `@unit`, `target=`, and, on a unit frame line, `help`, `harm` or `dead`), the macro's later casts on that line are
  not shown. A cast with `combat`, `mod`, several groups or any other condition does not stop the ones after it.
- Overrides are never hidden; for dimming see "Label options". Items always count as learned.

Clicked uses `IsSpellKnown(id, false)` in `Addon:IsBindingValidForCurrentState`.

## Dimming what cannot be cast right now

An option, **off by default**, dims casts that cannot be used at this moment: on cooldown, out of
range, not enough mana or other resource, or otherwise unusable. Each reason can be turned off
separately. It never hides, moves or resizes anything.

- Look: the same fade as unlearned dimming, with its own strength (default 40%); icons are also
  desaturated. On a joined line only the affected casts fade.
- The rules are Rotation Master's, which already handles Forever; ClickGrid does not need it installed.
  Sources in the `rotationmaster` repository:
  - `Core/action_policy.lua` (`buildReadiness`): a cast is ready when known, usable, off cooldown and in range.
  - `Platform:IsSpellUsable` (see `Conditions/spell_usable.lua`): returns usable and lacking-resource from
    `C_Spell.IsSpellUsable` / `IsUsableSpell`, which also covers form and reactive requirements.
  - `Platform/spells.lua` (`IsSpellReady`, `flagReadiness`): uses cooldown times when readable, where a
    cooldown ending within the global cooldown counts as ready. When times are hidden it uses the
    never-secret flags. `isOnGCD` alone is not trustworthy when polled, so it also checks that a global
    cooldown is actually running.
  - `Platform/spells.lua` (`IsSpellKnown`) for learned spells, `Platform/range.lua` for range,
    `IsItemReady` and `GetItemRangeState` for items, and `CanReadValue` for secrets.
- No countdowns are shown.
- A cast bound only for or against certain states also dims when those do not hold: combat (Clicked's
  load setting, or `combat`/`nocombat` in a macro clause), and Clicked's form and pet settings
 .
- Range needs a unit: for friendly and friendly dead lines, the mouseover unit if it is
  friendly, else the target if friendly; for enemy, either and global lines, the target. With no suitable
  unit, or a spell with no range, range never dims.
- Items: item usability, range and cooldown where readable.
- An unreadable or unknown answer never dims.
- Range has no event, so while the option is on and the grid is shown it is checked a few times a second.
  With the option off, none of this work runs.
- Select and Menu are never dimmed. Typed labels: see "Label options".

## Name, icon or both

A setting shows each cast as **name** (default), **icon**, or **both**, icon
before the name. Items use the item icon, unsorted macros their Clicked macro icon. Select, Menu and
typed labels are always words. Joined casts in icon mode sit side by side. Icon size can be
set; by default it matches the line's font size. Dimming applies to icons too.

Icons have no text color, so in icon mode green, red, gray, yellow and purple would be lost. Each cast icon can
have a thin border in its line's color; it is on by default.

## Header labels

Headers can be **icons**, **words** or **none**. Row headers and column headers are chosen
separately; both default to words.

- Icons: rows show a mouse with the clicked button highlighted (wheel with a direction; buttons 4 and up
  show their number, so typed button names are not shown). Columns show key caps for Ctrl, Shift and Alt,
  several for a combination. The Normal column has an empty header, and if it is the only column, the
  header row takes no space.
- None: that header row or column is not drawn and takes no space.
- The icon artwork is made for this addon.

## Reading Clicked

- List bindings with `Clicked:IterateActiveBindings()`. Only these, so the grid follows the character and
  Clicked's load conditions.
- Rebuild after `hooksecurefunc(Clicked, "ProcessActiveBindings", ...)`, which Clicked calls after it
  reloads bindings and after some option changes. Also rebuild at login. Combine several calls in one
  frame into one rebuild.
- `binding.keybind` looks like `BUTTON1`, `CTRL-BUTTON4`, `ALT-CTRL-SHIFT-MOUSEWHEELUP`. Ignore anything
  that is not a mouse button or wheel, and empty keybinds.
- `binding.targets.hovercastEnabled` with `hovercast.hostility` (`ANY`, `HELP`, `HARM`) and
  `hovercast.vitals` (`ANY`, `ALIVE`, `DEAD`) is the unit frame side.
  `binding.targets.regularEnabled` with the list `targets.regular` is the other side.
- Clicked's own flags are not enough. It never casts unmodified `BUTTON1` or `BUTTON2` outside unit
  frames, even if `regularEnabled` is true, and select target and unit menu are unit-frame only. Apply
  the same rules (`Addon:IsRestrictedKeybind`, `Addon:IsRestrictedAction` in `Core/Utils.lua`). This
  matters: macros bound to left click often have both flags set.
- `binding.action` holds `spellValue` (spell ID or name), `itemValue`, `macroValue`, `macroName`.
  Show spell and item names without rank text. If a name is not loaded yet, rebuild when
  the game reports it.
- Action types: `SPELL`, `ITEM`, `MACRO`, `UNIT_SELECT` ("Select"), `UNIT_MENU` ("Menu"),
  `CANCELAURA` ("Cancel <name>", placed as a global line), `APPEND` (not shown).
- Clicked's option to also bind unused modifiers (`bindUnassignedModifiers`) is ignored: the grid shows a
  binding only in the column it was configured for.
- If Clicked is missing or its data does not have the expected shape, show an empty grid and say why once
  in chat. Never raise errors repeatedly.

### Source interface

A source produces a list of normalized entries (mouse button, modifier set, line, text) and tells the
grid when they changed. The grid, layout and settings know nothing about Clicked.

## Grid content

Rows are mouse buttons, in the order Left (1), Middle (3), Right (2), button 5, button 4, then buttons 6
and up in number order, then wheel up and wheel down. Any
number of buttons is supported.

Columns are Normal, Ctrl, Shift, Alt, then any modifier combinations.

**Empty rows and columns are dropped.** A row or column with nothing to show (no binding and no override)
is not drawn, and comes back as soon as it has something. This includes the Normal column and the Left,
Middle and Right rows. As with sizing, this depends only on what is bound, never on the current target: a
row whose only cast is a currently hidden target line stays. A setting turns dropping off, which then
always shows Left, Middle, Right, buttons 5 and 4 and the four basic columns; it is on by default
. If nothing at all is bound, the grid draws nothing while locked and a placeholder while
unlocked, so it can still be moved.

**Button names.** The player can rename every button from 4 up. Defaults are "Back" for 4, "Forward" for
5 and "Button N" for the rest. Names are part of the settings, so they are shared or per
character and are copied with them. Everything else that refers to a row (styles, widths,
overrides) uses the button number, so renaming never loses anything.

### Lines in a cell

```
top      friendly        green, shown whenever bound
middle   either          yellow, centered: a cast on unit frames for friend and enemy alike
middle   global          purple, centered
middle   special         white, centered ("Select", "Menu")
bottom   target line     red or gray, one of three at a time
```

The target line:

| Current target | Shows |
| --- | --- |
| Attackable and alive | enemy cast (red) |
| Attackable and dead | enemy dead cast (gray), such as Cannibalize |
| No target, or not attackable (a dead friend included) | friendly dead cast (gray), such as a resurrect |

If the matching cast is not bound, the line is blank.

The intent is that a hostile or neutral corpse shows the enemy dead cast and a friendly corpse the friendly
dead cast. So check death first: a dead target is an enemy if it is not friendly to the player
(`UnitIsFriend`), because `UnitCanAttack` may be false for corpses. A living target is "attackable" by
`UnitCanAttack("player", "target")`. The line must update when the target changes and when the current
target dies or is revived or changes faction. Only the selected target counts, not the mouseover. If a
needed value is unreadable, the target line is blank.

### When the grid is shown

"Enable the grid" turns it off entirely. With it on, "Show the grid" picks Always, Only in combat or Only out of
combat. Entering or leaving combat only shows or hides the grid: nothing is measured, rebuilt or moved, and the
dimming checks pause while it is hidden. The grid stays in view regardless while the settings window is open or
order editing is on, so a grid set to "only in combat" can still be placed. A login in combat counts as in combat.

The show/hide key (`Bindings.xml`, unset by default) and `/clickgrid toggle` flip "Enable the grid". If that turns
the grid on while the combat choice keeps it off screen, chat says so. The key can be set in the game's Key Bindings
or on the General tab; the game refuses binding changes in combat, and the tab says which action a taken key had.

### Where bindings come from

Every source that has something is read, and their casts share the grid.

**Clicked** is described below and in the Clicked facts section.

**Clique** (its active profile). A binding with any set other than "global" and "hovercast" is on unit frames;
"hovercast" and "global" put it on the purple line (and on frames too), except plain left and right clicks. "friend"
and "enemy" restrict it and beat an unrestricted binding on that unit; otherwise a binding that names a combat phase
or specialization beats one that does not, then the later one wins. A cast limited to one combat phase dims in the
other (with dimming on). An unrestricted cast that works everywhere is only the purple line, and one that is only on unit frames, with neither
friendly nor hostile chosen, is the yellow line (the same for Clicked and the game's own click casting).

**The game's click casting** (`C_ClickBindings`) is unit frames only. Its spell, macro and pet bindings run instead
of any addon's on the same click, so they replace the other sources' lines there, apart from the purple line. Its own
plain left-click target and right-click menu are not drawn, and with nothing else set it counts as unused.

**The game's Key Bindings** (and keys that addons set there, such as ShamanPower's) are read for every mouse button
and wheel, with or without Ctrl, Shift and Alt: `GetBindingAction` for each key. A spell, item or macro binding is shown
as that cast; a ShamanPower key is shown as the spell ShamanPower says it casts now (its shield, weapon imbue or the
totem assigned to an element); anything else is shown by the name the game has for the command, without a leading
"Cast " (a click on a frame shows as "Click frame"). They work away from unit frames, so they are on the purple line. Clicked and Clique bind their clicks over
key bindings, so a key binding is hidden on a click where one of them has a cast on the purple line. The game's own
camera and turn clicks and mouse wheel zoom are not drawn, and with nothing else bound this counts as unused.

For the two above, which have no friendly/enemy choice of their own, a spell that only helps is on the friendly line, one that
only harms is on the enemy line, and any other is on both.

### Where a spell or item goes

| Unit frame side | Other side | Lines |
| --- | --- | --- |
| friendly, alive or any | off | friendly |
| enemy, alive or any | off | enemy |
| friendly, dead | off | friendly dead |
| enemy, dead | off | enemy dead |
| any hostility, alive or any | off | friendly and enemy |
| any hostility, dead | off | friendly dead and enemy dead |
| off | on | global |
| any, any | on | global |
| restricted by hostility or vitals | on | its unit frame lines, and global |

Every target unit on the other side (including mouseover) counts as global. When several entries land on
one line, show them joined with " / " in a stable order.

### Macros

Clicked names an unnamed custom macro only "Run custom macro", and a left click is often a
single macro holding all of its casts. For example:

```
/run RM_Announce(...) ; /cast [@mouseover,help,nodead]Flash of Light;[@mouseover,help,dead,nocombat]Redemption; [@mouseover,harm,dead,nocombat]Cannibalize; [@mouseover,harm,nodead]Holy Strike
```

(In the saved data each command may be on its own line.)

- Read `/cast` and `/use` lines. Ignore every other command, including `/run`, `/script` and `/click`.
- Each `;` clause is placed by its conditions: `help` is friendly, `harm` is enemy; `dead` selects the
  dead line and its absence (or `nodead`) the alive line. Several bracket groups on one clause place it
  once for each group. Other conditions, such as `nocombat`, do not affect placement.
- When a binding's unit frame side is on, including when the other side is on too, a macro produces
  friendly, friendly dead, enemy and enemy dead entries from these, and no extra global line
 . This is an exception to the table above.
- If any cast clause cannot be placed (no `help` or `harm`), or the macro uses something the parser does
  not understand (such as `/castsequence`), or it has no cast lines, the whole macro is shown by its
  Clicked macro name on a purple middle line. No half-sorted macros.
- A macro on a binding that is only global is shown as its spell names joined on the global line, or its
  macro name if it cannot be read.
- For a macro, `help`/`harm` clauses decide the line even when Clicked's own hostility setting is "any".

#### Several bindings on one click

- Joined entries are ordered by Clicked's `executionOrder`, then configuration order. Repeated names are
  shown once.
- Within one execution order on one click and side, the first binding decides the command (`/cast`, `/use`,
  `/cancelaura`, or none for a custom macro or append). Clicked drops later bindings that need another command, and
  so does the grid.
- Clicked runs custom macro text ahead of the casts it generates for the same order. So a spell is not shown on a
  line where a custom macro on the same side casts at an earlier or the same order. A macro that runs later, sits on
  the other side, or casts nothing hides no spell.
- Where Clicked drops one of two conflicting bindings (select or menu against spells or macros on the same
  click and side), the grid drops the same one.
- Bindings that differ only by combat, form or pet conditions stay joined. The grid never adds or removes
  lines for those states; the optional dimming above can fade the ones that do not apply.

## Overrides

The player can type their own text for any cell line (button, modifiers and one of: friendly, enemy,
enemy dead, friendly dead, global, special). It replaces what was read, can fill an empty line, and stays
until removed. A line can also be set to hidden. Overrides are part of the settings. The
settings screen lists them all, so a stale one is easy to find and remove.

## Sizing

Space is reserved from what is bound (and overrides), never from the current target. Dropped rows and
columns take no space. A dropped column keeps its manual width and styles for when it returns.

- A cell uses a top position if friendly is bound, a bottom position if any of the three target casts is
  bound, and a middle position for each global or special entry.
- A row has a top position if any of its cells does, the same for bottom, so lines align across the row.
  Friendly sits at the top and the target line at the bottom. Middle entries are centered vertically.
  A row needs enough height for its fullest cell, and is at least one line high. Usually this is one or
  two lines; a cell with friendly, target and global casts needs three.
- A line's width reserves the widest text that could appear on it, including each of the three target
  casts.

| Mode | Width | Height |
| --- | --- | --- |
| Fixed | all cells equal | all cells equal |
| Dynamic rows | all columns equal | per row |
| Dynamic columns | per column | all rows equal |
| Full dynamic | per column | per row |
| Manual | set per column by the player | per row |

In Fixed mode the size defaults to fitting the largest cell, and the player may set width and height
instead. In Manual mode, widths are adjusted by dragging column edges while unlocked and by
number fields in settings. Text that does not fit a set size is truncated with an ellipsis
.

Spacing follows the same rule as sizing. Dynamic spacing means widths come from the widest text that
**could** be shown (never what is showing right now), plus padding. Fixed spacing means set widths, as in
Fixed with entered sizes or Manual. The padding inside cells and the gap between them are settings in
both cases.

Cell contents align left, center or right; the default is left. Each line is aligned by itself, its icon and name
together. Left aligned, the icons therefore form a straight column; centered or right
aligned, icons beside names of different lengths do not.
The font setting shows each font name in that font.

Headers do not follow cell sizing: the row header column is only as wide as it needs, each row header
only as tall as its row needs, and column headers are one line. Column headers align left, center or
right; row headers top, center or bottom. Both default to center.

## Style

- Fonts (face, size, outline, shadow) and text colors can be set for: the default; the two kinds of
  header; each kind of cast (friendly, enemy, friendly dead, enemy dead, global, special); each row; each
  column; each row-and-column cell.
- When several apply: cell, then cast kind, then row, then column, then default. Each property (face,
  size, color and so on) is resolved on its own, and a level may leave it unset. Out of the box only the
  cast kinds set colors (green, red, gray, gray, purple, white), so clearing one lets row and column
  colors show.
- Fonts and textures come from LibSharedMedia.
- Backgrounds: whole grid, row, column or cell. The most specific one set wins, in the order cell, row,
  column, grid.
- Borders are optional.
- The default look: no background, shadowed text, gold headers.

## Placement

Drag the grid while unlocked. When locked it cannot be moved and, except for the gear and the right-click
setting below, does not take mouse clicks. Position is
saved.

The **Anchor point** (General) is the point of the grid that stays put when the grid changes size: one of the four
corners, the middle of an edge, or the center. The grid grows away from it, so a top left anchor grows right and
down. Choosing another does not move the grid, and dragging keeps it. A grid that was never moved is anchored at
its center. Dragging a column edge holds the top left corner until the drag ends. A setting and a slash command show or hide it; `/clickgrid` opens settings.

## Settings storage

- Each character uses either the shared settings or its own. Editing while on shared settings changes them
  for every character using them.
- A character can copy another character's settings into its own. This covers appearance, sizing,
  position and lock.
- Overrides are settings: shared or per character, and copied with the rest.
- A character starts on shared settings.

## Row and column order

An **Order** page lists the rows and columns on the grid, with **Up** and **Down** buttons for
rows and **Left** and **Right** for columns, plus **Reset order**. A dropped row or column keeps its place for when it returns; one never moved
goes after its neighbor in the default order. The order is a setting, so it is shared or per
character and copied with the rest.

## Header icon colors

Header pictures have three parts, each with its own color and opacity: **outline**,
**fill** and **highlight** (the pressed button or wheel direction). They are set for all row headers or all
column headers, and a single row or column can override them. Text on a picture keeps the header text color.
Out of the box the pictures look as before.

## Lines between cells

Internal lines have their own on/off (off by default), color and thickness,
and run through the middle of the space between cells. They span the whole table, so empty cells are boxed.
**Include headers** (on by default) chooses whether headers are boxed too. With it off, the
lines surround only the cells. The outer border always surrounds the whole grid, headers included, and keeps its own
on/off and style.

## Opening the settings

- The settings also appear under the game's **Options > AddOns**, with the same pages. `/clickgrid` opens
  ClickGrid's own window.
- A **gear** sits in the corner where the row and column headers meet, or just outside the grid's top left
  when either header is off. It can be turned off. It works while locked, catching only its own clicks. An
  empty locked grid draws no gear.
- **Right-clicking** the grid: **Off** (default), **While unlocked** or **Always**. With Always, a locked grid
  catches mouse clicks over its whole area.
- Both open ClickGrid's own window.

## Dragging to reorder

- Turned on and off by the **Edit order on the grid** check box (Order section) or `/clickgrid edit`. The
  settings window stays open.
- Nothing is added to the grid and nothing moves or resizes. The headers themselves are dragged, and carry a
  faint tint while they can be.
- Hovering a row or column header highlights that whole row or column. Hovering the corner, gear included,
  highlights the row headers and the column headers.
- Where one side has no headers, a cell stands in for it. With neither, the direction of the drag chooses the
  row or the column.
- While dragging, what is moving stays highlighted and a line shows where it will land. Releasing drops it and
  saves at once. Hidden rows and columns keep their places.
- Moving the whole grid and the width handles are paused. It works while locked and leaves the lock setting
  alone.
- Entering combat ends it, and it cannot start in combat. A drag in progress is dropped; earlier moves stay. A
  redraw (a binding changed) also drops a drag in progress.
- The **Up/Down/Left/Right** buttons and **Reset order** stay.

## Renaming rows and columns

Every row and column can be renamed, not only buttons 4 and up. A blank name restores the
default. Names show on word headers, on the order controls; picture headers are unchanged.
Names are settings, so they are shared or per character.

## Label options

The form has the cell (**Row**, **Column**, **Line**), **Display**, **Text** and **Ignore dimming**,
then **Save** and **Cancel**. **Cancel** clears the form and changes nothing.

Each listed label can be edited (changing its place moves it) or deleted.

**Display** chooses one of:

- **Show** (the default): the label takes the line's place.
- **Always show**: the label shows whatever is targeted. On the three target lines that means a line of its own
  in the middle, so it cannot overlap the casts that follow the target. Other lines always show anyway.
- **Always hide**: the line is left empty. **Text** and **Ignore dimming** are turned off.

**Ignore dimming** is off by default. Without it, a label that replaces a cast dims when that cast would, unlearned
included. A label on a line where nothing was read has nothing to check and stays bright.

## Settings pages and window

Four tabs, with titled boxes inside: **General** (visibility, lock, gear, right-click,
dimming, sharing), **Layout** (sizing, spacing, alignment, display choices, order), **Appearance** (text, header
icon colors, backgrounds, lines and border) and **Names & labels** (row, column and button names, typed labels).
ClickGrid's own window has a title, an X at the top right, no status bar and no Close button at the bottom. It
can be moved and resized, and Escape closes it. The page under Options > AddOns stays.
