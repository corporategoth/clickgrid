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

local function shownTabs(E)
  local out = {}
  for _, tab in ipairs(E.tabs) do
    if tab:IsShown() then out[#out + 1] = tab.axis .. " " .. tab.label.text end
  end
  return out
end

local function tabFor(E, axis, key)
  for _, tab in ipairs(E.tabs) do
    if tab:IsShown() and tab.axis == axis and tab.key == key then return tab end
  end
  error("no tab for " .. axis .. " " .. tostring(key))
end

-- Puts the pointer over a point of the grid's cells, in the layout's coordinates. The fake frame's corner is 100, 500.
local function point(w, x, y)
  w.cursor = { 100 + 6 + x, 500 - 6 - y }
end

local function move(w, E)
  w.ns.Grid.frame.scripts.OnUpdate(w.ns.Grid.frame, 0.1)
end

local function drag(w, E, axis, key, x, y)
  local tab = tabFor(E, axis, key)
  tab.scripts.OnMouseDown(tab, "LeftButton")
  point(w, x, y); move(w, E)
  tab.scripts.OnMouseUp(tab, "LeftButton"); w.flush()
end

test("edit mode shows a tab for every row and column, whatever the headers, and moves nothing", function()
  local w, E = started()
  w.ns.settings().headers = { row = "none", col = "icons" }
  w.ns.Refresh(); w.flush()
  local width, height = w.ns.Grid.frame.width, w.ns.Grid.frame.height
  h.eq(#shownTabs(E), 0)
  E.start(); w.flush()
  h.eq(shownTabs(E), { "cols Normal", "cols Ctrl", "cols Shift", "rows Middle", "rows Forward", "rows Back" })
  h.eq({ E.done:IsShown(), w.ns.Grid.gear:IsShown(), w.ns.Grid.frame.width, w.ns.Grid.frame.height },
       { true, false, width, height })
  E.done.scripts.OnClick(E.done); w.flush()
  h.eq({ #shownTabs(E), E.done:IsShown(), w.ns.Grid.gear:IsShown(), E.active }, { 0, false, true, false })
end)

test("dragging a column tab drops the column where it is released, and saves", function()
  local w, E = started()
  E.start(); w.flush()
  local L = w.ns.Grid.layout
  drag(w, E, "cols", "SHIFT", L.cols[""].x + 1, 0)
  h.eq(w.ns.Grid.model.cols, { "SHIFT", "", "CTRL" })
  h.eq(w.ns.settings().order.cols, { "SHIFT", "", "CTRL" })
  L = w.ns.Grid.layout
  drag(w, E, "cols", "SHIFT", L.cols.CTRL.x + L.cols.CTRL.w - 1, 0)
  h.eq(w.ns.Grid.model.cols, { "", "CTRL", "SHIFT" })
end)

test("dragging a row tab moves the row", function()
  local w, E = started()
  E.start(); w.flush()
  local L = w.ns.Grid.layout
  drag(w, E, "rows", 4, 0, L.rows[3].y + 1)
  h.eq(w.ns.Grid.model.rows, { 4, 3, 5 })
end)

test("while dragging, the moving column is marked and a line shows where it will land", function()
  local w, E = started()
  E.start(); w.flush()
  local L = w.ns.Grid.layout
  local tab = tabFor(E, "cols", "SHIFT")
  tab.scripts.OnMouseDown(tab, "LeftButton")
  point(w, L.cols[""].x + 1, 0); move(w, E)
  h.eq({ E.highlight:IsShown(), E.marker:IsShown() }, { true, true })
  h.eq({ E.highlight.width, E.highlight.point[4] }, { L.cols.SHIFT.w, 6 + L.cols.SHIFT.x })
  h.eq(E.marker.point[4] < 6 + L.cols[""].x + 1, true)
  point(w, L.cols.CTRL.x + L.cols.CTRL.w - 1, 0); move(w, E)
  h.eq(E.marker.point[4] > 6 + L.cols.CTRL.x + L.cols.CTRL.w / 2, true)
  tab.scripts.OnMouseUp(tab, "LeftButton"); w.flush()
  h.eq({ E.highlight:IsShown(), E.marker:IsShown() }, { false, false })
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
  local tab = tabFor(E, "cols", "CTRL")
  h.eq(tab.mouse, true)
  E.stop(); w.flush()
  h.eq({ w.ns.settings().locked, frame.mouse }, { true, false })
  w.ns.settings().locked = false
  E.start(); w.flush()
  for _, handle in ipairs(w.ns.Grid.handles) do h.eq(handle:IsShown(), false) end
end)

test("combat ends edit mode, dropping a drag but keeping earlier moves; it cannot start in combat", function()
  local w, E = started()
  E.start(); w.flush()
  local L = w.ns.Grid.layout
  drag(w, E, "cols", "SHIFT", L.cols[""].x + 1, 0)
  local tab = tabFor(E, "cols", "SHIFT")
  tab.scripts.OnMouseDown(tab, "LeftButton")
  point(w, 10000, 0); move(w, E)
  w.inCombat = true
  w.fire("PLAYER_REGEN_DISABLED"); w.flush()
  tab.scripts.OnMouseUp(tab, "LeftButton"); w.flush()
  h.eq({ E.active, #shownTabs(E), E.marker:IsShown() }, { false, 0, false })
  h.eq(w.ns.Grid.model.cols, { "SHIFT", "", "CTRL" })
  E.start(); w.flush()
  h.eq(E.active, false)
  h.eq(w.printed[#w.printed], "ClickGrid: you cannot edit the order in combat.")
end)

test("a redraw during a drag drops the drag", function()
  local w, E = started()
  E.start(); w.flush()
  local tab = tabFor(E, "cols", "SHIFT")
  tab.scripts.OnMouseDown(tab, "LeftButton")
  point(w, 0, 0); move(w, E)
  w.env.Clicked:ProcessActiveBindings(); w.flush()
  tab.scripts.OnMouseUp(tab, "LeftButton"); w.flush()
  h.eq({ w.ns.Grid.model.cols, E.marker:IsShown() }, { { "", "CTRL", "SHIFT" }, false })
end)

test("the command and the button start it; a hidden or empty grid says why not", function()
  local w, E = started()
  w.env.SlashCmdList.CLICKGRID("edit"); w.flush()
  h.eq(E.active, true)
  w.env.SlashCmdList.CLICKGRID("edit"); w.flush()
  h.eq(E.active, false)
  local closed = 0
  w.ns.Window.close = function() closed = closed + 1 end
  w.ns.Options.table().args.layout.args.order.args.edit.func(); w.flush()
  h.eq({ E.active, closed }, { true, 1 })
  E.stop(); w.flush()
  w.env.SlashCmdList.CLICKGRID("hide"); w.flush()
  E.start()
  h.eq({ E.active, w.printed[#w.printed] }, { false, "ClickGrid: show the grid first." })
  w.env.SlashCmdList.CLICKGRID("show"); w.flush()
  for i = #w.bindings, 1, -1 do w.bindings[i] = nil end
  w.ns.Refresh(); w.flush()
  E.start()
  h.eq({ E.active, w.printed[#w.printed] }, { false, "ClickGrid: there is nothing to reorder yet." })
end)
