# ClickGrid extras: plan

Spec: ../specs/2026-12-01-clickgrid-design.md (the four sections approved after first play-testing).
Constraints: Lua 5.1; `luajit tests/run.lua` green after every task; a failing test first; explicit `git add`
paths; nothing pushed. Each task ends in a commit.

1. **Order.** `Keys.arrange(keys, saved)` and `Keys.move(saved, visible, key, delta)` (Core/Keys.lua);
   `Model.build(..., unlearned, order)`; `order = { rows = {}, cols = {} }` default; Order page.
   Tests: arrange keeps saved order, places unsaved keys by default neighbor; move skips hidden keys and keeps
   them; grid draws the saved order.
2. **Header icon colors.** make.py writes `<name>-fill|line|hot.tga` as white masks; `Icons.header` parts carry
   `layers`; `Style.iconColor(headerIcons, axis, key, part)` resolves single, then all, then default;
   `headerIcons` default; Header icons page. Tests: resolution, tinting on the grid, files exist.
3. **Lines.** `lines = { enabled, color, thickness, headers }`; drawn in UI/Grid.lua; the border moves to its
   own child frame around either the whole grid or only the cells. Tests: line positions, header exclusion,
   border extent, no lines when off.
4. **Opening settings.** `Options.register()` at login (also AddToBlizOptions); gear button with `gear.tga`;
   `gear = true`, `rightClick = "unlocked"`. Tests: panel registered with the real Ace3, gear placement and
   click, right-click modes and mouse capture.

Review focus: a saved order naming keys that no longer exist; a gap of 0 with lines on; headers off with the
gear on; locking after "Always" is set; a login where the options libraries fail.
