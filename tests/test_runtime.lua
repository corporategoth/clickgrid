-- Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

local h = require("tests.helpers")
local Wow = require("tests.wow")
local fx = Wow.fx
local Config = h.load("Core/Config.lua").Config

local function labeled(key)
  return { chars = { [key] = { useShared = true, overrides = { ["1||friend"] = { text = "Mine" } } } } }
end

local function shown(w, text) return w.visible()[text] ~= nil end

local function start(opts, setup)
  local w = Wow.new(opts)
  if setup then setup(w) end
  w.login()
  return w
end

local function one() return { fx.binding{ keybind = "BUTTON5", spell = "Blink", global = true } } end

test("saved settings are read at login and changes stay in the saved table", function()
  local saved = { shared = { locked = true, cellAlign = "RIGHT", position = { point = "TOPLEFT",
    relativePoint = "BOTTOMLEFT", x = 321, y = 123 } } }
  local w = start({ bindings = one() }, function(w) w.env.ClickGridDB = saved end)
  h.eq(w.env.ClickGridDB == saved, true)
  h.eq({ w.ns.settings().cellAlign, w.ns.settings().locked }, { "RIGHT", true })
  h.eq({ w.ns.Grid.frame.point[4], w.ns.Grid.frame.point[5] }, { 321, 123 })
  w.env.SlashCmdList.CLICKGRID("unlock"); w.flush()
  h.eq(w.env.ClickGridDB.shared.locked, false)
end)

test("a character is known by first name and surname, and keeps what was saved under the first name", function()
  local w = start({ bindings = one() }, function(w)
    w.env.ClickGridDB = labeled("Tester-Realm")
    w.env.UnitNameUnmodified = function() return "Tester", "Surname" end
  end)
  h.eq(w.ns.charKey, "Tester Surname-Realm")
  h.eq(w.ns.overrides()["1||friend"], { text = "Mine" })
  h.eq(w.env.ClickGridDB.chars["Tester-Realm"], nil)
end)

test("where names are unique in a region the realm is left out", function()
  local w = start({ bindings = one() }, function(w)
    w.env.UnitNameUnmodified = function() return "Tester", "Surname" end
    w.env.RegionalUniqueNamesEnabled = function() return true end
  end)
  h.eq(w.ns.charKey, "Tester Surname")
end)

test("an old record is claimed once, and never replaces one under the new name", function()
  local db = labeled("A")
  Config.init(db, "A B", "A")
  h.eq({ db.chars["A B"].overrides["1||friend"].text, db.chars.A }, { "Mine", nil })
  db.chars.A = { useShared = true, overrides = {} }
  Config.init(db, "A B", "A")
  h.eq(db.chars["A B"].overrides["1||friend"].text, "Mine")
end)

test("wrongly typed saved data falls back to defaults, keeps what it replaced and raises nothing", function()
  for _, bad in ipairs({
    { shared = "x" }, { version = "x" }, { chars = "x" }, { chars = { ["Tester-Realm"] = true } },
    { chars = { ["Tester-Realm"] = { overrides = "x" } } }, { shared = { styles = "x", layout = 5 } },
    { chars = { ["Tester-Realm"] = { overrides = { ["abc||friend"] = { text = "a" }, ["1|HYPER|friend"] = { text = "b" },
                                                   ["1||enemy"] = "x" } } } },
  }) do
    local w = start({ bindings = one() }, function(w) w.env.ClickGridDB = bad end)
    h.eq(shown(w, "Blink"), true)
  end
  local db = Config.init({ shared = { styles = "x" } }, "A")
  h.eq({ db.damaged["shared.styles"], type(db.shared.styles) }, { "x", "table" })
end)

test("a cast written twice with different conditions dims only when neither applies", function()
  local w = start({ bindings = { fx.binding{ keybind = "BUTTON5", type = "MACRO", global = true,
    macro = "/cast [help,combat]Renew; [help,nocombat]Renew" } } })
  w.ns.settings().dimUnusable.enabled = true
  w.ns.Refresh(); w.flush()
  h.eq(w.visible()["Renew"].alpha, 1)
  w.inCombat = true
  w.ns.Dimmer.update()
  h.eq(w.visible()["Renew"].alpha, 1)
end)

test("an item cast by name with /cast is shown, not taken for an unlearned spell", function()
  local w = start({ bindings = { fx.binding{ keybind = "BUTTON5", type = "MACRO", global = true,
    macro = "/cast Heavy Bandage" } } }, function(w)
    w.items["Heavy Bandage"] = true
    local info = w.env.C_Spell.GetSpellInfo
    w.env.C_Spell.GetSpellInfo = function(id) if id == "Heavy Bandage" then return nil end return info(id) end
  end)
  h.eq(shown(w, "Heavy Bandage"), true)
end)

test("changing equipment rereads the bindings", function()
  local w = start({ bindings = one() })
  w.bindings[1] = fx.binding{ keybind = "BUTTON5", spell = "Frostbolt", global = true }
  w.fire("PLAYER_EQUIPMENT_CHANGED", 13); w.flush()
  h.eq(shown(w, "Frostbolt"), true)
end)

test("the debug report explains the grid and cannot be garbled by the game's escape character", function()
  local w = start({ bindings = { fx.binding{ keybind = "CTRL-BUTTON5", spell = "Blink", global = true } } })
  w.ns.settings().unlearned = "dim"
  w.ns.Options.setOverride(4, "", "global", "Note", false); w.flush()
  w.env.SlashCmdList.CLICKGRID("debug")
  local text = w.ns.debugBox.text
  for _, wanted in ipairs({ "check it for names before you share it", "unlearned = dim", "dimming = off",
    "screen height", "SPELL CTRL-BUTTON5 order 1, unit frames no, elsewhere yes", "label 4//global: Note" }) do
    if not text:find(wanted, 1, true) then error("missing: " .. wanted .. "\n" .. text) end
  end
  h.eq(text:find("|", 1, true), nil)
end)
