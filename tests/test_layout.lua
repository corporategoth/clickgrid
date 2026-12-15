-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local ns = h.load("Core/Keys.lua", "Core/Model.lua", "Core/Layout.lua")

local function measure(text) return #text * 10, 10 end

local function build(list, drop)
  local entries = {}
  for i, x in ipairs(list) do entries[i] = { button = x[1], mods = x[2], line = x[3], text = x[4] } end
  return ns.Model.build(entries, {}, drop ~= false, "hide")
end

local function cfg(over)
  local out = { mode = "full", manualWidths = {}, padding = 2, gap = 1, headers = { row = "words", col = "words" },
                rowNames = { [1] = "Left", [4] = "Back" }, colNames = { [""] = "N", CTRL = "C", ALT = "A" } }
  for k, v in pairs(over or {}) do out[k] = v end
  return out
end

local sample = { { 1, "", "friend", "aaaa" }, { 1, "CTRL", "friend", "a" }, { 1, "CTRL", "enemy", "aaaaaaaa" },
                 { 4, "", "global", "g" } }

local function sizes(over)
  local L = ns.Layout.compute(build(sample), cfg(over), measure)
  return { L.cols[""].w, L.cols.CTRL.w, L.rows[1].h, L.rows[4].h }
end

test("each mode", function()
  h.eq(sizes(), { 44, 84, 24, 14 })
  h.eq(sizes{ mode = "rows" }, { 84, 84, 24, 14 })
  h.eq(sizes{ mode = "columns" }, { 44, 84, 24, 24 })
  h.eq(sizes{ mode = "fixed" }, { 84, 84, 24, 24 })
  h.eq(sizes{ mode = "fixed", fixedW = 50, fixedH = 30 }, { 50, 50, 30, 30 })
  local widths = { [""] = 100, SHIFT = 200 }
  h.eq(sizes{ mode = "manual", manualWidths = widths }, { 100, 84, 24, 14 })
  h.eq(widths.SHIFT, 200)
end)

test("positions and totals", function()
  local L = ns.Layout.compute(build(sample), cfg(), measure)
  h.eq({ L.rowHeaderW, L.colHeaderH, L.width, L.height }, { 40, 10, 170, 50 })
  h.eq({ L.cols[""].x, L.cols.CTRL.x, L.rows[1].y, L.rows[4].y }, { 41, 86, 11, 36 })
  h.eq({ L.cells["1|CTRL"].x, L.cells["1|CTRL"].y, L.cells["1|CTRL"].w, L.cells["1|CTRL"].h }, { 86, 11, 84, 24 })
  h.eq(L.cells["4|CTRL"], nil)
end)

local function yOf(L, slot, kind)
  for _, line in ipairs(L.cells[slot].lines) do
    if line.kind == kind then return line.y end
  end
end

test("target casts reserve the widest and share a y", function()
  local L = ns.Layout.compute(build{ { 1, "", "enemy", "a" }, { 1, "", "friendDead", "aaaaaa" } }, cfg(), measure)
  h.eq(L.cols[""].w, 64)
  h.eq(#L.cells["1|"].lines, 2)
  h.eq(yOf(L, "1|", "enemy"), yOf(L, "1|", "friendDead"))
  h.eq(L.cells["1|"].lines[1].runs[1].text ~= nil, true)
end)

test("screenshot rows", function()
  local L = ns.Layout.compute(build{ { 1, "", "friend", "f" }, { 1, "", "enemy", "e" }, { 1, "SHIFT", "enemy", "e" },
                                     { 1, "ALT", "special", "s" } }, cfg(), measure)
  h.eq({ L.rows[1].h, yOf(L, "1|SHIFT", "enemy"), yOf(L, "1|ALT", "special") }, { 24, 12, 7 })
end)

test("a row with friend in one cell and target in another is two lines", function()
  local L = ns.Layout.compute(build{ { 1, "", "friend", "f" }, { 1, "SHIFT", "enemy", "e" } }, cfg(), measure)
  h.eq({ L.rows[1].h, yOf(L, "1|", "friend"), yOf(L, "1|SHIFT", "enemy") }, { 24, 2, 12 })
end)

test("three-line cell", function()
  local L = ns.Layout.compute(build{ { 1, "", "friend", "f" }, { 1, "", "global", "g" }, { 1, "", "enemy", "e" } }, cfg(), measure)
  h.eq({ L.rows[1].h, yOf(L, "1|", "friend"), yOf(L, "1|", "global"), yOf(L, "1|", "enemy") }, { 34, 2, 12, 22 })
end)

test("top and middle without bottom", function()
  local L = ns.Layout.compute(build{ { 1, "", "friend", "f" }, { 1, "", "global", "g" }, { 1, "SHIFT", "enemy", "e" } },
                              cfg(), measure)
  h.eq(yOf(L, "1|", "global"), 12)
end)

test("headers", function()
  local L = ns.Layout.compute(build(sample), cfg{ headers = { row = "none", col = "none" } }, measure)
  h.eq({ L.rowHeaderW, L.colHeaderH, L.cols[""].x, L.rows[1].y }, { 0, 0, 0, 0 })
  -- an icon-mode lone Normal column measures zero wide
  local lone = ns.Layout.compute(build{ { 1, "", "friend", "f" } }, cfg(), function(text, kind)
    if kind == "colHeader" then return 0, 10 end
    return measure(text)
  end)
  h.eq({ lone.colHeaderH, lone.rows[1].y }, { 0, 0 })
  local empty = ns.Layout.compute(build{}, cfg(), measure)
  h.eq({ empty.width, empty.height }, { 0, 0 })
end)

test("a wide column header widens its column", function()
  local L = ns.Layout.compute(build{ { 1, "", "friend", "f" } }, cfg{ colNames = { [""] = "Normal" } }, measure)
  h.eq(L.cols[""].w, 64)
end)

test("a cast for friend or enemy sits in the middle, above the global one, and gets its own line", function()
  local L = ns.Layout.compute(build{ { 1, "", "friend", "f" }, { 1, "", "either", "e" }, { 1, "", "global", "g" },
                                     { 1, "", "enemy", "x" } }, cfg(), measure)
  local either, global = yOf(L, "1|", "either"), yOf(L, "1|", "global")
  h.eq({ L.rows[1].h, either < global, either > yOf(L, "1|", "friend"), global < yOf(L, "1|", "enemy") },
    { 2 + 4 * 10 + 2, true, true, true })
end)
