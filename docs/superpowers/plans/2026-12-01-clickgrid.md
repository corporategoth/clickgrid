# ClickGrid Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A World of Warcraft: Forever addon that reads Clicked mouse bindings and draws them as a self-updating, styleable grid.

**Architecture:** Pure Lua modules (`Core/`) turn binding tables into normalized entries, a grid model, a pixel layout and resolved styles, and are tested with luajit. A thin game layer reads Clicked, draws non-secure frames, follows the target and hosts the settings screen. The grid never knows that Clicked exists.

**Tech Stack:** Lua 5.1, WoW Forever API (interface 16001), AceConfig/AceGUI, LibStub, CallbackHandler, LibSharedMedia-3.0, luajit for tests.

**Spec:** `docs/superpowers/specs/2026-12-01-clickgrid-design.md`

## Global Constraints

- TOC `## Interface: 16001`; Lua 5.1 only; written against Clicked v1.19.2.
- Never compare or compute with a secret value (`issecretvalue`).
- Display only: no secure frames, no casting, no binding edits.
- Nothing on screen may resize or move because the target changed.
- A macro that cannot be fully sorted shows its Clicked macro name. Never half-sort.
- English text only. Keep the licence files of bundled libraries.
- Never push or upload anything. Linking into the game folder (Task 8) is the only write outside the project.
- Every pure module starts with `local _, ns = ...`, adds one table to `ns`, and calls no game API.

## Review Focus

1. Spell or item name not loaded yet at login: entry is skipped without error and appears after the game reports the data (Tasks 3, 8).
2. A unit value is secret or nil: the target line is blank, no error (Tasks 5, 8).
3. Clicked missing, or a binding lacks `targets` or `action`: that binding (or all) is skipped, one chat message, no repeated errors (Tasks 3, 8).
4. Old or partial saved settings, or widths and styles for a currently dropped column: defaults fill gaps, stored values survive (Tasks 6, 7).
5. Malformed or unsupported macro (unclosed `[`, empty clause, `/castsequence`, `/use 13`): falls back to the macro name (Task 2).

## Shared types

```
Button  = integer 1..31 | "WHEELUP" | "WHEELDOWN"
Mods    = "" or CTRL, SHIFT, ALT joined with "-" in that order ("CTRL-SHIFT")
Line    = "friend" | "friendDead" | "enemy" | "enemyDead" | "global" | "special"
Entry   = { button=Button, mods=Mods, line=Line, text=string, unknown=true?,
            icon=(number|string)?, ref={type="spell"|"item", id=number|string}?, when={combat=bool?, binding=table?}? }
          -- list order is display order; ref is nil for specials, macro-name fallbacks and labels
Run     = { text=string, unknown=bool, icon=?, ref=?, when=? }
Slot    = tostring(button) .. "|" .. mods                        -- e.g. "5|CTRL", "1|"
```

---

### Task 1: Test harness and key parsing

**Files:** Create `Core/Keys.lua`, `tests/run.lua`, `tests/helpers.lua`, `tests/test_keys.lua`, `.gitignore`

**Interfaces:**
- Produces: `ns.Keys.parse(keybind) -> Button, Mods` or `nil`; `ns.Keys.slot(button, mods) -> string`; `ns.Keys.rowOrder(buttons) -> list`; `ns.Keys.colOrder(modsList) -> list`; `ns.Keys.buttonName(button, names) -> string`.
- Produces (tests): `helpers.load(...paths) -> ns` (calls each chunk as `chunk("ClickGrid", ns)`), `helpers.eq(actual, expected)` (deep equality), global `test(name, fn)`. `luajit tests/run.lua` runs every `tests/test_*.lua`, prints failures, exits 1 on any.

- [ ] **Step 1: Write the harness and the failing tests**

```lua
local h = require("tests.helpers")
local K = h.load("Core/Keys.lua").Keys

test("parse canonicalizes modifier order", function()
  h.eq({ K.parse("ALT-CTRL-SHIFT-BUTTON4") }, { 4, "CTRL-SHIFT-ALT" })
  h.eq({ K.parse("BUTTON1") }, { 1, "" })
  h.eq({ K.parse("SHIFT-MOUSEWHEELUP") }, { "WHEELUP", "SHIFT" })
end)

test("parse rejects non-mouse keys", function()
  for _, bad in ipairs({ "", "F1", "CTRL-Q", "BUTTON", "META-BUTTON1" }) do h.eq(K.parse(bad), nil) end
  h.eq(K.parse(nil), nil)
end)

test("row and column order", function()
  h.eq(K.rowOrder({ "WHEELDOWN", 4, 12, 1, 5, 2, 6, 3, "WHEELUP" }),
       { 1, 3, 2, 5, 4, 6, 12, "WHEELUP", "WHEELDOWN" })
  h.eq(K.colOrder({ "CTRL-SHIFT", "ALT", "", "SHIFT", "CTRL" }), { "", "CTRL", "SHIFT", "ALT", "CTRL-SHIFT" })
end)

test("button names", function()
  h.eq(K.buttonName(4, {}), "Back"); h.eq(K.buttonName(5, {}), "Forward")
  h.eq(K.buttonName(9, {}), "Button 9"); h.eq(K.buttonName(9, { [9] = "Thumb" }), "Thumb")
  h.eq(K.buttonName(1, { [1] = "x" }), "Left"); h.eq(K.buttonName("WHEELUP", {}), "Wheel Up")
end)
```

Combination columns sort by number of modifiers, then CTRL-SHIFT, CTRL-ALT, SHIFT-ALT, CTRL-SHIFT-ALT.

- [ ] **Step 2:** Run `luajit tests/run.lua`; expect failure (cannot open `Core/Keys.lua`).
- [ ] **Step 3:** Implement `Core/Keys.lua`.
- [ ] **Step 4:** Run `luajit tests/run.lua`; expect all pass.
- [ ] **Step 5:** Commit `feat: key parsing and test harness`.

### Task 2: Macro parser

**Files:** Create `Core/Macro.lua`, `tests/test_macro.lua`

**Interfaces:**
- Produces: `ns.Macro.parse(text) -> casts` or `nil`. `casts` is an ordered list of `{ name=string, lines={Line,...}, combat=bool? }` (`combat` is true for `combat`, false for `nocombat`, nil when absent or when groups disagree; the Task 2 tests omit it where nil, and the paladin test must expect `combat=false` on Redemption and Cannibalize); `lines` is empty when no bracket group of the clause has `help` or `harm`. A clause with several groups collects one line per group, deduplicated; if any group of a clause lacks `help`/`harm`, its `lines` is empty. `nil` when there are no cast lines or anything is unsupported.

Reads `/cast` and `/use` only (case-insensitive); every other line is ignored. Commands are one per line. Strip a leading `!` and a trailing `(Rank N)` from names. Unsupported (return `nil`): `/castsequence`, `/castrandom`, `/userandom`, unbalanced brackets, an empty clause, a numeric or `item:` argument.

- [ ] **Step 1: Write the failing tests**

```lua
local h = require("tests.helpers")
local M = h.load("Core/Macro.lua").Macro
local PALADIN = '/run RM_Announce("REZ", "mouseover", "Ancestral Spirit")\n' ..
  '/cast [@mouseover,help,nodead]Flash of Light;[@mouseover,help,dead,nocombat]Redemption; ' ..
  '[@mouseover,harm,dead,nocombat]Cannibalize; [@mouseover,harm,nodead]Holy Strike\n' ..
  '/click [@mouseover,help,nodead] RM_Bandages_mouseover'

test("paladin macro sorts into four lines", function()
  h.eq(M.parse(PALADIN), {
    { name = "Flash of Light", lines = { "friend" } }, { name = "Redemption", lines = { "friendDead" } },
    { name = "Cannibalize", lines = { "enemyDead" } }, { name = "Holy Strike", lines = { "enemy" } } })
end)

test("several groups, rank and bang", function()
  h.eq(M.parse("#showtooltip\n/CAST [help][harm,nodead] !Smite(Rank 3)"),
       { { name = "Smite", lines = { "friend", "enemy" } } })
end)

test("unplaced clause keeps its name", function()
  h.eq(M.parse("/cast [@cursor]Blizzard"), { { name = "Blizzard", lines = {} } })
  h.eq(M.parse("/cast [help]Renew; Smite")[2], { name = "Smite", lines = {} })
  h.eq(M.parse("/cast [help][@focus]Renew")[1].lines, {})
end)

test("unsupported or malformed input is nil", function()
  for _, bad in ipairs({ "", "/run foo()", "/castsequence a, b", "/cast [help Renew", "/cast [help]Renew;;Smite",
                         "/use 13", "/use [help]item:6948", "/cast [help]" }) do
    h.eq(M.parse(bad), nil)
  end
  h.eq(M.parse(nil), nil)
end)
```

- [ ] **Step 2:** Run; expect failures. 
- [ ] **Step 3:** Implement `Core/Macro.lua`.
- [ ] **Step 4:** Run; expect all pass.
- [ ] **Step 5:** Commit `feat: macro parser`.

### Task 3: Clicked bindings to entries

**Files:** Create `Core/ClickedMap.lua`, `tests/test_clickedmap.lua`, `tests/fixtures.lua`

**Interfaces:**
- Consumes: `ns.Keys.parse`, `ns.Keys.slot`, `ns.Macro.parse`.
- Produces: `ns.ClickedMap.entries(bindings, env) -> { Entry,... }`. `bindings` is the list in Clicked's active order. `env.name(binding) -> string|nil` (spell or item name without rank; nil while unloaded), `env.knowsBinding(binding) -> boolean` (SPELL only), `env.knowsSpell(name) -> boolean` (macro casts), `env.icon(binding)` and `env.spellIcon(name)` (may be nil). Entries carry `icon`, `ref` and `when` (`when.combat` from the macro clause or `binding.load.combat` when selected; `when.binding` is the source binding). Tests compare slot, line and text, plus one test that `icon`, `ref` and `when.combat` are set for a spell, an item and a macro cast and absent on Select.
- Produces (fixtures): `fx.binding{ keybind=, type="SPELL", frame={hostility, vitals}|nil, global=boolean, spell=, item=, macro=, macroName=, order=1, uid= }` building Clicked's real shape: `actionType, keybind, uid, action={spellValue,itemValue,macroValue,macroName,executionOrder}, targets={hovercastEnabled, hovercast={hostility,vitals}, regularEnabled, regular={{unit="DEFAULT",hostility="ANY",vitals="ANY"}}}`.

Rules, from the spec's placement, macro and several-bindings sections:
- Global side is off for raw keybind `BUTTON1` or `BUTTON2`, and for `UNIT_SELECT`/`UNIT_MENU`.
- Frame side by hostility `ANY|HELP|HARM` and vitals `ANY|ALIVE|DEAD`: HELP gives friend/friendDead, HARM gives enemy/enemyDead, ANY gives both; DEAD picks the dead lines, otherwise the alive ones.
- Both sides on: `ANY/ANY` gives only `global`; anything restricted gives its frame lines and `global`.
- `UNIT_SELECT` "Select", `UNIT_MENU` "Menu", on line `special`. `CANCELAURA` "Cancel <name>" on `global`. `APPEND` skipped.
- `MACRO`: frame side on and every cast placed → one entry per cast per line, no global entry. Frame side on and not fully placed, or parse nil → macro name on `global`. Global only → cast names joined " / " on `global`, or the macro name if parse is nil. Entries for unknown casts are kept and carry `unknown=true` (spells via `env.knowsBinding`, macro casts via `env.knowsSpell`; items, specials and macro-name fallbacks are never unknown). Sorting and placement ignore the flag. In a global-only macro each cast is then its own `global` entry, which Task 4 joins.
- Drop select/menu against spell/item/macro on the same side of the same raw keybind: the first in input order wins, as in Clicked's `GenerateBuckets` / `GetInternalBindingType` (`Core/BindingProcessor.lua`). Read those before implementing.
- Output order: `executionOrder`, then `uid`.
- Where a known macro entry exists on a slot and line, spell and item entries there are dropped.

- [ ] **Step 1: Write the failing tests** (`t(bindings)` returns entries as sorted `"slot line text"` strings; `env` knows everything unless stated; `fx.PALADIN` is the Task 2 macro text)

```lua
test("frame placement table", function()
  local function lines(hostility, vitals, global, key)
    return t({ fx.binding{ keybind = key or "CTRL-BUTTON4", spell = "X", frame = { hostility, vitals }, global = global } })
  end
  h.eq(lines("HELP", "ALIVE"), { "4|CTRL friend X" })
  h.eq(lines("HARM", "ANY"),   { "4|CTRL enemy X" })
  h.eq(lines("HELP", "DEAD"),  { "4|CTRL friendDead X" })
  h.eq(lines("HARM", "DEAD"),  { "4|CTRL enemyDead X" })
  h.eq(lines("ANY", "ALIVE"),  { "4|CTRL enemy X", "4|CTRL friend X" })
  h.eq(lines("ANY", "DEAD"),   { "4|CTRL enemyDead X", "4|CTRL friendDead X" })
  h.eq(lines("ANY", "ANY", true), { "4|CTRL global X" })
  h.eq(lines("HELP", "ANY", true), { "4|CTRL friend X", "4|CTRL global X" })
  h.eq(lines("ANY", "ANY", true, "BUTTON1"), { "1| enemy X", "1| friend X" })
end)

test("macros", function()
  local mac = fx.binding{ keybind = "CTRL-BUTTON1", type = "MACRO", macro = fx.PALADIN, frame = { "ANY", "ANY" }, global = true }
  h.eq(#t({ mac }), 4)
  mac.action.macroValue = "/cast [help]Renew; Smite"
  h.eq(t({ mac }), { "1|CTRL global Run custom macro" })
  mac.targets.hovercastEnabled = false
  h.eq(t({ mac }), { "1|CTRL global Renew / Smite" })
end)

test("unlearned spells and macro casts are flagged", function()
  -- env.knowsBinding false for "Y"; env.knowsSpell false for "Cannibalize"
  -- expect the "Y" entry and the Cannibalize entry with unknown=true, all others without it
  -- and an unknown macro cast does not drop a known spell on the same slot and line
end)

test("macro pre-empts spells only on lines it fills", function()
  -- BUTTON1 macro filling friend and enemy, plus spells HELP/ALIVE "A" and HELP/DEAD "B":
  -- "A" is gone, "B" remains on friendDead
end)

test("select versus spell on one click: first wins", function() end)
test("specials, cancel aura, append, keyboard and empty keybinds", function() end)
test("order is executionOrder then uid", function() end)

test("unloaded names and broken bindings are skipped", function()
  -- env.name returns nil; a binding with targets=nil; one with action=nil; all yield {} without error
end)
```

The five tests shown as comments or empty must be written with assertions that match their comment and the matching rule above.

- [ ] **Step 2:** Run; expect failures.
- [ ] **Step 3:** Implement `Core/ClickedMap.lua`.
- [ ] **Step 4:** Run; expect all pass.
- [ ] **Step 5:** Commit `feat: map Clicked bindings to entries`.

### Task 4: Grid model

**Files:** Create `Core/Model.lua`, `tests/test_model.lua`

**Interfaces:**
- Consumes: `ns.Keys.slot/rowOrder/colOrder`.
- Produces: `ns.Model.build(entries, overrides, dropEmpty, unlearned) -> { rows={Button}, cols={Mods}, cells={ [Slot]=Cell } }`; `unlearned = "hide"|"dim"`; `Cell = { friend=string?, friendDead=string?, enemy=string?, enemyDead=string?, global=string?, special=string?, runs={ [Line]={ Run, ... } } }`. `overrides = { [Slot .. "|" .. Line] = { text=string } | { hidden=true } }`.

Several texts on one line join with " / ", repeats removed, order kept (a name that is both known and unknown counts as known). With `"hide"`, unknown entries are discarded before anything else. With `"dim"`, they are kept and marked in `runs`; the line string is the same joined text. Override runs are never unknown. Runs keep `icon`, `ref` and `when` from their entry. An override replaces or removes a line and can create a cell. With `dropEmpty` false the rows `1,3,2,5,4` and columns `"",CTRL,SHIFT,ALT` are always present, plus any others in use.

- [ ] **Step 1: Write the failing tests:** `joins and dedupes` ({A, B, A} gives "A / B"); `override replaces, hides, creates`; `hidden last line drops its row and column`; `dropEmpty drops Normal and Left too` (only `5|CTRL` gives rows `{5}`, cols `{"CTRL"}`); `dropEmpty false keeps base rows and columns`; `dead-only cell keeps its row`; `nothing bound gives empty rows and cols`; `hide drops an unknown-only column`; `dim keeps it and marks the run`; `known wins over unknown for the same name`.
- [ ] **Step 2:** Run; expect failures.
- [ ] **Step 3:** Implement. 
- [ ] **Step 4:** Run; expect all pass.
- [ ] **Step 5:** Commit `feat: grid model with overrides and dropping`.

### Task 5: Target line choice

**Files:** Create `Core/TargetLine.lua`, `tests/test_targetline.lua`

**Interfaces:**
- Produces: `ns.TargetLine.pick(state) -> "enemy"|"enemyDead"|"friendDead"|nil`, with `state = { exists=bool?, dead=bool?, friendly=bool?, attackable=bool? }`; nil means unreadable.

No target → `friendDead`. Dead: friendly → `friendDead`, not friendly → `enemyDead` (`attackable` not consulted). Alive: attackable → `enemy`, else `friendDead`. A needed nil → nil.

- [ ] **Step 1: Write the failing tests:** one assertion per sentence above, including `pick{exists=true, dead=true, friendly=false}` being `enemyDead` and each needed field nil giving nil.
- [ ] **Step 2:** Run; expect failures. **Step 3:** Implement. **Step 4:** Run; expect pass. **Step 5:** Commit `feat: target line choice`.

### Task 6: Layout

**Files:** Create `Core/Layout.lua`, `tests/test_layout.lua`

**Interfaces:**
- Consumes: the Task 4 model.
- Produces: `ns.Layout.compute(model, cfg, measure) -> L`.
  `cfg` also has `headers={row="words"|"icons"|"none", col=same}`; with `"none"`, or when every column header measures zero wide, that header takes no size and no gap. `cfg = { mode="fixed"|"rows"|"columns"|"full"|"manual", fixedW=number?, fixedH=number?, manualWidths={[Mods]=number}, padding=number, gap=number }`.
  `measure(text, kind, button, mods, runs) -> width, height` (`runs` is nil for headers; header sizes may be zero wide); `kind` is a Line, `"rowHeader"` or `"colHeader"` (header calls pass the row name or column name as `text`; names come from `cfg.rowNames[button]`, `cfg.colNames[mods]`).
  `L = { width, height, rowHeaderW, colHeaderH, cols={[Mods]={x,w}}, rows={[Button]={y,h}}, cells={[Slot]={x,y,w,h, lines={ {kind=Line, text=string, y=number, h=number}, ... }}} }`. Offsets are from the top left, y downward; line `y` is relative to its cell. All three target kinds that exist in a cell get a line entry with the same `y`.

Per row: `lineH` = tallest text in the row. Cell line count = (friend and 1) + (any target cast and 1) + (global and 1) + (special and 1). Row line count = max of every cell count, 2 if the row has both a friend cell and a target cell, else 1. Friend is at the top, target lines at the bottom, and middle lines (global, then special) are centered in what is left after this cell's own top and bottom lines. Height = count × lineH + 2 × padding; width = widest text in the column (all target casts, and the column header) + 2 × padding. `fixed`: all equal to the maximum, or `fixedW`/`fixedH`. `rows`: equal widths. `columns`: equal heights. `full`: both per. `manual`: `manualWidths[mods]`, falling back to automatic; heights per row. `gap` separates cells and headers.

- [ ] **Step 1: Write the failing tests** with `measure = function(text) return #text * 10, 10 end`, `padding=2`, `gap=1`:
  - `each mode`: model with column "" holding friend "aaaa" and column CTRL holding friend "a", enemy "aaaaaaaa", global row of one line; assert exact widths and heights for all five modes, plus `fixedW=50, fixedH=30`, plus a `manualWidths` entry for a column absent from the model being ignored and left in `cfg`.
  - `target casts reserve the widest and share a y`: cell with enemy "a", friendDead "aaaaaa" gives width 64 and two lines with equal `y`.
  - `screenshot rows`: friend+enemy cell, enemy-only cell, special-only cell in one row: height 24; enemy-only line `y` = 12; special line `y` = 7.
  - `three-line cell`: friend, global, enemy gives height 34 with `y` 2, 12, 22.
  - `top and middle without bottom` in a two-line row: middle `y` = 12.
  - `headers`: `rowHeaderW` is the widest row name with no padding added; `colHeaderH` is 10; `headers none` and an icon-mode lone Normal column (measure returns width 0) give zero size and no gap; empty model gives `width` 0 and `height` 0.
- [ ] **Step 2:** Run; expect failures. **Step 3:** Implement. **Step 4:** Run; expect pass. **Step 5:** Commit `feat: grid layout and sizing modes`.

### Task 7: Styles and settings storage

**Files:** Create `Core/Style.lua`, `Core/Config.lua`, `tests/test_style.lua`, `tests/test_config.lua`

**Interfaces:**
- Produces: `ns.Style.resolve(styles, prop, kind, button, mods) -> value`; `styles = { default={}, headers={row={},col={}}, kinds={[Line]={}}, rows={[Button]={}}, cols={[Mods]={}}, cells={[Slot]={}} }`; `prop` is `font|size|outline|shadow|color`. Order: cell, kind, row, column, default. For `kind="rowHeader"|"colHeader"`: that header table, then row or column, then default.
- Produces: `ns.Style.background(backgrounds, button, mods) -> value|nil`; `backgrounds = { grid=?, rows={}, cols={}, cells={} }`; order cell, row, column (grid is drawn separately).
- Produces: `ns.Config.defaults() -> Settings`, `Settings = { layout={mode="full", manualWidths={}, padding=4, gap=8}, styles=, backgrounds=, border={enabled=false, texture="Blizzard Tooltip", size=12, color={1,1,1,1}}, headerAlign={col="CENTER", row="MIDDLE"}, unlearned="hide", unlearnedAlpha=0.4, castDisplay="name", iconSize=0 (match font), iconBorder=true, headers={row="words", col="words"}, dimUnusable={enabled=false, alpha=0.4, cooldown=true, resource=true, range=true, conditions=true}, buttonNames={}, dropEmpty=true, locked=false, shown=true, position={point="CENTER", x=0, y=0} }`.
- Produces: `ns.Config.init(db, charKey) -> db` (`db = { shared=Settings, chars={[key]={useShared=true, own=Settings?, overrides={}}} }`), `Config.get(db,key) -> Settings`, `Config.setUseShared(db,key,flag)`, `Config.copyFrom(db,key,otherKey)`, `Config.otherCharacters(db,key) -> sorted keys`.

Defaults: font "Friz Quadrata TT", size 16, shadow true, default color white, header colors gold `{1,0.82,0,1}`; kind colors friend `{0.1,1,0.1,1}`, enemy `{1,0.1,0.1,1}`, friendDead and enemyDead `{0.6,0.6,0.6,1}`, global `{0.75,0.3,1,1}`, special white. `init` fills missing keys recursively without overwriting, but never refills a color the player cleared: a cleared property is stored as `false`, and `resolve` treats `false` as unset. First switch to own settings copies shared. `copyFrom` deep-copies the other character's effective settings into `own`, sets `useShared=false`, and leaves overrides alone.

- [ ] **Step 1: Write the failing tests:** `precedence per property` (cell has only size; color comes from kind); `cleared kind color lets row show`; `background order`; `init fills gaps and keeps values including false`; `switching to own copies shared and later edits do not leak`; `copyFrom is a deep copy, from a shared or own source, and keeps overrides`; `otherCharacters excludes self and sorts`.
- [ ] **Step 2:** Run; expect failures. **Step 3:** Implement. **Step 4:** Run; expect pass. **Step 5:** Commit `feat: style resolution and settings storage`.

### Task 8: In the game: source, drawing, target following

**Files:** Create `ClickGrid.toc`, `embeds.xml`, `Libs/` (copy LibStub, CallbackHandler-1.0, LibSharedMedia-3.0, AceGUI-3.0, AceConfig-3.0 with licence files from the installed Clicked `Libs/`), `Sources/Clicked.lua`, `UI/Grid.lua`, `ClickGrid.lua`, `tools/link.sh`

**Interfaces:**
- Consumes: everything above.
- Produces: `ns.Sources.Clicked = { available() -> bool, reason?, read() -> {Entry}, onChange(fn) }`; `ns.sources` is the list of registered sources. `ns.Grid.rebuild(model, settings)`, `ns.Grid.setTargetLine(line|nil)`, `ns.Grid.frame`. `ns.Refresh()` (queued to next frame), `ns.settings()`, `ns.db`, `ns.charKey` (`"Name-Realm"`).

Work:
- TOC: `## Interface: 16001`, `## Title: ClickGrid`, `## OptionalDeps: Clicked`, `## SavedVariables: ClickGridDB`.
- Source: `read` uses `Clicked:IterateActiveBindings()` inside `pcall`. `env.name` uses `C_Spell.GetSpellName` for numeric `spellValue` (the string itself otherwise) and the item API for `itemValue`, requesting load when nil. `env.knowsBinding`/`knowsSpell` resolve a spell ID and use `IsSpellKnown(id, false)`, also accepting pet knowledge `IsSpellKnown(id, true)`.
- `onChange`: `hooksecurefunc(Clicked, "ProcessActiveBindings", fn)`; also refresh on `PLAYER_LOGIN`, `SPELLS_CHANGED`, `SPELL_DATA_LOAD_RESULT`, `GET_ITEM_INFO_RECEIVED`.
- Failure message: once per session, `ClickGrid: <reason>`.
- Dimming: a line whose runs are all unknown gets font string alpha `unlearnedAlpha`; in a mixed line each unknown name is wrapped in a `|cffRRGGBB` code of the resolved color multiplied by `unlearnedAlpha`. `L` line entries carry the cell's `runs` for that line.
- Grid: one font string per layout line, created once and reused; measure with a hidden font string; width-limited strings truncate with an ellipsis (`SetWordWrap(false)`). Headers per `headerAlign`. Backgrounds and optional `BackdropTemplate` border. `setTargetLine` only toggles visibility of the three target strings; it must not call rebuild or layout.
- Target: refresh on `PLAYER_TARGET_CHANGED`, and `UNIT_HEALTH`, `UNIT_FLAGS`, `UNIT_FACTION` registered for `"target"`, plus `PLAYER_FLAGS_CHANGED`. Read each of `UnitExists`, `UnitIsDeadOrGhost`, `UnitIsFriend`, `UnitCanAttack` through a helper that returns nil when `issecretvalue(v)`.
- `tools/link.sh <AddOns dir>`: creates the `ClickGrid` symlink; refuses if something that is not a link to this project is already there.

- [ ] **Step 1:** Write `tests/test_toc.lua`: every file named in the TOC and `embeds.xml` exists, and every `.lua` under `Core/`, `Sources/`, `UI/`, `Options/` is in the TOC. Run; expect failure.
- [ ] **Step 2:** Implement the files. **Step 3:** Run `luajit tests/run.lua` and `luajit -bl <file> >/dev/null` on every `.lua`; expect all pass.
- [ ] **Step 4:** Link into `/opt/games/fast/lutris/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns`.
- [ ] **Step 5 (player, in game):** First check corpses: target a dead enemy, a dead neutral and a dead friend, in and out of combat, and confirm the right gray line. Then: grid matches Clicked; no Lua errors; ranks and pet spells are not wrongly hidden. `/clickgrid debug` (added here) opens a selectable multi-line box with the four target values, their secrecy and the current entries, focused and highlighted for copying.
- [ ] **Step 6:** Commit `feat: draw the grid from Clicked in game`.

### Task 9: Moving, locking, manual widths, slash command

**Files:** Modify `UI/Grid.lua`, `ClickGrid.lua`

**Interfaces:** Produces `ns.Grid.applyLock(locked)`; slash `/clickgrid` (open options, Task 10), `/clickgrid show|hide|lock|unlock|debug`.

Unlocked: drag to move, position saved to `settings.position`; in manual mode, handles on column right edges set `layout.manualWidths[mods]` (minimum 30). Locked: `EnableMouse(false)` on the grid and every child. Empty model: nothing when locked, a "ClickGrid (no bindings)" placeholder when unlocked.

- [ ] **Step 1:** Implement. **Step 2:** Run `luajit tests/run.lua`; expect pass.
- [ ] **Step 3 (player, in game):** move, reload, same place; locked grid cannot be dragged and clicks reach the world; widths persist and survive a column being dropped and restored.
- [ ] **Step 4:** Commit `feat: move, lock and manual widths`.

### Task 10: Settings screen

**Files:** Create `Options/Options.lua`

**Interfaces:** Produces `ns.Options.open()`, `ns.Options.table() -> AceConfig options table`. Every setter writes to `ns.settings()` (or character overrides) and calls `ns.Refresh()`.

Pages: **General** (shown, locked, drop empty, unlearned spells hide or dim with fade strength, use shared settings, copy from character with confirm, names for buttons 4 and up that are in use plus 4 and 5); **Layout** (mode, fixed width and height with "0 = fit", manual width fields, padding, gap, header alignment); **Text** (pick a target: default, row header, column header, a cast kind, a row, a column, or a row and column; then face, size, outline, shadow, color, each with "inherit"); **Backgrounds and border**; **My labels** (add by button, modifiers, line, text or hidden; list of all with remove). Font and texture choices come from LibSharedMedia.

- [ ] **Step 1:** Write `tests/test_options.lua` with stub `ns` data: setting a label creates `overrides["5|CTRL|friend"]`, removing deletes it; "inherit" on a kind color stores `false`; renaming button 5 stores `buttonNames[5]`, empty text removes it. Run; expect failure.
- [ ] **Step 2:** Implement. **Step 3:** Run; expect pass.
- [ ] **Step 4 (player, in game):** each control changes the grid at once; two characters can share, split and copy settings; labels do not copy.
- [ ] **Step 5:** Commit `feat: settings screen`.

### Task 11: Icons and header modes

**Files:** Modify `UI/Grid.lua`, `Options/Options.lua`, `ClickGrid.toc`; Create `UI/Icons.lua`, `Media/Headers/*.tga`, `Media/Headers/make.py`

**Interfaces:** Consumes `settings.castDisplay/iconSize/iconBorder/headers`, line `runs`. Produces `ns.Icons.header(axis, key) -> list of { texture=path, label=string? }` (`key` is a Button or Mods; `""` gives an empty list) and `ns.Icons.runParts(run, display) -> { icon=?, text=? }`.

Each run is drawn as its own texture and font string (so one can be faded and desaturated alone), pooled and reused; the measure function sums the same parts, with " / " only between two text parts. A run without `icon` or `ref` shows text in every mode. `make.py` generates original uncompressed 32-bit TGAs with power-of-two sides: mouse (left, middle, right, side, wheel up, wheel down) and one key cap each for Ctrl, Shift, Alt; button numbers are drawn as text on top.

- [ ] **Step 1:** Write `tests/test_icons.lua`: `runParts` for name/icon/both, a label run staying text in icon mode; `header("col","")` is empty; `header("col","CTRL-SHIFT")` has two parts; `header("row",9)` has label "9". Run; expect failure.
- [ ] **Step 2:** Implement, including the options controls. **Step 3:** Run `luajit tests/run.lua`; expect pass.
- [ ] **Step 4 (player, in game):** all three displays and all nine header combinations; borders show line colors.
- [ ] **Step 5:** Commit `feat: cast icons and header modes`.

### Task 12: Dim what cannot be cast

**Files:** Create `Core/Castable.lua`, `UI/Castable.lua`, `tests/test_castable.lua`; Modify `UI/Grid.lua`, `Options/Options.lua`, `ClickGrid.toc`

**Interfaces:** Produces `ns.Castable.rangeUnit(line, mouseover, target) -> "mouseover"|"target"|nil` where each argument is `{ exists=bool?, friendly=bool? }`; `ns.Castable.dimmed(facts, opts) -> bool` with `facts = { onCooldown=bool?, noResource=bool?, unusable=bool?, outOfRange=bool?, conditionBlocked=bool? }` and `opts = settings.dimUnusable`. `ns.Grid.setRunDim(predicate)` restyles runs only, never layout.

friend and friendDead use a friendly mouseover, else a friendly target; enemy, enemyDead and global use the target if it exists; special has none. Only a value that is readable and true dims. Adapt the game reads from the `rotationmaster` repository (`/home/prez/src/rotationmaster`, read only) into `UI/Castable.lua`, with its copyright notice and secret guard; do not depend on it at runtime. Read first: `Core/action_policy.lua` (`buildReadiness`, including its per-poll memo), `Platform:IsSpellUsable` (find it from `Conditions/spell_usable.lua`), `Platform/spells.lua` (`IsSpellKnown`, `cooldownValues`, `cooldownFlags`, `flagReadiness`, `IsSpellReady`, `GetGlobalCooldown`, item readiness) and `Platform/range.lua`. Also replace Task 8's known check with its `IsSpellKnown` approach. `onCooldown` is `IsSpellReady == false` (nil never dims); it must not be a plain `isActive and not isOnGCD`. Facts also include `noResource=bool?`: when the usable answer reports lacking resource, set `noResource` (toggle `resource`); any other not-usable answer sets `unusable` (toggle `conditions`). `conditionBlocked` covers combat, and Clicked's `load.form` and `load.pet` from `when.binding` (read how `IsBindingValidForCurrentState` maps forms). An unlearned, dimmed run keeps the unlearned fade and is not faded twice.

Events: `SPELL_UPDATE_COOLDOWN`, `SPELL_UPDATE_USABLE`, `UNIT_POWER_UPDATE` (player), `PLAYER_REGEN_DISABLED/ENABLED`, `UPDATE_SHAPESHIFT_FORM`, `UNIT_PET` (player), `PLAYER_TARGET_CHANGED`, `UPDATE_MOUSEOVER_UNIT`, plus a 0.2 s ticker. All registered only while enabled and shown.

- [ ] **Step 1: Write the failing tests:** `off never dims`; `each reason dims only when its toggle is on`; `nil facts never dim`; `range unit table` (every line against friendly mouseover, hostile mouseover with friendly target, no units).
- [ ] **Step 2:** Run; expect failures. **Step 3:** Implement. **Step 4:** Run `luajit tests/run.lua`; expect pass.
- [ ] **Step 5 (player, in game, in and out of combat):** cooldown dims and clears, the global cooldown does not dim, out of mana, in and out of range, resurrect in combat; no Lua errors; nothing moves; no work with the option off.
- [ ] **Step 6:** Commit `feat: dim casts that cannot be used now`.

### Task 13: README and full in-game pass

**Files:** Create `README.md`

- [ ] **Step 1:** Write what it does, requirements, install with `tools/link.sh`, the slash commands, how macros are read, and the test command.
- [ ] **Step 2:** Run `luajit tests/run.lua`; expect all pass.
- [ ] **Step 3 (player, in game):** the spec's Testing list, including adding, changing and removing a binding, and no resize when the target changes or dies in combat.
- [ ] **Step 4:** Commit `docs: readme`.
