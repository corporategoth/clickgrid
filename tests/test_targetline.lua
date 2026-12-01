-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local pick = h.load("Core/TargetLine.lua").TargetLine.pick

test("no target shows the friendly dead cast", function() h.eq(pick{ exists = false }, "friendDead") end)
test("dead friend and dead enemy", function()
  h.eq(pick{ exists = true, dead = true, friendly = true }, "friendDead")
  h.eq(pick{ exists = true, dead = true, friendly = false }, "enemyDead")
  h.eq(pick{ exists = true, dead = true, friendly = false, attackable = false }, "enemyDead")
end)
test("living target", function()
  h.eq(pick{ exists = true, dead = false, attackable = true }, "enemy")
  h.eq(pick{ exists = true, dead = false, attackable = false }, "friendDead")
end)
test("unreadable values blank the line", function()
  h.eq(pick{}, nil)
  h.eq(pick{ exists = true, attackable = true }, nil)
  h.eq(pick{ exists = true, dead = true }, nil)
  h.eq(pick{ exists = true, dead = false, friendly = false }, nil)
end)
