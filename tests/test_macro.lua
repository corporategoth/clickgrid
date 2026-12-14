-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local M = h.load("Core/Macro.lua").Macro
local PALADIN = require("tests.fixtures").PALADIN

-- What a clause places, without whether it always runs (the test below).
local function placed(casts)
  local out = {}
  for index, cast in ipairs(casts or {}) do
    out[index] = { name = cast.name, lines = cast.lines, combat = cast.combat }
  end
  return out
end

test("paladin macro sorts into four lines", function()
  h.eq(placed(M.parse(PALADIN)), {
    { name = "Flash of Light", lines = { "friend" } },
    { name = "Redemption", lines = { "friendDead" }, combat = false },
    { name = "Cannibalize", lines = { "enemyDead" }, combat = false },
    { name = "Holy Strike", lines = { "enemy" } } })
end)

test("several groups, rank and bang", function()
  h.eq(placed(M.parse("#showtooltip\n/CAST [help][harm,nodead] !Smite(Rank 3)")),
       { { name = "Smite", lines = { "friend", "enemy" } } })
end)

test("combat is nil when groups disagree", function()
  h.eq(M.parse("/cast [help,combat][harm,nocombat]Smite")[1].combat, nil)
  h.eq(M.parse("/use [help,combat]Bandage")[1].combat, true)
end)

test("unplaced clause keeps its name", function()
  h.eq(placed(M.parse("/cast [@cursor]Blizzard")), { { name = "Blizzard", lines = {} } })
  h.eq(placed(M.parse("/cast [help]Renew; Smite"))[2], { name = "Smite", lines = {} })
  h.eq(M.parse("/cast [help][@focus]Renew")[1].lines, {})
  h.eq(M.parse("/cast [nohelp]Smite")[1].lines, {})
end)

test("parentheses that are not a rank stay in the name", function()
  h.eq(M.parse("/cast [help]Faerie Fire (Feral)")[1].name, "Faerie Fire (Feral)")
end)

test("unsupported or malformed input is nil", function()
  for _, bad in ipairs({ "", "/run foo()", "/castsequence a, b", "/castrandom a, b", "/userandom a", "/cast [help Renew",
                         "/cast help]Renew", "/cast [help]Renew;;Smite", "/cast ;", "/use 13",
                         "/use [help]item:6948", "/cast [help]" }) do
    if M.parse(bad) ~= nil then error("not nil: " .. bad) end
  end
  h.eq(M.parse(nil), nil)
end)

test("a trailing semicolon is ignored, as the game does", function()
  h.eq(placed(M.parse("/cast [help]Renew;[harm]Smite; ")), {
    { name = "Renew", lines = { "friend" } }, { name = "Smite", lines = { "enemy" } } })
end)

test("a cast always runs when nothing but its target decides it", function()
  local function always(text) return M.parse(text)[1].always end
  h.eq(always("/cast Water Shield"), true)
  h.eq(always("/cast [@mouseover] Heal"), true)
  h.eq(always("/cast [target=focus] Heal"), true)
  h.eq(always("/cast [help] Heal"), true)
  h.eq(always("/cast [mod:shift] Heal"), false)
  h.eq(always("/cast [combat] Heal"), false)
  h.eq(always("/cast [nodead] Heal"), false)
  h.eq(always("/cast [help][harm] Heal"), false)
  h.eq(M.parse("/cast [help] Heal")[1].targeted, true)
  h.eq(M.parse("/cast Heal")[1].targeted, false)
end)
