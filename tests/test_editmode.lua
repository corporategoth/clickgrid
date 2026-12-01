-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx
local Keys = h.load("Core/Keys.lua").Keys

test("moving to a place puts the key there and keeps keys that are gone", function()
  h.eq(Keys.moveTo({}, { 1, 2, 5, 4 }, 4, 1), { 4, 1, 2, 5 })
  h.eq(Keys.moveTo({}, { 1, 2, 5, 4 }, 1, 3), { 2, 5, 1, 4 })
  h.eq(Keys.moveTo({ 3, 1, 2 }, { 1, 2 }, 2, 1), { 3, 2, 1 })
  h.eq(Keys.moveTo({}, { 1, 2 }, 1, 9), { 2, 1 })
end)

-- Rows Middle, Forward, Back; columns Normal, Ctrl, Shift.
local function started()
  local w = Wow.new{ bindings = {
    fx.binding{ keybind = "BUTTON5", spell = "Blink", global = true, uid = 1 },
    fx.binding{ keybind = "CTRL-BUTTON4", spell = "Fear", global = true, uid = 2 },
    fx.binding{ keybind = "SHIFT-BUTTON3", spell = "Sprint", global = true, uid = 3 } } }
  w.cursor = { 0, 0 }
  w.env.GetCursorPosition = function() return w.cursor[1], w.cursor[2] end
  w.login()
  return w, w.ns.EditMode
end

local function shownZones(E)
  local out = {}
  for _, zone in ipairs(E.zones) do
    if zone:IsShown() then out[#out + 1] = zone end
  end
  return out
end

-- The grab area for a header: axis is "cols" or "rows".
local function headerFor(E, axis, key)
  for _, zone in ipairs(shownZones(E)) do
    if zone.axis == axis and zone.key == key then return zone end
  end
  error("no header area for " .. axis .. " " .. tostring(key))
end

local function cellFor(E, button, mods)
  for _, zone in ipairs(shownZones(E)) do
    if zone.axis == "cell" and zone.row == button and zone.col == mods then return zone end
  end
  error("no cell area for " .. tostring(button) .. " " .. mods)
end

-- What is highlighted, each as { x, y, width, height } in the layout's coordinates.
local function lit(E)
  local out = {}
  for _, texture in ipairs(E.highlights) do
    if texture:IsShown() then
      out[#out + 1] = { texture.point[4] - 6, -texture.point[5] - 6, texture.width, texture.height }
    end
  end
  return out
end

-- Puts the pointer over a point of the grid, in the layout's coordinates. The fake frame's corner is 100, 500.
local function point(w, x, y)
  w.cursor = { 100 + 6 + x, 500 - 6 - y }
end

local function move(w)
  w.ns.Grid.frame.scripts.OnUpdate(w.ns.Grid.frame, 0.1)
end

local function press(w, zone, x, y)
  point(w, x, y)
  zone.scripts.OnMouseDown(zone, "LeftButton")
end

local function release(w, zone)
  zone.scripts.OnMouseUp(zone, "LeftButton"); w.flush()
end

local function drag(w, zone, x, y)
  press(w, zone, zone.point[4] - 6 + 1, -zone.point[5] - 6 + 1)
  point(w, x, y); move(w)
  release(w, zone)
end

local function places(w)
  local L, out = w.ns.Grid.layout, {}
  for _, key in ipairs(w.ns.Grid.model.cols) do out[#out + 1] = L.cols[key].x end
  for _, key in ipairs(w.ns.Grid.model.rows) do out[#out + 1] = L.rows[key].y end
  out[#out + 1], out[#out + 2] = w.ns.Grid.frame.width, w.ns.Grid.frame.height
  return out
end

test("edit mode adds no tabs or buttons: the grab areas lie on the headers and nothing moves", function()
  local w, E = started()
  local before = places(w)
  h.eq(#shownZones(E), 0)
  E.start(); w.flush()
  h.eq(places(w), before)
  local L = w.ns.Grid.layout
  h.eq(#shownZones(E), 3 + 3 + 1)
  local column = headerFor(E, "cols", "CTRL")
  h.eq({ column.point[4] - 6, -column.point[5] - 6, column.width, column.height },
       { L.cols.CTRL.x, 0, L.cols.CTRL.w, L.colHeaderH })
  local row = headerFor(E, "rows", 5)
  h.eq({ row.point[4] - 6, -row.point[5] - 6, row.width, row.height }, { 0, L.rows[5].y, L.rowHeaderW, L.rows[5].h })
  h.eq({ E.done, w.ns.Grid.gear:IsShown() }, { nil, true })
  E.stop(); w.flush()
  h.eq({ #shownZones(E), E.active }, { 0, false })
end)

test("hovering a header highlights its whole row or column; the corner highlights both header strips", function()
  local w, E = started()
  E.start(); w.flush()
  local L = w.ns.Grid.layout
  local column = headerFor(E, "cols", "SHIFT")
  column.scripts.OnEnter(column)
  h.eq(lit(E), { { L.cols.SHIFT.x, 0, L.cols.SHIFT.w, L.height } })
  column.scripts.OnLeave(column)
  h.eq(lit(E), {})
  local row = headerFor(E, "rows", 4)
  row.scripts.OnEnter(row)
  h.eq(lit(E), { { 0, L.rows[4].y, L.width, L.rows[4].h } })
  row.scripts.OnLeave(row)
  local both = { { 0, 0, L.width, L.colHeaderH }, { 0, 0, L.rowHeaderW, L.height } }
  local gear = w.ns.Grid.gear
  gear.scripts.OnEnter(gear)
  h.eq(lit(E), both)
  gear.scripts.OnLeave(gear)
  h.eq(lit(E), {})
  -- With the gear off, the corner still answers.
  w.ns.settings().gear = false
  w.ns.Refresh(); w.flush()
  local corner = headerFor(E, "corner", nil)
  corner.scripts.OnEnter(corner)
  h.eq(lit(E), both)
end)

test("nothing highlights outside edit mode", function()
  local w, E = started()
  local gear = w.ns.Grid.gear
  gear.scripts.OnEnter(gear)
  h.eq(E.highlights == nil or #lit(E) == 0, true)
end)

test("dragging a column header drops the column where it is released, and saves", function()
  local w, E = started()
  E.start(); w.flush()
  drag(w, headerFor(E, "cols", "SHIFT"), w.ns.Grid.layout.cols[""].x + 1, 0)
  h.eq(w.ns.Grid.model.cols, { "SHIFT", "", "CTRL" })
  h.eq(w.ns.settings().order.cols, { "SHIFT", "", "CTRL" })
  local L = w.ns.Grid.layout
  drag(w, headerFor(E, "cols", "SHIFT"), L.cols.CTRL.x + L.cols.CTRL.w - 1, 0)
  h.eq(w.ns.Grid.model.cols, { "", "CTRL", "SHIFT" })
end)

test("dragging a row header moves the row", function()
  local w, E = started()
  E.start(); w.flush()
  drag(w, headerFor(E, "rows", 4), 0, w.ns.Grid.layout.rows[3].y + 1)
  h.eq(w.ns.Grid.model.rows, { 4, 3, 5 })
end)

test("without row headers, dragging a cell up or down moves its row", function()
  local w, E = started()
  w.ns.settings().headers.row = "none"
  w.ns.Refresh(); w.flush()
  E.start(); w.flush()
  local cell = cellFor(E, 4, "CTRL")
  cell.scripts.OnEnter(cell)
  local L = w.ns.Grid.layout
  h.eq(lit(E), { { 0, L.rows[4].y, L.width, L.rows[4].h } })
  drag(w, cell, 0, L.rows[3].y + 1)
  h.eq(w.ns.Grid.model.rows, { 4, 3, 5 })
end)

test("without any headers, the direction of the drag chooses the row or the column", function()
  local w, E = started()
  w.ns.settings().headers = { row = "none", col = "none" }
  w.ns.Refresh(); w.flush()
  E.start(); w.flush()
  local L = w.ns.Grid.layout
  local cell = cellFor(E, 4, "CTRL")
  cell.scripts.OnEnter(cell)
  h.eq(#lit(E), 2)
  local x, y = L.cols.CTRL.x + 1, L.rows[4].y + 1
  press(w, cell, x, y); point(w, L.cols[""].x, y + 1); move(w); release(w, cell)
  h.eq({ w.ns.Grid.model.cols, w.ns.Grid.model.rows }, { { "CTRL", "", "SHIFT" }, { 3, 5, 4 } })
  L = w.ns.Grid.layout
  cell = cellFor(E, 4, "CTRL")
  x, y = L.cols.CTRL.x + 1, L.rows[4].y + 1
  press(w, cell, x, y); point(w, x + 1, L.rows[3].y); move(w); release(w, cell)
  h.eq(w.ns.Grid.model.rows, { 4, 3, 5 })
end)

test("a click that barely moves changes nothing", function()
  local w, E = started()
  w.ns.settings().headers = { row = "none", col = "none" }
  w.ns.Refresh(); w.flush()
  E.start(); w.flush()
  local cell = cellFor(E, 4, "CTRL")
  press(w, cell, 40, 20); point(w, 42, 21); move(w); release(w, cell)
  h.eq({ w.ns.Grid.model.cols, w.ns.Grid.model.rows }, { { "", "CTRL", "SHIFT" }, { 3, 5, 4 } })
end)

test("while dragging, the moving column stays highlighted and a line shows where it will land", function()
  local w, E = started()
  E.start(); w.flush()
  local L = w.ns.Grid.layout
  local zone = headerFor(E, "cols", "SHIFT")
  press(w, zone, L.cols.SHIFT.x + 1, 0)
  point(w, L.cols[""].x + 1, 0); move(w)
  zone.scripts.OnLeave(zone)
  h.eq(lit(E), { { L.cols.SHIFT.x, 0, L.cols.SHIFT.w, L.height } })
  h.eq({ E.marker:IsShown(), E.marker.point[4] < 6 + L.cols[""].x + 1 }, { true, true })
  point(w, L.cols.CTRL.x + L.cols.CTRL.w - 1, 0); move(w)
  h.eq(E.marker.point[4] > 6 + L.cols.CTRL.x + L.cols.CTRL.w / 2, true)
  release(w, zone)
  h.eq({ #lit(E), E.marker:IsShown() }, { 0, false })
end)

test("the grid cannot be dragged while editing, and a locked grid can be edited and stays locked", function()
  local w, E = started()
  local frame, moved = w.ns.Grid.frame, 0
  frame.StartMoving = function() moved = moved + 1 end
  E.start(); w.flush()
  frame.scripts.OnDragStart(frame)
  h.eq(moved, 0)
  E.stop(); w.flush()
  w.ns.settings().locked, w.ns.settings().layout.mode = true, "manual"
  w.ns.Refresh(); w.flush()
  E.start(); w.flush()
  h.eq(headerFor(E, "cols", "CTRL").mouse, true)
  E.stop(); w.flush()
  h.eq({ w.ns.settings().locked, frame.mouse }, { true, false })
  for _, zone in ipairs(E.zones) do h.eq(zone.mouse, false) end
  w.ns.settings().locked = false
  E.start(); w.flush()
  for _, handle in ipairs(w.ns.Grid.handles) do h.eq(handle:IsShown(), false) end
end)

test("combat ends edit mode, dropping a drag but keeping earlier moves; it cannot start in combat", function()
  local w, E = started()
  E.start(); w.flush()
  drag(w, headerFor(E, "cols", "SHIFT"), w.ns.Grid.layout.cols[""].x + 1, 0)
  local zone = headerFor(E, "cols", "SHIFT")
  press(w, zone, 1, 0)
  point(w, 10000, 0); move(w)
  w.inCombat = true
  w.fire("PLAYER_REGEN_DISABLED"); w.flush()
  release(w, zone)
  h.eq({ E.active, #shownZones(E), E.marker:IsShown() }, { false, 0, false })
  h.eq(w.ns.Grid.model.cols, { "SHIFT", "", "CTRL" })
  E.start(); w.flush()
  h.eq(E.active, false)
  h.eq(w.printed[#w.printed], "ClickGrid: you cannot edit the order in combat.")
end)

test("a redraw during a drag drops the drag", function()
  local w, E = started()
  E.start(); w.flush()
  local zone = headerFor(E, "cols", "SHIFT")
  press(w, zone, 1, 0)
  point(w, 0, 0); move(w)
  w.env.Clicked:ProcessActiveBindings(); w.flush()
  release(w, zone)
  h.eq({ w.ns.Grid.model.cols, E.marker:IsShown() }, { { "", "CTRL", "SHIFT" }, false })
end)

test("the command and the check box turn it on and off; a hidden or empty grid says why not", function()
  local w, E = started()
  w.env.SlashCmdList.CLICKGRID("edit"); w.flush()
  h.eq(E.active, true)
  w.env.SlashCmdList.CLICKGRID("edit"); w.flush()
  h.eq(E.active, false)
  local box = w.ns.Options.table().args.layout.args.order.args.edit
  h.eq({ box.type, box.get() }, { "toggle", false })
  box.set(nil, true); w.flush()
  h.eq({ E.active, box.get() }, { true, true })
  box.set(nil, false); w.flush()
  h.eq({ E.active, box.get() }, { false, false })
  w.env.SlashCmdList.CLICKGRID("hide"); w.flush()
  E.start()
  h.eq({ E.active, w.printed[#w.printed] }, { false, "ClickGrid: show the grid first." })
  w.env.SlashCmdList.CLICKGRID("show"); w.flush()
  for i = #w.bindings, 1, -1 do w.bindings[i] = nil end
  w.ns.Refresh(); w.flush()
  E.start()
  h.eq({ E.active, w.printed[#w.printed] }, { false, "ClickGrid: there is nothing to reorder yet." })
end)
