-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Style = h.load("Core/Keys.lua", "Core/Style.lua").Style

local function styles()
  return { default = { color = "white", size = 16 }, headers = { row = { color = "gold" }, col = {} },
           kinds = { friend = { color = "green" } }, rows = { [1] = { color = "rowc", size = 20 } },
           cols = { CTRL = { color = "colc", font = "colfont" } }, cells = { ["1|CTRL"] = { size = 30 } } }
end

test("precedence per property", function()
  local s = styles()
  h.eq(Style.resolve(s, "size", "friend", 1, "CTRL"), 30)
  h.eq(Style.resolve(s, "color", "friend", 1, "CTRL"), "green")
  h.eq(Style.resolve(s, "font", "friend", 1, "CTRL"), "colfont")
  h.eq(Style.resolve(s, "color", "enemy", 1, "CTRL"), "rowc")
  h.eq(Style.resolve(s, "color", "enemy", 4, "CTRL"), "colc")
  h.eq(Style.resolve(s, "color", "enemy", 4, ""), "white")
  h.eq(Style.resolve(s, "outline", "enemy", 4, ""), nil)
end)

test("cleared kind color lets row show", function()
  local s = styles()
  s.kinds.friend.color = false
  h.eq(Style.resolve(s, "color", "friend", 1, ""), "rowc")
  s.default.shadow = false
  h.eq(Style.resolve(s, "shadow", "friend", 1, ""), nil)
end)

test("an explicit off is not the same as inherit for shadow", function()
  local s = styles()
  s.default.shadow = true
  s.rows[1].shadow = "off"
  h.eq(Style.resolve(s, "shadow", "friend", 1, ""), "off")
end)

test("headers", function()
  local s = styles()
  h.eq(Style.resolve(s, "color", "rowHeader", 1, nil), "gold")
  h.eq(Style.resolve(s, "size", "rowHeader", 1, nil), 20)
  h.eq(Style.resolve(s, "color", "colHeader", nil, "CTRL"), "colc")
  h.eq(Style.resolve(s, "size", "colHeader", nil, "CTRL"), 16)
end)

test("background order", function()
  local b = { grid = "g", rows = { [1] = "r" }, cols = { CTRL = "c" }, cells = { ["1|CTRL"] = "x" } }
  h.eq(Style.background(b, 1, "CTRL"), "x")
  h.eq(Style.background(b, 1, ""), "r")
  h.eq(Style.background(b, 4, "CTRL"), "c")
  h.eq(Style.background(b, 4, ""), nil)
end)

test("an icon color comes from the single header, then all headers, then the artwork's own", function()
  local icons = { row = { line = "all", fill = "allfill" }, col = {}, rows = { [1] = { line = "one", fill = false } },
                  cols = { CTRL = { hot = "ctrl" } } }
  h.eq(Style.iconColor(icons, "row", 1, "line"), "one")
  h.eq(Style.iconColor(icons, "row", 1, "fill"), "allfill")
  h.eq(Style.iconColor(icons, "row", 2, "line"), "all")
  h.eq(Style.iconColor(icons, "col", "CTRL", "hot"), "ctrl")
  h.eq(Style.iconColor(icons, "col", "ALT", "line"), Style.ICON_COLORS.line)
  h.eq(Style.ICON_COLORS.fill, { 0.16, 0.16, 0.16, 0.9 })
end)
