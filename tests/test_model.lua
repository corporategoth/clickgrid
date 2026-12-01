-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Model = h.load("Core/Keys.lua", "Core/Model.lua").Model

local function e(button, mods, line, text, over)
  local out = { button = button, mods = mods, line = line, text = text }
  for k, v in pairs(over or {}) do out[k] = v end
  return out
end

test("joins and dedupes", function()
  local m = Model.build({ e(1, "", "friend", "A"), e(1, "", "friend", "B"), e(1, "", "friend", "A") }, {}, true, "hide")
  h.eq(m.cells["1|"].friend, "A / B")
  h.eq(#m.cells["1|"].runs.friend, 2)
end)

test("runs keep icon, ref and when", function()
  local ref, when = { type = "spell", id = 1 }, { combat = true }
  local m = Model.build({ e(1, "", "friend", "A", { icon = 7, ref = ref, when = when }) }, {}, true, "hide")
  h.eq(m.cells["1|"].runs.friend[1], { text = "A", unknown = false, icon = 7, ref = ref, when = when })
end)

test("override replaces, hides, creates", function()
  local m = Model.build({ e(1, "", "friend", "A"), e(1, "", "enemy", "B") }, {
    ["1||friend"] = { text = "Mine" }, ["1||enemy"] = { hidden = true }, ["5|CTRL|global"] = { text = "New" } }, true, "hide")
  h.eq(m.cells["1|"].friend, "Mine")
  h.eq(m.cells["1|"].runs.friend,
    { { text = "Mine", unknown = false, follows = { { text = "A", unknown = false } } } })
  h.eq(m.cells["1|"].enemy, nil)
  h.eq(m.cells["5|CTRL"].global, "New")
  h.eq(m.rows, { 1, 5 })
end)

test("hidden last line drops its row and column", function()
  local m = Model.build({ e(1, "", "friend", "A"), e(4, "ALT", "friend", "B") }, { ["4|ALT|friend"] = { hidden = true } }, true, "hide")
  h.eq({ m.rows, m.cols }, { { 1 }, { "" } })
  h.eq(m.cells["4|ALT"], nil)
end)

test("dropEmpty drops Normal and Left too", function()
  local m = Model.build({ e(5, "CTRL", "global", "A") }, {}, true, "hide")
  h.eq({ m.rows, m.cols }, { { 5 }, { "CTRL" } })
end)

test("dropEmpty false keeps base rows and columns", function()
  local m = Model.build({ e(8, "CTRL-ALT", "global", "A") }, {}, false, "hide")
  h.eq({ m.rows, m.cols }, { { 1, 3, 2, 5, 4, 8 }, { "", "CTRL", "SHIFT", "ALT", "CTRL-ALT" } })
end)

test("dead-only cell keeps its row", function()
  local m = Model.build({ e(2, "", "enemyDead", "A") }, {}, true, "hide")
  h.eq(m.rows, { 2 })
end)

test("nothing bound gives empty rows and cols", function()
  local m = Model.build({}, {}, true, "hide")
  h.eq({ m.rows, m.cols, m.cells }, { {}, {}, {} })
end)

test("hide drops an unknown-only column", function()
  local m = Model.build({ e(1, "", "friend", "A"), e(1, "ALT", "friend", "B", { unknown = true }) }, {}, true, "hide")
  h.eq(m.cols, { "" })
end)

test("dim keeps it and marks the run", function()
  local m = Model.build({ e(1, "ALT", "friend", "B", { unknown = true }) }, {}, true, "dim")
  h.eq(m.cols, { "ALT" })
  h.eq(m.cells["1|ALT"].runs.friend[1].unknown, true)
end)

test("known wins over unknown for the same name", function()
  local m = Model.build({ e(1, "", "friend", "A", { unknown = true }), e(1, "", "friend", "A", { icon = 3 }) }, {}, true, "dim")
  h.eq(m.cells["1|"].runs.friend, { { text = "A", unknown = false, icon = 3 } })
end)
