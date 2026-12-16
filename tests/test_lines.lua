-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx

local function started()
  local w = Wow.new{ bindings = {
    fx.binding{ keybind = "BUTTON5", spell = "Blink", global = true, uid = 1 },
    fx.binding{ keybind = "CTRL-BUTTON4", spell = "Fear", global = true, uid = 2 } } }
  w.login()
  local s = w.ns.settings()
  s.lines.thickness, s.layout.gap = 2, 8
  return w, s
end

local function redraw(w) w.ns.Refresh(); w.flush() end

-- Drawn rules as "x,y wxh", in a fixed order.
local function rules(w)
  local out = {}
  for _, r in ipairs(w.ns.Grid.rules) do out[#out + 1] = string.format("%d,%d %dx%d", r.x, r.y, r.w, r.h) end
  table.sort(out)
  return out
end

local function wanted(list)
  local out = {}
  for _, r in ipairs(list) do out[#out + 1] = string.format("%d,%d %dx%d", unpack(r)) end
  table.sort(out)
  return out
end

test("no lines until they are turned on", function()
  local w = started()
  redraw(w)
  h.eq(#w.ns.Grid.rules, 0)
end)

test("lines run through the middle of each gap, headers included", function()
  local w, s = started()
  s.lines.enabled = true
  redraw(w)
  local L = w.ns.Grid.layout
  h.eq(rules(w), wanted({
    { L.cols[""].x - 5, 0, 2, L.height }, { L.cols.CTRL.x - 5, 0, 2, L.height },
    { 0, L.rows[5].y - 5, L.width, 2 }, { 0, L.rows[4].y - 5, L.width, 2 },
  }))
end)

test("with headers left out, only the cells are divided; the border stays around the headers", function()
  local w, s = started()
  s.lines.enabled, s.lines.headers, s.border.enabled = true, false, true
  redraw(w)
  local L = w.ns.Grid.layout
  local left, top = L.cols[""].x, L.rows[5].y
  h.eq(rules(w), wanted({
    { L.cols.CTRL.x - 5, top, 2, L.height - top }, { left, L.rows[4].y - 5, L.width - left, 2 },
  }))
  local border = w.ns.Grid.border
  local frame = w.ns.Grid.frame
  h.eq({ border.point[4], border.point[5], border.width, border.height }, { 0, 0, frame.width, frame.height })
  h.eq(border.backdrop ~= nil, true)
end)

test("the border surrounds the whole grid with headers included, and goes when off", function()
  local w, s = started()
  s.border.enabled = true
  redraw(w)
  local frame, border = w.ns.Grid.frame, w.ns.Grid.border
  h.eq({ border.point[4], border.point[5], border.width, border.height }, { 0, 0, frame.width, frame.height })
  h.eq(frame.backdrop, nil)
  s.border.enabled = false
  redraw(w)
  h.eq(border.backdrop, nil)
end)

test("without headers or space between cells, lines still sit on the boundaries", function()
  local w, s = started()
  s.lines.enabled, s.layout.gap = true, 0
  s.headers = { row = "none", col = "none" }
  redraw(w)
  local L = w.ns.Grid.layout
  h.eq(rules(w), wanted({ { L.cols.CTRL.x - 1, 0, 2, L.height }, { 0, L.rows[4].y - 1, L.width, 2 } }))
end)

test("line settings can be changed", function()
  local w = started()
  local args = w.ns.Options.table().args.appearance.args.lines.args
  args.linesOn.set(nil, true)
  args.linesHeaders.set(nil, false)
  args.linesThickness.set(nil, 3)
  args.linesColor.set(nil, 1, 0, 0, 1)
  local lines = w.ns.settings().lines
  h.eq({ lines.enabled, lines.headers, lines.thickness, lines.color }, { true, false, 3, { 1, 0, 0, 1 } })
end)

-- Child frames draw over their parent's text and icons unless they share its level.
test("the border stays behind the cell contents", function()
  local w, s = started()
  s.border.enabled = true
  redraw(w)
  h.eq(w.ns.Grid.border:GetFrameLevel(), w.ns.Grid.frame:GetFrameLevel())
end)
